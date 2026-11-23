import { AnalysisResult } from '../types';

/** One record that points at a tension: a claim, an act, a plan item. */
export interface TensionRef {
  tensionId: string;
  /** When the referring record was written, in milliseconds. */
  at: number;
}

export interface TensionScore {
  tensionId: string;
  refs: number;
  /** Reference count weighted by how recent each reference is. */
  decisiveness: number;
}

const DAY_MS = 86400000;

/**
 * Ranks tensions by how much currently hangs on them. Recency decays with a half life,
 * so an old pile of references does not outrank a live one. The ranking proposes a
 * candidate; deciding which tension is primary stays with the author.
 */
export function rankTensions(refs: TensionRef[], now: number,
  halfLifeDays: number = 14): AnalysisResult<TensionScore[]> {
  const counts = new Map<string, number>();
  const weights = new Map<string, number>();
  const half = halfLifeDays > 0 ? halfLifeDays : 14;
  for (const ref of refs) {
    const ageDays = Math.max(0, (now - ref.at) / DAY_MS);
    const decay = Math.pow(0.5, ageDays / half);
    counts.set(ref.tensionId, (counts.get(ref.tensionId) ?? 0) + 1);
    weights.set(ref.tensionId, (weights.get(ref.tensionId) ?? 0) + decay);
  }
  const scores: TensionScore[] = [];
  counts.forEach((count: number, id: string) => {
    scores.push({
      tensionId: id,
      refs: count,
      decisiveness: weights.get(id) ?? 0
    });
  });
  scores.sort((a: TensionScore, b: TensionScore): number => b.decisiveness - a.decisiveness);
  return {
    value: scores,
    samples: refs.length,
    excluded: 0,
    excludeReasons: [],
    basis: ['判断、行动与计划里指向该矛盾的链接', `近期活跃度按 ${half} 天半衰期衰减`],
    cannotSay: DECISIVENESS_CANNOT_SAY,
    computedAt: now
  };
}

export const DECISIVENESS_CANNOT_SAY: string[] = [
  '排序只给主要矛盾候选，判定权在本人',
  '决定度不衡量矛盾的重要性，只衡量当前有多少记录挂在它上面',
  '没有链接的矛盾不出现在排序里，不等于它已经消失'
];

/** One look-back: what was judged primary at the time, and what actually decided it. */
export interface RankReview {
  judgedPrimary: string;
  actualPrimary: string;
}

export interface RankAccuracy {
  hits: number;
  total: number;
  /** Fraction in 0..1; 0 when nothing has been reviewed. */
  rate: number;
  missed: string[];
}

/** How often the tension judged primary turned out to be the one that decided things. */
export function rankAccuracy(reviews: RankReview[]): RankAccuracy {
  let hits = 0;
  const missed: string[] = [];
  for (const review of reviews) {
    if (review.judgedPrimary.length > 0 && review.judgedPrimary === review.actualPrimary) {
      hits += 1;
    } else {
      missed.push(review.judgedPrimary);
    }
  }
  return {
    hits: hits,
    total: reviews.length,
    rate: reviews.length > 0 ? hits / reviews.length : 0,
    missed: missed
  };
}

/**
 * True when the author marked more tensions primary than the budget can carry. Treating
 * every tension as primary spreads effort and builds anxiety; the count is the author's
 * own record, not a judgement about them.
 */
export function tooManyPrimary(primaryCount: number, limit: number = 2): boolean {
  return primaryCount > limit;
}

/** Share of the weekly time budget the primary tension should get. */
export function primaryShare(primaryCount: number): number {
  if (primaryCount <= 0) {
    return 0;
  }
  if (primaryCount === 1) {
    return 1;
  }
  return 1 / primaryCount;
}