import { ExperienceMaterial } from '../model/ExperienceMaterial';
import { SecurityLevel } from '../model/SecurityLevel';

/** One day of local record coverage. */
export interface CoverageDay {
  date: string;
  count: number;
}

function dateKey(stamp: number): string {
  const moment = new Date(stamp);
  const month = `${moment.getMonth() + 1}`.padStart(2, '0');
  const day = `${moment.getDate()}`.padStart(2, '0');
  return `${moment.getFullYear()}-${month}-${day}`;
}

/** Days with a scene record over the last span days, oldest first; sealed material never counts. */
export function buildCoverage(materials: ExperienceMaterial[], now: number, span: number): CoverageDay[] {
  const counts = new Map<string, number>();
  for (const item of materials) {
    if (item.level === SecurityLevel.SEALED || item.deleted) {
      continue;
    }
    const key = dateKey(item.observedAt);
    counts.set(key, (counts.get(key) ?? 0) + 1);
  }
  const rows: CoverageDay[] = [];
  for (let back = span - 1; back >= 0; back -= 1) {
    const key = dateKey(now - back * 86400000);
    rows.push({ date: key, count: counts.get(key) ?? 0 });
  }
  return rows;
}