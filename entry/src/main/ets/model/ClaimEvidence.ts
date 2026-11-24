import { SecurityLevel } from './SecurityLevel';

/**
 * Joins a claim to one piece of evidence already stored elsewhere. The note, source and effect
 * stay on the evidence row; this link only says which claim that row bears on.
 */
export interface ClaimEvidence {
  id: string;
  claimId: string;
  evidenceId: string;
  level: SecurityLevel;
  createdAt: number;
}

/** Builds the link a fresh attachment writes. */
export function createClaimEvidence(claimId: string, evidenceId: string, level: SecurityLevel,
  now: number): ClaimEvidence {
  return {
    id: `ce_${claimId}_${evidenceId}`,
    claimId: claimId,
    evidenceId: evidenceId,
    level: level,
    createdAt: now
  };
}
