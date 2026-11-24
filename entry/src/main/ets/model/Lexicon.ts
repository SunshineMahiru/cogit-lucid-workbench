/** One concept the app names, and the word the author prefers for it. */
export interface LexiconEntry {
  key: string;
  term: string;
  note: string;
  createdAt: number;
}

/**
 * The app's own words. They are defaults, not a vocabulary imposed on the author: every
 * one of them can be replaced, and the private concept is never rewritten into jargon.
 */
export const DEFAULT_TERMS: Record<string, string> = {
  'workbench': '工作台',
  'logs': '日志',
  'prediction': '预测',
  'drawer': '抽屉',
  'mine': '我的',
  'trace': '痕迹',
  'review': '省察',
  'chat': '对话',
  'limit': '限度',
  'run': '运行',
  'claim': '判断',
  'model': '模型',
  'tension': '矛盾',
  'act': '行动',
  'cost': '代价',
  'vow': '承诺',
  'gate': '门',
  'inscription': '刻字',
  'other': '他者',
  'anchor': '价值锚点',
  'rule': '规则',
  'body': '身体',
  'critique': '批判',
  'scale': '尺度',
  'translation': '双栏翻译'
};

/** Every renameable concept, in the order the settings list shows them. */
export const TERM_KEYS: string[] = [
  'workbench', 'logs', 'prediction', 'drawer', 'mine',
  'trace', 'review', 'chat', 'limit', 'run', 'claim', 'model', 'tension',
  'act', 'cost', 'vow', 'gate', 'inscription', 'other', 'anchor',
  'rule', 'body', 'critique', 'scale', 'translation'
];

export function defaultTerm(key: string): string {
  const value = DEFAULT_TERMS[key];
  return value === undefined ? key : value;
}

export function createEntry(key: string, term: string, note: string, now: number): LexiconEntry {
  return { key: key, term: term.trim(), note: note.trim(), createdAt: now };
}

/** True when the entry actually renames something; an empty term falls back to the default. */
export function isRenamed(entry: LexiconEntry): boolean {
  return entry.term.length > 0 && entry.term !== defaultTerm(entry.key);
}