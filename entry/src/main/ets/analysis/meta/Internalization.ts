import { Run } from '../../model/Run';

/** One time the app put a question in front of the author. */
export interface PromptAsk {
  promptKey: string;
  shownAt: number;
}

export interface Internalization {
  /** Steps the app refuses to save without; the direction is toward 1. */
  mandatorySteps: number;
  /** Times the same question was asked again inside the window; toward 0. */
  repeatedPrompts: number;
  /** Meta-check seconds over run seconds; null when no run recorded any time. */
  metaShare: number | null;
  notice: string;
  cannotSay: string[];
}

/**
 * The mandatory count read off the app's own save rule: one zone is the floor, a recorded
 * decision adds its reason, and a joint decision adds the relation it must name.
 */
export function mandatoryStepCount(decided: boolean, joint: boolean): number {
  let count = 1;
  if (decided) {
    count += 1;
  }
  if (decided && joint) {
    count += 1;
  }
  return count;
}

/**
 * Mean number of steps the app refused to save without across the window. With no run
 * recorded it is the floor of one: the scene alone is always enough.
 */
export function meanMandatorySteps(runs: Run[]): number {
  if (runs.length === 0) {
    return 1;
  }
  let total = 0;
  for (const run of runs) {
    total += mandatoryStepCount(run.decidedRecorded, run.jointRecorded);
  }
  return total / runs.length;
}

/** Seconds the post-run meta check actually took, summed over the window. */
export function metaSecondsOf(runs: Run[]): number {
  let seconds = 0;
  for (const run of runs) {
    seconds += Math.max(0, run.metaSeconds);
  }
  return seconds;
}

/** How many times a question already asked was asked again inside the window. */
export function repeatedPromptCount(asks: PromptAsk[], now: number, windowDays: number = 30): number {
  const since = now - windowDays * 86400000;
  const counts: Map<string, number> = new Map<string, number>();
  for (const ask of asks) {
    if (ask.shownAt < since || ask.promptKey.length === 0) {
      continue;
    }
    counts.set(ask.promptKey, (counts.get(ask.promptKey) ?? 0) + 1);
  }
  let repeats = 0;
  counts.forEach((count: number) => {
    if (count > 1) {
      repeats += count - 1;
    }
  });
  return repeats;
}

/**
 * Three quantities produced by the app's own behaviour, so none of them asks the author
 * to monitor themselves. They describe how forcing the app is, never the person's state,
 * and internalisation is never declared achieved.
 */
export function internalization(mandatorySteps: number, repeatedPrompts: number,
  metaSeconds: number, totalSeconds: number): Internalization {
  const share = totalSeconds <= 0 ? null : metaSeconds / totalSeconds;
  const forcing = mandatorySteps > 1 || repeatedPrompts > 0;
  return {
    mandatorySteps: mandatorySteps,
    repeatedPrompts: repeatedPrompts,
    metaShare: share,
    notice: forcing ? '应用仍在强制若干步骤或重复追问，可以选择降低监控强度。' : '',
    cannotSay: [
      '这三个量描述应用的强制程度，不描述人的状态',
      '任一量上升时应用不自动增加监控',
      '内化不能宣布达成，也不做成一个分数'
    ]
  };
}