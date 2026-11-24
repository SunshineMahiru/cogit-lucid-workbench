import { RunPathStep } from '../../model/Run';

/** The only actions that grow a run path; scrolling is deliberately not one of them. */
export type RunPathEventKind = 'start' | 'select' | 'reveal';

export const RUN_PATH_KINDS: RunPathEventKind[] = ['start', 'select', 'reveal'];

/**
 * One navigation action. start opens the first step, select is an explicit user move,
 * reveal is an app-driven correction that moves the interface without touching the path.
 */
export interface RunPathEvent {
  kind: RunPathEventKind;
  step: number;
  atSecond: number;
  openSteps: number[];
}

/** The path walked so far and the step the interface currently shows. */
export interface RunPathState {
  path: RunPathStep[];
  activeStep: number;
}

/**
 * Folds one event into the path. select closes the previous visit and opens the target,
 * refuses closed targets and repeated same-step clicks; reveal only changes activeStep;
 * start applies to an empty path alone.
 */
export function reduceRunPath(path: RunPathStep[], event: RunPathEvent): RunPathState {
  const activeStep = path.length > 0 ? path[path.length - 1].step : event.step;
  if (event.kind === 'start') {
    if (path.length > 0) {
      return { path: path, activeStep: activeStep };
    }
    return {
      path: [{ step: event.step, enteredAt: event.atSecond, leftAt: event.atSecond }],
      activeStep: event.step
    };
  }
  if (event.kind === 'reveal') {
    return { path: path, activeStep: event.step };
  }
  if (!event.openSteps.includes(event.step)) {
    return { path: path, activeStep: activeStep };
  }
  if (path.length > 0 && path[path.length - 1].step === event.step) {
    return { path: path, activeStep: event.step };
  }
  const next = path.slice();
  if (next.length > 0) {
    const last = next[next.length - 1];
    next[next.length - 1] = { step: last.step, enteredAt: last.enteredAt, leftAt: event.atSecond };
  }
  next.push({ step: event.step, enteredAt: event.atSecond, leftAt: event.atSecond });
  return { path: next, activeStep: event.step };
}

/** Closes the still-open last visit at the given second when the run ends. */
export function closeRunPath(path: RunPathStep[], atSecond: number): RunPathStep[] {
  if (path.length === 0) {
    return path;
  }
  const next = path.slice();
  const last = next[next.length - 1];
  next[next.length - 1] = { step: last.step, enteredAt: last.enteredAt, leftAt: atSecond };
  return next;
}

/** Whether a step is open this session; a closed step can never be a navigation target. */
export function isOpenStep(openSteps: number[], step: number): boolean {
  return openSteps.includes(step);
}

/** The next open step after the given one, or null when the given one is last. */
export function nextOpenStep(openSteps: number[], step: number): number | null {
  const at = openSteps.indexOf(step);
  if (at < 0 || at + 1 >= openSteps.length) {
    return null;
  }
  return openSteps[at + 1];
}

/** The previous open step before the given one, or null when the given one is first. */
export function previousOpenStep(openSteps: number[], step: number): number | null {
  const at = openSteps.indexOf(step);
  if (at <= 0) {
    return null;
  }
  return openSteps[at - 1];
}
