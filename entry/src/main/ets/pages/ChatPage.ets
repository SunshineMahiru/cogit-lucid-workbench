import { common } from '@kit.AbilityKit';
import { AppTheme, sheetHex } from '../theme/AppTheme';
import { roleLineHeight } from '../theme/SurfaceSpec';
import { SurfaceFace } from '../theme/Surface';
import { HdsActionBar, ActionBarButton, ActionBarStyle } from '@kit.UIDesignKit';
import { ColorMetrics, LengthMetrics } from '@kit.ArkUI';
import { actionBarStyle } from '../theme/HdsStyle';
import { AppDestination } from '../components/AppDestination';
import { ConfirmSheetItem, RequestConfirmSheet } from '../components/RequestConfirmSheet';
import { Skeleton } from '../components/Skeleton';
import { ROUTES } from '../navigation/Routes';
import { AppSettings, SettingsStore, defaultAppSettings } from '../settings';
import { term } from '../settings/Terms';
import { LlmProvider } from '../settings/AppSettings';
import {
  buildChatContext, ChatContextInput, ChatContextItem, ChatContextKind, CHAT_CONTEXT_CAP_CHARS
} from '../security/ChatContext';
import { ChatHistoryTurn, ChatService } from '../review/ChatService';
import { formatMonthDayTime } from '../analysis/time/DateTime';
import { ContradictionCandidate } from '../analysis/contradiction/ContradictionAnalyzer';
import { VisibleCandidate, visibleCandidates, appendNote } from '../review/ChatCandidates';
import { QuickNoteService } from '../note/QuickNoteService';
import { createFreeformNoteDraft } from '../note/NoteDraftFactory';
import { securityLevelText } from '../note/NoteDetail';
import { notifyHomeRefresh } from '../app/HomeRefreshBus';
import { ChatEntryParams } from '../navigation/RouteParams';
import { LlmSpendStore } from '../settings/LlmSpendStore';
import { RunService } from '../run/RunService';
import { MaterialPicker } from '../components/MaterialPicker';
import { ExperienceMaterial } from '../model/ExperienceMaterial';
import { ReviewService } from '../review/ReviewService';
import { mergePickedMaterials } from '../review/ChatMaterials';

/** One visible message in the conversation; the author's turn and the answer alternate. */
interface ChatBubble {
  role: 'user' | 'assistant';
  text: string;
  /** Which provider answered; empty on the author's own turn. */
  label: string;
  /** When the turn was sent, in memory only; never written to storage. */
  at: number;
}

const NOT_READY = '运行环境未就绪';
const EMPTY_REPLY = '这一轮没有得到回应，文字还在。';

function providerLabelOf(provider: LlmProvider): string {
  if (provider === 'mock') {
    return '本地模拟';
  }
  if (provider === 'model') {
    return '模型端点';
  }
  return '离线模板';
}

function contextKindLabel(kind: ChatContextKind): string {
  if (kind === 'note') {
    return '记录';
  }
  if (kind === 'material') {
    return '材料';
  }
  if (kind === 'anchor') {
    return '锚点';
  }
  if (kind === 'claim') {
    return '判断';
  }
  return '对方自述';
}

function uncertaintyLabel(value: string): string {
  if (value === 'low') {
    return '低';
  }
  if (value === 'medium') {
    return '中';
  }
  if (value === 'high') {
    return '高';
  }
  return '';
}

/**
 * One conversation page. It is a pushed destination, not a fourth root position: the run key,
 * the three tabs and every existing page stay where they are.
 */
@ComponentV2
export struct ChatPage {
  @Local turns: ChatBubble[] = [];
  @Local inputText: string = '';
  @Local sending: boolean = false;
  @Local providerLabel: string = '离线模板';
  @Local notice: string = '';
  @Local confirmVisible: boolean = false;
  @Local confirmItems: ConfirmSheetItem[] = [];
  @Local confirmDropped: number = 0;
  @Local confirmProviderLabel: string = '';
  @Local confirmHost: string = '';
  @Local latestCandidates: ContradictionCandidate[] = [];
  @Local ignoredCandidateKeys: string[] = [];
  @Local candidatesClosed: boolean = false;
  @Local editingCandidateKey: string = '';
  @Local candidateEditText: string = '';
  @Local notes: string = '';
  @Local savingNote: boolean = false;
  @Local noteNotice: string = '';
  @Local contextLabel: string = '自由对话';
  @Local contextItems: ChatContextItem[] = [];
  @Local materials: ExperienceMaterial[] = [];
  @Local pickedMaterialIds: string[] = [];
  @Local pickSheetVisible: boolean = false;
  @Local spentYuan: number = 0;
  @Local monthlyBudget: number = 30;
  @Local truncated: boolean = false;
  @Local retryAvailable: boolean = false;
  @Local settingsLinkAvailable: boolean = false;
  private history: ChatHistoryTurn[] = [];
  private entryItems: ChatContextItem[] = [];
  private pendingTurn: string = '';
  private pendingItems: ChatContextItem[] = [];
  private lastTurnText: string = '';
  private confirmedThisSession: boolean = false;
  private confirmedContextKey: string = '';
  private scroller: Scroller = new Scroller();
  private navStack: NavPathStack | null = null;

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    this.readSettings(context).then((settings: AppSettings) => {
      this.providerLabel = providerLabelOf(settings.llmProvider);
      this.monthlyBudget = settings.llmMonthlyBudget;
    }).catch(() => {
    });
    this.refreshLedger(context);
  }

  private async refreshLedger(context: common.Context): Promise<void> {
    try {
      const store = await LlmSpendStore.open(context);
      const spend = await store.load();
      this.spentYuan = spend.spentYuan;
    } catch (error) {
    }
  }

  private ledgerText(): string {
    const base = `本月已记账 ¥${this.spentYuan.toFixed(2)} / 预算 ¥${this.monthlyBudget}`;
    return this.truncated ? `${base} · 上下文已截断` : base;
  }

  /** Loads the object an entry carries; empty ids and missing rows leave the free conversation. */
  private async loadEntry(kind: string, id: string): Promise<void> {
    const value = id.trim();
    if (value.length === 0) {
      return;
    }
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      if (kind === 'note') {
        const service = await QuickNoteService.open(context);
        const detail = await service.findNote(value);
        if (detail === null || await service.isDeleted(value)) {
          return;
        }
        const body = detail.content.trim();
        this.entryItems = [{
          id: detail.id,
          kind: 'note',
          text: body.length > 0 ? body : detail.title,
          level: detail.level
        }];
        this.applyEntryContext();
        this.contextLabel = `记录：${detail.title.trim().length > 0 ? detail.title.trim() : '未命名'} · ${securityLevelText(detail.level)}`;
        return;
      }
      if (kind === 'run') {
        const service = await RunService.open(context);
        const run = await service.find(value);
        if (run === null) {
          return;
        }
        const parts: string[] = [];
        if (run.principle.trim().length > 0) {
          parts.push(`原则：${run.principle.trim()}`);
        }
        for (const answer of run.metaAnswers) {
          if (answer.trim().length > 0) {
            parts.push(`自检：${answer.trim()}`);
          }
        }
        if (parts.length === 0) {
          return;
        }
        this.entryItems = [{
          id: run.id,
          kind: 'material',
          text: parts.join('\n'),
          level: run.level
        }];
        this.applyEntryContext();
        this.contextLabel = `运行：${run.period} · ${run.endKind} · ${securityLevelText(run.level)}`;
      }
    } catch (error) {
    }
  }

  /** Materials currently picked in the sheet, in the order they were picked. */
  private pickedMaterials(): ExperienceMaterial[] {
    const picked: ExperienceMaterial[] = [];
    for (const id of this.pickedMaterialIds) {
      const material = this.materials.find((item: ExperienceMaterial): boolean => item.id === id);
      if (material !== undefined) {
        picked.push(material);
      }
    }
    return picked;
  }

  /** Keeps the entry object while appending whatever the author picked. */
  private applyEntryContext(): void {
    this.contextItems = mergePickedMaterials(this.entryItems, this.pickedMaterials());
  }

  /** Loads the recent materials once, then opens the sheet even when the load failed. */
  private async openMaterialPicker(): Promise<void> {
    if (this.materials.length === 0) {
      const context = this.getUIContext().getHostContext();
      if (context !== undefined) {
        try {
          const service = await ReviewService.open(context);
          this.materials = await service.recentMaterials(50);
        } catch (error) {
        }
      }
    }
    this.pickSheetVisible = true;
  }

  /** One pick changes the context, so the next non-template turn asks for confirmation again. */
  private togglePickedMaterial(id: string): void {
    if (this.pickedMaterialIds.includes(id)) {
      this.pickedMaterialIds = this.pickedMaterialIds.filter((item: string): boolean => item !== id);
    } else {
      this.pickedMaterialIds = this.pickedMaterialIds.concat([id]);
    }
    this.applyEntryContext();
    this.confirmedThisSession = false;
    this.confirmedContextKey = '';
  }

  /** The bar names the entry object and how many picked materials ride along. */
  private contextBarLabel(): string {
    const picked = this.pickedMaterialIds.length;
    return picked > 0 ? `${this.contextLabel} · 已挑 ${picked} 条材料` : this.contextLabel;
  }

  private async readSettings(context: common.Context): Promise<AppSettings> {
    try {
      const store = await SettingsStore.open(context);
      return await store.load();
    } catch (error) {
      return defaultAppSettings();
    }
  }

  /** The request context: the entry object plus whatever materials the picker added. */
  private contextInput(): ChatContextInput {
    return this.contextInputWith(this.contextItems);
  }

  private contextInputWith(items: ChatContextItem[]): ChatContextInput {
    return {
      items: items,
      relationForbidsAnalysis: false,
      relationInvolved: false,
      relationId: '',
      relationBoundary: ''
    };
  }

  private contextKey(): string {
    const items = this.contextInput().items;
    const parts: string[] = [];
    for (const item of items) {
      parts.push(`${item.kind}:${item.id}:${item.level}`);
    }
    return parts.join('|');
  }

  /** One confirmation per session; a changed context forces the sheet again. */
  private isSessionConfirmed(): boolean {
    return this.confirmedThisSession && this.confirmedContextKey === this.contextKey();
  }

  private sheetItems(allowed: ChatContextItem[]): ConfirmSheetItem[] {
    const items: ConfirmSheetItem[] = [];
    for (const item of allowed) {
      items.push({
        id: `${item.kind}:${item.id}`,
        label: `${contextKindLabel(item.kind)} ${item.id}`,
        level: item.level,
        chars: item.text.length
      });
    }
    return items;
  }

  private async submit(): Promise<void> {
    const text = this.inputText.trim();
    if (text.length === 0 || this.sending) {
      return;
    }
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.notice = NOT_READY;
      return;
    }
    this.sending = true;
    this.notice = '';
    try {
      const settings = await this.readSettings(context);
      this.providerLabel = providerLabelOf(settings.llmProvider);
      this.monthlyBudget = settings.llmMonthlyBudget;
      if (settings.llmProvider !== 'template' && !this.isSessionConfirmed()) {
        const built = buildChatContext(this.contextInput(), settings.llmProvider, CHAT_CONTEXT_CAP_CHARS);
        this.pendingTurn = text;
        this.pendingItems = built.allowed;
        this.confirmItems = this.sheetItems(built.allowed);
        this.confirmDropped = built.dropped.length;
        this.confirmProviderLabel = providerLabelOf(settings.llmProvider);
        this.confirmHost = settings.llmBaseUrl;
        this.confirmVisible = true;
        this.sending = false;
        return;
      }
      await this.runTurn(context, text, settings.llmProvider !== 'template', this.contextItems, true);
    } catch (error) {
      this.sending = false;
      this.notice = EMPTY_REPLY;
    }
  }

  private async runTurn(context: common.Context, text: string, confirmed: boolean,
    items: ChatContextItem[], appendUser: boolean): Promise<void> {
    this.sending = true;
    this.lastTurnText = text;
    this.retryAvailable = false;
    this.settingsLinkAvailable = false;
    this.truncated = false;
    if (appendUser) {
      this.inputText = '';
      this.turns = this.turns.concat([{ role: 'user', text: text, label: '', at: Date.now() }]);
      this.scrollToBottom();
    }
    try {
      const service = await ChatService.create(context);
      const outcome = await service.send(text, this.history, this.contextInputWith(items), Date.now(), confirmed);
      this.providerLabel = providerLabelOf(outcome.provider);
      this.truncated = outcome.truncated;
      this.turns = this.turns.concat([{
        role: 'assistant',
        text: outcome.reply,
        label: providerLabelOf(outcome.provider),
        at: Date.now()
      }]);
      this.history = this.history.concat([{ user: text, assistant: outcome.reply }]);
      if (outcome.fellBack) {
        this.notice = outcome.message;
        this.retryAvailable = outcome.failure === 'network' || outcome.failure === 'parse';
        this.settingsLinkAvailable = outcome.failure === 'auth';
      } else {
        this.notice = '';
      }
      this.refreshLedger(context);
      this.latestCandidates = outcome.candidates;
      this.ignoredCandidateKeys = [];
      this.candidatesClosed = false;
      this.editingCandidateKey = '';
      this.candidateEditText = '';
      this.noteNotice = '';
      this.scrollToBottom();
    } catch (error) {
      this.turns = this.turns.concat([{ role: 'assistant', text: EMPTY_REPLY, label: '', at: Date.now() }]);
      this.notice = EMPTY_REPLY;
    } finally {
      this.sending = false;
    }
  }

  private scrollToBottom(): void {
    try {
      this.scroller.scrollEdge(Edge.Bottom);
    } catch (error) {
    }
  }

  private async confirmSend(): Promise<void> {
    const text = this.pendingTurn.trim();
    this.confirmVisible = false;
    this.pendingTurn = '';
    if (text.length === 0) {
      this.sending = false;
      return;
    }
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.sending = false;
      this.notice = NOT_READY;
      return;
    }
    const items = this.pendingItems;
    this.pendingItems = [];
    this.confirmedThisSession = true;
    this.contextItems = items;
    this.confirmedContextKey = this.contextKey();
    await this.runTurn(context, text, true, items, true);
  }

  private cancelSend(): void {
    this.confirmVisible = false;
    this.pendingTurn = '';
    this.pendingItems = [];
    this.sending = false;
  }

  /** Retry sends the same question again through the whole path, including the budget check. */
  private async retryLast(): Promise<void> {
    if (this.sending || this.lastTurnText.trim().length === 0) {
      return;
    }
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.notice = NOT_READY;
      return;
    }
    this.turns = this.turns.slice(0, Math.max(0, this.turns.length - 1));
    if (this.history.length > 0) {
      this.history = this.history.slice(0, this.history.length - 1);
    }
    this.notice = '';
    await this.runTurn(context, this.lastTurnText, true, this.contextItems, false);
  }

  private openSettings(): void {
    if (this.navStack !== null) {
      this.navStack.pushPathByName(ROUTES.SETTINGS, null);
    }
  }

  private candidateAt(index: number): ContradictionCandidate | null {
    if (index < 0 || index >= this.latestCandidates.length) {
      return null;
    }
    return this.latestCandidates[index];
  }

  private acceptCandidate(index: number): void {
    const candidate = this.candidateAt(index);
    if (candidate !== null) {
      this.notes = appendNote(this.notes, candidate.prompt);
      this.noteNotice = '';
      this.scrollToBottom();
    }
  }

  private startRewrite(index: number): void {
    const candidate = this.candidateAt(index);
    if (candidate === null) {
      return;
    }
    this.editingCandidateKey = `${index}`;
    this.candidateEditText = candidate.prompt;
  }

  private fillRewrite(index: number): void {
    this.notes = appendNote(this.notes, this.candidateEditText);
    this.editingCandidateKey = '';
    this.candidateEditText = '';
    this.noteNotice = '';
    this.scrollToBottom();
  }

  private ignoreCandidate(index: number): void {
    const key = `${index}`;
    if (!this.ignoredCandidateKeys.includes(key)) {
      this.ignoredCandidateKeys = this.ignoredCandidateKeys.concat([key]);
    }
    if (this.editingCandidateKey === key) {
      this.editingCandidateKey = '';
      this.candidateEditText = '';
    }
  }

  private restoreCandidates(): void {
    this.ignoredCandidateKeys = [];
    this.candidatesClosed = false;
  }

  /** The chat page has no free-think toggle, so accepted questions count as ordinary notes. */
  private async saveNotes(): Promise<void> {
    const text = this.notes.trim();
    if (this.savingNote || text.length === 0) {
      return;
    }
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.noteNotice = NOT_READY;
      return;
    }
    this.savingNote = true;
    try {
      const settings = await this.readSettings(context);
      const service = await QuickNoteService.open(context);
      const draft = createFreeformNoteDraft();
      draft.content = text;
      draft.level = settings.defaultLevel;
      draft.materials = [{
        kind: 'existing_action',
        text: text,
        source: 'direct',
        form: '',
        unproductive: false
      }];
      await service.save(draft);
      this.notes = '';
      this.noteNotice = '已存为一条速记。';
      notifyHomeRefresh();
    } catch (error) {
      this.noteNotice = '没有存上，整理区还在。';
    } finally {
      this.savingNote = false;
    }
  }

  @Builder
  contextBar() {
    Column({ space: 2 }) {
      Row({ space: AppTheme.spacing.s8 }) {
        Text(`${this.contextBarLabel()} · ${this.providerLabel}`)
          .id('chat_context_bar')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textSecondary)
          .layoutWeight(1)
        Text(this.pickedMaterialIds.length > 0 ? '已挑材料' : '挑材料')
          .id('chat.pick.material')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.inkQuiet)
          .height(AppTheme.spacing.touchMin)
          .onClick(() => {
            this.openMaterialPicker();
          })
      }
      .width('100%')
      Text(this.ledgerText())
        .id('chat_ledger')
        .fontSize(AppTheme.font.reading)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppTheme.color.inkQuiet)
        .lineHeight(roleLineHeight('reading'))
        .width('100%')
    }
    .width('100%')
    .padding({ top: AppTheme.spacing.s8, bottom: AppTheme.spacing.s8 })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  emptyState() {
    Column({ space: AppTheme.spacing.s8 }) {
      Text('可以就一条记录问一句，也可以直接问。')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.textSecondary)
        .width('100%')
      Text('带进来的记录会先按密级与关系边界筛选；对方自述不会进入。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .lineHeight(roleLineHeight('note'))
        .width('100%')
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Start)
  }

  /** The fallback explanation belongs to the latest answer only. */
  private turnNote(turn: ChatBubble, index: number): string {
    if (index !== this.turns.length - 1) {
      return '';
    }
    if (this.notice.length === 0 || this.notice === turn.text) {
      return '';
    }
    return this.notice;
  }

  /** Retry and settings actions sit under the latest answer's fallback note. */
  private actionsOnTurn(index: number): boolean {
    return index === this.turns.length - 1 && (this.retryAvailable || this.settingsLinkAvailable);
  }

  /** True when no answer can carry the notice, so the input bar shows it instead. */
  private noticeInInputBar(): boolean {
    if (this.notice.length === 0) {
      return false;
    }
    return this.turns.length === 0 || this.turns[this.turns.length - 1].role !== 'assistant';
  }

  @Builder
  messageList() {
    List({ space: AppTheme.spacing.s12, scroller: this.scroller }) {
      ForEach(this.turns, (turn: ChatBubble, index: number) => {
        ListItem() {
          if (turn.role === 'user') {
            Column({ space: AppTheme.spacing.s2 }) {
              Text(turn.text)
                .fontSize(AppTheme.font.body)
                .fontColor(AppTheme.color.ink)
                .lineHeight(roleLineHeight('body'))
                .width('100%')
              Text(formatMonthDayTime(turn.at))
                .fontSize(AppTheme.font.note)
                .fontColor(AppTheme.color.inkQuiet)
                .lineHeight(roleLineHeight('note'))
                .width('100%')
            }
            .id(`chat_turn_${index}`)
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          } else {
            SurfaceFace({ form: 'open', contentPadding: AppTheme.spacing.s16, nodeId: `chat_turn_${index}` }) {
              Column({ space: AppTheme.spacing.s8 }) {
                Text(turn.text)
                  .fontSize(AppTheme.font.body)
                  .fontColor(AppTheme.color.ink)
                  .lineHeight(roleLineHeight('body'))
                  .width('100%')
                if (turn.label.length > 0 || this.turnNote(turn, index).length > 0 || this.actionsOnTurn(index)) {
                  Column({ space: AppTheme.spacing.s2 }) {
                    if (turn.label.length > 0) {
                      Text(turn.label)
                        .fontSize(AppTheme.font.note)
                        .fontColor(AppTheme.color.inkQuiet)
                        .lineHeight(roleLineHeight('note'))
                        .width('100%')
                    }
                    if (this.turnNote(turn, index).length > 0) {
                      Text(this.turnNote(turn, index))
                        .id('chat_notice')
                        .fontSize(AppTheme.font.note)
                        .fontColor(AppTheme.color.inkQuiet)
                        .lineHeight(roleLineHeight('note'))
                        .width('100%')
                    }
                    if (this.actionsOnTurn(index)) {
                      Row({ space: AppTheme.spacing.s8 }) {
                        if (this.retryAvailable) {
                          Text('重试')
                            .id('chat_retry')
                            .fontSize(AppTheme.font.body)
                            .fontColor(AppTheme.color.inkQuiet)
                            .height(AppTheme.spacing.touchMin)
                            .onClick(() => {
                              this.retryLast();
                            })
                        }
                        if (this.settingsLinkAvailable) {
                          Text('去设置')
                            .id('chat_settings_link')
                            .fontSize(AppTheme.font.body)
                            .fontColor(AppTheme.color.inkQuiet)
                            .height(AppTheme.spacing.touchMin)
                            .onClick(() => {
                              this.openSettings();
                            })
                        }
                      }
                      .width('100%')
                    }
                  }
                  .width('100%')
                  .alignItems(HorizontalAlign.Start)
                }
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
          }
        }
        .width('100%')
      }, (turn: ChatBubble, index: number) => `${index}_${turn.role}`)
      if (this.sending) {
        ListItem() {
          SurfaceFace({ form: 'open', contentPadding: AppTheme.spacing.s16, nodeId: 'chat_reply_skeleton' }) {
            Skeleton({ surface: 'block' })
          }
        }
        .width('100%')
      }
      if (this.latestCandidates.length > 0) {
        ListItem() {
          this.candidatesBlock()
        }
      }
      if (this.notes.length > 0) {
        ListItem() {
          this.notesArea()
        }
      }
    }
    .width('100%')
    .layoutWeight(1)
    .scrollBar(BarState.Auto)
  }

  private candidateHasDetails(candidate: ContradictionCandidate): boolean {
    return (candidate.basis ?? '').trim().length > 0 ||
      (candidate.unknowns ?? '').trim().length > 0 ||
      uncertaintyLabel(candidate.uncertainty ?? '').length > 0;
  }

  @Builder
  candidatesBlock() {
    if (this.latestCandidates.length > 0) {
      SurfaceFace({ form: 'held', contentPadding: AppTheme.spacing.s16, nodeId: 'chat_candidates' }) {
        Column({ space: AppTheme.spacing.s8 }) {
          Row({ space: AppTheme.spacing.s8 }) {
            Text('追问候选')
              .fontSize(AppTheme.font.caption)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppTheme.color.inkQuiet)
              .lineHeight(roleLineHeight('label'))
              .layoutWeight(1)
            if (this.ignoredCandidateKeys.length > 0 || this.candidatesClosed) {
              Text('全部恢复')
                .id('chat_ignored_restore')
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.inkQuiet)
                .height(AppTheme.spacing.touchMin)
                .onClick(() => {
                  this.restoreCandidates();
                })
            }
            if (!this.candidatesClosed) {
              Text('收起')
                .id('chat_candidates_close')
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.inkQuiet)
                .height(AppTheme.spacing.touchMin)
                .onClick(() => {
                  this.candidatesClosed = true;
                })
            }
          }
          .width('100%')

          if (visibleCandidates(this.latestCandidates, this.ignoredCandidateKeys, this.candidatesClosed).length > 0) {
            Column({ space: AppTheme.spacing.s8 }) {
              ForEach(visibleCandidates(this.latestCandidates, this.ignoredCandidateKeys, this.candidatesClosed),
                (item: VisibleCandidate) => {
                  Column({ space: AppTheme.spacing.s2 }) {
                    Row({ space: AppTheme.spacing.s8 }) {
                      Text('候选')
                        .fontSize(AppTheme.font.caption)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(AppTheme.color.inkQuiet)
                        .lineHeight(roleLineHeight('label'))
                      if ((item.candidate.gap ?? '').length > 0) {
                        Text(item.candidate.gap)
                          .fontSize(AppTheme.font.caption)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(AppTheme.color.inkQuiet)
                          .lineHeight(roleLineHeight('label'))
                          .layoutWeight(1)
                      }
                    }
                    .width('100%')
                    Text(item.candidate.prompt)
                      .fontSize(AppTheme.font.body)
                      .fontColor(AppTheme.color.inkQuiet)
                      .lineHeight(roleLineHeight('body'))
                      .width('100%')
                    if (this.candidateHasDetails(item.candidate)) {
                      Column({ space: AppTheme.spacing.s2 }) {
                        if ((item.candidate.basis ?? '').length > 0) {
                          Text(`依据：${item.candidate.basis}`)
                            .fontSize(AppTheme.font.note)
                            .fontColor(AppTheme.color.inkQuiet)
                            .lineHeight(roleLineHeight('note'))
                            .width('100%')
                        }
                        if ((item.candidate.unknowns ?? '').length > 0) {
                          Text(`未知：${item.candidate.unknowns}`)
                            .fontSize(AppTheme.font.note)
                            .fontColor(AppTheme.color.inkQuiet)
                            .lineHeight(roleLineHeight('note'))
                            .width('100%')
                        }
                        if (uncertaintyLabel(item.candidate.uncertainty ?? '').length > 0) {
                          Text(`不确定度：${uncertaintyLabel(item.candidate.uncertainty ?? '')}`)
                            .fontSize(AppTheme.font.note)
                            .fontColor(AppTheme.color.inkQuiet)
                            .lineHeight(roleLineHeight('note'))
                            .width('100%')
                        }
                      }
                      .width('100%')
                      .alignItems(HorizontalAlign.Start)
                      .margin({ top: AppTheme.spacing.s8 })
                    }
                    Row({ space: AppTheme.spacing.s8 }) {
                      Text('接受')
                        .id(`chat_candidate_${item.index}_accept`)
                        .fontSize(AppTheme.font.caption)
                        .fontColor(AppTheme.color.inkQuiet)
                        .height(AppTheme.spacing.touchMin)
                        .onClick(() => {
                          this.acceptCandidate(item.index);
                        })
                      Text('改写')
                        .id(`chat_candidate_${item.index}_rewrite`)
                        .fontSize(AppTheme.font.caption)
                        .fontColor(AppTheme.color.inkQuiet)
                        .height(AppTheme.spacing.touchMin)
                        .onClick(() => {
                          this.startRewrite(item.index);
                        })
                      Text('忽略')
                        .id(`chat_candidate_${item.index}_ignore`)
                        .fontSize(AppTheme.font.caption)
                        .fontColor(AppTheme.color.inkQuiet)
                        .height(AppTheme.spacing.touchMin)
                        .onClick(() => {
                          this.ignoreCandidate(item.index);
                        })
                    }
                    .width('100%')
                    if (this.editingCandidateKey === `${item.index}`) {
                      TextArea({ text: this.candidateEditText, placeholder: '改成自己的问法' })
                        .id('chat_candidate_edit')
                        .fontSize(AppTheme.font.caption)
                        .height(84)
                        .padding(AppTheme.spacing.s8)
                        .backgroundColor(AppTheme.color.surfaceAlt)
                        .borderRadius(AppTheme.radius.sm)
                        .onChange((value: string) => {
                          this.candidateEditText = value;
                        })
                      Text('填入改写')
                        .id(`chat_candidate_${item.index}_fill`)
                        .fontSize(AppTheme.font.caption)
                        .fontColor(AppTheme.color.inkQuiet)
                        .height(AppTheme.spacing.touchMin)
                        .onClick(() => {
                          this.fillRewrite(item.index);
                        })
                    }
                  }
                  .width('100%')
                  .alignItems(HorizontalAlign.Start)
                }, (item: VisibleCandidate) => `${item.index}_${item.candidate.prompt}`)
            }
            .width('100%')
          } else {
            Text('这一轮的候选都收起了。')
              .fontSize(AppTheme.font.note)
              .fontColor(AppTheme.color.inkQuiet)
              .lineHeight(roleLineHeight('note'))
              .width('100%')
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
  }

  @Builder
  notesArea() {
    if (this.notes.length > 0) {
      SurfaceFace({ form: 'open', contentPadding: AppTheme.spacing.s16, nodeId: 'chat_notes_face' }) {
        Column() {
          Text('整理区')
            .fontSize(AppTheme.font.reading)
            .fontWeight(FontWeight.Medium)
            .fontColor(AppTheme.color.ink)
            .lineHeight(roleLineHeight('reading'))
            .width('100%')
          TextArea({ text: this.notes, placeholder: '收下的追问' })
            .id('chat_notes')
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.ink)
            .lineHeight(roleLineHeight('body'))
            .height(88)
            .padding(AppTheme.spacing.s10)
            .margin({ top: AppTheme.spacing.s2 })
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
            .onChange((value: string) => {
              this.notes = value;
              this.noteNotice = '';
            })
          Row({ space: AppTheme.spacing.s8 }) {
            if (this.noteNotice.length > 0) {
              Text(this.noteNotice)
                .fontSize(AppTheme.font.note)
                .fontColor(AppTheme.color.inkQuiet)
                .lineHeight(roleLineHeight('note'))
                .layoutWeight(1)
            } else {
              Blank()
            }
            Text('存为速记')
              .id('chat_save_note')
              .fontSize(AppTheme.font.body)
              .fontWeight(FontWeight.Medium)
              .fontColor(sheetHex())
              .height(AppTheme.spacing.touch)
              .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16 })
              .backgroundColor(AppTheme.color.ink)
              .borderRadius(AppTheme.radius.control)
              .textAlign(TextAlign.Center)
              .onClick(() => {
                this.saveNotes();
              })
          }
          .width('100%')
          .margin({ top: AppTheme.spacing.s16 })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
  }

  @Builder
  chatSendKey() {
    Stack() {
      Row()
        .width(AppTheme.spacing.touch)
        .height(AppTheme.spacing.touch)
        .backgroundColor(this.sending ? AppTheme.color.inkFaint : AppTheme.color.ink)
        .borderRadius(AppTheme.radius.control)
      SymbolGlyph($r('sys.symbol.chevron_forward'))
        .fontSize(20)
        .fontColor([sheetHex()])
    }
    .width(AppTheme.spacing.touch)
    .height(AppTheme.spacing.touch)
    .id('chat_send')
    .accessibilityText('发送')
    .onClick(() => {
      if (!this.sending) {
        this.submit();
      }
    })
  }

  @Builder
  inputBar() {
    Column({ space: AppTheme.spacing.s6 }) {
      if (this.sending) {
        Text('正在回应…')
          .id('chat_loading')
          .fontSize(AppTheme.font.note)
          .fontColor(AppTheme.color.inkQuiet)
          .lineHeight(roleLineHeight('note'))
          .width('100%')
      }
      if (this.noticeInInputBar()) {
        Column({ space: AppTheme.spacing.s4 }) {
          Text(this.notice)
            .id('chat_notice')
            .fontSize(AppTheme.font.note)
            .fontColor(AppTheme.color.inkQuiet)
            .lineHeight(roleLineHeight('note'))
            .width('100%')
          Row({ space: AppTheme.spacing.s8 }) {
            if (this.retryAvailable) {
              Text('重试')
                .id('chat_retry')
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.inkQuiet)
                .height(AppTheme.spacing.touchMin)
                .onClick(() => {
                  this.retryLast();
                })
            }
            if (this.settingsLinkAvailable) {
              Text('去设置')
                .id('chat_settings_link')
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.inkQuiet)
                .height(AppTheme.spacing.touchMin)
                .onClick(() => {
                  this.openSettings();
                })
            }
          }
          .width('100%')
        }
        .width('100%')
      }
      Row({ space: AppTheme.spacing.s8 }) {
        TextInput({ text: this.inputText, placeholder: '问一句，或者贴一段想不通的事' })
          .id('chat_input')
          .fontSize(AppTheme.font.body)
          .layoutWeight(1)
          .height(AppTheme.spacing.touch)
          .padding({ left: AppTheme.spacing.s10, right: AppTheme.spacing.s10 })
          .backgroundColor(AppTheme.color.surface)
          .borderRadius(AppTheme.radius.control)
          .enabled(!this.sending)
          .onChange((value: string) => {
            this.inputText = value;
            this.notice = '';
          })
        HdsActionBar({
          primaryButtonBuilder: () => {
            this.chatSendKey()
          },
          primaryButtonBuilderWidth: LengthMetrics.vp(AppTheme.spacing.touch),
          endButtons: [new ActionBarButton({
            baseIcon: $r('sys.symbol.plus'),
            id: 'chat_pick_material_bar',
            accessibilityText: '附加上下文',
            backgroundColor: ColorMetrics.resourceColor(AppTheme.color.surfaceAlt),
            iconFillColor: ColorMetrics.resourceColor(AppTheme.color.text),
            onClick: () => {
              this.openMaterialPicker();
            }
          })],
          actionBarStyle: new ActionBarStyle({
            backgroundColor: ColorMetrics.resourceColor(AppTheme.color.surface),
            backgroundBlurStyle: BlurStyle.NONE,
            isHorizontal: actionBarStyle().isHorizontal
          }),
          isExpand: true
        })
      }
      .width('100%')
    }
    .width('100%')
    .padding({ top: AppTheme.spacing.s8, bottom: AppTheme.spacing.s16 })
  }

  @Builder
  body() {
    Column() {
      Column() {
        this.contextBar()
        if (this.turns.length === 0) {
          this.emptyState()
        } else {
          this.messageList()
        }
        this.inputBar()
      }
      .width('100%')
      .height('100%')
      .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16 })
      .backgroundColor(AppTheme.color.page)
      .bindSheet($$this.confirmVisible, this.confirmSheet(), {
        height: 380,
        dragBar: false,
        backgroundColor: AppTheme.color.surface
      })
    }
    .width('100%')
    .height('100%')
    .bindSheet($$this.pickSheetVisible, this.pickSheet(), {
      height: 520,
      dragBar: true,
      backgroundColor: AppTheme.color.surfaceWarm
    })
  }

  @Builder
  pickSheet() {
    Column({ space: AppTheme.spacing.s8 }) {
      Text('挑要带上的材料')
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
      Text('勾选的材料会先按密级与关系边界筛选；对方自述不会进入。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
      Scroll() {
        MaterialPicker({
          materials: this.materials,
          selectedIds: this.pickedMaterialIds,
          onToggle: (id: string) => {
            this.togglePickedMaterial(id);
          }
        })
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Auto)
    }
    .id('chat.pick.sheet')
    .width('100%')
    .height('100%')
    .padding(AppTheme.spacing.s16)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  confirmSheet() {
    RequestConfirmSheet({
      visible: this.confirmVisible,
      providerLabel: this.confirmProviderLabel,
      host: this.confirmHost,
      items: this.confirmItems,
      droppedCount: this.confirmDropped,
      onConfirm: () => {
        this.confirmSend();
      },
      onCancel: () => {
        this.cancelSend();
      },
      onRemove: (id: string) => {
        this.confirmItems = this.confirmItems.filter((item: ConfirmSheetItem): boolean => item.id !== id);
        this.pendingItems = this.pendingItems.filter((item: ChatContextItem): boolean =>
          `${item.kind}:${item.id}` !== id);
      }
    })
  }

  build() {
    AppDestination({
      route: ROUTES.CHAT,
      title: term('chat'),
      content: () => {
        this.body();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
        if (context.pathInfo.param !== undefined) {
          const params = context.pathInfo.param as ChatEntryParams;
          this.loadEntry(params.kind, params.id);
        }
      }
    })
  }
}