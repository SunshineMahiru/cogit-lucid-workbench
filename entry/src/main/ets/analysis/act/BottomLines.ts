import {
  Act,
  ActWeights,
  BOTTOM_LINES,
  BottomLine,
  BottomLineKey,
  bottomLineLabel,
  needsFullChecks
} from '../../model/Act';

export interface ActVerdict {
  accepted: boolean;
  reason: string;
  /** Lines still unmarked or crossed without a note, in the original order. */
  missing: BottomLineKey[];
}

function lineOf(act: Act, key: BottomLineKey): BottomLine {
  const found = act.bottomLines.find((item: BottomLine): boolean => item.key === key);
  return found ?? { key: key, verdict: 'unmarked', note: '' };
}

/**
 * The five lines are mandatory once the act touches another person or goes outside, and
 * every crossed line needs its own note. Crossing the legal line additionally closes the
 * public copy, so a recorded crossing can never be turned into something shareable.
 */
export function checkBottomLines(act: Act): ActVerdict {
  const missing: BottomLineKey[] = [];
  const required = needsFullChecks(act);
  for (const key of BOTTOM_LINES) {
    const line = lineOf(act, key);
    if (required && line.verdict === 'unmarked') {
      missing.push(key);
      continue;
    }
    if (line.verdict === 'crossed' && line.note.trim().length === 0) {
      missing.push(key);
    }
  }
  if (missing.length === 0) {
    return { accepted: true, reason: '', missing: [] };
  }
  const names = missing.map((key: BottomLineKey): string => bottomLineLabel(key)).join('、');
  return {
    accepted: false,
    reason: required ? `${names}：涉及他者或公开时五项必填，越线项必须写说明。` :
      `${names}：越线项必须写说明。`,
    missing: missing
  };
}

/** A crossed legal line keeps the record but never lets it become a public copy. */
export function publicCopyAllowed(act: Act): boolean {
  return lineOf(act, 'law').verdict !== 'crossed';
}

/** Weights are emphasis. An uneven allocation has to say why it was made. */
export function checkWeights(weights: ActWeights, reason: string): ActVerdict {
  const values: number[] = [weights.efficiency, weights.meaning, weights.sincerity,
    weights.strategy, weights.self, weights.other];
  for (const value of values) {
    if (value < 0 || value > 4) {
      return { accepted: false, reason: '每项权重取 0 到 4。', missing: [] };
    }
  }
  const even = values.every((value: number): boolean => value === values[0]);
  if (!even && reason.trim().length === 0) {
    return { accepted: false, reason: '权重不相等时写下这样分配的理由。', missing: [] };
  }
  return { accepted: true, reason: '', missing: [] };
}