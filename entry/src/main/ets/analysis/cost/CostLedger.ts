import { CostDimension } from '../../model/CostNote';
import { AnalysisResult } from '../types';

/** Who carried a cost; unclear stays a value rather than being guessed. */
export type CostBearer = 'me' | 'other' | 'both' | 'unclear';

/** Whether the cost can be undone, and at what price. */
export type CostReversibility = 'recoverable' | 'needs_time' | 'irreversible';

export const COST_BEARERS: CostBearer[] = ['me', 'other', 'both', 'unclear'];
export const COST_REVERSIBILITIES: CostReversibility[] = ['recoverable', 'needs_time', 'irreversible'];

/** One charged cost with its magnitude; null magnitude means the author did not rate it. */
export interface RatedCost {
  dimension: CostDimension;
  /** 0 none, 1 light, 2 medium, 3 heavy, 4 unbearable; null when not rated. */
  magnitude: number | null;
  bearer: CostBearer;
  reversibility: CostReversibility;
  bearable: boolean;
}

export interface DimensionTotal {
  dimension: CostDimension;
  /** Sum of rated magnitudes; unrated rows do not add zero, they are counted separately. */
  total: number;
  rated: number;
  unrated: number;
  unbearable: number;
  irreversible: number;
}

export function bearerText(value: CostBearer): string {
  if (value === 'me') {
    return '我承担';
  }
  if (value === 'other') {
    return '对方承担';
  }
  if (value === 'both') {
    return '双方共担';
  }
  return '不清楚';
}

export function reversibilityText(value: CostReversibility): string {
  if (value === 'recoverable') {
    return '可恢复';
  }
  if (value === 'needs_time') {
    return '需时间';
  }
  return '不可逆';
}

export function magnitudeText(value: number | null): string {
  if (value === null) {
    return '未标注';
  }
  if (value <= 0) {
    return '无';
  }
  if (value === 1) {
    return '轻';
  }
  if (value === 2) {
    return '中';
  }
  if (value === 3) {
    return '重';
  }
  return '不可承受';
}

export function toCostBearer(value: string): CostBearer {
  for (const item of COST_BEARERS) {
    if (item === value) {
      return item;
    }
  }
  return 'unclear';
}

export function toCostReversibility(value: string): CostReversibility {
  for (const item of COST_REVERSIBILITIES) {
    if (item === value) {
      return item;
    }
  }
  return 'recoverable';
}

/**
 * Sums each dimension separately. Unbearable and irreversible rows are counted on their
 * own so an average never hides them.
 */
export function sumByDimension(costs: RatedCost[], order: CostDimension[]): DimensionTotal[] {
  const rows: DimensionTotal[] = [];
  for (const dimension of order) {
    const total: DimensionTotal = {
      dimension: dimension, total: 0, rated: 0, unrated: 0, unbearable: 0, irreversible: 0
    };
    for (const cost of costs) {
      if (cost.dimension !== dimension) {
        continue;
      }
      if (cost.magnitude === null) {
        total.unrated += 1;
      } else {
        total.rated += 1;
        total.total += cost.magnitude;
      }
      if (!cost.bearable || cost.magnitude === 4) {
        total.unbearable += 1;
      }
      if (cost.reversibility === 'irreversible') {
        total.irreversible += 1;
      }
    }
    rows.push(total);
  }
  return rows;
}

export interface BearerFlow {
  me: number;
  other: number;
  both: number;
  unclear: number;
  /** Signed imbalance in -1..1; positive means the author carried more. */
  imbalance: number;
}

export const FLOW_CANNOT_SAY: string[] = [
  '只表示已记录的承担次数，不表示关系质量或亲密程度',
  '不表示对方投入了多少，未记录的承担不计入',
  '未标注承担者的条目单列，不摊到任何一方'
];

/**
 * Counts who carried what. It reports recorded counts only: it does not rate the
 * relationship, its closeness, or the other person's investment.
 */
export function bearerFlow(costs: RatedCost[], now: number): AnalysisResult<BearerFlow> {
  const flow: BearerFlow = { me: 0, other: 0, both: 0, unclear: 0, imbalance: 0 };
  for (const cost of costs) {
    if (cost.bearer === 'me') {
      flow.me += 1;
    } else if (cost.bearer === 'other') {
      flow.other += 1;
    } else if (cost.bearer === 'both') {
      flow.both += 1;
    } else {
      flow.unclear += 1;
    }
  }
  const named = flow.me + flow.other;
  flow.imbalance = named > 0 ? (flow.me - flow.other) / named : 0;
  const excludeReasons: string[] = [];
  if (flow.unclear > 0) {
    excludeReasons.push(`${flow.unclear} 条未标注承担者，不进流向比`);
  }
  if (flow.both > 0) {
    excludeReasons.push(`${flow.both} 条共同承担，不进流向比`);
  }
  return {
    value: flow,
    samples: named,
    excluded: flow.unclear + flow.both,
    excludeReasons: excludeReasons,
    basis: ['代价账本里已标注承担者的条目'],
    cannotSay: FLOW_CANNOT_SAY,
    computedAt: now
  };
}

/** Four recorded counts in a fixed order: me, other, both, unclear. */
export function bearingSegments(flow: BearerFlow): number[] {
  return [flow.me, flow.other, flow.both, flow.unclear];
}

/** Counts named bearers apart from the rows that stay outside the flow ratio. */
export function bearingCountText(flow: BearerFlow): string {
  const named = flow.me + flow.other;
  const excluded = flow.both + flow.unclear;
  return `已标承担 ${named} 条；${excluded} 条共同或未明另列`;
}

export interface ScissorPoint {
  label: string;
  functionScore: number;
  pleasureScore: number;
  /** Function minus pleasure; a widening gap is the long-term price of high tolerance. */
  gap: number;
  /** Rated days behind each mean; the two may differ when one side was left unrated. */
  functionSamples: number;
  pleasureSamples: number;
}

/** One day's two self-ratings; unrated days are left out rather than filled with zero. */
export interface DayScores {
  label: string;
  functionScore: number | null;
  pleasureScore: number | null;
}

/** Days averaged into each point of the two lines. */
export const SCISSOR_WINDOW_DAYS = 7;

function windowMean(days: DayScores[], end: number, pick: (day: DayScores) => number | null):
  { mean: number; samples: number } {
  let total = 0;
  let samples = 0;
  const start = Math.max(0, end - SCISSOR_WINDOW_DAYS + 1);
  for (let index = start; index <= end; index += 1) {
    const value = pick(days[index]);
    if (value !== null) {
      total += value;
      samples += 1;
    }
  }
  return { mean: samples === 0 ? 0 : total / samples, samples: samples };
}

/**
 * Two trailing seven-day means, one per day. A day only appears once both sides have at
 * least one rated day behind them; an unrated day is never read as a zero.
 */
export function scissorSeries(days: DayScores[]): ScissorPoint[] {
  const points: ScissorPoint[] = [];
  for (let index = 0; index < days.length; index += 1) {
    const functionSide = windowMean(days, index, (day: DayScores) => day.functionScore);
    const pleasureSide = windowMean(days, index, (day: DayScores) => day.pleasureScore);
    if (functionSide.samples === 0 || pleasureSide.samples === 0) {
      continue;
    }
    points.push({
      label: days[index].label,
      functionScore: functionSide.mean,
      pleasureScore: pleasureSide.mean,
      gap: functionSide.mean - pleasureSide.mean,
      functionSamples: functionSide.samples,
      pleasureSamples: pleasureSide.samples
    });
  }
  return points;
}

/** Mean gap over the rated days; zero when nothing was rated. */
export function meanGap(points: ScissorPoint[]): number {
  if (points.length === 0) {
    return 0;
  }
  let total = 0;
  for (const point of points) {
    total += point.gap;
  }
  return total / points.length;
}