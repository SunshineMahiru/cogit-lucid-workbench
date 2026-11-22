import { SecurityLevel } from './SecurityLevel';

/** Whether the other person supplied information, or explicitly did not. */
export type OtherInput = 'stated' | 'not_provided' | '';

export type ConversionStatus = 'draft' | 'converted';

/**
 * Turning an over-reaching assertion into a testable hypothesis. The strength matrix
 * stops the assertion; this is the way out, so the author does not simply keep asserting
 * it in their head instead.
 */
export interface ClaimConversion {
  id: string;
  claimId: string;
  /** Step 1: what was observed and over what material. */
  observedScope: string;
  /** Step 2: at least one other explanation. */
  alternative: string;
  /** Step 3: did the other person supply information. */
  otherInput: OtherInput;
  /** Their own statement when they did; empty otherwise. */
  otherVoiceId: string;
  /** Step 4: the testable form and its deadline. */
  criterion: string;
  dueAt: string;
  /** Step 5: the author confirms the reach the matrix gives. */
  reachConfirmed: boolean;
  status: ConversionStatus;
  level: SecurityLevel;
  createdAt: number;
}

export function createConversion(claimId: string, now: number): ClaimConversion {
  return {
    id: `cv_${now}`,
    claimId: claimId,
    observedScope: '',
    alternative: '',
    otherInput: '',
    otherVoiceId: '',
    criterion: '',
    dueAt: '',
    reachConfirmed: false,
    status: 'draft',
    level: SecurityLevel.LOCAL_ONLY,
    createdAt: now
  };
}

export function otherInputText(value: OtherInput): string {
  if (value === 'stated') {
    return '对方提供了信息';
  }
  if (value === 'not_provided') {
    return '对方未提供';
  }
  return '未标注';
}

export function toOtherInput(value: string): OtherInput {
  if (value === 'stated' || value === 'not_provided') {
    return value;
  }
  return '';
}

export function toConversionStatus(value: string): ConversionStatus {
  return value === 'converted' ? 'converted' : 'draft';
}