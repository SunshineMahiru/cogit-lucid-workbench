import { SecurityLevel } from './SecurityLevel';

/** Whether the two sides can be reconciled without one giving up its ground. */
export type TensionNature = 'antagonistic' | 'non_antagonistic';

/** Which tension currently decides things; a judgement that can change, not a label. */
export type TensionRank = 'primary' | 'secondary';

export type TensionStatus = 'active' | 'transformed' | 'exited';

/** What a condition watches: a claim, a body reading, or an interaction. */
export type IndicatorKind = 'claim' | 'reading' | 'interaction' | 'none';

export interface Tension {
  id: string;
  sideA: string;
  sideB: string;
  nature: TensionNature;
  rank: TensionRank;
  judgedAt: number;
  judgeBasis: string;
  status: TensionStatus;
  level: SecurityLevel;
  createdAt: number;
}

/** A condition that, once observed, means the tension may have changed shape. */
export interface TensionCondition {
  id: string;
  tensionId: string;
  text: string;
  indicatorKind: IndicatorKind;
  indicatorId: string;
  /** Zero until the condition has been observed. */
  firedAt: number;
}

/** One look-back at what actually decided things, compared with the judgement made then. */
export interface TensionReview {
  id: string;
  tensionId: string;
  reviewedAt: number;
  /** The tension that turned out to decide things; may point at another one. */
  actualTensionId: string;
  missReason: string;
}

export function createTension(sideA: string, sideB: string, now: number): Tension {
  return {
    id: `tn_${now}`,
    sideA: sideA.trim(),
    sideB: sideB.trim(),
    nature: 'non_antagonistic',
    rank: 'secondary',
    judgedAt: now,
    judgeBasis: '',
    status: 'active',
    level: SecurityLevel.LOCAL_ONLY,
    createdAt: now
  };
}

export function tensionNatureText(value: TensionNature): string {
  return value === 'antagonistic' ? '对抗性' : '非对抗性';
}

export function tensionRankText(value: TensionRank): string {
  return value === 'primary' ? '主要' : '次要';
}

export function tensionStatusText(value: TensionStatus): string {
  if (value === 'transformed') {
    return '已转化';
  }
  if (value === 'exited') {
    return '已退出';
  }
  return '活跃';
}

export function toTensionRank(value: string): TensionRank {
  return value === 'primary' ? 'primary' : 'secondary';
}

export function toTensionNature(value: string): TensionNature {
  return value === 'antagonistic' ? 'antagonistic' : 'non_antagonistic';
}

export function toTensionStatus(value: string): TensionStatus {
  if (value === 'transformed' || value === 'exited') {
    return value;
  }
  return 'active';
}

/** One line naming both sides, used wherever a tension is listed. */
export function tensionLabel(tension: Tension): string {
  return `${tension.sideA} ↔ ${tension.sideB}`;
}