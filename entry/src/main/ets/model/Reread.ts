import { SecurityLevel } from './SecurityLevel';

/** A reread aims at a value anchor or an early scene. */
export type RereadTarget = 'anchor' | 'scene';

export interface Reread {
  id: string;
  targetType: RereadTarget;
  targetId: string;
  rereadAt: number;
  /** What the text meant when it was written, recalled at this reread. */
  thenUnderstanding: string;
  /** What the same text means today; it never overwrites the earlier reading. */
  nowUnderstanding: string;
  level: SecurityLevel;
}

export function createReread(targetType: RereadTarget, targetId: string, now: number): Reread {
  return {
    id: `rr_${now}`,
    targetType: targetType,
    targetId: targetId,
    rereadAt: now,
    thenUnderstanding: '',
    nowUnderstanding: '',
    level: SecurityLevel.LOCAL_ONLY
  };
}

export function toRereadTarget(value: string): RereadTarget {
  return value === 'scene' ? 'scene' : 'anchor';
}

export function rereadTargetText(value: RereadTarget): string {
  return value === 'scene' ? '早期现场' : '价值锚点';
}