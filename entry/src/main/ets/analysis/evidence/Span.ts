import { EvidenceItem } from '../../model/EvidenceItem';
import { evidenceClassOf } from '../../model/EvidenceClass';

/**
 * Days between the first and the last long-term result actually on record. The claim's own
 * age never counts: a claim written long ago does not make yesterday's evidence long-term.
 */
export function longTermSpanDays(items: EvidenceItem[]): number {
  let earliest = Number.MAX_VALUE;
  let latest = 0;
  let found = 0;
  for (const item of items) {
    if (evidenceClassOf(item.sourceType) !== 'long_term') {
      continue;
    }
    found += 1;
    if (item.createdAt < earliest) {
      earliest = item.createdAt;
    }
    if (item.createdAt > latest) {
      latest = item.createdAt;
    }
  }
  if (found < 2) {
    return 0;
  }
  return Math.max(0, Math.floor((latest - earliest) / 86400000));
}

export const SPAN_CANNOT_SAY: string[] = [
  '跨度只由已记录的长期结果条目算出，不由自述',
  '只有一条长期结果时跨度为零，不足以支持长期结论'
];