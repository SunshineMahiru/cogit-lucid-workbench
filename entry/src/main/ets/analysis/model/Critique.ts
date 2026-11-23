import { Critique } from '../../model/Critique';
import { MaterialStance } from '../../model/ExperienceMaterial';

export interface CritiqueVerdict {
  accepted: boolean;
  reason: string;
}

/**
 * A critique must point at a failing step or state what would be seen either way.
 * Writing only "this is wrong" is not a completed critique.
 */
export function checkCritique(critique: Critique): CritiqueVerdict {
  if (critique.kind === 'logic') {
    if (critique.text.trim().length === 0) {
      return { accepted: false, reason: '指出哪一步不成立；只写「这不对」不算完成。' };
    }
    return { accepted: true, reason: '' };
  }
  if (critique.ifTrue.trim().length === 0 || critique.ifFalse.trim().length === 0) {
    return { accepted: false, reason: '两侧都要写：如果它对会看到什么，如果它错会看到什么。' };
  }
  return { accepted: true, reason: '' };
}

/**
 * Negation alone is not critique. Such an entry may be saved and may stay unfinished
 * forever, but it adds no explanatory power and never becomes grounds for a revision.
 */
export function isUnfinished(critique: Critique): boolean {
  if (critique.addedVariable.trim().length > 0) {
    return false;
  }
  return critique.kind !== 'prediction' ||
    critique.ifTrue.trim().length === 0 || critique.ifFalse.trim().length === 0;
}

/** True when the entry may be cited as grounds for revising a model. */
export function countsAsGrounds(critique: Critique): boolean {
  return checkCritique(critique).accepted && !isUnfinished(critique);
}

export interface SelfReviewRatio {
  total: number;
  towardSelf: number;
  /** Null when nothing was written; an absent share is never zero. */
  ratio: number | null;
  notice: string;
  cannotSay: string[];
}

/** Whether critique also turns on the author's own conclusions, not only on external ones. */
export function selfReviewRatio(critiques: Critique[], minSamples: number = 5): SelfReviewRatio {
  let towardSelf = 0;
  for (const item of critiques) {
    if (item.toward === 'self') {
      towardSelf += 1;
    }
  }
  const total = critiques.length;
  const ratio = total === 0 ? null : towardSelf / total;
  const notice = ratio !== null && total >= minSamples && towardSelf === 0 ?
    '批判只朝向外部。' : '';
  return {
    total: total,
    towardSelf: towardSelf,
    ratio: ratio,
    notice: notice,
    cannotSay: [
      '这个比值不说明批判质量',
      '朝向自己不自动等于更深刻'
    ]
  };
}

export interface StanceQuota {
  readings: number;
  supporting: number;
  challenging: number;
  undecided: number;
  /** True when every marked reading supports the author's current position. */
  allSupporting: boolean;
  notice: string;
  cannotSay: string[];
}

/** Whether the reading inside the window only brought back agreement. */
export function stanceQuota(stances: MaterialStance[], minSamples: number = 5,
  windowDays: number = 30): StanceQuota {
  let supporting = 0;
  let challenging = 0;
  let undecided = 0;
  for (const stance of stances) {
    if (stance === 'support') {
      supporting += 1;
    } else if (stance === 'challenge') {
      challenging += 1;
    } else {
      undecided += 1;
    }
  }
  const marked = supporting + challenging;
  const allSupporting = marked > 0 && challenging === 0;
  const notice = allSupporting && stances.length >= minSamples ?
    `近 ${windowDays} 天阅读材料全为支持立场，没有对立材料。` : '';
  return {
    readings: stances.length,
    supporting: supporting,
    challenging: challenging,
    undecided: undecided,
    allSupporting: allSupporting,
    notice: notice,
    cannotSay: [
      '立场配额不说明材料质量',
      '未表态的材料不计入支持或对立'
    ]
  };
}