/** One completed turn of a vow, with the delight it produced. */
export interface CycleSample {
  complete: boolean;
  pleasure: number | null;
}

export interface FatigueThresholds {
  /** Completed turns before the first condition can fire. */
  minCycles: number;
  /** Share of recent acts driven by an internal command. */
  internalCommandShare: number;
  /** Days in the last week meeting the personal body rule. */
  alertDays: number;
  /** How many conditions must fire before the app suggests reducing itself. */
  reduceAt: number;
}

/** Synthetic defaults shipped in the repo; the author's own values live in local settings. */
export function defaultThresholds(): FatigueThresholds {
  return { minCycles: 3, internalCommandShare: 0.4, alertDays: 3, reduceAt: 3 };
}

/** Clamps a threshold set into the ranges the settings screen accepts. */
export function sanitizeThresholds(raw: FatigueThresholds): FatigueThresholds {
  const defaults = defaultThresholds();
  const minCycles = Number.isFinite(raw.minCycles) ? raw.minCycles : defaults.minCycles;
  const share = Number.isFinite(raw.internalCommandShare) ? raw.internalCommandShare : defaults.internalCommandShare;
  const alertDays = Number.isFinite(raw.alertDays) ? raw.alertDays : defaults.alertDays;
  const reduceAt = Number.isFinite(raw.reduceAt) ? raw.reduceAt : defaults.reduceAt;
  return {
    minCycles: Math.round(Math.min(50, Math.max(1, minCycles))),
    internalCommandShare: Math.round(Math.min(1, Math.max(0.05, share)) * 20) / 20,
    alertDays: Math.round(Math.min(7, Math.max(1, alertDays))),
    reduceAt: Math.round(Math.min(5, Math.max(1, reduceAt)))
  };
}

export interface FatigueInput {
  cycles: CycleSample[];
  /** Weekly counts of sessions that produced another ultimate reason, oldest first. */
  reasonCounts: number[];
  /** Weekly mean delight, oldest first; null weeks are skipped. */
  pleasureTrend: (number | null)[];
  /** Motivation of recent acts, newest first. */
  motivations: string[];
  /** Days in the last week that met the personal body rule. */
  bodyAlertDays: number;
  thresholds: FatigueThresholds;
}

export interface FatigueCondition {
  key: string;
  label: string;
  fired: boolean;
  detail: string;
}

export interface FatigueSignal {
  conditions: FatigueCondition[];
  firedCount: number;
  /** True when the app should reduce itself rather than add another prompt. */
  suggestReduction: boolean;
  /** Never empty: these are observation conditions, not a scale or a diagnosis. */
  cannotSay: string[];
}

function completeCycles(cycles: CycleSample[]): CycleSample[] {
  return cycles.filter((item: CycleSample): boolean => item.complete);
}

/** True when delight fell in each of the last two rated turns. */
function delightFalling(cycles: CycleSample[]): boolean {
  const rated: number[] = [];
  for (const item of completeCycles(cycles)) {
    if (item.pleasure !== null) {
      rated.push(item.pleasure);
    }
  }
  if (rated.length < 3) {
    return false;
  }
  const last = rated[rated.length - 1];
  const middle = rated[rated.length - 2];
  const first = rated[rated.length - 3];
  return middle < first && last < middle;
}

/** True when reason production rose while delight fell over the same window. */
function reasonsRisingDelightFalling(reasons: number[], pleasure: (number | null)[]): boolean {
  if (reasons.length < 2) {
    return false;
  }
  const rated: number[] = [];
  for (const value of pleasure) {
    if (value !== null) {
      rated.push(value);
    }
  }
  if (rated.length < 2) {
    return false;
  }
  const reasonRose = reasons[reasons.length - 1] > reasons[0];
  const delightFell = rated[rated.length - 1] < rated[0];
  return reasonRose && delightFell;
}

function internalShare(motivations: string[]): number {
  const window = motivations.slice(0, 10);
  if (window.length === 0) {
    return 0;
  }
  let commands = 0;
  for (const value of window) {
    if (value === 'internal_command') {
      commands += 1;
    }
  }
  return commands / window.length;
}

/**
 * Five checkable conditions. The signal reports which ones fired and never combines them
 * into a score: published constructs for tracking fatigue have no validated standard yet,
 * so these stay the author's own observation conditions.
 */
export function fatigueSignal(input: FatigueInput): FatigueSignal {
  const thresholds = input.thresholds;
  const completed = completeCycles(input.cycles).length;
  const share = internalShare(input.motivations);
  const conditions: FatigueCondition[] = [
    {
      key: 'cycles',
      label: '完整轮次',
      fired: completed >= thresholds.minCycles,
      detail: `建立到失去再重建的完整轮次 ${completed} 次，门槛 ${thresholds.minCycles} 次`
    },
    {
      key: 'delight',
      label: '愉悦连续下降',
      fired: delightFalling(input.cycles),
      detail: '最近三轮的愉悦自评是否连续走低'
    },
    {
      key: 'reasons',
      label: '理由生产上升而愉悦下降',
      fired: reasonsRisingDelightFalling(input.reasonCounts, input.pleasureTrend),
      detail: '同一窗口里追问次数上升、愉悦下降'
    },
    {
      key: 'command',
      label: '内部命令占比',
      fired: share >= thresholds.internalCommandShare,
      detail: `近十次行动里内部命令占 ${Math.round(share * 100)}%，门槛 ${Math.round(thresholds.internalCommandShare * 100)}%`
    },
    {
      key: 'body',
      label: '身体报警天数',
      fired: input.bodyAlertDays >= thresholds.alertDays,
      detail: `近七天有 ${input.bodyAlertDays} 天达到个人观察规则，门槛 ${thresholds.alertDays} 天`
    }
  ];
  let firedCount = 0;
  for (const condition of conditions) {
    if (condition.fired) {
      firedCount += 1;
    }
  }
  return {
    conditions: conditions,
    firedCount: firedCount,
    suggestReduction: firedCount >= thresholds.reduceAt,
    cannotSay: [
      '这是本人可核查的观察条件，不是量表，也不是诊断',
      '不给合成分数，不给等级',
      '触发之后应用减少自己，不追加一个更宏大的理由'
    ]
  };
}

/** What the app does when the signal fires: it removes, it never adds. */
export const REDUCTION_ACTIONS: string[] = [
  '收起命中率、趋势与计数类徽标',
  '运行必填降到最低，只留现场',
  '提供无理由行动模式：记录行动，不询问意义',
  '提供一键降低监控强度，附恢复条件',
  '不发通知，不显示连续天数'
];

/**
 * Self-review of the monitor itself: when monitoring rose but the signal did not fall,
 * adding more monitoring is no longer the default answer.
 */
export function monitorSelfReview(monitorCounts: number[], firedCounts: number[]): boolean {
  if (monitorCounts.length < 2 || firedCounts.length < 2) {
    return false;
  }
  const monitorRose = monitorCounts[monitorCounts.length - 1] > monitorCounts[0];
  const signalFell = firedCounts[firedCounts.length - 1] < firedCounts[0];
  return monitorRose && !signalFell;
}

/** Counts, rates and trends are collapsed once the author lowers the monitor. */
export function quietIndicators(monitorLevel: string, noReasonMode: boolean): boolean {
  return noReasonMode || monitorLevel === 'reduced' || monitorLevel === 'silent';
}

/** Prompts stop only in the silent mode; a reduced monitor still allows one question. */
export function asksQuestions(monitorLevel: string, noReasonMode: boolean): boolean {
  return !noReasonMode && monitorLevel !== 'silent';
}