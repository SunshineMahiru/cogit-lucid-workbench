import { ClaimConversion } from '../../model/ClaimConversion';
import { ClaimScope } from '../../model/ClaimScope';

export interface ConversionVerdict {
  accepted: boolean;
  reason: string;
  missing: string[];
}

/** Scopes whose reach goes beyond what private experience can carry on its own. */
export function needsConversion(scope: ClaimScope): boolean {
  return scope === 'other_inner' || scope === 'relation_course' || scope === 'public_law';
}

/**
 * The five steps. An alternative explanation and a testable form are the two that cannot
 * be skipped: without them the assertion has only changed its wording.
 */
export function checkConversion(conversion: ClaimConversion): ConversionVerdict {
  const missing: string[] = [];
  if (conversion.observedScope.trim().length === 0) {
    missing.push('观察对象与资料范围');
  }
  if (conversion.alternative.trim().length === 0) {
    missing.push('至少一条其他解释');
  }
  if (conversion.otherInput === '') {
    missing.push('对方是否提供信息');
  }
  if (conversion.otherInput === 'stated' && conversion.otherVoiceId.trim().length === 0) {
    missing.push('对方自述的链接');
  }
  if (conversion.criterion.trim().length === 0) {
    missing.push('可检验形式');
  }
  if (!/^\d{4}-\d{2}-\d{2}$/.test(conversion.dueAt)) {
    missing.push('期限');
  }
  if (!conversion.reachConfirmed) {
    missing.push('确认结论范围');
  }
  if (missing.length === 0) {
    return { accepted: true, reason: '', missing: [] };
  }
  return { accepted: false, reason: `还缺：${missing.join('、')}。`, missing: missing };
}

/**
 * An unconverted strong assertion may always be saved. It stays a lead, stays out of the
 * hit rate and the calibration curve, and is never grounds for a model explaining something.
 */
export function staysAsLead(scope: ClaimScope, converted: boolean): boolean {
  return needsConversion(scope) && !converted;
}

export const CONVERSION_CANNOT_SAY: string[] = [
  '转换只把断言变成假设，不说明假设为真',
  '未转换的主张永远停在提示位置，可以一直不改写',
  '应用不反复追问要不要改写'
];

/** Type language is a lead about oneself, never a substitute for a concrete person. */
export const TYPE_LABEL_NOTICE = '类型标记，不能替代具体的人。';