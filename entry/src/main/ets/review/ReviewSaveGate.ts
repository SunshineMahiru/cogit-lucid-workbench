import { ReviewPayload } from '../model/ReviewPayload';

/** Whether a review may be saved, and the reason shown when it may not. */
export interface SaveGateOutcome {
  allowed: boolean;
  reason: string;
}

/**
 * Save gate: the scene is the lower bound. A review saves once the scene carries text
 * or a material is cited; the other five zones stay optional.
 */
export function saveGate(payload: ReviewPayload, materialIds: string[]): SaveGateOutcome {
  if (payload.scene.trim().length === 0 && materialIds.length === 0) {
    return { allowed: false, reason: '先写一句现场，或引用一条材料' };
  }
  return { allowed: true, reason: '' };
}