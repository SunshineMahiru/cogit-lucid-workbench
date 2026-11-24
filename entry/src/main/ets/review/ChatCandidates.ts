import { ContradictionCandidate } from '../analysis/contradiction/ContradictionAnalyzer';

/** One candidate plus the index it had in its assistant turn. */
export interface VisibleCandidate {
  index: number;
  candidate: ContradictionCandidate;
}

/** At most three candidates stay visible; ignored keys and a closed group remove them from the tree. */
export function visibleCandidates(candidates: ContradictionCandidate[], ignoredKeys: string[],
  groupClosed: boolean): VisibleCandidate[] {
  if (groupClosed) {
    return [];
  }
  const visible: VisibleCandidate[] = [];
  for (let index = 0; index < candidates.length && index < 3; index += 1) {
    if (!ignoredKeys.includes(`${index}`)) {
      visible.push({ index: index, candidate: candidates[index] });
    }
  }
  return visible;
}

/** Appends one accepted or rewritten candidate to the organizing area, one line per item. */
export function appendNote(notes: string, text: string): string {
  const value = text.trim();
  if (value.length === 0) {
    return notes;
  }
  const base = notes.trim();
  return base.length === 0 ? value : `${base}\n${value}`;
}