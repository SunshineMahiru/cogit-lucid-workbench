import { DecisionRecordType } from '../../model/DecisionRecord';
import { ReviewStanding } from '../../model/ReviewPayload';
import { Run, RunEndKind, RunExtension, RunPathStep, createRun } from '../../model/Run';

/** Result of the post-run check, computed without any UI or platform dependency. */
export interface MetaOutcome {
  metaSkipped: boolean;
  metaSeconds: number;
  metaAnswers: string[];
}

/** Result of a budget extension request. */
export interface ExtensionOutcome {
  extensions: RunExtension[];
  accepted: boolean;
  notice: string;
}

/** Which of the three exits the author took. */
export type RunExit = 'save' | 'discard' | 'extend';

/** Why the clock stopped: it did not, the budget ran out, or the author is resting. */
export type RunStopCause = 'none' | 'budget' | 'pause';

/** Pressing the stop key means the author judges the run enough; only an exhausted budget terminates. */
export function endKindFor(exit: RunExit, stopCause: RunStopCause): RunEndKind | null {
  if (exit === 'extend') {
    return null;
  }
  if (exit === 'discard') {
    return 'discarded';
  }
  if (stopCause === 'budget') {
    return 'terminated';
  }
  if (stopCause === 'pause') {
    return 'paused';
  }
  return 'saved';
}

/**
 * Fills a Run's non-platform fields for one ending. The caller keeps the platform
 * side: recording the run and advancing the component state.
 */
export function runOutcomeFor(
  endKind: RunEndKind,
  reviewId: string,
  reason: string,
  elapsedSeconds: number,
  path: RunPathStep[],
  extensions: RunExtension[],
  standing: ReviewStanding,
  decisionType: DecisionRecordType | null
): Run {
  const run = createRun('', 0);
  run.reviewId = reviewId;
  run.elapsedSeconds = elapsedSeconds;
  run.endKind = endKind;
  run.discardReason = reason;
  run.path = path;
  run.extensions = extensions.slice();
  run.decidedRecorded = standing === 'decided';
  run.jointRecorded = standing === 'decided' && decisionType === 'joint';
  return run;
}

/** Seconds spent on the post-run check; a skipped check writes zero and three empty answers. */
export function metaOutcome(skipped: boolean, startedAt: number, endedAt: number, answers: string[]): MetaOutcome {
  return {
    metaSkipped: skipped,
    metaSeconds: skipped ? 0 : Math.max(0, Math.round((endedAt - startedAt) / 1000)),
    metaAnswers: skipped ? ['', '', ''] : answers.slice()
  };
}

/** Appends one extension when the reason is non-empty; otherwise rejects with a notice. */
export function runExtensionFor(extensions: RunExtension[], atSecond: number, reason: string): ExtensionOutcome {
  const trimmed = reason.trim();
  if (trimmed.length === 0) {
    return { extensions: extensions, accepted: false, notice: '追加要写一句理由' };
  }
  const next = extensions.slice();
  next.push({ atSecond: atSecond, reason: trimmed });
  return { extensions: next, accepted: true, notice: '' };
}