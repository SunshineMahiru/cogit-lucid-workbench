import { Act, emptyBottomLines, emptyWeights } from '../model/Act';
import { Direction } from '../model/Direction';
import { Plan } from '../model/Plan';
import { PlanItem } from '../model/PlanItem';
import { PlanNode } from '../model/PlanNode';
import { Run } from '../model/Run';
import { SecurityLevel } from '../model/SecurityLevel';
import { parsePlanDate } from './PlanFactory';

/** Source ids already written by an earlier projection. */
export interface ContractedSources {
  acts: string[]; runs: string[]; directions: string[];
}

/** Old rows plus the source ids that an earlier run already projected. */
export interface PlanContractionInput {
  plans: Plan[]; nodes: PlanNode[]; items: PlanItem[]; existing: ContractedSources;
}

/** Rows the contraction would add, with the source ids it skipped. */
export interface PlanContractionOutput {
  acts: Act[]; runs: Run[]; directions: Direction[];
  skippedActs: string[]; skippedRuns: string[]; skippedDirections: string[];
}

/**
 * One checklist item becomes one act: the text moves into who/what/when, the category is the
 * fixed task default rather than a guess from the wording, and the checklist tick is not an
 * outcome because only the author judges that.
 */
export function projectItemToAct(item: PlanItem): Act {
  return {
    id: `act_plan_${item.id}`, sourcePlanItemId: item.id, situation: 'task',
    weights: emptyWeights(), weightReason: '', bottomLines: emptyBottomLines(),
    posture: 'direct', bearer: 'unclear', beneficiary: '', whoWhatWhen: item.text,
    resolutionEvidence: '', expectedConsequence: '', actualConsequence: '', outcome: null,
    rejectedAlternatives: '', outcomeRange: '', worstCaseAcceptable: '', opportunityCost: '',
    bodyStateAtDecision: '', motivation: 'unclear', dueAt: 0, reviewAt: 0, publicFacing: false,
    level: item.level ?? SecurityLevel.LOCAL_ONLY, createdAt: 0
  };
}

/** One seven-day node becomes one weekly run; unknown durations stay zero instead of guessed. */
export function projectNodeToRun(node: PlanNode, level: SecurityLevel = SecurityLevel.LOCAL_ONLY): Run {
  const createdAt = parsePlanDate(node.startDate).getTime();
  return {
    id: `run_plan_${node.id}`, sourcePlanNodeId: node.id, period: 'week',
    reviewId: node.reviewId ?? '', situation: 'task', depth: 'deep', breadth: 'full',
    precision: 'exact', budgetSeconds: 0, elapsedSeconds: 0, endKind: 'saved',
    discardReason: '', path: [], extensions: [], principle: '', metaSeconds: 0,
    metaAnswers: ['', '', ''], metaSkipped: false, decidedRecorded: false,
    jointRecorded: false, level: level, createdAt: Number.isNaN(createdAt) ? 0 : createdAt
  };
}

/** One old goal becomes one direction; the anchor stays empty until the author links it. */
export function projectPlanToDirection(plan: Plan): Direction {
  return {
    id: `dir_plan_${plan.id}`, text: plan.title, goal: plan.goal, anchorId: '',
    sourcePlanId: plan.id, level: plan.level ?? SecurityLevel.LOCAL_ONLY, createdAt: plan.createdAt
  };
}

/** Projects every old plan row, skipping any source id that an earlier run already wrote. */
export function projectContraction(input: PlanContractionInput): PlanContractionOutput {
  const existingActs = new Set<string>(input.existing.acts);
  const existingRuns = new Set<string>(input.existing.runs);
  const existingDirections = new Set<string>(input.existing.directions);
  const output: PlanContractionOutput = {
    acts: [], runs: [], directions: [],
    skippedActs: [], skippedRuns: [], skippedDirections: []
  };
  const planLevels = new Map<string, SecurityLevel>();
  for (const plan of input.plans) {
    planLevels.set(plan.id, plan.level ?? SecurityLevel.LOCAL_ONLY);
    if (plan.id.length === 0) { continue; }
    if (existingDirections.has(plan.id)) { output.skippedDirections.push(plan.id); }
    else { output.directions.push(projectPlanToDirection(plan)); }
  }
  for (const node of input.nodes) {
    if (node.id.length === 0) { continue; }
    if (existingRuns.has(node.id)) { output.skippedRuns.push(node.id); }
    else { output.runs.push(projectNodeToRun(node, planLevels.get(node.planId) ?? SecurityLevel.LOCAL_ONLY)); }
  }
  for (const item of input.items) {
    if (item.id.length === 0) { continue; }
    if (existingActs.has(item.id)) { output.skippedActs.push(item.id); }
    else { output.acts.push(projectItemToAct(item)); }
  }
  return output;
}