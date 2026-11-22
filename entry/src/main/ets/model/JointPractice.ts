import { SecurityLevel } from './SecurityLevel';

/**
 * How the participation mode was established. Only these two are legal: the other person
 * said it, or both sides confirmed it together. Inferring what they would accept is not
 * a third option.
 */
export type ModeSource = 'stated' | 'jointly_agreed';

export const MODE_SOURCES: ModeSource[] = ['stated', 'jointly_agreed'];
export const MODE_SOURCE_LABELS: string[] = ['对方明确陈述', '双方共同确认'];

export interface JointPractice {
  id: string;
  otherId: string;
  /** What the two sides do together. */
  task: string;
  participationMode: string;
  /** Empty until the author marks where the mode came from. */
  modeSource: ModeSource | '';
  myInput: string;
  /** May stay empty: not knowing is more honest than a guess. */
  otherInput: string;
  outcome: string;
  myCost: string;
  otherCost: string;
  reviewAt: number;
  level: SecurityLevel;
  createdAt: number;
}

export function createJointPractice(otherId: string, task: string, now: number): JointPractice {
  return {
    id: `jp_${now}`,
    otherId: otherId,
    task: task.trim(),
    participationMode: '',
    modeSource: '',
    myInput: '',
    otherInput: '',
    outcome: '',
    myCost: '',
    otherCost: '',
    reviewAt: 0,
    level: SecurityLevel.LOCAL_ONLY,
    createdAt: now
  };
}

export function modeSourceLabel(value: ModeSource | ''): string {
  const index = MODE_SOURCES.indexOf(value as ModeSource);
  return index < 0 ? '未标注来源' : MODE_SOURCE_LABELS[index];
}

export function toModeSource(value: string): ModeSource | '' {
  const index = MODE_SOURCES.indexOf(value as ModeSource);
  return index < 0 ? '' : MODE_SOURCES[index];
}