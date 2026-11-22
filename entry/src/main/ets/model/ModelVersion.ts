import { ClaimScope } from './ClaimScope';
import { CoverageItem, FailureSource, FailureTarget, PreservedItem } from '../analysis/model/Negation';
import { SecurityLevel } from './SecurityLevel';

/** One variable the author wrote down; preservation points at these, not at prose. */
export interface ModelVariable {
  key: string;
  statement: string;
}

/**
 * A draft revision keeps its text but takes no version number until the five steps hold.
 * Challenged means one of the three veto sources put it back under examination.
 */
export type ModelStatus = 'active' | 'challenged' | 'draft_revision' | 'retired';

/**
 * One version of a model. It states what it explains, what it predicts, where it applies,
 * what would weaken it, and what is still unknown.
 */
export interface ModelVersion {
  id: string;
  rootId: string;
  version: number;
  title: string;
  statement: string;
  variables: ModelVariable[];
  scope: ClaimScope;
  falsification: string;
  unknowns: string;
  /** Version this one replaces; empty for the first. */
  supersedes: string;
  revisionReason: string;
  failureTarget: FailureTarget | '';
  failureSources: FailureSource[];
  failureNote: string;
  preserved: PreservedItem[];
  keptCases: string[];
  failingCase: string;
  coverage: CoverageItem[];
  status: ModelStatus;
  level: SecurityLevel;
  createdAt: number;
}

export function createModelVersion(title: string, now: number): ModelVersion {
  const id = `mv_${now}`;
  return {
    id: id,
    rootId: id,
    version: 1,
    title: title,
    statement: '',
    variables: [],
    scope: 'my_model',
    falsification: '',
    unknowns: '',
    supersedes: '',
    revisionReason: '',
    failureTarget: '',
    failureSources: [],
    failureNote: '',
    preserved: [],
    keptCases: [],
    failingCase: '',
    coverage: [],
    status: 'active',
    level: SecurityLevel.LOCAL_ONLY,
    createdAt: now
  };
}

export function modelStatusText(value: ModelStatus): string {
  if (value === 'challenged') {
    return '待修订';
  }
  if (value === 'draft_revision') {
    return '草稿修订';
  }
  if (value === 'retired') {
    return '已停用';
  }
  return '使用中';
}

export function toModelStatus(value: string): ModelStatus {
  if (value === 'challenged' || value === 'draft_revision' || value === 'retired') {
    return value;
  }
  return 'active';
}

/** True when the four model questions all carry text; a model without them is not yet a model. */
export function hasModelBoundary(model: ModelVersion): boolean {
  return model.statement.trim().length > 0 && model.scope.length > 0 &&
    model.falsification.trim().length > 0;
}