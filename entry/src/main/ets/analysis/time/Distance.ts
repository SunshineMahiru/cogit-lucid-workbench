const DAY_MS = 86400000;

/** Whole days from one moment to a later one; never negative. */
export function wholeDaysBetween(from: number, to: number): number {
  return to <= from ? 0 : Math.floor((to - from) / DAY_MS);
}

/** Days still to wait, rounded up so a part of a day reads as one more day. */
export function daysRemaining(now: number, target: number): number {
  return now >= target ? 0 : Math.ceil((target - now) / DAY_MS);
}

/** Month arithmetic that clamps to the last day, so the 31st never spills into the next month. */
function addMonths(base: Date, months: number): Date {
  const year = base.getFullYear();
  const month = base.getMonth() + months;
  const lastDay = new Date(year, month + 1, 0).getDate();
  return new Date(year, month, Math.min(base.getDate(), lastDay),
    base.getHours(), base.getMinutes(), base.getSeconds());
}

/** Calendar distance in years, months and days, the way a person reads a gap. */
export function distanceText(from: number, to: number): string {
  if (to <= from) {
    return '同一天';
  }
  const start = new Date(from);
  const end = new Date(to);
  let months = (end.getFullYear() - start.getFullYear()) * 12 +
    end.getMonth() - start.getMonth();
  if (addMonths(start, months).getTime() > to) {
    months -= 1;
  }
  if (months < 0) {
    months = 0;
  }
  const days = wholeDaysBetween(addMonths(start, months).getTime(), to);
  const years = Math.floor(months / 12);
  const restMonths = months % 12;
  const parts: string[] = [];
  if (years > 0) {
    parts.push(`${years} 年`);
  }
  if (restMonths > 0) {
    parts.push(`${restMonths} 个月`);
  }
  if (days > 0) {
    parts.push(`${days} 天`);
  }
  return parts.length === 0 ? '同一天' : `相隔 ${parts.join(' ')}`;
}