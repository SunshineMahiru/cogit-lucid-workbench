import { SecurityLevel } from './SecurityLevel';

/** One long-running line of intent, tied to a value anchor when the author picks one. */
export interface Direction {
  id: string;
  text: string;
  goal: string;
  /** Id of the value anchor this direction is tied to; empty while unlinked. */
  anchorId: string;
  /** Old plan this direction was projected from; empty for directions written in place. */
  sourcePlanId: string;
  level: SecurityLevel;
  createdAt: number;
}

/** Whether the stored anchor id still resolves to an anchor the author can read. */
export type DirectionAnchorState = 'unlinked' | 'linked';

export function createDirection(text: string, now: number): Direction {
  return {
    id: `dir_${now}`, text: text.trim(), goal: '', anchorId: '', sourcePlanId: '',
    level: SecurityLevel.LOCAL_ONLY, createdAt: now
  };
}

/** A direction stays unlinked while its anchor id is empty or names no stored anchor. */
export function directionAnchorState(direction: Direction, anchorIds: string[]): DirectionAnchorState {
  if (direction.anchorId.length === 0) {
    return 'unlinked';
  }
  return anchorIds.includes(direction.anchorId) ? 'linked' : 'unlinked';
}