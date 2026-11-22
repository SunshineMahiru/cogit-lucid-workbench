import { SecurityLevel } from './SecurityLevel';

/** A gate stays outside until time opens it; answering is the only other state. */
export type GateStatus = 'outside' | 'answered';

export interface Gate {
  id: string;
  question: string;
  askedAt: number;
  /** Fixed when the gate is asked; it may be pushed later, never brought forward. */
  earliestConclusionAt: number;
  conclusion: string;
  concludedAt: number;
  /** The model version this question tests; empty when not linked. */
  modelId: string;
  status: GateStatus;
  level: SecurityLevel;
}

/** A dated letter to a later self; sealing freezes the text, the day releases it. */
export interface Inscription {
  id: string;
  /** Empty when the letter stands on its own instead of hanging on a gate. */
  gateId: string;
  title: string;
  text: string;
  writtenAt: number;
  /** Non-zero once sealed; a sealed text is never rewritten. */
  sealedAt: number;
  unlockAt: number;
  /** Id of the letter this one answers or continues. */
  replyTo: string;
  /** The early record this letter answers; empty when it answers a letter instead. */
  recordType: string;
  recordId: string;
  level: SecurityLevel;
}

export function createGate(question: string, now: number, waitDays: number): Gate {
  const days = Math.max(1, Math.round(waitDays));
  return {
    id: `gate_${now}`,
    question: question.trim(),
    askedAt: now,
    earliestConclusionAt: now + days * 86400000,
    conclusion: '',
    concludedAt: 0,
    modelId: '',
    status: 'outside',
    level: SecurityLevel.LOCAL_ONLY
  };
}

export function createInscription(gateId: string, title: string, text: string,
  now: number, unlockAt: number): Inscription {
  return {
    id: `insc_${now}`,
    gateId: gateId,
    title: title.trim(),
    text: text.trim(),
    writtenAt: now,
    sealedAt: 0,
    unlockAt: unlockAt,
    replyTo: '',
    recordType: '',
    recordId: '',
    level: SecurityLevel.LOCAL_ONLY
  };
}

export function gateStatusText(value: GateStatus): string {
  return value === 'answered' ? '已结论' : '门外';
}

export function toGateStatus(value: string): GateStatus {
  return value === 'answered' ? 'answered' : 'outside';
}