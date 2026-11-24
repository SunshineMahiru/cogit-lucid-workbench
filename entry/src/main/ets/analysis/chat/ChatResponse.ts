import { ContradictionCandidate } from '../contradiction/ContradictionAnalyzer';
import { parseContradictionCandidates } from '../contradiction/LlmContradictionAnalyzer';
import { LlmProvider } from '../../settings/AppSettings';

/** Reply shown when the payload carries candidates but no reply text. */
export function chatReplyFallback(provider: LlmProvider): string {
  if (provider === 'mock') {
    return '本地模拟已返回候选，可以逐条处理。';
  }
  if (provider === 'model') {
    return '模型端点已返回候选，可以逐条处理。';
  }
  return '离线模板已给出候选，先按事实与解释的差距自问一句。';
}

/** Parses the chat payload; candidate validation and the three-item cap stay in the contradiction parser. */
export function parseChatResponse(content: string, fallbackReply: string): ParsedChatReply {
  const cleaned = content.trim().replace(/^```json/i, '').replace(/^```/, '').replace(/```$/, '').trim();
  const payload = JSON.parse(cleaned) as ChatReplyPayload;
  const candidates = parseContradictionCandidates(cleaned);
  const reply = typeof payload.reply === 'string' && payload.reply.trim().length > 0 ?
    payload.reply.trim() : fallbackReply;
  return { reply: reply, candidates: candidates };
}

interface ChatReplyPayload {
  reply?: string;
}

/** One parsed reply plus the candidates the author may act on. */
export interface ParsedChatReply {
  reply: string;
  candidates: ContradictionCandidate[];
}