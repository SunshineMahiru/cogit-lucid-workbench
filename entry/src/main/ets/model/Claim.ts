import { ClaimScope } from './ClaimScope';
import { Prediction } from './Prediction';
import { PredictionStatus } from './PredictionStatus';
import { ProbabilityBand } from './ProbabilityBand';
import { SecurityLevel } from './SecurityLevel';

/** A claim is open until settled; a superseded one keeps its history read-only. */
export type ClaimStatus = 'open' | 'settled' | 'superseded';

/**
 * One assertion with a stated reach. A prediction is the testable case of a claim;
 * an interpretation about a person is a claim too, and is capped the same way.
 */
export interface Claim {
  id: string;
  text: string;
  scope: ClaimScope;
  /** Verbal band; empty when the author did not state one */
  probabilityBand: ProbabilityBand | '';
  /** Optional numeric probability in 0..100; null means not quantified */
  probabilityValue: number | null;
  /** Required below full strength: why the evidence cannot carry more */
  downgradeReason: string;
  testable: boolean;
  criterion: string;
  /** Local date in YYYY-MM-DD; empty when the claim has no deadline */
  dueAt: string;
  modelId: string;
  rootId: string;
  version: number;
  status: ClaimStatus;
  /** Prediction id when this claim is projected from the prediction log; empty for native claims */
  originId: string;
  level: SecurityLevel;
  createdAt: number;
}

/** Narrows a stored value; unknown values read as an open claim. */
export function toClaimStatus(value: string): ClaimStatus {
  if (value === 'settled') {
    return 'settled';
  }
  if (value === 'superseded') {
    return 'superseded';
  }
  return 'open';
}

/** A fresh claim reaches only as far as the author's own model until evidence says otherwise. */
export function createClaim(text: string, now: number): Claim {
  return {
    id: `claim_${now}`,
    text: text,
    scope: 'my_model',
    probabilityBand: '',
    probabilityValue: null,
    downgradeReason: '',
    testable: false,
    criterion: '',
    dueAt: '',
    modelId: '',
    rootId: '',
    version: 1,
    status: 'open',
    originId: '',
    level: SecurityLevel.LOCAL_ONLY,
    createdAt: now
  };
}

/**
 * Projects a stored prediction onto the claim shape. The reach and the downgrade reason come
 * from the record when it states them; an older row that never stated a reach reads as the
 * author's own model. A claim is testable only when the record names what would falsify it.
 */
export function claimFromPrediction(prediction: Prediction): Claim {
  const settled = prediction.status === PredictionStatus.SETTLED;
  const criterion = prediction.falsification ?? '';
  return {
    id: `claim_of_${prediction.id}`,
    text: prediction.judgment,
    scope: prediction.claimScope ?? 'my_model',
    probabilityBand: '',
    probabilityValue: prediction.confidence,
    downgradeReason: prediction.downgradeReason ?? '',
    testable: criterion.trim().length > 0,
    criterion: criterion,
    dueAt: prediction.settlementDate,
    modelId: prediction.modelId ?? '',
    rootId: prediction.rootId ?? '',
    version: prediction.version,
    status: settled ? 'settled' : 'open',
    originId: prediction.id,
    level: prediction.level ?? SecurityLevel.LOCAL_ONLY,
    createdAt: prediction.createdAt
  };
}