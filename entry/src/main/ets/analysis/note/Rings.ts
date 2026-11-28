import { ExperienceMaterial } from '../../model/ExperienceMaterial';
import { SecurityLevel } from '../../model/SecurityLevel';

/** Weeks drawn in one year of rings; the last week absorbs the odd extra days. */
export const RING_WEEKS = 52;

const MIN_WIDTH = 1.5;
const MAX_WIDTH = 6;

export interface Ring {
  /** 0 is the first week of the year, the innermost circle. */
  week: number;
  /** Local date the week starts on. */
  weekStart: string;
  count: number;
  sceneCount: number;
  feltCount: number;
  /** Stroke width in vp, grown by how much was recorded that week. */
  width: number;
  /** 0..1; more scene than feeling reads as a denser grain. */
  density: number;
}

export interface YearRings {
  year: number;
  rings: Ring[];
  total: number;
  maxCount: number;
}

function pad(value: number): string {
  return value < 10 ? `0${value}` : `${value}`;
}

/** Week index of a moment inside the given year, clipped to the 52 drawn rings. */
export function weekIndexOf(observedAt: number, year: number): number {
  const start = new Date(year, 0, 1);
  const days = Math.floor((observedAt - start.getTime()) / 86400000);
  return Math.min(RING_WEEKS - 1, Math.max(0, Math.floor(days / 7)));
}

/**
 * A year grown into rings. A week without records is a narrow pale circle that is still
 * on the ring: the year never breaks, and nothing here compares it with another year.
 */
export function buildRings(materials: ExperienceMaterial[], year: number): YearRings {
  const counts: number[] = [];
  const scenes: number[] = [];
  const felts: number[] = [];
  for (let week = 0; week < RING_WEEKS; week += 1) {
    counts.push(0);
    scenes.push(0);
    felts.push(0);
  }
  let total = 0;
  for (const item of materials) {
    if (item.deleted === true || item.level === SecurityLevel.SEALED) {
      continue;
    }
    const date = new Date(item.observedAt);
    if (date.getFullYear() !== year) {
      continue;
    }
    const week = weekIndexOf(item.observedAt, year);
    counts[week] += 1;
    total += 1;
    if (item.kind === 'scene') {
      scenes[week] += 1;
    } else if (item.kind === 'feeling') {
      felts[week] += 1;
    }
  }
  let maxCount = 0;
  for (const count of counts) {
    if (count > maxCount) {
      maxCount = count;
    }
  }
  const rings: Ring[] = [];
  for (let week = 0; week < RING_WEEKS; week += 1) {
    const start = new Date(year, 0, 1 + week * 7);
    const share = counts[week] === 0 ? 0 : scenes[week] / counts[week];
    const ratio = maxCount === 0 ? 0 : counts[week] / maxCount;
    rings.push({
      week: week,
      weekStart: `${year}-${pad(start.getMonth() + 1)}-${pad(start.getDate())}`,
      count: counts[week],
      sceneCount: scenes[week],
      feltCount: felts[week],
      width: counts[week] === 0 ? MIN_WIDTH : MIN_WIDTH + (MAX_WIDTH - MIN_WIDTH) * ratio,
      density: share
    });
  }
  return { year: year, rings: rings, total: total, maxCount: maxCount };
}

/** The visible traces of one week, oldest first; sealed and deleted rows never appear. */
export function materialsInWeek(materials: ExperienceMaterial[], year: number,
  week: number): ExperienceMaterial[] {
  const picked: ExperienceMaterial[] = [];
  for (const item of materials) {
    if (item.deleted === true || item.level === SecurityLevel.SEALED) {
      continue;
    }
    if (new Date(item.observedAt).getFullYear() !== year) {
      continue;
    }
    if (weekIndexOf(item.observedAt, year) === week) {
      picked.push(item);
    }
  }
  picked.sort((left: ExperienceMaterial, right: ExperienceMaterial) => left.observedAt - right.observedAt);
  return picked;
}

/** The line shown when the year has nothing in it yet; it never urges anything. */
export function ringsNotice(rings: YearRings): string {
  return rings.total === 0 ? '今年只有空圈。' : '';
}

export const RINGS_CANNOT_SAY: string[] = [
  '年轮只由痕迹条数与类型分布长成，不评级',
  '不与去年比较，也不说明今年更勤奋',
  '空白的一周仍然在圈上，年轮不断裂'
];