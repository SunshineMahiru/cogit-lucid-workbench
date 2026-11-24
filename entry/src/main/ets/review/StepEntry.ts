import { ROUTES } from '../navigation/Routes';
import { STEP_COST, STEP_MODEL, STEP_REGULATION, STEP_RELATION } from '../analysis/run/Scheduler';

/** One doorway from a review step into the page that step's question belongs to. */
export interface ReviewStepEntry {
  id: string;
  route: string;
  step: number;
  /** Field of the current review carried into the target page, so it opens on the right object. */
  contextKey: 'modelId' | 'relationId' | 'otherId' | 'runId';
}

/**
 * Five entries, each living inside the step whose question it continues. They are separate
 * doors, never one "more" menu, so the path from a question to its object stays one tap.
 */
export const REVIEW_STEP_ENTRIES: ReviewStepEntry[] = [
  { id: 'run.entry.model', route: ROUTES.MODEL, step: STEP_MODEL, contextKey: 'modelId' },
  { id: 'run.entry.tension', route: ROUTES.TENSION, step: STEP_RELATION, contextKey: 'relationId' },
  { id: 'run.entry.cost', route: ROUTES.COST, step: STEP_COST, contextKey: 'runId' },
  { id: 'run.entry.other', route: ROUTES.OTHER, step: STEP_RELATION, contextKey: 'otherId' },
  { id: 'run.entry.act', route: ROUTES.ACT, step: STEP_REGULATION, contextKey: 'runId' }
];

/** The context one entry carries out of the current review. */
export interface ReviewEntryContext {
  modelId: string;
  relationId: string;
  otherId: string;
  runId: string;
}

/** What one target page reads back when it opens. */
export interface ReviewEntryParams {
  modelId?: string;
  relationId?: string;
  otherId?: string;
  runId?: string;
}

/** Drops empty values so a target page without a named object opens as-is. */
export function compactEntryParams(params: ReviewEntryParams): ReviewEntryParams | null {
  const out: ReviewEntryParams = {};
  if (params.modelId !== undefined && params.modelId.length > 0) {
    out.modelId = params.modelId;
  }
  if (params.relationId !== undefined && params.relationId.length > 0) {
    out.relationId = params.relationId;
  }
  if (params.otherId !== undefined && params.otherId.length > 0) {
    out.otherId = params.otherId;
  }
  if (params.runId !== undefined && params.runId.length > 0) {
    out.runId = params.runId;
  }
  return out.modelId !== undefined || out.relationId !== undefined ||
    out.otherId !== undefined || out.runId !== undefined ? out : null;
}

/** Picks the one key this entry needs; an empty value means "open the page as-is". */
export function entryParamsFor(entry: ReviewStepEntry, context: ReviewEntryContext): ReviewEntryParams {
  const params: ReviewEntryParams = {};
  if (entry.contextKey === 'modelId') {
    params.modelId = context.modelId;
  } else if (entry.contextKey === 'relationId') {
    params.relationId = context.relationId;
  } else if (entry.contextKey === 'otherId') {
    params.otherId = context.otherId;
  } else {
    params.runId = context.runId;
  }
  return params;
}
