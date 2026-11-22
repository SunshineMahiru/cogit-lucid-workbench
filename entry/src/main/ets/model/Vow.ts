import { SecurityLevel } from './SecurityLevel';

/**
 * Where a vow started. It marks a position, not a taxonomy: the final relation between
 * creating, constructing and discovering meaning is still open in the methodology.
 */
export type VowOrigin = 'vacuum' | 'repair' | 'response' | 'unmarked';

export type VowStatus = 'running' | 'resting' | 'done' | 'released';

/** The six steps of the original starting method, in order. */
export const VOW_STEPS: number[] = [1, 2, 3, 4, 5, 6];

export const VOW_STEP_LABELS: string[] = [
  '识别叙事真空',
  '停止等待外部安置',
  '作出主动承诺',
  '以行动生成意义',
  '留下实践痕迹',
  '形成新的叙事'
];

export const VOW_STEP_HINTS: string[] = [
  '现成的逆袭、失败、平凡叙事都放不下这段经历吗？',
  '不再把哪种身份、关系或承认当作开始行动的先决条件？',
  '选一件能够承担的事。',
  '直接赋予这项行动意义，不必等一个更大的理由。',
  '让它进入物质与社会生活，留下可观察、可回忆的痕迹。',
  '在行动与反馈里慢慢组织能容纳自身经历的说法，可留空。'
];

/** The four ready-made narratives offered only so the fifth option can be chosen. */
export const READY_NARRATIVES: string[] = ['逆袭', '失败', '平凡', '成长'];

export interface Vow {
  id: string;
  text: string;
  origin: VowOrigin;
  /** Furthest step reached, 1..6. */
  step: number;
  /** What the author no longer waits for; step 2. */
  stoppedWaitingFor: string;
  /** The narrative formed so far; may stay empty. */
  narrative: string;
  status: VowStatus;
  level: SecurityLevel;
  createdAt: number;
}

/** One turn of build, realise, lose, rebuild; pleasure is rated per turn. */
export interface VowCycle {
  id: string;
  vowId: string;
  builtAt: number;
  realizedAt: number;
  lostAt: number;
  rebuiltAt: number;
  /** Intellectual delight this turn, 0..4; null when not rated. */
  pleasure: number | null;
  bodyCost: string;
  relationCost: string;
}

/** A trace the vow left behind: a scene, an act, a plan item. */
export interface VowTrace {
  id: string;
  vowId: string;
  targetType: string;
  targetId: string;
  createdAt: number;
}

export function createVow(text: string, now: number): Vow {
  return {
    id: `vow_${now}`,
    text: text.trim(),
    origin: 'unmarked',
    step: 1,
    stoppedWaitingFor: '',
    narrative: '',
    status: 'running',
    level: SecurityLevel.LOCAL_ONLY,
    createdAt: now
  };
}

export function vowOriginText(value: VowOrigin): string {
  if (value === 'vacuum') {
    return '叙事真空处启动';
  }
  if (value === 'repair') {
    return '修复既有理解';
  }
  if (value === 'response') {
    return '回应他者与情境';
  }
  return '暂不判断';
}

export function vowStatusText(value: VowStatus): string {
  if (value === 'resting') {
    return '休眠';
  }
  if (value === 'done') {
    return '已完成';
  }
  if (value === 'released') {
    return '已放下';
  }
  return '运行中';
}

export function toVowOrigin(value: string): VowOrigin {
  if (value === 'vacuum' || value === 'repair' || value === 'response') {
    return value;
  }
  return 'unmarked';
}

export function toVowStatus(value: string): VowStatus {
  if (value === 'resting' || value === 'done' || value === 'released') {
    return value;
  }
  return 'running';
}

/** A cycle counts as complete only when it went through loss and rebuild. */
export function isCompleteCycle(cycle: VowCycle): boolean {
  return cycle.builtAt > 0 && cycle.lostAt > 0 && cycle.rebuiltAt > 0;
}