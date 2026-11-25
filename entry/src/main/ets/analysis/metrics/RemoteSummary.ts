import { RemoteStats } from '../../network/RemoteStats';

/** Totals shown under the remote monthly line. */
export interface RemoteMonthsSummary {
  settled: number;
  months: number;
  label: string;
}

/** Total activity count shown next to the heatmap legend. */
export interface RemoteActivitySummary {
  total: number;
  label: string;
}

/** Day count shown in the readings title (at most seven, matching the rendered rows). */
export interface RemoteReadingsSummary {
  days: number;
  label: string;
}

/** Span and recorded days shown under the coverage calendar. */
export interface RemoteCoverageSummary {
  span: number;
  recorded: number;
  label: string;
}

/** Sums months.settled for the line section sample line. */
export function remoteMonthsSummary(stats: RemoteStats): RemoteMonthsSummary {
  let settled = 0;
  for (const month of stats.months) {
    settled += month.settled;
  }
  const months = stats.months.length;
  return { settled: settled, months: months, label: `共 ${settled} 条已结算 · ${months} 个月` };
}

/** Sums activity.count for the heatmap legend sample note. */
export function remoteActivitySummary(stats: RemoteStats): RemoteActivitySummary {
  let total = 0;
  for (const cell of stats.activity) {
    total += cell.count;
  }
  return { total: total, label: `共 ${total} 次记录` };
}

/** Counts the rendered reading rows (at most seven) for the readings title. */
export function remoteReadingsSummary(stats: RemoteStats): RemoteReadingsSummary {
  const days = Math.min(7, stats.readings.length);
  return { days: days, label: `最近 ${days} 天读数` };
}

/** Counts the coverage span and recorded days for the coverage sample line. */
export function remoteCoverageSummary(stats: RemoteStats): RemoteCoverageSummary {
  let recorded = 0;
  for (const day of stats.coverage) {
    if (day.recorded) {
      recorded += 1;
    }
  }
  const span = stats.coverage.length;
  return { span: span, recorded: recorded, label: `最近 ${span} 天 · ${recorded} 天有记录` };
}

const CAUSAL_SENTENCE = '相关展示不构成因果证明';

/**
 * Full caveat line for one correlation-flavoured section: the existing custom
 * sentence stays verbatim, followed by the shared non-causal sentence.
 * The remote sections render the two sentences from their own literals so the
 * frozen source-text assertions keep matching.
 */
export function remoteCaveat(kind: string): string {
  if (kind === 'sleep') {
    return '相关展示不构成因果证明；读数来自远端合成示例。';
  }
  if (kind === 'activity') {
    return `格子只表示记录次数，不表示状态好坏，也不构成作息建议。${CAUSAL_SENTENCE}。`;
  }
  if (kind === 'readings') {
    return `原始读数逐日列出，不作健康判断，也不推断长期轨迹。${CAUSAL_SENTENCE}。`;
  }
  if (kind === 'interactions') {
    return `只表示记录次数，不表示关系质量、亲密程度或对方投入。${CAUSAL_SENTENCE}。`;
  }
  return '';
}