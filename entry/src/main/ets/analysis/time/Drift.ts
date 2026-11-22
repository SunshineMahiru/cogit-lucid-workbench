import { Reread } from '../../model/Reread';
import { distanceText } from './Distance';

export interface DriftEntry {
  id: string;
  rereadAt: number;
  thenUnderstanding: string;
  nowUnderstanding: string;
  /** Distance from today back to this reread. */
  ago: string;
  /** Distance from the previous reread; empty for the first one. */
  gap: string;
  /** True when both readings were written and they differ. */
  changed: boolean;
}

export interface DriftTimeline {
  entries: DriftEntry[];
  rereadCount: number;
  changedCount: number;
  cannotSay: string[];
}

function differs(then: string, now: string): boolean {
  const before = then.trim();
  const after = now.trim();
  return before.length > 0 && after.length > 0 && before !== after;
}

/**
 * The same text read again at different times. Both readings stay side by side; the
 * timeline counts how often the understanding moved and never ranks the readings.
 */
export function driftTimeline(rereads: Reread[], now: number): DriftTimeline {
  const ordered = rereads.slice().sort((left: Reread, right: Reread): number =>
    left.rereadAt - right.rereadAt);
  const entries: DriftEntry[] = [];
  let changedCount = 0;
  for (let index = 0; index < ordered.length; index += 1) {
    const item = ordered[index];
    const changed = differs(item.thenUnderstanding, item.nowUnderstanding);
    if (changed) {
      changedCount += 1;
    }
    entries.push({
      id: item.id,
      rereadAt: item.rereadAt,
      thenUnderstanding: item.thenUnderstanding,
      nowUnderstanding: item.nowUnderstanding,
      ago: distanceText(item.rereadAt, now),
      gap: index === 0 ? '' : distanceText(ordered[index - 1].rereadAt, item.rereadAt),
      changed: changed
    });
  }
  return {
    entries: entries,
    rereadCount: entries.length,
    changedCount: changedCount,
    cannotSay: [
      '漂移不表示进步或退步',
      '两次理解都保留，后来的不覆盖先前的',
      '重读次数不衡量认识深度'
    ]
  };
}