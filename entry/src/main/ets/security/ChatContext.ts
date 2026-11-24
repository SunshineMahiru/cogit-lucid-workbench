import { SecurityLevel } from '../model/SecurityLevel';
import { LlmProvider } from '../settings/AppSettings';
import { DroppedItem } from './RequestBuilder';

/** Context material kinds a chat turn can reference. */
export type ChatContextKind = 'note' | 'material' | 'anchor' | 'claim' | 'voice';

/** One author-owned material offered as chat context. */
export interface ChatContextItem {
  id: string;
  kind: ChatContextKind;
  text: string;
  level: SecurityLevel;
}

/** Candidate items plus the relation boundary flags of the source object. */
export interface ChatContextInput {
  items: ChatContextItem[];
  relationForbidsAnalysis: boolean;
  relationInvolved: boolean;
  relationId: string;
  relationBoundary: string;
}

/** Context that may enter the request, with every exclusion explained by id and level only. */
export interface ChatContextResult {
  allowed: ChatContextItem[];
  dropped: DroppedItem[];
  chars: number;
  truncated: boolean;
}

/** Character cap for one chat context; the appendix A1 ruling. */
export const CHAT_CONTEXT_CAP_CHARS = 6000;

/** Number of most recent chat turns kept in the request; the appendix A1 ruling. */
export const CHAT_HISTORY_TURN_LIMIT = 12;

const VOICE_REASON = '对方自述不进入对话上下文';
const SEALED_REASON = '封存内容不进入对话';
const LOCAL_ONLY_REASON = '不是可分析级';
const RELATION_FORBIDS_REASON = '关系已禁止分析';
const RELATION_MISSING_ID_REASON = '关系材料未绑定关系';
const RELATION_MISSING_BOUNDARY_REASON = '关系材料未填写分析边界';
const CAP_REASON = '超出对话上下文上限';

/** The single path deciding which chat context material may leave this device. */
export function buildChatContext(raw: ChatContextInput, provider: LlmProvider,
  capChars: number): ChatContextResult {
  const dropped: DroppedItem[] = [];
  const survivors: ChatContextItem[] = [];
  for (const item of raw.items) {
    if (item.kind === 'voice') {
      dropped.push({ kind: 'voice', id: item.id, reason: VOICE_REASON });
      continue;
    }
    if (item.level === SecurityLevel.SEALED) {
      dropped.push({ kind: item.kind, id: item.id, reason: SEALED_REASON });
      continue;
    }
    survivors.push(item);
  }
  if (raw.relationForbidsAnalysis === true) {
    dropped.push({ kind: 'relation', reason: RELATION_FORBIDS_REASON });
    for (const item of survivors) {
      dropped.push({ kind: item.kind, id: item.id, reason: RELATION_FORBIDS_REASON });
    }
    return { allowed: [], dropped: dropped, chars: 0, truncated: false };
  }
  if (raw.relationInvolved === true) {
    const relationId = (raw.relationId ?? '').trim();
    const boundary = (raw.relationBoundary ?? '').trim();
    if (relationId.length === 0 || boundary.length === 0) {
      const reason = relationId.length === 0 ? RELATION_MISSING_ID_REASON : RELATION_MISSING_BOUNDARY_REASON;
      dropped.push({ kind: 'relation', reason: reason });
      if (provider !== 'template') {
        for (const item of survivors) {
          dropped.push({ kind: item.kind, id: item.id, reason: reason });
        }
        return { allowed: [], dropped: dropped, chars: 0, truncated: false };
      }
    }
  }
  const levelAllowed = (level: SecurityLevel): boolean =>
    provider === 'template' ? level !== SecurityLevel.SEALED : level === SecurityLevel.ANALYZABLE;
  let allowed: ChatContextItem[] = [];
  for (const item of survivors) {
    if (levelAllowed(item.level)) {
      allowed.push(item);
    } else {
      dropped.push({ kind: item.kind, id: item.id, reason: LOCAL_ONLY_REASON });
    }
  }
  let chars = 0;
  for (const item of allowed) {
    chars += item.text.length;
  }
  let truncated = false;
  if (chars > capChars) {
    truncated = true;
    while (allowed.length > 0 && chars > capChars) {
      const removed = allowed[allowed.length - 1];
      allowed = allowed.slice(0, allowed.length - 1);
      chars -= removed.text.length;
      dropped.push({ kind: removed.kind, id: removed.id, reason: CAP_REASON });
    }
  }
  return { allowed: allowed, dropped: dropped, chars: chars, truncated: truncated };
}