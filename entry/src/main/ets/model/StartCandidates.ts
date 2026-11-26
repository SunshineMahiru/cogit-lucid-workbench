import { ExperienceMaterial } from './ExperienceMaterial';
import { PlanItem } from './PlanItem';
import { PredictionListItem } from '../prediction/PredictionListItem';
import { PredictionStatus } from './PredictionStatus';
import { formatMonthDayTime } from '../analysis/time/DateTime';

/** One material a start row offers before the run begins. */
export interface StartCandidate {
  source: string;
  /** Time or due date shown after the source; empty when the row has none. */
  dateNote: string;
  text: string;
}

export interface StartCandidates {
  scene: StartCandidate[];
  act: StartCandidate[];
  claim: StartCandidate[];
}

export function emptyStartCandidates(): StartCandidates {
  return { scene: [], act: [], claim: [] };
}

/** Scene materials become scene candidates, newest first; the newest leans on its own label. */
export function sceneCandidates(materials: ExperienceMaterial[], limit: number): StartCandidate[] {
  const scenes: ExperienceMaterial[] = materials.filter((material: ExperienceMaterial) =>
    material.kind === 'scene' && material.text.trim().length > 0);
  scenes.sort((left: ExperienceMaterial, right: ExperienceMaterial) => right.observedAt - left.observedAt);
  return scenes.slice(0, limit).map((material: ExperienceMaterial, index: number): StartCandidate => {
    return {
      source: index === 0 ? '最近的一条现场' : '更早的一条现场',
      dateNote: formatMonthDayTime(material.observedAt),
      text: material.text.trim()
    };
  });
}

/** Undone items of the current plan node become decision candidates. */
export function actCandidates(items: PlanItem[], planTitle: string): StartCandidate[] {
  const result: StartCandidate[] = [];
  const title = planTitle.trim();
  for (const item of items) {
    const text = item.text.trim();
    if (item.done || text.length === 0) {
      continue;
    }
    result.push({
      source: title.length > 0 ? `计划 · ${title}` : '计划',
      dateNote: '',
      text: text
    });
  }
  return result;
}

/** Pending claims past their due date, earliest first; the first row is the oldest. */
export function claimCandidates(predictions: PredictionListItem[], today: string): StartCandidate[] {
  const due: PredictionListItem[] = predictions.filter((prediction: PredictionListItem) =>
    prediction.status === PredictionStatus.PENDING &&
      prediction.settlementDate.length > 0 &&
      prediction.settlementDate <= today);
  due.sort((left: PredictionListItem, right: PredictionListItem) =>
    left.settlementDate.localeCompare(right.settlementDate));
  return due.map((prediction: PredictionListItem): StartCandidate => {
    const judgment = prediction.judgment.trim();
    return {
      source: '到期判断',
      dateNote: prediction.settlementDate,
      text: judgment.length > 0 ? judgment : prediction.target
    };
  });
}

/** The candidate a row shows after the given number of material swaps. */
export function candidateAt(candidates: StartCandidate[], turn: number): StartCandidate | null {
  if (candidates.length === 0) {
    return null;
  }
  return candidates[turn % candidates.length];
}
