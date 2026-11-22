import { SecurityLevel } from './SecurityLevel';

/** What the critique is aimed at. */
export type CritiqueTarget = 'claim' | 'model' | 'reading';

/** Logic asks which step fails; prediction asks what would be seen either way. */
export type CritiqueKind = 'logic' | 'prediction';

/** Whether the critique turns on the author's own conclusion or on an external one. */
export type CritiqueToward = 'self' | 'external';

export type CritiqueStatus = 'open' | 'resolved';

export const CRITIQUE_TARGETS: CritiqueTarget[] = ['claim', 'model', 'reading'];
export const CRITIQUE_TARGET_LABELS: string[] = ['判断', '模型', '阅读材料'];

export const CRITIQUE_KINDS: CritiqueKind[] = ['logic', 'prediction'];
export const CRITIQUE_KIND_LABELS: string[] = ['逻辑漏洞', '实践预测'];

export const CRITIQUE_TOWARDS: CritiqueToward[] = ['self', 'external'];
export const CRITIQUE_TOWARD_LABELS: string[] = ['朝向自己', '朝向外部'];

export interface Critique {
  id: string;
  targetType: CritiqueTarget;
  targetId: string;
  kind: CritiqueKind;
  toward: CritiqueToward;
  /** Which step fails, for the logic kind. */
  text: string;
  /** What would be seen if it holds; the prediction kind requires both sides. */
  ifTrue: string;
  ifFalse: string;
  /** The variable the critique adds; empty when it only negates. */
  addedVariable: string;
  status: CritiqueStatus;
  level: SecurityLevel;
  createdAt: number;
}

export function createCritique(targetType: CritiqueTarget, targetId: string,
  kind: CritiqueKind, toward: CritiqueToward, now: number): Critique {
  return {
    id: `cr_${now}`,
    targetType: targetType,
    targetId: targetId,
    kind: kind,
    toward: toward,
    text: '',
    ifTrue: '',
    ifFalse: '',
    addedVariable: '',
    status: 'open',
    level: SecurityLevel.LOCAL_ONLY,
    createdAt: now
  };
}

function labelOf(values: string[], labels: string[], value: string): string {
  const index = values.indexOf(value);
  return index < 0 ? labels[0] : labels[index];
}

export function critiqueTargetLabel(value: CritiqueTarget): string {
  return labelOf(CRITIQUE_TARGETS, CRITIQUE_TARGET_LABELS, value);
}

export function critiqueKindLabel(value: CritiqueKind): string {
  return labelOf(CRITIQUE_KINDS, CRITIQUE_KIND_LABELS, value);
}

export function critiqueTowardLabel(value: CritiqueToward): string {
  return labelOf(CRITIQUE_TOWARDS, CRITIQUE_TOWARD_LABELS, value);
}

export function toCritiqueTarget(value: string): CritiqueTarget {
  const index = CRITIQUE_TARGETS.indexOf(value as CritiqueTarget);
  return index < 0 ? 'model' : CRITIQUE_TARGETS[index];
}

export function toCritiqueKind(value: string): CritiqueKind {
  return value === 'prediction' ? 'prediction' : 'logic';
}

export function toCritiqueToward(value: string): CritiqueToward {
  return value === 'external' ? 'external' : 'self';
}

export function toCritiqueStatus(value: string): CritiqueStatus {
  return value === 'resolved' ? 'resolved' : 'open';
}

/** The testable form a prediction critique produces, ready to become a claim criterion. */
export function criterionOf(critique: Critique): string {
  if (critique.kind !== 'prediction') {
    return '';
  }
  if (critique.ifTrue.trim().length === 0 || critique.ifFalse.trim().length === 0) {
    return '';
  }
  return `成立会看到：${critique.ifTrue.trim()}；不成立会看到：${critique.ifFalse.trim()}`;
}