import { Act, needsFullChecks } from '../../model/Act';
import {
  LAYER_HINTS,
  MeasureFour,
  ThreeLayerCheck,
  Translation,
  abstractTermsIn
} from '../../model/Expression';
import { publicCopyAllowed } from './BottomLines';

export interface ExpressionVerdict {
  accepted: boolean;
  reason: string;
  missing: string[];
}

export interface LayerReport {
  /** Layers still empty, in the order method / reason / feeling. */
  missing: string[];
  /** The methodology's own hint for each empty layer. */
  hints: string[];
  /** Non-empty when the feeling column names a collective instead of a person. */
  abstractWarning: string;
  /** False only when a required column is empty; abstract wording never blocks by itself. */
  accepted: boolean;
  reason: string;
}

/**
 * The three layers run before the act. When another person is involved the feeling column
 * must be filled and must point at one concrete record; a collective word only draws a
 * notice, because the author keeps the right to write an abstract sentence.
 */
export function checkLayers(act: Act, layers: ThreeLayerCheck): LayerReport {
  const values: string[] = [layers.law, layers.reason, layers.feeling];
  const missing: string[] = [];
  const hints: string[] = [];
  for (let index = 0; index < values.length; index += 1) {
    if (values[index].trim().length === 0) {
      missing.push(['法', '理', '情'][index]);
      hints.push(LAYER_HINTS[index]);
    }
  }
  const terms = abstractTermsIn(layers.feeling);
  const abstractWarning = terms.length === 0 ? '' :
    `「${terms.join('、')}」没有指向具体的人，可以选一条他者记录。`;
  const required = needsFullChecks(act);
  if (required && layers.feeling.trim().length === 0) {
    return {
      missing: missing,
      hints: hints,
      abstractWarning: abstractWarning,
      accepted: false,
      reason: '涉及他者时「情」栏必填。'
    };
  }
  if (required && layers.otherId.trim().length === 0) {
    return {
      missing: missing,
      hints: hints,
      abstractWarning: abstractWarning,
      accepted: false,
      reason: '「情」栏必须指向一条具体的他者记录。'
    };
  }
  return {
    missing: missing,
    hints: hints,
    abstractWarning: abstractWarning,
    accepted: true,
    reason: ''
  };
}

function missingMeasure(measure: MeasureFour): string[] {
  const missing: string[] = [];
  if (measure.audience.trim().length === 0) {
    missing.push('对象与承受');
  }
  if (measure.angle.trim().length === 0) {
    missing.push('角度与语言');
  }
  if (measure.consequence.trim().length === 0) {
    missing.push('关系与公共后果');
  }
  if (measure.honesty.trim().length === 0) {
    missing.push('真诚与策略');
  }
  return missing;
}

/**
 * Both columns are kept. A public rendering needs the four questions answered first, and
 * an act that crossed the legal line never produces one.
 */
export function checkPublicCopy(act: Act | null, translation: Translation): ExpressionVerdict {
  if (translation.privateText.trim().length === 0) {
    return { accepted: false, reason: '先写下自我语言那一栏。', missing: [] };
  }
  if (act !== null && !publicCopyAllowed(act)) {
    return { accepted: false, reason: '越过了法律底线，这条记录不生成公共副本。', missing: [] };
  }
  if (translation.publicText.trim().length === 0) {
    return { accepted: false, reason: '公共语言那一栏还是空的，两栏都要存。', missing: [] };
  }
  const missing = missingMeasure(translation.measure);
  if (missing.length > 0) {
    return {
      accepted: false,
      reason: `分享前四问还缺：${missing.join('、')}。`,
      missing: missing
    };
  }
  return { accepted: true, reason: '', missing: [] };
}