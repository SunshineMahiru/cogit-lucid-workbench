import { ClaimScope } from '../model/ClaimScope';
import { EvidenceItem } from '../model/EvidenceItem';
import { RunPrecision } from '../model/Run';
import { StrengthEvidence, StrengthInput, StrengthVerdict, computeStrength } from '../analysis/evidence/StrengthMatrix';
import { needsConversion } from '../analysis/claim/Conversion';
import { claimScopeText } from '../model/ClaimScope';
import { evidenceClassOf } from '../model/EvidenceClass';
import { AnalysisResult } from '../analysis/types';

/** The observation span the matrix demands before long-term evidence counts, in days. */
export const REVIEW_MIN_SPAN_DAYS = 90;

/** What the numeric input asks for under each precision setting. */
export interface PrecisionFields {
  showExactField: boolean;
  allowApprox: boolean;
}

/**
 * The estimate setting never demands a precise number: the exact field is hidden and an
 * approximate reading is enough. Exact means the author states the number, not a range.
 */
export function precisionFields(precision: RunPrecision): PrecisionFields {
  if (precision === 'exact') {
    return { showExactField: true, allowApprox: false };
  }
  return { showExactField: false, allowApprox: true };
}

/** The displayed name of one reach; six labels, one per reach. */
export function scopeLabel(scope: ClaimScope): string {
  return claimScopeText(scope);
}

/** The pieces of a claim the review has gathered so far, before any storage happens. */
export interface ReviewStrengthDraft {
  scope: ClaimScope | undefined;
  /** Material rows attached to this claim, the same rows the prediction side reads. */
  evidenceItems: EvidenceItem[];
  /** Model the claim hangs on; a model that names what would falsify it lifts the cap. */
  modelFalsification: string;
  /** Claim's own criterion; either one counts as a testable form. */
  criterion: string;
  /** Scopes the cited person closed to inference. */
  blockedScopes: ClaimScope[];
  /** Days of record the cited materials actually span. */
  observedSpanDays: number;
  /** Whether this claim already completed its five-step conversion. */
  converted: boolean;
}

/** One claim judged as lead only, because the reach is missing. */
export function strengthOrLead(scope: ClaimScope | undefined): StrengthVerdict {
  if (scope === undefined) {
    return {
      cap: 1, robustness: 0, supporting: [], challenging: [], unclear: [],
      downgradeReasonRequired: true
    };
  }
  const result = computeStrength({
    scope: scope, evidence: [], blockedScopes: [],
    observedSpanDays: 0, minSpanDays: REVIEW_MIN_SPAN_DAYS,
    hasTestableForm: false, hasAlternative: false
  }, 0);
  return result.value;
}

/** Turns the review's draft into the exact input `computeStrength` expects. */
export function toStrengthInput(draft: ReviewStrengthDraft): StrengthInput {
  const scope = draft.scope ?? 'my_model';
  const evidence: StrengthEvidence[] = draft.evidenceItems.map((row: EvidenceItem): StrengthEvidence => {
    const item: StrengthEvidence = {
      source: evidenceClassOf(row.sourceType),
      effect: row.effect,
      form: row.form ?? ''
    };
    return item;
  });
  return {
    scope: scope,
    evidence: evidence,
    blockedScopes: draft.blockedScopes,
    observedSpanDays: draft.observedSpanDays,
    minSpanDays: REVIEW_MIN_SPAN_DAYS,
    hasTestableForm: draft.criterion.trim().length > 0 || draft.modelFalsification.trim().length > 0,
    hasAlternative: draft.evidenceItems.some((row: EvidenceItem) => row.effect === 'challenges'),
    requiresConversion: needsConversion(scope),
    converted: draft.converted
  };
}

/** Runs the one shared cap computation for a claim drafted inside a review. */
export function reviewStrength(draft: ReviewStrengthDraft, now: number): AnalysisResult<StrengthVerdict> {
  if (draft.scope === undefined) {
    const lead = strengthOrLead(undefined);
    return {
      value: lead, samples: 0, excluded: 0, excludeReasons: [], basis: [],
      cannotSay: ['没有写明这条判断的范围，只能作为线索保留'], computedAt: now
    };
  }
  return computeStrength(toStrengthInput(draft), now);
}
