import { InferenceZone, INFERENCE_ZONES, Other, inferenceZoneLabel } from '../../model/Other';
import { CitationScope } from '../../model/Relation';
import { TrustLevel } from '../../model/TrustLevel';

export interface OtherVerdict {
  accepted: boolean;
  reason: string;
}

const TIER_ORDER: TrustLevel[] = [TrustLevel.FRIENDLY, TrustLevel.SINCERE, TrustLevel.TRANSPARENT];

/** Zones still open for this person; a banned zone never comes back through another path. */
export function allowedZones(other: Other): InferenceZone[] {
  return INFERENCE_ZONES.filter((zone: InferenceZone): boolean =>
    !other.noInferenceZones.includes(zone));
}

/**
 * An account must name its zone before it can be saved, so an unmarked row cannot slip
 * past a per-zone ban.
 */
export function checkInference(other: Other, zone: InferenceZone | '', text: string): OtherVerdict {
  if (text.trim().length === 0) {
    return { accepted: false, reason: '先写下这条记录本身。' };
  }
  if (zone === '') {
    return { accepted: false, reason: '先标注它落在哪个分区；未标注不能保存。' };
  }
  if (other.noInferenceZones.includes(zone)) {
    return { accepted: false, reason: `${inferenceZoneLabel(zone)}分区禁止推断，任何路径不得放宽。` };
  }
  return { accepted: true, reason: '' };
}

/** Disclosure only describes reach. Widening it needs a checked event from the other side. */
export function checkDisclosureChange(current: TrustLevel, next: TrustLevel,
  evidenceLinkId: string): OtherVerdict {
  const from = TIER_ORDER.indexOf(current);
  const to = TIER_ORDER.indexOf(next);
  if (to <= from) {
    return { accepted: true, reason: '' };
  }
  if (evidenceLinkId.trim().length === 0) {
    return { accepted: false, reason: '升级披露需要链接一次他者类证据的检验事件。' };
  }
  return { accepted: true, reason: '' };
}

/** A statement marked as staying on the device cannot also enter a model request. */
export function checkVoiceScope(quoteScope: CitationScope, allowContext: boolean): OtherVerdict {
  if (quoteScope === 'hidden' && allowContext) {
    return { accepted: false, reason: '这条自述不出本机，不能进入模型上下文。' };
  }
  return { accepted: true, reason: '' };
}