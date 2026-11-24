import { term } from './Terms';

/** One cell of the privacy matrix: a security level crossed with a provider. */
export interface PrivacyCell {
  level: string;
  provider: string;
  scope: string;
  label: string;
}

/** The nine cells plus the line about the other person's own words. */
export interface PrivacyMatrix {
  cells: PrivacyCell[];
  voice: string;
}

interface NamedKey {
  key: string;
  name: string;
}

const SCREENS: string[] = ['what', 'walk', 'privacy'];

const WHAT_LINES: string[] = [
  '先把此刻发生的事写下来。一条现场、一种感受、一个身体信号都算。',
  '写过的会留在这里，隔一段时间回头看，看看当时想的和后来发生的能不能对上。',
  '内容先存在本机。只有你确认之后，它才会离开设备。'
];

const EXPLANATIONS: Record<string, string> = {
  review: '一次按步骤走的检查：先写现场，再看当时怎么想，最后拿事实对照。',
  claim: '一个可以被事实检验的想法，写下结算日期，到期回来看。',
  security: '每条记录带一个范围：只存本机、可送入分析，还是可以留一份公开副本。',
  provider: '接住内容的三个地方：本机模板、本机 Mock 服务、模型接口。'
};

const CONCEPT_NAMES: Record<string, string> = {
  security: '密级',
  provider: '提供者'
};

const LEVELS: NamedKey[] = [
  { key: 'local', name: '只存本机' },
  { key: 'analyzable', name: '可送入分析' },
  { key: 'public', name: '可公开副本' }
];

const PROVIDERS: NamedKey[] = [
  { key: 'template', name: '本机模板' },
  { key: 'mock', name: '本机 Mock' },
  { key: 'model', name: '模型接口' }
];

const SCOPES: Record<string, Record<string, string>> = {
  local: {
    template: '只在本机，模板也不读取。',
    mock: '只在本机，Mock 也不读取。',
    model: '只在本机，模型接口不接收。'
  },
  analyzable: {
    template: '本机规则可以读取，内容不离开设备。',
    mock: '本机 Mock 可以读取，内容不离开设备。',
    model: '选用模型时，内容会发送给模型接口。'
  },
  public: {
    template: '本人确认导出后才离开设备。',
    mock: '本人确认后才离开设备；Mock 不主动接收。',
    model: '本人确认后才离开设备；选用模型时发送给接口。'
  }
};

const VOICE_LINE = '对方自述默认不出本机：不进模型上下文，也不进入导出图。';

const FALLBACK_DETAIL = '这个词按界面上的用法理解，不影响你写下的内容。';

/** The guide always has exactly three screens, in this order. */
export function onboardScreens(): string[] {
  return SCREENS.slice();
}

/** Screen one: three plain sentences, written before any method term appears. */
export function whatLines(): string[] {
  return WHAT_LINES.slice();
}

/** One line for a concept when it first appears; an unknown key still gets a sentence. */
export function termExplanation(key: string): string {
  const known = CONCEPT_NAMES[key];
  const name = known === undefined ? term(key) : known;
  const detail = EXPLANATIONS[key];
  return `${name}：${detail === undefined ? FALLBACK_DETAIL : detail}`;
}

/** Nine cells of level by provider, plus the voice line that stays on screen. */
export function privacyMatrix(): PrivacyMatrix {
  const cells: PrivacyCell[] = [];
  for (const level of LEVELS) {
    for (const provider of PROVIDERS) {
      cells.push({
        level: level.key,
        provider: provider.key,
        scope: SCOPES[level.key][provider.key],
        label: `${level.name} · ${provider.name}`
      });
    }
  }
  return { cells: cells, voice: VOICE_LINE };
}