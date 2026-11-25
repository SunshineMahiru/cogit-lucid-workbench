import { Gate, Inscription } from '../../model/Gate';
import { daysRemaining, distanceText } from './Distance';

export interface GateVerdict {
  accepted: boolean;
  reason: string;
}

export interface GateState {
  open: boolean;
  remainingDays: number;
  waitText: string;
  /** Why a conclusion is refused right now; empty once the gate is open. */
  refusal: string;
  allowed: string[];
  /** What the wait accumulated, so more thinking reads as no shortcut. */
  accumulation: string[];
  cannotSay: string[];
}

export interface InscriptionState {
  /** A sealed letter stays unreadable until its own day. */
  readable: boolean;
  editable: boolean;
  unlocked: boolean;
  waitText: string;
  /** Distance from the writing to now, for the two-column echo. */
  spanText: string;
}

/**
 * What the gate permits at this moment. Thinking depth cannot stand in for bodily
 * experience, accumulated relations or the saturation that only time produces, so the
 * waiting moment is a condition on writing a conclusion, not a reminder.
 */
export function gateState(gate: Gate, now: number, sceneCount: number, bodyDays: number): GateState {
  const open = now >= gate.earliestConclusionAt;
  const remaining = daysRemaining(now, gate.earliestConclusionAt);
  const allowed: string[] = ['继续刻字', '重读早期现场'];
  if (open) {
    allowed.push('写下结论');
  }
  return {
    open: open,
    remainingDays: remaining,
    waitText: open ? '已到可结论时间' : `还要等 ${remaining} 天`,
    refusal: open ? '' : '这扇门只能由时间打开。现在可以看见问题、继续刻字，不能写下结论。',
    allowed: allowed,
    accumulation: [
      `等待期间留下 ${sceneCount} 条现场记录`,
      `等待期间身体记录 ${bodyDays} 天`
    ],
    cannotSay: [
      '到期只打开结论入口，不保证结论成立',
      '等待时长不衡量认识深度',
      '等待期间的记录数量不能换取提前结论'
    ]
  };
}

/** The single place that decides whether a conclusion may be written. */
export function checkConclusion(gate: Gate, text: string, now: number): GateVerdict {
  if (gate.status === 'answered') {
    return { accepted: false, reason: '这扇门已经写下过结论；新的理解另立一门。' };
  }
  if (now < gate.earliestConclusionAt) {
    const remaining = daysRemaining(now, gate.earliestConclusionAt);
    return { accepted: false, reason: `还要等 ${remaining} 天。现在只能继续刻字。` };
  }
  if (text.trim().length === 0) {
    return { accepted: false, reason: '先写下结论本身。' };
  }
  return { accepted: true, reason: '' };
}

/** Waiting may be lengthened when the experience needs longer; it may never be shortened. */
export function checkWaitChange(gate: Gate, proposedEarliest: number): GateVerdict {
  if (proposedEarliest < gate.earliestConclusionAt) {
    return { accepted: false, reason: '等待只能延长，不能缩短。' };
  }
  return { accepted: true, reason: '' };
}

export function inscriptionState(item: Inscription, now: number): InscriptionState {
  const sealed = item.sealedAt > 0;
  const unlocked = now >= item.unlockAt;
  return {
    readable: !sealed || unlocked,
    editable: !sealed,
    unlocked: unlocked,
    waitText: unlocked ? '已到期' : `还有 ${daysRemaining(now, item.unlockAt)} 天到期`,
    spanText: distanceText(item.writtenAt, now)
  };
}

/** Sealed letters whose day has arrived and that nobody has answered yet. */
export function dueInscriptions(items: Inscription[], now: number): Inscription[] {
  return items.filter((item: Inscription): boolean => {
    if (item.sealedAt === 0 || now < item.unlockAt) {
      return false;
    }
    return !items.some((other: Inscription): boolean => other.replyTo === item.id);
  });
}
/** The one reached letter the timeline points at; the earliest unlock day wins, then the earliest writing. */
export function firstDueLetter(items: Inscription[], now: number): Inscription | null {
  const due = dueInscriptions(items, now);
  let first: Inscription | null = null;
  for (const item of due) {
    if (first === null || item.unlockAt < first.unlockAt ||
      (item.unlockAt === first.unlockAt && item.writtenAt < first.writtenAt)) {
      first = item;
    }
  }
  return first;
}

/** A deep link to a sealed letter stops at its sealed face until the unlock day. */
export function inscriptionDeepLinkState(item: Inscription, now: number): 'sealed' | 'readable' {
  if (item.sealedAt > 0 && now < item.unlockAt) {
    return 'sealed';
  }
  return 'readable';
}

/** What a reply row says about the letter it answers; a missing original says so. */
export function replyLinkLabel(original: Inscription | null): string {
  return original === null ? '原文已不在' : `原文：${original.title}`;
}