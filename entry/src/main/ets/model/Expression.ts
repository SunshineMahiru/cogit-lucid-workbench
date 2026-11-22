import { SecurityLevel } from './SecurityLevel';

/** The four questions asked before anything is put into public language. */
export interface MeasureFour {
  /** Who it reaches and what they can understand and bear. */
  audience: string;
  /** Which angle and which words it needs. */
  angle: string;
  /** How saying it affects the relation and the public consequences. */
  consequence: string;
  /** Whether sincerity and strategy can both hold. */
  honesty: string;
}

export const MEASURE_LABELS: string[] = [
  '对象是谁，能理解与承受什么',
  '需要何种角度与语言',
  '表达会怎样影响关系与公共后果',
  '真诚与策略能否同时保持'
];

/** The three layers, each with the hint the methodology gives for its absence. */
export interface ThreeLayerCheck {
  /** Boundaries that may not be crossed; linked to the five bottom lines. */
  law: string;
  /** Relation analysis, constraints on the act, consequence checking. */
  reason: string;
  /** Which concrete person, their situation, what the reciprocity is. */
  feeling: string;
  /** The other-person record the feeling column points at; empty when unlinked. */
  otherId: string;
}

export const LAYER_LABELS: string[] = ['法', '理', '情'];

export const LAYER_HINTS: string[] = [
  '容易失去边界',
  '容易把人转成资源',
  '容易失去具体的人'
];

export const LAYER_CONTENT: string[] = [
  '不可越过的边界，与底线五项联动，法律项为强制约束',
  '关系分析、行动约束、后果检查',
  '具体的人是谁、他的处境、互惠是什么'
];

/** Collective words that name no concrete person; they warn, they never block on their own. */
export const ABSTRACT_TERMS: string[] = ['群众', '大家', '所有人', '人们', '众人', '群体'];

/** Two columns kept side by side. The private original is never overwritten. */
export interface Translation {
  id: string;
  /** The act this copy belongs to; empty when it stands on a scene. */
  actId: string;
  sceneId: string;
  privateText: string;
  publicText: string;
  /** Private concepts marked as not to be translated. */
  untranslatable: string[];
  /** The return leg: how the author sees it after translating; may stay empty. */
  afterTranslation: string;
  measure: MeasureFour;
  layers: ThreeLayerCheck;
  createdAt: number;
  level: SecurityLevel;
}

export function emptyMeasure(): MeasureFour {
  return { audience: '', angle: '', consequence: '', honesty: '' };
}

export function emptyLayers(): ThreeLayerCheck {
  return { law: '', reason: '', feeling: '', otherId: '' };
}

export function createTranslation(actId: string, sceneId: string, privateText: string,
  now: number): Translation {
  return {
    id: `tr_${now}`,
    actId: actId,
    sceneId: sceneId,
    privateText: privateText.trim(),
    publicText: '',
    untranslatable: [],
    afterTranslation: '',
    measure: emptyMeasure(),
    layers: emptyLayers(),
    createdAt: now,
    level: SecurityLevel.LOCAL_ONLY
  };
}

/** Which collective words appear in a piece of text, in the order they are listed. */
export function abstractTermsIn(text: string): string[] {
  return ABSTRACT_TERMS.filter((term: string): boolean => text.includes(term));
}