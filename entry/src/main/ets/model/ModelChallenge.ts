import { SecurityLevel } from './SecurityLevel';

/** The three kinds of evidence that hold a veto over a model. */
export type VetoSource = 'settlement' | 'other_reply' | 'gate';

export const VETO_SOURCES: VetoSource[] = ['settlement', 'other_reply', 'gate'];

export const VETO_SOURCE_LABELS: string[] = ['实践结算', '他者回应', '时间到门'];

/**
 * One piece of evidence that puts a model back under examination. It never resolves
 * itself and never deletes anything: only the five-step gate produces a new version.
 */
export interface ModelChallenge {
  id: string;
  modelId: string;
  source: VetoSource;
  /** The record that raised it: a prediction, a reply, or a gate. */
  targetId: string;
  note: string;
  createdAt: number;
  level: SecurityLevel;
}

export function createChallenge(modelId: string, source: VetoSource, targetId: string,
  note: string, now: number): ModelChallenge {
  return {
    id: `mc_${now}`,
    modelId: modelId,
    source: source,
    targetId: targetId,
    note: note.trim(),
    createdAt: now,
    level: SecurityLevel.LOCAL_ONLY
  };
}

export function vetoSourceLabel(value: VetoSource): string {
  const index = VETO_SOURCES.indexOf(value);
  return index < 0 ? VETO_SOURCE_LABELS[0] : VETO_SOURCE_LABELS[index];
}

export function toVetoSource(value: string): VetoSource {
  const index = VETO_SOURCES.indexOf(value as VetoSource);
  return index < 0 ? 'settlement' : VETO_SOURCES[index];
}