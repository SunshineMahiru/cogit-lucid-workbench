import { ExperienceMaterial } from '../../model/ExperienceMaterial';
import { SecurityLevel } from '../../model/SecurityLevel';

/** Two traces must be at least this far apart for the pairing to be worth showing. */
export const ENCOUNTER_GAP_DAYS = 90;

export interface Encounter {
  left: ExperienceMaterial;
  right: ExperienceMaterial;
  gapDays: number;
}

function usable(materials: ExperienceMaterial[]): ExperienceMaterial[] {
  return materials.filter((item: ExperienceMaterial): boolean => {
    if (item.deleted === true || item.level === SecurityLevel.SEALED) {
      return false;
    }
    // The author's own scene and felt tracks only; another person's words never appear.
    return (item.kind === 'scene' || item.kind === 'feeling') && item.text.trim().length > 0;
  });
}

/**
 * Two of the author's own traces, far apart in time, placed side by side. The app asks
 * whether they are related and never answers: extracting the relation is the author's
 * judgement, and nothing here counts how often the drawer was opened.
 */
export function pickEncounter(materials: ExperienceMaterial[], seed: number): Encounter | null {
  const pool = usable(materials).slice().sort((left: ExperienceMaterial, right: ExperienceMaterial): number =>
    left.observedAt - right.observedAt);
  if (pool.length < 2) {
    return null;
  }
  const gapMs = ENCOUNTER_GAP_DAYS * 86400000;
  const pairs: Encounter[] = [];
  for (let left = 0; left < pool.length; left += 1) {
    for (let right = left + 1; right < pool.length; right += 1) {
      const gap = pool[right].observedAt - pool[left].observedAt;
      if (gap >= gapMs) {
        pairs.push({ left: pool[left], right: pool[right], gapDays: Math.floor(gap / 86400000) });
      }
    }
  }
  if (pairs.length === 0) {
    return null;
  }
  const index = Math.abs(Math.round(seed)) % pairs.length;
  return pairs[index];
}

export const ENCOUNTER_CANNOT_SAY: string[] = [
  '应用只把两条并置，不判断它们有没有关系',
  '不计数、不连续、不做今日任务',
  '表面相似不等于同一条关系'
];