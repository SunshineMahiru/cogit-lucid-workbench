import { common } from '@kit.AbilityKit';
import { Anchor } from '../model/Anchor';
import { SecurityLevel } from '../model/SecurityLevel';
import { RequestAudit } from '../model/RequestAudit';
import { ContradictionCandidate, ContradictionInput } from '../analysis/contradiction/ContradictionAnalyzer';
import { TemplateContradictionAnalyzer } from '../analysis/contradiction/TemplateContradictionAnalyzer';
import { CHAT_SYSTEM_PROMPT, buildChatUserPrompt } from '../analysis/chat/ChatPrompt';
import { chatReplyFallback, parseChatResponse } from '../analysis/chat/ChatResponse';
import { LlmClient, LlmMessage } from '../analysis/llm/LlmClient';
import { HttpClient, HttpError } from '../network/HttpClient';
import { mockBaseFrom } from '../network/ApiConfig';
import { LocalMockLlmClient } from '../network/LocalMockLlmClient';
import { OpenAiCompatibleClient } from '../network/OpenAiCompatibleClient';
import {
  buildChatContext, ChatContextInput, ChatContextItem, ChatContextResult,
  CHAT_CONTEXT_CAP_CHARS, CHAT_HISTORY_TURN_LIMIT
} from '../security/ChatContext';
import { DroppedItem } from '../security/RequestBuilder';
import { AppSettings, LlmProvider, defaultAppSettings } from '../settings/AppSettings';
import { estimateCostYuan } from '../settings/LlmBudget';
import { LlmSpendStore } from '../settings/LlmSpendStore';
import { SettingsStore } from '../settings/SettingsStore';
import { DbHelper } from '../db/DbHelper';
import { RequestAuditDao } from '../db/dao/RequestAuditDao';

/** One completed exchange kept by the page; only the latest twelve turns go to the endpoint. */
export interface ChatHistoryTurn {
  user: string;
  assistant: string;
}

/** Why a turn fell back, so the page can offer retry or a settings link. */
export type ChatFailure = 'none' | 'unconfirmed' | 'budget' | 'budgetStore' | 'network' | 'auth' | 'parse';

/** The result of one chat turn; reply and candidates are never empty. */
export interface ChatOutcome {
  reply: string;
  candidates: ContradictionCandidate[];
  provider: LlmProvider;
  fellBack: boolean;
  message: string;
  dropped: DroppedItem[];
  truncated: boolean;
  failure: ChatFailure;
}

const BUDGET_MESSAGE = '本月预算已用完，已改用离线模板。';
const BUDGET_STORE_MESSAGE = '预算存储不可用，已改用离线模板。';
const NETWORK_MESSAGE = '网络不可用，已改用离线模板。';
const AUTH_MESSAGE = 'Key 无效或未配置，已改用离线模板。';
const PARSE_MESSAGE = '回应无法解析，已改用离线模板。';
const UNCONFIRMED_MESSAGE = '需要确认发送范围后才能调用模型，已改用离线模板';

/** Chooses template, local mock or the OpenAI-compatible endpoint for one chat turn. */
export class ChatService {
  private settings: AppSettings;
  private spendStore: LlmSpendStore | null;
  private auditDao: RequestAuditDao | null;
  private httpFactory: () => HttpClient;
  private template: TemplateContradictionAnalyzer = new TemplateContradictionAnalyzer();
  private seq: number = 0;

  private constructor(settings: AppSettings, spendStore: LlmSpendStore | null,
    auditDao: RequestAuditDao | null, httpFactory: () => HttpClient) {
    this.settings = settings;
    this.spendStore = spendStore;
    this.auditDao = auditDao;
    this.httpFactory = httpFactory;
  }

  /** Reads the current settings once per page; falls back to defaults if storage is unavailable. */
  static async create(context: common.Context): Promise<ChatService> {
    let auditDao: RequestAuditDao | null = null;
    try {
      auditDao = new RequestAuditDao(await DbHelper.init(context));
    } catch (error) {
      auditDao = null;
    }
    try {
      const store = await SettingsStore.open(context);
      const settings = await store.load();
      let spendStore: LlmSpendStore | null = null;
      try {
        spendStore = await LlmSpendStore.open(context);
      } catch (error) {
        spendStore = null;
      }
      return new ChatService(settings, spendStore, auditDao, () => new HttpClient());
    } catch (error) {
      return new ChatService(defaultAppSettings(), null, auditDao, () => new HttpClient());
    }
  }

  /** Runs one turn: assemble context, route by provider, record the ledger and always answer. */
  async send(turn: string, history: ChatHistoryTurn[], contextInput: ChatContextInput,
    now: number = Date.now(), confirmed: boolean = false): Promise<ChatOutcome> {
    const built = buildChatContext(contextInput, this.settings.llmProvider, CHAT_CONTEXT_CAP_CHARS);
    const offline = await this.template.analyze(this.templateInput(turn, built.allowed), { now: now });
    if (this.settings.llmProvider === 'template') {
      return this.asOutcome(chatReplyFallback('template'), offline, 'template', false, '离线模板', built, 'none');
    }
    if (!confirmed) {
      const chars = this.settings.llmProvider === 'mock' ? 0 : this.inputChars(built, history);
      await this.audit(this.settings.llmProvider, built.allowed, chars, false, true);
      return this.asOutcome(chatReplyFallback('template'), offline, 'template', true,
        UNCONFIRMED_MESSAGE, built, 'unconfirmed');
    }
    return ChatService.runExclusive(async (): Promise<ChatOutcome> => {
      if (this.settings.llmProvider === 'model') {
        const inputChars = this.inputChars(built, history);
        if (this.settings.llmMonthlyBudget <= 0) {
          await this.audit('model', built.allowed, inputChars, true, true);
          return this.asOutcome(chatReplyFallback('template'), offline, 'template', true,
            BUDGET_MESSAGE, built, 'budget');
        }
        if (this.spendStore === null) {
          await this.audit('model', built.allowed, inputChars, true, true);
          return this.asOutcome(chatReplyFallback('template'), offline, 'template', true,
            BUDGET_STORE_MESSAGE, built, 'budgetStore');
        }
        let affordable = false;
        try {
          affordable = await this.spendStore.canAfford(this.settings.llmMonthlyBudget,
            estimateCostYuan(inputChars, 0), now);
        } catch (error) {
          affordable = false;
        }
        if (!affordable) {
          await this.audit('model', built.allowed, inputChars, true, true);
          return this.asOutcome(chatReplyFallback('template'), offline, 'template', true,
            BUDGET_MESSAGE, built, 'budget');
        }
      }
      const provider = this.settings.llmProvider;
      const auditChars = provider === 'mock' ? 0 : this.inputChars(built, history);
      let content = '';
      try {
        content = (await this.clientFor(provider).complete({
          model: this.settings.llmModel,
          messages: this.messages(turn, history, built.allowed),
          temperature: 0.3
        })).content;
      } catch (error) {
        const failure: ChatFailure = error instanceof HttpError &&
          (error.statusCode === 401 || error.statusCode === 403) ? 'auth' : 'network';
        await this.audit(provider, built.allowed, auditChars, true, true);
        return this.asOutcome(chatReplyFallback('template'), offline, 'template', true,
          failure === 'auth' ? AUTH_MESSAGE : NETWORK_MESSAGE, built, failure);
      }
      let reply = '';
      let parsed: ContradictionCandidate[] = [];
      try {
        const result = parseChatResponse(content, chatReplyFallback(provider));
        reply = result.reply;
        parsed = result.candidates;
      } catch (error) {
        parsed = [];
      }
      if (parsed.length === 0) {
        await this.audit(provider, built.allowed, auditChars, true, true);
        return this.asOutcome(chatReplyFallback('template'), offline, 'template', true,
          PARSE_MESSAGE, built, 'parse');
      }
      if (provider === 'model' && this.spendStore !== null) {
        try {
          await this.spendStore.record(estimateCostYuan(this.inputChars(built, history),
            reply.length + this.candidateChars(parsed)), now);
        } catch (error) {
        }
      }
      await this.audit(provider, built.allowed, auditChars, true, false);
      return this.asOutcome(reply, parsed, provider, false,
        provider === 'mock' ? '本地模拟' : '模型端点', built, 'none');
    });
  }

  /** Builds the client for one provider; the mock host is derived from the configured base URL. */
  private clientFor(provider: LlmProvider): LlmClient {
    if (provider === 'mock') {
      return new LocalMockLlmClient(this.httpFactory(), mockBaseFrom(this.settings.llmBaseUrl));
    }
    return new OpenAiCompatibleClient(this.settings.llmBaseUrl, this.settings.llmApiKey, this.httpFactory());
  }

  /** Messages for the endpoint: system, the latest twelve completed turns, then this turn. */
  private messages(turn: string, history: ChatHistoryTurn[], items: ChatContextItem[]): LlmMessage[] {
    const messages: LlmMessage[] = [{ role: 'system', content: CHAT_SYSTEM_PROMPT }];
    const recent = history.slice(Math.max(0, history.length - CHAT_HISTORY_TURN_LIMIT));
    for (const exchange of recent) {
      messages.push({ role: 'user', content: exchange.user });
      messages.push({ role: 'assistant', content: exchange.assistant });
    }
    messages.push({ role: 'user', content: buildChatUserPrompt(turn, items) });
    return messages;
  }

  /** Offline mapping of chat context to the contradiction analyzer; it never touches the network. */
  private templateInput(turn: string, items: ChatContextItem[]): ContradictionInput {
    const facts: string[] = [];
    const anchors: Anchor[] = [];
    for (const item of items) {
      if (item.kind === 'anchor') {
        anchors.push({ id: item.id, text: item.text, source: 'self', order: anchors.length, level: item.level });
      } else {
        facts.push(item.text);
      }
    }
    return {
      facts: facts.join('\n'),
      interpretation: turn.trim(),
      anchors: anchors,
      factsLevel: SecurityLevel.LOCAL_ONLY,
      interpretationLevel: SecurityLevel.LOCAL_ONLY,
      relationForbidsAnalysis: false
    };
  }

  /** Input estimate per the ledger clause: context, history and the system prompt. */
  private inputChars(built: ChatContextResult, history: ChatHistoryTurn[]): number {
    const recent = history.slice(Math.max(0, history.length - CHAT_HISTORY_TURN_LIMIT));
    let chars = built.chars + CHAT_SYSTEM_PROMPT.length;
    for (const exchange of recent) {
      chars += exchange.user.length + exchange.assistant.length;
    }
    return chars;
  }

  private candidateChars(candidates: ContradictionCandidate[]): number {
    let sum = 0;
    for (const item of candidates) {
      sum += item.gap.length + item.prompt.length;
    }
    return sum;
  }

  private asOutcome(reply: string, candidates: ContradictionCandidate[], provider: LlmProvider,
    fellBack: boolean, message: string, built: ChatContextResult, failure: ChatFailure): ChatOutcome {
    return {
      reply: reply,
      candidates: candidates.slice(0, 3),
      provider: provider,
      fellBack: fellBack,
      message: message,
      dropped: built.dropped,
      truncated: built.truncated,
      failure: failure
    };
  }

  /** Writes ids and levels only; text never enters the audit trail. */
  private async audit(provider: LlmProvider, items: ChatContextItem[], chars: number,
    confirmed: boolean, fellBack: boolean): Promise<void> {
    if (this.auditDao === null) {
      return;
    }
    this.seq += 1;
    const entry: RequestAudit = {
      id: `chat-aud-${Date.now()}-${this.seq}`,
      provider: provider,
      host: provider === 'mock' ? mockBaseFrom(this.settings.llmBaseUrl) : this.settings.llmBaseUrl,
      materialIds: items.map((item) => item.id),
      levels: items.map((item) => item.level),
      chars: chars,
      confirmed: confirmed,
      fellBack: fellBack,
      removedCount: 0,
      createdAt: Date.now()
    };
    try {
      await this.auditDao.insert(entry);
    } catch (error) {
    }
  }

  private static gate: Promise<void> = Promise.resolve();

  /** Serializes budget check, request and recording so concurrent turns cannot overspend. */
  private static async runExclusive(work: () => Promise<ChatOutcome>): Promise<ChatOutcome> {
    const previous = ChatService.gate;
    let release: () => void = () => {
    };
    ChatService.gate = new Promise<void>((resolve: () => void) => {
      release = resolve;
    });
    await previous;
    try {
      return await work();
    } finally {
      release();
    }
  }
}