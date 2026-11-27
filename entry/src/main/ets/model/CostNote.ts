/** The dimension a cost entry is charged to. */
export type CostDimension =
  | 'cognition'
  | 'emotion'
  | 'body'
  | 'relationship'
  | 'time'
  | 'public'
  | 'meaning'
  | 'other';

/** Every dimension in display order; meaning and other stay for rows written before the split. */
export const COST_DIMENSIONS: CostDimension[] = [
  'cognition',
  'emotion',
  'body',
  'relationship',
  'time',
  'public',
  'meaning',
  'other'
];

/** The six dimensions the method budgets for; meaning and other hold rows written before the split. */
export const COST_DIMENSION_COLUMNS: CostDimension[] = [
  'cognition',
  'emotion',
  'body',
  'relationship',
  'time',
  'public'
];

/** Narrows a stored value; values from older schemas read as other. */
export function toCostDimension(value: string): CostDimension {
  for (const item of COST_DIMENSIONS) {
    if (item === value) {
      return item;
    }
  }
  return 'other';
}

/** Human label for one dimension. */
export function costDimensionText(value: CostDimension): string {
  if (value === 'cognition') {
    return '认知';
  }
  if (value === 'emotion') {
    return '情绪';
  }
  if (value === 'body') {
    return '身体';
  }
  if (value === 'relationship') {
    return '关系';
  }
  if (value === 'time') {
    return '时间';
  }
  if (value === 'public') {
    return '公共生活';
  }
  if (value === 'meaning') {
    return '意义';
  }
  return '其他';
}

/** The cost fields a review session fills in before it is saved. */
export interface CostDraft {
  dimension: CostDimension;
  text: string;
  bearable: boolean;
  /** 0..4; null when the author did not rate it. */
  magnitude?: number | null;
  bearer?: string;
  reversibility?: string;
}

/** One cost kept against a review. */
export interface CostNote {
  id: string;
  /** Id of the review this cost belongs to. */
  reviewId: string;
  /** Id of the joint practice this cost belongs to; empty for review costs. */
  jointId?: string;
  dimension: CostDimension;
  text: string;
  /** True when the cost was judged tolerable. */
  bearable: boolean;
  /** 0 none .. 4 unbearable; null when not rated, which is not the same as zero. */
  magnitude?: number | null;
  bearer?: string;
  reversibility?: string;
  createdAt: number;
}
