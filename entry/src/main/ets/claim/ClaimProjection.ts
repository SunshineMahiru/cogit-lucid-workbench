import { Claim, claimFromPrediction } from '../model/Claim';
import { Prediction } from '../model/Prediction';

/** One claim to write, with the prediction rows its evidence is read from. */
export interface ProjectedClaim {
  claim: Claim;
  /** Prediction id the claim was projected from; its evidence rows are attached to the claim. */
  predictionId: string;
}

/** The whole projection for one store: what to write and what was left alone. */
export interface ClaimProjectionPlan {
  claims: ProjectedClaim[];
  /** Rows skipped because the judgment was blank. */
  skipped: number;
}

/**
 * Projects predictions onto claims, one claim per revision chain. Revisions share a root id, so
 * only the newest version becomes the claim; the older rows stay readable in the prediction
 * table. Origins already present in the claim table are left alone, which keeps the backfill
 * safe to run on every launch.
 */
export function planClaimProjection(predictions: Prediction[],
  existingOrigins: string[]): ClaimProjectionPlan {
  const known: Set<string> = new Set(existingOrigins);
  const newest: Map<string, Prediction> = new Map();
  for (const prediction of predictions) {
    const root = prediction.rootId !== undefined && prediction.rootId.length > 0
      ? prediction.rootId : prediction.id;
    const current = newest.get(root);
    if (current === undefined || prediction.version > current.version ||
      (prediction.version === current.version && prediction.createdAt > current.createdAt)) {
      newest.set(root, prediction);
    }
  }
  const plan: ClaimProjectionPlan = { claims: [], skipped: 0 };
  for (const prediction of newest.values()) {
    const text = prediction.judgment.trim();
    if (text.length === 0) {
      plan.skipped += 1;
      continue;
    }
    if (known.has(prediction.id)) {
      continue;
    }
    plan.claims.push({ claim: claimFromPrediction(prediction), predictionId: prediction.id });
  }
  plan.claims.sort((left: ProjectedClaim, right: ProjectedClaim) =>
    left.claim.createdAt - right.claim.createdAt);
  return plan;
}
