import { relationalStore } from '@kit.ArkData';
import { ClaimDao } from '../db/dao/ClaimDao';
import { ClaimEvidenceDao } from '../db/dao/ClaimEvidenceDao';
import { EvidenceItemDao } from '../db/dao/EvidenceItemDao';
import { PredictionDao } from '../db/dao/PredictionDao';
import { planClaimProjection } from './ClaimProjection';

/**
 * Writes the claim of every prediction that has none yet and attaches that prediction's
 * evidence to it. Runs on every launch; origins already projected are skipped, so a second
 * run writes nothing.
 */
export async function backfillClaims(store: relationalStore.RdbStore): Promise<number> {
  const predictions = await new PredictionDao(store).queryAll();
  const origins = await new ClaimDao(store).originIds();
  const plan = planClaimProjection(predictions, origins);
  if (plan.claims.length === 0) {
    return 0;
  }
  const claimDao = new ClaimDao(store);
  const linkDao = new ClaimEvidenceDao(store);
  const evidenceDao = new EvidenceItemDao(store);
  for (const item of plan.claims) {
    await claimDao.insert(item.claim);
    const evidence = await evidenceDao.queryByTarget('prediction', item.predictionId);
    for (const row of evidence) {
      if (!(await linkDao.hasLink(item.claim.id, row.id))) {
        await linkDao.link(item.claim.id, row.id, row.level, item.claim.createdAt);
      }
    }
  }
  return plan.claims.length;
}
