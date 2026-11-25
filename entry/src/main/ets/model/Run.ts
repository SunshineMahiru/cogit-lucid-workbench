import { SecurityLevel } from './SecurityLevel';

/** What the session is mainly about; it sets the default weight order. */
export type Situation = 'task' | 'relation' | 'mixed';
export type RunDepth = 'surface' | 'deep';
export type RunBreadth = 'local' | 'full';
export type RunPrecision = 'estimate' | 'exact';

/** How a run ended. Discarding is a result, not a failure. */
export type RunEndKind = 'saved' | 'discarded' | 'terminated' | 'paused';

export const RUN_END_KINDS: RunEndKind[] = ['saved', 'discarded', 'terminated', 'paused'];

/** One visit to a step; entering and leaving are seconds since the run started. */
export interface RunPathStep {
  step: number;
  enteredAt: number;
  leftAt: number;
}

/** One budget extension, with the reason the author wrote for it. */
export interface RunExtension {
  atSecond: number;
  reason: string;
}

/**
 * One cognitive run. It records what the session cost and how it ended, so stopping
 * and discarding leave the same kind of trace as finishing does.
 */
export interface Run {
  id: string;
  /** Old plan node this run was projected from; empty for runs written in place. */
  sourcePlanNodeId: string;
  period: string;
  /** Review saved by this run; empty when the run was discarded */
  reviewId: string;
  situation: Situation;
  depth: RunDepth;
  breadth: RunBreadth;
  precision: RunPrecision;
  budgetSeconds: number;
  elapsedSeconds: number;
  endKind: RunEndKind;
  discardReason: string;
  path: RunPathStep[];
  extensions: RunExtension[];
  /** One sentence that could trigger action on the spot; may stay empty */
  principle: string;
  /** Seconds spent on the post-run meta check; 0 when it was skipped */
  metaSeconds: number;
  /** The three answers, any of which may stay empty */
  metaAnswers: string[];
  metaSkipped: boolean;
  /** Whether this run recorded a decision, and whether that decision involved another person */
  decidedRecorded: boolean;
  jointRecorded: boolean;
  level: SecurityLevel;
  createdAt: number;
}

export function createRun(period: string, now: number): Run {
  return {
    id: `run_${now}`,
    sourcePlanNodeId: '',
    period: period,
    reviewId: '',
    situation: 'task',
    depth: 'deep',
    breadth: 'full',
    precision: 'exact',
    budgetSeconds: 0,
    elapsedSeconds: 0,
    endKind: 'saved',
    discardReason: '',
    path: [],
    extensions: [],
    principle: '',
    metaSeconds: 0,
    metaAnswers: ['', '', ''],
    metaSkipped: false,
    decidedRecorded: false,
    jointRecorded: false,
    level: SecurityLevel.LOCAL_ONLY,
    createdAt: now
  };
}

export function runEndText(kind: RunEndKind): string {
  if (kind === 'discarded') {
    return '舍弃';
  }
  if (kind === 'terminated') {
    return '预算用完';
  }
  if (kind === 'paused') {
    return '暂停';
  }
  return '保存';
}

export function toRunEndKind(value: string): RunEndKind {
  for (const kind of RUN_END_KINDS) {
    if (kind === value) {
      return kind;
    }
  }
  return 'saved';
}

/** Seconds actually spent inside steps; a still-open visit counts up to its enter time. */
export function pathDwellSeconds(path: RunPathStep[]): number {
  let total = 0;
  for (const visit of path) {
    total += Math.max(0, visit.leftAt - visit.enteredAt);
  }
  return total;
}

/** Steps in the order they were first visited, without repeats. */
export function pathOrder(path: RunPathStep[]): number[] {
  const order: number[] = [];
  for (const visit of path) {
    if (!order.includes(visit.step)) {
      order.push(visit.step);
    }
  }
  return order;
}