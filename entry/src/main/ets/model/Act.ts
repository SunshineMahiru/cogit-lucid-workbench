import { SecurityLevel } from './SecurityLevel';

/** What kind of situation the act sits in; it decides which checks are mandatory. */
export type ActSituation = 'task' | 'relation' | 'mixed';

/** The stance taken in the act, kept so its consequences can be compared later. */
export type Posture = 'strong' | 'soft' | 'direct' | 'delay' | 'exit';

export type ActBearer = 'me' | 'other' | 'both' | 'unclear';

export type ActMotivation = 'autonomous' | 'external' | 'internal_command' | 'unclear';

/** The author's own reading of how the act turned out; null while unjudged. */
export type ActOutcome = 'better' | 'as_expected' | 'worse';

export const POSTURES: Posture[] = ['strong', 'soft', 'direct', 'delay', 'exit'];
export const POSTURE_LABELS: string[] = ['示强', '示弱', '直说', '延迟', '退出'];

export const ACT_SITUATIONS: ActSituation[] = ['task', 'relation', 'mixed'];
export const ACT_SITUATION_LABELS: string[] = ['事务', '关系', '两者都有'];

/** The five bottom lines, in the order the original text lists them. */
export type BottomLineKey = 'innocent' | 'identity' | 'trust' | 'promise' | 'law';

export const BOTTOM_LINES: BottomLineKey[] = ['innocent', 'identity', 'trust', 'promise', 'law'];
export const BOTTOM_LINE_LABELS: string[] = [
  '不伤害无辜',
  '不违背核心认同',
  '不出卖长期信任',
  '不违背公开承诺',
  '不违背重大法律'
];

export type BottomLineVerdict = 'pass' | 'crossed' | 'unmarked';

export interface BottomLine {
  key: BottomLineKey;
  verdict: BottomLineVerdict;
  /** Required whenever the line was crossed. */
  note: string;
}

/** Six weights the author allocates, each 0..4; they are emphasis, not a budget. */
export interface ActWeights {
  efficiency: number;
  meaning: number;
  sincerity: number;
  strategy: number;
  self: number;
  other: number;
}

export interface Act {
  id: string;
  /** Old plan item this act was projected from; empty for acts written in place. */
  sourcePlanItemId: string;
  situation: ActSituation;
  weights: ActWeights;
  weightReason: string;
  bottomLines: BottomLine[];
  posture: Posture;
  bearer: ActBearer;
  /** Who the act serves; a concrete person rather than an abstract collective. */
  beneficiary: string;
  /** Who does what by when; the half of an A3 that makes the act executable. */
  whoWhatWhen: string;
  /** Evidence the problem is actually settled; the judgement basis for looking back. */
  resolutionEvidence: string;
  expectedConsequence: string;
  actualConsequence: string;
  outcome: ActOutcome | null;
  rejectedAlternatives: string;
  outcomeRange: string;
  worstCaseAcceptable: string;
  opportunityCost: string;
  /** Id of the body record for the moment of deciding; empty when not linked. */
  bodyStateAtDecision: string;
  motivation: ActMotivation;
  dueAt: number;
  reviewAt: number;
  /** True when the act is meant to reach beyond the author. */
  publicFacing: boolean;
  level: SecurityLevel;
  createdAt: number;
}

export function emptyWeights(): ActWeights {
  return { efficiency: 2, meaning: 2, sincerity: 2, strategy: 2, self: 2, other: 2 };
}

export function emptyBottomLines(): BottomLine[] {
  return BOTTOM_LINES.map((key: BottomLineKey): BottomLine => {
    return { key: key, verdict: 'unmarked', note: '' };
  });
}

export function createAct(situation: ActSituation, now: number): Act {
  return {
    id: `act_${now}`,
    sourcePlanItemId: '',
    situation: situation,
    weights: emptyWeights(),
    weightReason: '',
    bottomLines: emptyBottomLines(),
    posture: 'direct',
    bearer: 'unclear',
    beneficiary: '',
    whoWhatWhen: '',
    resolutionEvidence: '',
    expectedConsequence: '',
    actualConsequence: '',
    outcome: null,
    rejectedAlternatives: '',
    outcomeRange: '',
    worstCaseAcceptable: '',
    opportunityCost: '',
    bodyStateAtDecision: '',
    motivation: 'unclear',
    dueAt: 0,
    reviewAt: 0,
    publicFacing: false,
    level: SecurityLevel.LOCAL_ONLY,
    createdAt: now
  };
}

export function postureLabel(value: Posture): string {
  const index = POSTURES.indexOf(value);
  return index < 0 ? POSTURE_LABELS[2] : POSTURE_LABELS[index];
}

export function toPosture(value: string): Posture {
  const index = POSTURES.indexOf(value as Posture);
  return index < 0 ? 'direct' : POSTURES[index];
}

export function situationLabel(value: ActSituation): string {
  const index = ACT_SITUATIONS.indexOf(value);
  return index < 0 ? ACT_SITUATION_LABELS[0] : ACT_SITUATION_LABELS[index];
}

export function toActSituation(value: string): ActSituation {
  const index = ACT_SITUATIONS.indexOf(value as ActSituation);
  return index < 0 ? 'task' : ACT_SITUATIONS[index];
}

export function bottomLineLabel(key: BottomLineKey): string {
  const index = BOTTOM_LINES.indexOf(key);
  return index < 0 ? BOTTOM_LINE_LABELS[0] : BOTTOM_LINE_LABELS[index];
}

export function toBottomLineVerdict(value: string): BottomLineVerdict {
  if (value === 'pass' || value === 'crossed') {
    return value;
  }
  return 'unmarked';
}

export function toActOutcome(value: string): ActOutcome | null {
  if (value === 'better' || value === 'as_expected' || value === 'worse') {
    return value;
  }
  return null;
}

/** True when the act touches another person or is meant to be seen outside. */
export function needsFullChecks(act: Act): boolean {
  return act.situation !== 'task' || act.publicFacing;
}