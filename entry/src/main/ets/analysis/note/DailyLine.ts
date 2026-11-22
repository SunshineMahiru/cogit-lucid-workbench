import { ExperienceMaterial } from '../../model/ExperienceMaterial';
import { SecurityLevel } from '../../model/SecurityLevel';

/** How old a trace must be before it is preferred for the daily line. */
export const OLD_TRACE_DAYS = 180;

export interface DailyLine {
  materialId: string;
  eventId: string;
  text: string;
  daysAgo: number;
}

/** A stable index for one calendar day, so reopening the app shows the same line. */
function dayIndex(dayKey: string, count: number): number {
  let sum = 0;
  for (let index = 0; index < dayKey.length; index += 1) {
    sum += dayKey.charCodeAt(index);
  }
  return count === 0 ? 0 : sum % count;
}

function eligible(materials: ExperienceMaterial[]): ExperienceMaterial[] {
  return materials.filter((item: ExperienceMaterial): boolean => {
    if (item.deleted === true || item.level === SecurityLevel.SEALED) {
      return false;
    }
    // Only the author's own scene and felt tracks; another person's words never appear here.
    return (item.kind === 'scene' || item.kind === 'feeling') && item.text.trim().length > 0;
  });
}

/**
 * One line from the author's own past, brought back in front of them. Old traces are
 * preferred, the pick is fixed for the whole day, and nothing is pushed or counted.
 */
export function pickDailyLine(materials: ExperienceMaterial[], now: number,
  dayKey: string): DailyLine | null {
  const usable = eligible(materials);
  if (usable.length === 0) {
    return null;
  }
  const cutoff = now - OLD_TRACE_DAYS * 86400000;
  const old = usable.filter((item: ExperienceMaterial): boolean => item.observedAt <= cutoff);
  const pool = old.length > 0 ? old : usable;
  const sorted = pool.slice().sort((left: ExperienceMaterial, right: ExperienceMaterial): number =>
    left.observedAt - right.observedAt);
  const picked = sorted[dayIndex(dayKey, sorted.length)];
  return {
    materialId: picked.id,
    eventId: picked.eventId,
    text: picked.text.trim(),
    daysAgo: Math.max(0, Math.floor((now - picked.observedAt) / 86400000))
  };
}

/** The tail a search result shows once the hit is older than the same threshold. */
export function echoSuffix(observedAt: number, now: number): string {
  const days = Math.floor((now - observedAt) / 86400000);
  return days >= OLD_TRACE_DAYS ? `${days} 天前写过` : '';
}