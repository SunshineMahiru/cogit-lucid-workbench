import { SecurityLevel } from './SecurityLevel';

/** The five scales one scene can be projected onto; any of them may stay empty. */
export type Scale = 'individual' | 'relation' | 'group' | 'book' | 'history';

export const SCALES: Scale[] = ['individual', 'relation', 'group', 'book', 'history'];

export const SCALE_LABELS: string[] = ['个体', '关系', '群体', '书本', '历史'];

export const SCALE_QUESTIONS: string[] = [
  '这件事在我身上发生了什么',
  '它在哪一段关系里，双方各自的处境是什么',
  '同类处境的人会遇到什么，制度位置起了什么作用',
  '哪一套公共语言描述过它，它提供了什么新变量',
  '拉长到十年、一代人，它的形状是什么'
];

export interface ScaleView {
  id: string;
  sceneId: string;
  scale: Scale;
  text: string;
  writtenAt: number;
  level: SecurityLevel;
}

export function createScaleView(sceneId: string, scale: Scale, text: string, now: number): ScaleView {
  return {
    id: `sv_${sceneId}_${scale}`,
    sceneId: sceneId,
    scale: scale,
    text: text.trim(),
    writtenAt: now,
    level: SecurityLevel.LOCAL_ONLY
  };
}

export function scaleLabel(value: Scale): string {
  const index = SCALES.indexOf(value);
  return index < 0 ? SCALE_LABELS[0] : SCALE_LABELS[index];
}

export function scaleQuestion(value: Scale): string {
  const index = SCALES.indexOf(value);
  return index < 0 ? SCALE_QUESTIONS[0] : SCALE_QUESTIONS[index];
}

export function toScale(value: string): Scale {
  const index = SCALES.indexOf(value as Scale);
  return index < 0 ? 'individual' : SCALES[index];
}