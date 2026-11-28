import { LlmProvider } from '../settings/AppSettings';

/** How often the author talked to the app this month, and whether the model did any work. */
export interface ChatLedger {
  month: string;
  turns: number;
  usedModel: boolean;
}

/** Rolls the ledger over to the current month, then counts one more finished turn. */
export function countTurn(previous: ChatLedger, month: string, provider: LlmProvider): ChatLedger {
  const sameMonth = previous.month === month;
  const turns = sameMonth ? previous.turns : 0;
  const usedModel = sameMonth ? previous.usedModel : false;
  return { month: month, turns: turns + 1, usedModel: usedModel || provider === 'model' };
}

/** One line for the context bar and the ledger sheet. */
export function ledgerLine(turns: number, usedModel: boolean): string {
  return `本月 ${turns} 次 · ${usedModel ? '使用模型' : '未使用模型'}`;
}
