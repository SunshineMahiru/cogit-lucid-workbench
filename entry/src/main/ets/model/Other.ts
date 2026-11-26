import { SecurityLevel } from './SecurityLevel';
import { TrustLevel } from './TrustLevel';
import { CitationScope } from './Relation';

/** Zones where inferring anything about the other person is forbidden. */
export type InferenceZone = 'motive' | 'personality' | 'course' | 'health' | 'family';

export const INFERENCE_ZONES: InferenceZone[] = ['motive', 'personality', 'course', 'health', 'family'];

export const INFERENCE_ZONE_LABELS: string[] = ['动机', '人格', '关系走向', '健康', '家庭'];

export function inferenceZoneLabel(zone: InferenceZone): string {
  const index = INFERENCE_ZONES.indexOf(zone);
  return index < 0 ? '未标注' : INFERENCE_ZONE_LABELS[index];
}

export function toInferenceZone(value: string): InferenceZone | '' {
  const index = INFERENCE_ZONES.indexOf(value as InferenceZone);
  return index < 0 ? '' : INFERENCE_ZONES[index];
}

/**
 * Another person as a subject. Disclosure describes only how far the author may share;
 * it never grants permission to infer, and the forbidden zones are per zone, not global.
 */
export interface Other {
  id: string;
  /** Sanitized alias; never a real name. */
  alias: string;
  disclosure: TrustLevel;
  noInferenceZones: InferenceZone[];
  /** The author's own look-back day; arriving lists a line, never a notification. */
  lookBackAt: number;
  level: SecurityLevel;
}

/** Only what the other person said themselves about how they define things. */
export interface OtherVoice {
  id: string;
  otherId: string;
  text: string;
  saidAt: number;
  quoteScope: CitationScope;
  allowContext: boolean;
  level: SecurityLevel;
}

/** The author's own account. It can never be rendered as something the other said. */
export interface MyInference {
  id: string;
  otherId: string;
  text: string;
  /** Which zone this account falls in; empty means not marked yet. */
  zone: InferenceZone | '';
  /** The claim it belongs to once formalised; empty while it stands alone. */
  claimId: string;
  awaitingReply: boolean;
  replyId: string;
  /** Source of the original interaction entry, kept so migrated rows lose nothing. */
  origin: string;
  createdAt: number;
  level: SecurityLevel;
}

/** What the other person answered; it belongs to the other-and-joint-practice evidence class. */
export interface OtherReply {
  id: string;
  inferenceId: string;
  text: string;
  repliedAt: number;
  level: SecurityLevel;
}

/**
 * Rows other than the selected person. The selected row leaves the list so the alias can move
 * into the profile title instead of rendering twice.
 */
export function visibleOtherRows(others: Other[], selectedId: string): Other[] {
  if (selectedId.length === 0) {
    return others;
  }
  return others.filter((item: Other): boolean => item.id !== selectedId);
}

export function createOther(alias: string, now: number): Other {
  return {
    id: `other_${now}`,
    alias: alias.trim(),
    disclosure: TrustLevel.FRIENDLY,
    noInferenceZones: [],
    lookBackAt: 0,
    level: SecurityLevel.LOCAL_ONLY
  };
}

export function createVoice(otherId: string, text: string, now: number): OtherVoice {
  return {
    id: `voice_${now}`,
    otherId: otherId,
    text: text.trim(),
    saidAt: now,
    quoteScope: 'hidden',
    allowContext: false,
    level: SecurityLevel.LOCAL_ONLY
  };
}

export function createInference(otherId: string, text: string, zone: InferenceZone | '',
  now: number): MyInference {
  return {
    id: `inf_${now}`,
    otherId: otherId,
    text: text.trim(),
    zone: zone,
    claimId: '',
    awaitingReply: false,
    replyId: '',
    origin: 'inference',
    createdAt: now,
    level: SecurityLevel.LOCAL_ONLY
  };
}

/** One-line state shown beside my account in the person timeline. */
export function inferenceStateText(item: MyInference): string {
  const zone = item.zone === '' ? '分区未标注' : inferenceZoneLabel(item.zone);
  if (item.replyId.length > 0) {
    return `${zone} · 已有回应`;
  }
  return item.awaitingReply ? `${zone} · 待对方回应` : `${zone} · 我这一侧`;
}

export function createReply(inferenceId: string, text: string, now: number): OtherReply {
  return {
    id: `reply_${now}`,
    inferenceId: inferenceId,
    text: text.trim(),
    repliedAt: now,
    level: SecurityLevel.LOCAL_ONLY
  };
}

/**
 * One recognition check on a conflict: whether the act fits the other person's own
 * logic, an optional restatement, and the emotional cost rated before and after it.
 */
export interface RecognitionCheck {
  id: string;
  inferenceId: string;
  /** Null while the question is unanswered. */
  consistent: boolean | null;
  restatement: string;
  /** Emotional cost 0..4; null when not rated. */
  costBefore: number | null;
  costAfter: number | null;
  createdAt: number;
}

export function createRecognition(inferenceId: string, now: number): RecognitionCheck {
  return {
    id: `recog_${now}`,
    inferenceId: inferenceId,
    consistent: null,
    restatement: '',
    costBefore: null,
    costAfter: null,
    createdAt: now
  };
}