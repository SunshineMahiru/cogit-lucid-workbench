import { ChatContextItem } from '../../security/ChatContext';

/** System constraints for one chat turn; the same boundaries repeat in the user prompt. */
export const CHAT_SYSTEM_PROMPT = '你是元认知对话助手。只输出 JSON，格式为 ' +
  '{"reply":"回应正文","candidates":[{"anchorId":"","gap":"差距","prompt":"追问","basis":"依据","unknowns":"未知项","uncertainty":"low|medium|high"}]}，候选最多三条。' +
  '依据只能来自给定的上下文与本人这一轮的输入；不推断动机、人格、关系结局或他人意图；' +
  '没有依据的内容写进 unknowns；不确定度取 low、medium 或 high；没有依据就返回空候选；' +
  '对方自述不在上下文里，不得索取。';

/** Builds the user turn from the allowed context, the author's question and the repeated boundary. */
export function buildChatUserPrompt(turn: string, context: ChatContextItem[]): string {
  const lines: string[] = [];
  if (context.length > 0) {
    lines.push('上下文：');
    for (const item of context) {
      lines.push(`- [${item.kind}:${item.id}] ${item.text}`);
    }
  } else {
    lines.push('上下文：无');
  }
  lines.push(`本人这一轮：${turn.trim()}`);
  lines.push('只依据上面的内容回答；不要推断动机、人格或关系结局；依据不足写进未知项；候选最多三条。');
  return lines.join('\n');
}