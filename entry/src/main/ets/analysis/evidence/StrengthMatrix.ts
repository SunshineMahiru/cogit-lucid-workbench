import { ClaimScope, CLAIM_SCOPES, claimScopeText } from '../../model/ClaimScope';
import { EvidenceClass, EVIDENCE_CLASSES, evidenceClassLimit, evidenceClassText } from '../../model/EvidenceClass';
import { EvidenceEffect } from '../../model/EvidenceItem';
import { MaterialForm } from '../../model/ExperienceMaterial';
import { formEvidence } from './FormEvidence';
import { AnalysisResult } from '../types';

/** No support at all. */
export const STRENGTH_NONE = 0;
/** A lead worth writing down, never a conclusion. */
export const STRENGTH_HINT = 1;
/** A bounded conclusion, with its scope stated. */
export const STRENGTH_LIMITED = 2;
/** A conclusion the evidence can carry. */
export const STRENGTH_FULL = 3;

/**
 * Rows follow EVIDENCE_CLASSES, columns follow CLAIM_SCOPES.
 * Two weak sources never add up to a strong one, so the combination takes the maximum.
 */
const CAP_MATRIX: number[][] = [
  [3, 1, 2, 1, 1, 0],
  [1, 3, 2, 0, 0, 0],
  [1, 2, 3, 1, 1, 0],
  [0, 0, 2, 1, 1, 1],
  [2, 1, 2, 3, 2, 1],
  [2, 2, 3, 2, 3, 2]
];

/** One evidence row as the gate sees it. */
export interface StrengthEvidence {
  source: EvidenceClass;
  effect: EvidenceEffect;
  /** Genre the material was written in; absent leaves the declared class in charge. */
  form?: MaterialForm;
}

export interface StrengthInput {
  scope: ClaimScope;
  evidence: StrengthEvidence[];
  /** Scopes the cited person has closed to inference; they override every per-item grant. */
  blockedScopes: ClaimScope[];
  /** Days actually covered by the record, used to validate long-term evidence. */
  observedSpanDays: number;
  minSpanDays: number;
  hasTestableForm: boolean;
  hasAlternative: boolean;
  /** True when the reach needs the five-step conversion before it can conclude. */
  requiresConversion?: boolean;
  /** True once that conversion is complete. */
  converted?: boolean;
}

export interface StrengthVerdict {
  cap: number;
  /** Independent supporting classes minus challenging ones; never raises the cap. */
  robustness: number;
  supporting: EvidenceClass[];
  challenging: EvidenceClass[];
  unclear: EvidenceClass[];
  /** True below full strength: the author must write why it stays lower. */
  downgradeReasonRequired: boolean;
}

function capFor(source: EvidenceClass, scope: ClaimScope): number {
  const row = EVIDENCE_CLASSES.indexOf(source);
  const column = CLAIM_SCOPES.indexOf(scope);
  if (row < 0 || column < 0) {
    return STRENGTH_NONE;
  }
  return CAP_MATRIX[row][column];
}

function pushUnique(list: EvidenceClass[], value: EvidenceClass): void {
  if (!list.includes(value)) {
    list.push(value);
  }
}

/** Caps a claim by the classes of evidence behind it, keeping both sides visible. */
export function computeStrength(input: StrengthInput, now: number): AnalysisResult<StrengthVerdict> {
  const supporting: EvidenceClass[] = [];
  const challenging: EvidenceClass[] = [];
  const unclear: EvidenceClass[] = [];
  const excludeReasons: string[] = [];
  const supportingCaps: number[] = [];
  let excluded = 0;

  for (const item of input.evidence) {
    if (item.source === 'long_term' && input.observedSpanDays < input.minSpanDays) {
      excluded += 1;
      excludeReasons.push(`长期结果的观察跨度不足 ${input.minSpanDays} 天`);
      continue;
    }
    const genre = item.form === undefined ? null : formEvidence(item.form);
    const source = genre === null ? item.source : genre.evidenceClass;
    if (item.effect === 'supports') {
      pushUnique(supporting, source);
      let value = capFor(source, input.scope);
      if (genre !== null && genre.sceneCap !== null &&
        input.scope === 'scene_fact' && value > genre.sceneCap) {
        value = genre.sceneCap;
        excludeReasons.push(`文体限制：${genre.supports}`);
      }
      supportingCaps.push(value);
    } else if (item.effect === 'challenges') {
      pushUnique(challenging, source);
    } else {
      pushUnique(unclear, source);
    }
  }

  let cap = STRENGTH_NONE;
  for (const value of supportingCaps) {
    if (value > cap) {
      cap = value;
    }
  }

  const cannotSay: string[] = [];
  if (input.blockedScopes.includes(input.scope)) {
    cap = STRENGTH_NONE;
    cannotSay.push('这一段关系已把该范围列为不得推断区域');
    excludeReasons.push('不得推断区域覆盖任何材料级授权');
  }
  if (input.scope === 'public_law' && (!input.hasTestableForm || !input.hasAlternative)) {
    if (cap > STRENGTH_HINT) {
      cap = STRENGTH_HINT;
    }
    excludeReasons.push('公共规律需要可检验命题与至少一条替代解释');
  }
  if (input.requiresConversion === true && input.converted !== true) {
    if (cap > STRENGTH_HINT) {
      cap = STRENGTH_HINT;
    }
    excludeReasons.push('这条主张还没有改写成可检验假设，只作线索');
    cannotSay.push('未转换的强主张不进命中率与校准曲线，也不作为模型的解释依据');
  }

  const basis: string[] = [];
  for (const source of supporting) {
    basis.push(evidenceClassText(source));
    cannotSay.push(evidenceClassLimit(source));
  }
  if (supporting.length === 0) {
    cannotSay.push('目前没有支持性证据，任何结论都无从谈起');
  }
  cannotSay.push(`强度只说明证据能承载到哪一种${claimScopeText(input.scope)}，不说明主张为真`);

  const verdict: StrengthVerdict = {
    cap: cap,
    robustness: supporting.length - challenging.length,
    supporting: supporting,
    challenging: challenging,
    unclear: unclear,
    downgradeReasonRequired: cap < STRENGTH_FULL
  };

  return {
    value: verdict,
    samples: input.evidence.length,
    excluded: excluded,
    excludeReasons: excludeReasons,
    basis: basis,
    cannotSay: cannotSay,
    computedAt: now
  };
}