import { FatigueSnapshot, monitorSelfReview } from './Fatigue';

/** Fixed line shown while the last self-review is still inside its seven-day window. */
export const SELF_REVIEW_NOTICE = '监控次数在涨，条件命中没有降。应用建议降低监控强度。';
export const SELF_REVIEW_WINDOW_MS = 7 * 86400000;
/** One snapshot at most every three days, so a single session cannot fill the list. */
export const SAMPLE_MIN_GAP_MS = 3 * 86400000;
export const SAMPLE_LIMIT = 12;
export const SELF_REVIEW_WEEKS = 4;
const WEEK_MS = 7 * 86400000;

export interface SelfReviewOutcome {
  triggered: boolean;
  reason: string;
  /** The pause action the app writes when it triggers; empty otherwise. */
  pauseText: string;
  notice: string;
  cannotSay: string[];
}

/** Monday zero hour, local time, for the week that contains the stamp. */
export function weekStartOf(stamp: number): number {
  const date = new Date(stamp);
  const day = date.getDay();
  const offset = day === 0 ? -6 : 1 - day;
  return new Date(date.getFullYear(), date.getMonth(), date.getDate() + offset).getTime();
}

function windowStart(now: number): number {
  return weekStartOf(now) - (SELF_REVIEW_WEEKS - 1) * WEEK_MS;
}

function bucketOf(stamp: number, now: number): number {
  return Math.round((weekStartOf(stamp) - windowStart(now)) / WEEK_MS);
}

/** Runs started in each of the last four weeks, oldest first. */
export function weeklyRunCounts(stamps: number[], now: number): number[] {
  const counts: number[] = [];
  for (let index = 0; index < SELF_REVIEW_WEEKS; index += 1) {
    counts.push(0);
  }
  for (const stamp of stamps) {
    const bucket = bucketOf(stamp, now);
    if (bucket >= 0 && bucket < SELF_REVIEW_WEEKS) {
      counts[bucket] += 1;
    }
  }
  return counts;
}

/** Last snapshot of each week; a week without an evaluation reads as null. */
export function weeklyFiredCounts(samples: FatigueSnapshot[], now: number): (number | null)[] {
  const counts: (number | null)[] = [];
  for (let index = 0; index < SELF_REVIEW_WEEKS; index += 1) {
    counts.push(null);
  }
  for (const sample of samples) {
    const bucket = bucketOf(sample.at, now);
    if (bucket >= 0 && bucket < SELF_REVIEW_WEEKS) {
      counts[bucket] = sample.firedCount;
    }
  }
  return counts;
}

/** Appends one snapshot unless the previous one is younger than the minimum gap. */
export function appendFatigueSample(samples: FatigueSnapshot[], sample: FatigueSnapshot): FatigueSnapshot[] {
  if (samples.length > 0 && sample.at - samples[samples.length - 1].at < SAMPLE_MIN_GAP_MS) {
    return samples.slice();
  }
  const next = samples.concat([sample]);
  return next.length > SAMPLE_LIMIT ? next.slice(next.length - SAMPLE_LIMIT) : next;
}

/**
 * The app checks whether more monitoring still buys anything. Weeks without a snapshot are
 * skipped, and the decision only compares what the app itself recorded.
 */
export function selfReview(monitorCounts: number[], firedCounts: (number | null)[],
  lastReviewAt: number, now: number): SelfReviewOutcome {
  const cannotSay: string[] = [
    '这条只看运行次数与条件命中，不看人的状态',
    '触发后应用只建议，不自动改强度',
    '建议本身是一次暂停行动，留在痕迹里'
  ];
  const monitor: number[] = [];
  const fired: number[] = [];
  for (let index = 0; index < firedCounts.length; index += 1) {
    const value = firedCounts[index];
    if (value === null) {
      continue;
    }
    monitor.push(index < monitorCounts.length ? monitorCounts[index] : 0);
    fired.push(value);
  }
  if (monitor.length < 2) {
    return {
      triggered: false, reason: '自审还没有两周样本。', pauseText: '', notice: '', cannotSay: cannotSay
    };
  }
  if (now - lastReviewAt < SELF_REVIEW_WINDOW_MS) {
    return {
      triggered: false, reason: '七天内已自审过。', pauseText: '', notice: '', cannotSay: cannotSay
    };
  }
  if (!monitorSelfReview(monitor, fired)) {
    return {
      triggered: false, reason: '监控没有上涨，或条件命中在下降。',
      pauseText: '', notice: '', cannotSay: cannotSay
    };
  }
  const first = monitor[0];
  const latest = monitor[monitor.length - 1];
  const firedFirst = fired[0];
  const firedLatest = fired[fired.length - 1];
  return {
    triggered: true,
    reason: '监控次数在涨，条件命中没有降。',
    pauseText: `暂停监控一次：一周监控 ${first} 次，最近一周 ${latest} 次；条件命中 ${firedFirst} 条，最近 ${firedLatest} 条。`,
    notice: SELF_REVIEW_NOTICE,
    cannotSay: cannotSay
  };
}
