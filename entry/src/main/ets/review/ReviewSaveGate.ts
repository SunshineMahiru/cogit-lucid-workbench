import { hasAnyZone, ReviewPayload } from '../model/ReviewPayload';

/** Whether a review may be saved, and the reason shown when it may not. */
export interface SaveGateOutcome {
  allowed: boolean;
  reason: string;
}

/**
 * Current save gate: blocks only when all six zones are empty and no material is cited.
 * The scene-only lower bound is not enforced here yet; this preserves today's behavior.
 */
export function saveGate(payload: ReviewPayload, materialIds: string[]): SaveGateOutcome {
  if (!hasAnyZone(payload) && materialIds.length === 0) {
    return { allowed: false, reason: '先写一句现场，或引用一条材料' };
  }
  return { allowed: true, reason: '' };
}