import { RunBreadth, RunDepth, RunPathStep } from '../../model/Run';

export type { Situation, RunDepth, RunBreadth, RunPrecision } from '../../model/Run';

/** Step indices: 0 scene, 1 relations, 2 model, 3 evidence, 4 cost, 5 regulation. */
export const STEP_SCENE = 0;
export const STEP_RELATION = 1;
export const STEP_MODEL = 2;
export const STEP_EVIDENCE = 3;
export const STEP_COST = 4;
export const STEP_REGULATION = 5;

export interface RunPlan {
  steps: number[];
  budgetSeconds: number;
  /** Seconds per step, in the same order as steps. */
  perStepSeconds: number[];
  depth: RunDepth;
  breadth: RunBreadth;
  /** Set when the body reading lowered the default; the author can override it. */
  loweredByBody: boolean;
}

/** Which steps a depth-breadth combination opens. */
export function stepsFor(depth: RunDepth, breadth: RunBreadth): number[] {
  if (depth === 'surface') {
    return breadth === 'local' ? [STEP_SCENE, STEP_REGULATION] : [STEP_SCENE, STEP_RELATION, STEP_REGULATION];
  }
  return breadth === 'local' ? [STEP_SCENE, STEP_MODEL, STEP_EVIDENCE] :
    [STEP_SCENE, STEP_RELATION, STEP_MODEL, STEP_EVIDENCE, STEP_COST, STEP_REGULATION];
}

export function defaultBudget(depth: RunDepth, breadth: RunBreadth): number {
  if (depth === 'surface') {
    return breadth === 'local' ? 120 : 300;
  }
  return breadth === 'local' ? 600 : 1200;
}

/**
 * Splits the budget the way an after-action review does: a quarter on the scene,
 * a quarter on why it failed, half on what happens next. Equal splits leave the
 * last step with seconds, and the last step is the output of the whole run.
 */
export function allocateBudget(steps: number[], total: number): number[] {
  if (steps.length === 0 || total <= 0) {
    return steps.map((): number => 0);
  }
  const hasScene = steps.includes(STEP_SCENE);
  const hasRegulation = steps.includes(STEP_REGULATION);
  const middleCount = steps.filter((step: number): boolean =>
    step !== STEP_SCENE && step !== STEP_REGULATION).length;
  const sceneWeight = hasScene ? 1 : 0;
  const regulationWeight = hasRegulation ? 2 : 0;
  const middleWeight = middleCount > 0 ? 1 : 0;
  const totalWeight = sceneWeight + regulationWeight + middleWeight;
  if (totalWeight === 0) {
    return steps.map((): number => Math.round(total / steps.length));
  }
  const result: number[] = [];
  let assigned = 0;
  for (const step of steps) {
    let share = 0;
    if (step === STEP_SCENE) {
      share = sceneWeight;
    } else if (step === STEP_REGULATION) {
      share = regulationWeight;
    } else {
      share = middleWeight / middleCount;
    }
    const seconds = Math.round(total * share / totalWeight);
    result.push(seconds);
    assigned += seconds;
  }
  // Rounding drift goes to the last step so the parts still add up to the budget.
  result[result.length - 1] += total - assigned;
  return result;
}

/** Builds the plan for one combination without any body adjustment. */
export function planFor(depth: RunDepth, breadth: RunBreadth): RunPlan {
  const steps = stepsFor(depth, breadth);
  const budget = defaultBudget(depth, breadth);
  return {
    steps: steps,
    budgetSeconds: budget,
    perStepSeconds: allocateBudget(steps, budget),
    depth: depth,
    breadth: breadth,
    loweredByBody: false
  };
}

/**
 * Lowers the default one notch when the body cannot carry the load. It only changes
 * the default: the author keeps the choice and can raise it back in one step.
 */
export function adjustForBody(plan: RunPlan, capacity: string, sleepLow: boolean): RunPlan {
  const strained = capacity === 'pause' || capacity === 'limit' || sleepLow;
  if (!strained) {
    return plan;
  }
  const depth: RunDepth = plan.depth === 'deep' ? 'surface' : plan.depth;
  const steps = stepsFor(depth, plan.breadth);
  const budget = Math.max(60, Math.round(plan.budgetSeconds / 2));
  return {
    steps: steps,
    budgetSeconds: budget,
    perStepSeconds: allocateBudget(steps, budget),
    depth: depth,
    breadth: plan.breadth,
    loweredByBody: true
  };
}

/** True when the run has used its budget; zero budget means no limit was set. */
export function budgetExhausted(elapsedSeconds: number, budgetSeconds: number): boolean {
  return budgetSeconds > 0 && elapsedSeconds >= budgetSeconds;
}

/**
 * Seconds spent in one step across every visit. Closed visits count their interval; a final
 * visit that is still open runs up to the current second.
 */
export function stepDwellSeconds(path: RunPathStep[], step: number, elapsedSeconds: number): number {
  let total = 0;
  for (let index = 0; index < path.length; index += 1) {
    const visit = path[index];
    if (visit.step !== step) {
      continue;
    }
    const closed = visit.leftAt > visit.enteredAt;
    const stillOpen = index === path.length - 1 && !closed;
    const end = stillOpen ? Math.max(visit.enteredAt, elapsedSeconds) : visit.leftAt;
    total += Math.max(0, end - visit.enteredAt);
  }
  return total;
}

/** Seconds left in this step's share; zero means the share is used up. */
export function stepRemainingSeconds(shareSeconds: number, dwellSeconds: number): number {
  return Math.max(0, shareSeconds - dwellSeconds);
}

/** Share of the budget still left, clamped to 0..1; a zero budget reads as full. */
export function budgetRemaining(elapsedSeconds: number, budgetSeconds: number): number {
  if (budgetSeconds <= 0) {
    return 1;
  }
  return Math.min(1, Math.max(0, (budgetSeconds - elapsedSeconds) / budgetSeconds));
}