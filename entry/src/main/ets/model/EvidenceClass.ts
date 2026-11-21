import { EvidenceSource } from './EvidenceItem';

/** The six evidence classes of the methodology's evidence order. */
export type EvidenceClass =
  | 'scene'
  | 'felt'
  | 'self_model'
  | 'book'
  | 'other'
  | 'long_term';

/** Every class in matrix row order. */
export const EVIDENCE_CLASSES: EvidenceClass[] = [
  'scene',
  'felt',
  'self_model',
  'book',
  'other',
  'long_term'
];

/** Human label for one class. */
export function evidenceClassText(value: EvidenceClass): string {
  if (value === 'scene') {
    return '现场与行动记录';
  }
  if (value === 'felt') {
    return '当事感受与身体反馈';
  }
  if (value === 'self_model') {
    return '自我模型与第三人称观察';
  }
  if (value === 'book') {
    return '书本与公共理论';
  }
  if (value === 'other') {
    return '他者叙述与共同实践';
  }
  return '长期结果与时间经历';
}

/**
 * Maps a stored evidence source onto its class. Public material shares the book class:
 * both supply concepts and variables rather than lived record.
 */
export function evidenceClassOf(source: EvidenceSource): EvidenceClass {
  if (source === 'practice') {
    return 'scene';
  }
  if (source === 'body') {
    return 'felt';
  }
  if (source === 'other_person') {
    return 'other';
  }
  if (source === 'time') {
    return 'long_term';
  }
  if (source === 'self_model') {
    return 'self_model';
  }
  return 'book';
}

/** What one class can never establish on its own, shown beside every strength verdict. */
export function evidenceClassLimit(value: EvidenceClass): string {
  if (value === 'scene') {
    return '不能推出完整动机与普遍人格';
  }
  if (value === 'felt') {
    return '不能推出全部外部原因与固定生物机制';
  }
  if (value === 'self_model') {
    return '不能当成旁观者的客观证明';
  }
  if (value === 'book') {
    return '不能自动解释个人经验，也不保证效果';
  }
  if (value === 'other') {
    return '不能代表对方全部内在与永久结论';
  }
  return '不能用短期表现替代长期适应';
}