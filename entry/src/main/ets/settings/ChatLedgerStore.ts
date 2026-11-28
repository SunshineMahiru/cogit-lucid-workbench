import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { LlmProvider } from './AppSettings';
import { monthKey } from './LlmBudget';
import { ChatLedger, countTurn } from '../review/ChatLedger';

const STORE_NAME = 'cogit_chat_ledger';
const KEY_MONTH = 'chat_month';
const KEY_TURNS = 'chat_turns';
const KEY_USED_MODEL = 'chat_used_model';

/** Persists how many turns the month holds; a new month starts again at zero. */
export class ChatLedgerStore {
  private prefs: preferences.Preferences;

  private constructor(prefs: preferences.Preferences) {
    this.prefs = prefs;
  }

  static async open(context: common.Context): Promise<ChatLedgerStore> {
    const prefs = await preferences.getPreferences(context, { name: STORE_NAME });
    return new ChatLedgerStore(prefs);
  }

  async load(now: number = Date.now()): Promise<ChatLedger> {
    const month = monthKey(now);
    const storedMonth = await this.prefs.get(KEY_MONTH, '');
    if (storedMonth !== month) {
      return { month: month, turns: 0, usedModel: false };
    }
    const storedTurns = await this.prefs.get(KEY_TURNS, 0);
    const storedUsed = await this.prefs.get(KEY_USED_MODEL, false);
    return {
      month: month,
      turns: typeof storedTurns === 'number' ? storedTurns : 0,
      usedModel: storedUsed === true
    };
  }

  /** Counts one finished turn and reports the ledger afterwards. */
  async record(provider: LlmProvider, now: number = Date.now()): Promise<ChatLedger> {
    const previous = await this.load(now);
    const next = countTurn(previous, monthKey(now), provider);
    await this.prefs.put(KEY_MONTH, next.month);
    await this.prefs.put(KEY_TURNS, next.turns);
    await this.prefs.put(KEY_USED_MODEL, next.usedModel);
    await this.prefs.flush();
    return next;
  }
}
