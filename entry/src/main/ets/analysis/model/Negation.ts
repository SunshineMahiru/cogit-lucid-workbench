import { ClaimScope } from '../../model/ClaimScope';
import { AnalysisResult } from '../types';

/** What the failure actually hit. */
export type FailureTarget = 'whole_model' | 'one_premise' | 'unbounded_use';

export const FAILURE_TARGETS: FailureTarget[] = ['whole_model', 'one_premise', 'unbounded_use'];

/** What the old frame left out. */
export type FailureSource =
  | 'missed_relation'
  | 'missed_variable'
  | 'body_condition'
  | 'other_response'
  | 'time_factor'
  | 'insufficient_data';

export const FAILURE_SOURCES: FailureSource[] = [
  'missed_relation',
  'missed_variable',
  'body_condition',
  'other_response',
  'time_factor',
  'insufficient_data'
];

/** Where a preserved element sits in the new frame. */
export type Reposition = 'demote' | 'narrow' | 'promote' | 'conditional';

export const REPOSITIONS: Reposition[] = ['demote', 'narrow', 'promote', 'conditional'];

/** How the new frame treats a case the old frame used to explain. */
export type CoverageState = 'still' | 'narrowed' | 'no_longer';

export interface PreservedItem {
  variableKey: string;
  reposition: Reposition | '';
}

export interface CoverageItem {
  claimId: string;
  state: CoverageState;
  note: string;
}

export interface NegationInput {
  target: FailureTarget | '';
  sources: FailureSource[];
  sourceNote: string;
  preserved: PreservedItem[];
  /** Cases the old version explained and the new one still covers. */
  keptCases: string[];
  /** The case that broke the old version. */
  failingCase: string;
  coverage: CoverageItem[];
}

export interface NegationVerdict {
  /** All five structural conditions hold; only then does a new version get a number. */
  passes: boolean;
  /** Step numbers still missing, 1..5. */
  missingSteps: number[];
  /** Cases the new frame no longer explains without a stated limit. */
  regressions: string[];
}

export function failureTargetText(value: FailureTarget): string {
  if (value === 'whole_model') {
    return '整个模型';
  }
  if (value === 'one_premise') {
    return '某个前提';
  }
  return '无边界适用的主张';
}

export function failureSourceText(value: FailureSource): string {
  if (value === 'missed_relation') {
    return '忽略关系';
  }
  if (value === 'missed_variable') {
    return '忽略变量';
  }
  if (value === 'body_condition') {
    return '身体条件';
  }
  if (value === 'other_response') {
    return '他者反应';
  }
  if (value === 'time_factor') {
    return '时间因素';
  }
  return '资料不足';
}

export function repositionText(value: Reposition): string {
  if (value === 'demote') {
    return '降为次要';
  }
  if (value === 'narrow') {
    return '限定范围';
  }
  if (value === 'promote') {
    return '升为主要';
  }
  return '改为条件';
}

export function coverageStateText(value: CoverageState): string {
  if (value === 'still') {
    return '仍解释';
  }
  if (value === 'narrowed') {
    return '需限定';
  }
  return '不再解释';
}

/**
 * Checks the five steps of determinate negation structurally. Adding words is not a
 * rebuild: the new frame must point at real cases it still explains and at the one
 * that broke the old frame.
 */
export function checkNegation(input: NegationInput): NegationVerdict {
  const missingSteps: number[] = [];
  if (input.target === '') {
    missingSteps.push(1);
  }
  if (input.sources.length === 0 || input.sourceNote.trim().length === 0) {
    missingSteps.push(2);
  }
  if (input.preserved.length === 0) {
    missingSteps.push(3);
  }
  const unplaced = input.preserved.filter((item: PreservedItem): boolean => item.reposition === '');
  if (input.preserved.length === 0 || unplaced.length > 0) {
    missingSteps.push(4);
  }
  const kept = input.keptCases.filter((id: string): boolean => id.trim().length > 0);
  if (kept.length === 0 || input.failingCase.trim().length === 0) {
    missingSteps.push(5);
  }
  const regressions: string[] = [];
  for (const item of input.coverage) {
    if (item.state === 'no_longer' && item.note.trim().length === 0) {
      regressions.push(item.claimId);
    }
  }
  return {
    passes: missingSteps.length === 0,
    missingSteps: missingSteps,
    regressions: regressions
  };
}

/** A revision that only adds words keeps its text but never takes a version number. */
export function revisionStatusLabel(verdict: NegationVerdict): string {
  if (verdict.passes) {
    return '可生成新版本';
  }
  return '草稿修订：五步未齐，暂不生成版本号';
}

/** Scope a model reaches, used when its claims are capped. */
export function modelScopeOf(scopes: ClaimScope[]): ClaimScope {
  const order: ClaimScope[] = ['scene_fact', 'my_experience', 'my_model',
    'other_inner', 'relation_course', 'public_law'];
  let widest: ClaimScope = 'scene_fact';
  for (const scope of scopes) {
    if (order.indexOf(scope) > order.indexOf(widest)) {
      widest = scope;
    }
  }
  return widest;
}

/** Counts of the three coverage states, plus how many lost cases carry no stated limit. */
export interface CoverageSummary {
  still: number;
  narrowed: number;
  noLonger: number;
  unexplained: number;
}

export const COVERAGE_CANNOT_SAY: string[] = [
  '逐条表态由本人写下，应用不自动判定新版本退步',
  '不再解释且未写限定说明只是风险提示，不构成否决',
  '覆盖回归只比对旧版曾解释成立的判断，不衡量新模型为真'
];

export function coverageSummary(items: CoverageItem[], now: number): AnalysisResult<CoverageSummary> {
  const summary: CoverageSummary = { still: 0, narrowed: 0, noLonger: 0, unexplained: 0 };
  for (const item of items) {
    if (item.state === 'still') {
      summary.still += 1;
    } else if (item.state === 'narrowed') {
      summary.narrowed += 1;
    } else {
      summary.noLonger += 1;
      if (item.note.trim().length === 0) {
        summary.unexplained += 1;
      }
    }
  }
  const excludeReasons: string[] = [];
  if (summary.unexplained > 0) {
    excludeReasons.push(`${summary.unexplained} 条不再解释未写限定说明`);
  }
  return {
    value: summary,
    samples: items.length,
    excluded: 0,
    excludeReasons: excludeReasons,
    basis: ['旧版本里曾解释成立的判断逐条表态'],
    cannotSay: COVERAGE_CANNOT_SAY,
    computedAt: now
  };
}

/** Edge label between two versions: what the failure came from, or that it is the first. */
export function edgeLabel(sources: FailureSource[], isFirst: boolean): string {
  if (isFirst) {
    return '首次写下';
  }
  if (sources.length === 0) {
    return '未标失效来源';
  }
  const parts: string[] = [];
  for (const source of sources) {
    parts.push(failureSourceText(source));
  }
  return parts.join('、');
}