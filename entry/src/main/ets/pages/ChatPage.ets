import { common } from '@kit.AbilityKit';
import { AppTheme, sheetHex } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { officialSheetType } from '../components/OfficialSheets';
import { AppDestination } from '../components/AppDestination';
import { OfficialSkeleton } from '../components/OfficialBlocks';
import { ConfirmSheetItem, RequestConfirmSheet } from '../components/RequestConfirmSheet';
import { ROUTES } from '../navigation/Routes';
import { AppSettings, SettingsStore, defaultAppSettings } from '../settings';
import { term } from '../settings/Terms';
import { LlmProvider } from '../settings/AppSettings';
import {
  buildChatContext, ChatContextInput, ChatContextItem, ChatContextKind, CHAT_CONTEXT_CAP_CHARS
} from '../security/ChatContext';
import { ChatHistoryTurn, ChatService } from '../review/ChatService';
import { ContradictionCandidate } from '../analysis/contradiction/ContradictionAnalyzer';
import { VisibleCandidate, visibleCandidates, appendNote } from '../review/ChatCandidates';
import { ChatLedger, ledgerLine } from '../review/ChatLedger';
import { QuickNoteService } from '../note/QuickNoteService';
import { createFreeformNoteDraft } from '../note/NoteDraftFactory';
import { securityLevelText } from '../note/NoteDetail';
import { notifyHomeRefresh } from '../app/HomeRefreshBus';
import { ChatEntryParams } from '../navigation/RouteParams';
import { ChatLedgerStore } from '../settings/ChatLedgerStore';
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
  /** When the turn was written, shown under the author's own line. */
  at: number;
}

const NOT_READY = '运行环境未就绪';
const EMPTY_REPLY = '这一轮没有得到回应，文字还在。';

/** One provider choice above the input row; the current one carries the darker ink. */
interface ProviderTab {
  provider: LlmProvider;
  label: string;
}

const PROVIDER_TABS: ProviderTab[] = [
  { provider: 'template', label: '模板' },
  { provider: 'mock', label: '模拟' },
  { provider: 'model', label: '模型' }
];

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
  /** The provider this page answers with; the tab row switches it without touching settings. */
  @Local provider: LlmProvider = 'template';
  @Local notice: string = '';
  /** One half-modal at a time; the kind picks the body and the height. */
  @Local sheetVisible: boolean = false;
  @Local sheetKind: string = '';
  @Local confirmItems: ConfirmSheetItem[] = [];
  @Local confirmDropped: number = 0;
  @Local confirmProviderLabel: string = '';
  @Local confirmHost: string = '';
  @Local latestCandidates: ContradictionCandidate[] = [];
  @Local ignoredCandidateKeys: string[] = [];
  @Local candidatesClosed: boolean = false;
  /** Shows each candidate's basis, unknowns and uncertainty; hidden keeps the card to one question. */
  @Local candidateMetaOpen: boolean = false;
  @Local editingCandidateKey: string = '';
  @Local candidateEditText: string = '';
  @Local notes: string = '';
  @Local savingNote: boolean = false;
  @Local noteNotice: string = '';
  @Local contextLabel: string = '自由对话';
  @Local contextItems: ChatContextItem[] = [];
  @Local materials: ExperienceMaterial[] = [];
  @Local pickedMaterialIds: string[] = [];
  @Local chatTurns: number = 0;
  @Local usedModel: boolean = false;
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
      this.provider = settings.llmProvider;
    }).catch(() => {
    });
    this.refreshLedger(context);
  }

  private async refreshLedger(context: common.Context): Promise<void> {
    try {
      const store = await ChatLedgerStore.open(context);
      const ledger: ChatLedger = await store.load();
      this.chatTurns = ledger.turns;
      this.usedModel = ledger.usedModel;
    } catch (error) {
    }
  }

  /** One finished turn counts once, whatever provider answered it. */
  private async recordTurn(context: common.Context, provider: LlmProvider): Promise<void> {
    try {
      const store = await ChatLedgerStore.open(context);
      const ledger: ChatLedger = await store.record(provider);
      this.chatTurns = ledger.turns;
      this.usedModel = ledger.usedModel;
    } catch (error) {
    }
  }

  private barText(): string {
    return ledgerLine(this.chatTurns, this.usedModel);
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

  /** Loads the recent materials once, then opens the picker even when the load failed. */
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
    this.openSheet('pick');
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

  /** One sheet at a time: the kind picks the body and the height. */
  private sheetOpen(): boolean {
    return this.sheetVisible;
  }

  private openSheet(kind: string): void {
    if (this.sheetOpen()) {
      return;
    }
    this.sheetKind = kind;
    this.sheetVisible = true;
  }

  private closeSheet(): void {
    this.sheetVisible = false;
    this.sheetKind = '';
  }

  private sheetHeight(): number {
    if (this.sheetKind === 'pick') {
      return 560;
    }
    if (this.sheetKind === 'more') {
      return 320;
    }
    return 420;
  }

  /** The tab row switches the answering provider; a switch asks for confirmation again. */
  private selectProvider(next: LlmProvider): void {
    if (this.sending || this.sheetOpen() || this.provider === next) {
      return;
    }
    this.provider = next;
    this.confirmedThisSession = false;
    this.confirmedContextKey = '';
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
      const provider = this.provider;
      if (provider !== 'template' && !this.isSessionConfirmed()) {
        const built = buildChatContext(this.contextInput(), provider, CHAT_CONTEXT_CAP_CHARS);
        this.pendingTurn = text;
        this.pendingItems = built.allowed;
        this.confirmItems = this.sheetItems(built.allowed);
        this.confirmDropped = built.dropped.length;
        this.confirmProviderLabel = providerLabelOf(provider);
        this.confirmHost = settings.llmBaseUrl;
        this.openSheet('confirm');
        this.sending = false;
        return;
      }
      await this.runTurn(context, text, provider !== 'template', this.contextItems, true);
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
      this.turns = this.turns.concat([{ role: 'user', text: text, label: '', at: Date.now() }]);
      this.scrollToBottom();
    }
    try {
      const service = await ChatService.create(context);
      const outcome = await service.send(text, this.history, this.contextInputWith(items), Date.now(), confirmed,
        this.provider);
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
        this.inputText = '';
      }
      await this.recordTurn(context, outcome.provider);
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
    setTimeout(() => {
      try {
        this.scroller.scrollEdge(Edge.Bottom);
      } catch (error) {
      }
    }, 50);
  }

  private async confirmSend(): Promise<void> {
    const text = this.pendingTurn.trim();
    this.closeSheet();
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
    this.closeSheet();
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
    if (this.sheetOpen()) {
      return;
    }
    const candidate = this.candidateAt(index);
    if (candidate !== null) {
      this.notes = appendNote(this.notes, candidate.prompt);
      this.noteNotice = '';
    }
  }

  private startRewrite(index: number): void {
    if (this.sheetOpen()) {
      return;
    }
    const candidate = this.candidateAt(index);
    if (candidate === null) {
      return;
    }
    this.editingCandidateKey = `${index}`;
    this.candidateEditText = candidate.prompt;
  }

  private fillRewrite(index: number): void {
    if (this.sheetOpen()) {
      return;
    }
    this.notes = appendNote(this.notes, this.candidateEditText);
    this.editingCandidateKey = '';
    this.candidateEditText = '';
    this.noteNotice = '';
  }

  private ignoreCandidate(index: number): void {
    if (this.sheetOpen()) {
      return;
    }
    const key = `${index}`;
    if (!this.ignoredCandidateKeys.includes(key)) {
      this.ignoredCandidateKeys = this.ignoredCandidateKeys.concat([key]);
    }
    if (this.editingCandidateKey === key) {
      this.editingCandidateKey = '';
      this.candidateEditText = '';
    }
  }

  private expandCandidates(): void {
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

  /** Provider tier shown beside the context, so the answer's source is always visible. */
  private providerResponseLabel(): string {
    if (this.provider === 'mock') {
      return 'Mock 回应';
    }
    if (this.provider === 'model') {
      return '模型回应';
    }
    return '模板回应';
  }

  @Builder
  contextBar() {
    Column({ space: 4.75 }) {
      Row({ space: OfficialTokens.metric.gapVp }) {
        Text(this.contextBarLabel())
          .id('chat_context_bar')
          .fontSize(OfficialTokens.type.s16)
          .lineHeight(OfficialTokens.metric.lineSubtitle)
          .fontColor(OfficialTokens.color.textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
        Text(this.providerResponseLabel())
          .id('chat.provider.current')
          .fontSize(OfficialTokens.type.s14)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .maxLines(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Text(this.barText())
        .id('chat.ledger')
        .fontSize(OfficialTokens.type.s14)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textSecondary)
        .maxLines(1)
        .width('100%')
    }
    .id('chat.status.card')
    .width('100%')
    .height(68)
    .justifyContent(FlexAlign.Center)
    .padding({ left: OfficialTokens.size.gapL, right: OfficialTokens.size.gapL })
    .backgroundColor(OfficialTokens.color.card)
    .borderRadius(OfficialTokens.metric.radiusCardVp)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  emptyState() {
    Column({ space: OfficialTokens.metric.gapMVp }) {
      Text('可以就一条记录问一句，也可以直接问。')
        .fontSize(OfficialTokens.font.bodyM)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textPrimary)
        .width('100%')
      Text('带进来的记录会先按密级与关系边界筛选；对方自述不会进入。')
        .fontSize(OfficialTokens.font.captionL)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')
      Text('挑材料带进来')
        .id('chat.empty.pick')
        .fontSize(OfficialTokens.font.bodyM)
        .fontColor(OfficialTokens.color.brand)
        .constraintSize({ minHeight: OfficialTokens.size.touch })
        .onClick(() => {
          if (this.sheetOpen()) {
            return;
          }
          this.openMaterialPicker();
        })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Start)
  }

  /** Local clock of one turn, e.g. 14:20. */
  private clockLabel(at: number): string {
    const date = new Date(at);
    const hour = date.getHours();
    const minute = date.getMinutes();
    return `${hour < 10 ? '0' : ''}${hour}:${minute < 10 ? '0' : ''}${minute}`;
  }

  @Builder
  messageList() {
    List({ space: OfficialTokens.metric.gapMVp, scroller: this.scroller }) {
      ForEach(this.turns, (turn: ChatBubble, index: number) => {
        ListItem() {
          if (turn.role === 'assistant') {
            Column({ space: OfficialTokens.metric.gapLVp }) {
              Column({ space: 0 }) {
                Text(turn.text)
                  .fontSize(OfficialTokens.type.s16)
                  .fontColor(OfficialTokens.color.textPrimary)
                  .lineHeight(OfficialTokens.metric.lineBody)
                  .width('100%')
                Blank()
                if (turn.label.length > 0) {
                  Text(turn.label)
                    .fontSize(OfficialTokens.font.bodyM)
                    .lineHeight(OfficialTokens.metric.lineNote)
                    .fontColor(OfficialTokens.color.textSecondary)
                    .width('100%')
                }
              }
              .width('100%')
              .id(`chat_reply_${index}`)
              .constraintSize({ minHeight: 160 })
              .padding(16)
              .backgroundColor(OfficialTokens.color.listCard)
              .borderRadius(OfficialTokens.metric.radiusCardVp)
              .alignItems(HorizontalAlign.Start)
              if (index === this.turns.length - 1) {
                this.candidatePanel()
              }
            }
            .id(`chat_turn_${index}`)
            .width('100%')
            .margin({ top: 22.15 })
            .alignItems(HorizontalAlign.Start)
          } else {
            Column({ space: 0 }) {
              Text(turn.text)
                .id(`chat_text_${index}`)
                .fontSize(OfficialTokens.type.s16)
                .fontColor(OfficialTokens.color.textPrimary)
                .lineHeight(OfficialTokens.metric.lineBody)
                .width('100%')
              Text(this.clockLabel(turn.at))
                .id(`chat_time_${index}`)
                .fontSize(OfficialTokens.type.s12)
                .lineHeight(OfficialTokens.metric.lineNote)
                .fontColor(OfficialTokens.color.textTertiary)
                .width('100%')
                .margin({ top: 22.8 })
            }
            .id(`chat_turn_${index}`)
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
        }
      }, (turn: ChatBubble, index: number) => `${index}_${turn.role}`)
      if (this.sending) {
        ListItem() {
          this.skeletonRow()
        }
      }
      if (this.notice.length > 0) {
        ListItem() {
          this.noticeRow()
        }
      }
    }
    .width('100%')
    .layoutWeight(1)
    .margin({ top: 12.7 })
    .scrollBar(BarState.Auto)
  }

  /** Official bars while the turn is out; the author's own words stay above them. */
  @Builder
  skeletonRow() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      OfficialSkeleton({ rowCount: 2 })
      Text('正在加载，请稍候…')
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')
    }
    .id('chat.skeleton')
    .width('100%')
    .padding(OfficialTokens.metric.contentInsetVp)
    .backgroundColor(OfficialTokens.color.listCard)
    .borderRadius(OfficialTokens.metric.radiusCardVp)
    .alignItems(HorizontalAlign.Start)
  }

  /** A failure names its reason and what answered instead; retry or settings sit on the same row. */
  @Builder
  noticeRow() {
    Column({ space: OfficialTokens.metric.tightGapVp }) {
      Text(this.notice)
        .id('chat_notice')
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textSecondary)
        .width('100%')
      Row({ space: OfficialTokens.metric.gapVp }) {
        if (this.retryAvailable) {
          Text('重试')
            .id('chat_retry')
            .fontSize(OfficialTokens.font.bodyM)
            .fontColor(OfficialTokens.color.brand)
            .constraintSize({ minHeight: OfficialTokens.size.touch })
            .onClick(() => {
              this.retryLast();
            })
        }
        if (this.settingsLinkAvailable) {
          Text('去设置')
            .id('chat_settings_link')
            .fontSize(OfficialTokens.font.bodyM)
            .fontColor(OfficialTokens.color.brand)
            .constraintSize({ minHeight: OfficialTokens.size.touch })
            .onClick(() => {
              this.openSettings();
            })
        }
      }
      .width('100%')
    }
    .width('100%')
    .padding(OfficialTokens.metric.contentInsetVp)
    .backgroundColor(OfficialTokens.color.secondary)
    .borderRadius(OfficialTokens.metric.radiusCardVp)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  candidatePanel() {
    if (this.latestCandidates.length > 0) {
      Column({ space: OfficialTokens.metric.gapSVp }) {
        Row({ space: OfficialTokens.metric.gapVp }) {
          Text('候选 · 可以继续追问')
            .id('chat.candidate.header')
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .layoutWeight(1)
          Text(this.candidateMetaOpen ? '依据 · 收起' : '依据')
            .id('chat.candidate.meta')
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textTertiary)
            .onClick(() => {
              this.candidateMetaOpen = !this.candidateMetaOpen;
            })
          if (this.candidatesClosed) {
            Text('展开')
              .id('chat_candidates_expand')
              .fontSize(OfficialTokens.font.bodyM)
              .fontColor(OfficialTokens.color.brand)
              .constraintSize({ minHeight: OfficialTokens.size.touch })
              .onClick(() => {
                if (this.sheetOpen()) {
                  return;
                }
                this.expandCandidates();
              })
          } else {
            Text('收起')
              .id('chat_candidates_close')
              .fontSize(OfficialTokens.font.bodyM)
              .fontColor(OfficialTokens.color.brand)
              .constraintSize({ minHeight: OfficialTokens.size.touch })
              .onClick(() => {
                if (this.sheetOpen()) {
                  return;
                }
                this.candidatesClosed = true;
              })
          }
        }
        .width('100%')
        .height(24)
        .alignItems(VerticalAlign.Top)

        ForEach(visibleCandidates(this.latestCandidates, this.ignoredCandidateKeys, this.candidatesClosed),
          (item: VisibleCandidate) => {
            Column({ space: OfficialTokens.metric.tightGapVp }) {
              Text(item.candidate.prompt)
                .id(`chat.candidate.${item.index}.prompt`)
                .fontSize(OfficialTokens.type.s16)
                .lineHeight(OfficialTokens.metric.lineBody)
                .fontColor(OfficialTokens.color.textPrimary)
                .width('100%')
              if (this.candidateMetaOpen) {
                Text(item.candidate.gap)
                  .fontSize(OfficialTokens.font.bodyS)
                  .lineHeight(OfficialTokens.metric.lineNote)
                  .fontColor(OfficialTokens.color.textSecondary)
                  .width('100%')
                if ((item.candidate.basis ?? '').length > 0) {
                  Text(`依据：${item.candidate.basis}`)
                    .fontSize(OfficialTokens.font.bodyS)
                    .lineHeight(OfficialTokens.metric.lineNote)
                    .fontColor(OfficialTokens.color.textTertiary)
                    .width('100%')
                }
                if ((item.candidate.unknowns ?? '').length > 0) {
                  Text(`未知：${item.candidate.unknowns}`)
                    .fontSize(OfficialTokens.font.bodyS)
                    .lineHeight(OfficialTokens.metric.lineNote)
                    .fontColor(OfficialTokens.color.textTertiary)
                    .width('100%')
                }
                if (uncertaintyLabel(item.candidate.uncertainty ?? '').length > 0) {
                  Text(`不确定度：${uncertaintyLabel(item.candidate.uncertainty ?? '')}`)
                    .fontSize(OfficialTokens.font.bodyS)
                    .lineHeight(OfficialTokens.metric.lineNote)
                    .fontColor(OfficialTokens.color.textTertiary)
                    .width('100%')
                }
              }
              Row({ space: OfficialTokens.metric.gapVp }) {
                Text('接受')
                  .id(`chat_candidate_${item.index}_accept`)
                  .fontSize(OfficialTokens.type.s16)
                  .fontColor(OfficialTokens.color.brand)
                  .constraintSize({ minHeight: OfficialTokens.size.touch })
                  .onClick(() => {
                    this.acceptCandidate(item.index);
                  })
                Text('改写')
                  .id(`chat_candidate_${item.index}_rewrite`)
                  .fontSize(OfficialTokens.type.s16)
                  .fontColor(OfficialTokens.color.brand)
                  .constraintSize({ minHeight: OfficialTokens.size.touch })
                  .onClick(() => {
                    this.startRewrite(item.index);
                  })
                Blank()
                Text('忽略')
                  .id(`chat_candidate_${item.index}_ignore`)
                  .fontSize(OfficialTokens.type.s16)
                  .fontColor(OfficialTokens.color.textSecondary)
                  .constraintSize({ minHeight: OfficialTokens.size.touch })
                  .onClick(() => {
                    this.ignoreCandidate(item.index);
                  })
              }
              .width('100%')
              .margin({ top: 14 })
              .padding({ left: 18, right: 18 })
              if (this.editingCandidateKey === `${item.index}`) {
                TextArea({ text: this.candidateEditText, placeholder: '改成自己的问法' })
                  .id('chat_candidate_edit')
                  .fontSize(OfficialTokens.font.bodyM)
                  .height(84)
                  .padding(OfficialTokens.size.gapS)
                  .backgroundColor(OfficialTokens.color.secondary)
                  .borderRadius(OfficialTokens.radius.small)
                  .onChange((value: string) => {
                    this.candidateEditText = value;
                  })
                Text('填入改写')
                  .id(`chat_candidate_${item.index}_fill`)
                  .fontSize(OfficialTokens.font.bodyM)
                  .fontColor(OfficialTokens.color.brand)
                  .constraintSize({ minHeight: OfficialTokens.size.touch })
                  .onClick(() => {
                    this.fillRewrite(item.index);
                  })
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }, (item: VisibleCandidate) => `${item.index}_${item.candidate.prompt}`)

        if (visibleCandidates(this.latestCandidates, this.ignoredCandidateKeys, this.candidatesClosed).length === 0) {
          Text(this.candidatesClosed ? '这一轮的候选都收起了。' : '这一轮的候选都处理过了。')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textTertiary)
            .width('100%')
        }
      }
      .id('chat.candidate.panel')
      .width('100%')
      .padding({ left: 16, right: 16, top: 10.35, bottom: 16 })
      .backgroundColor(OfficialTokens.color.listCard)
      .borderRadius(OfficialTokens.metric.radiusCardVp)
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  notesArea() {
    if (this.notes.length > 0) {
      Column({ space: OfficialTokens.metric.gapSVp }) {
        TextArea({ text: this.notes, placeholder: '收下的追问' })
          .id('chat_notes')
          .fontSize(OfficialTokens.font.bodyM)
          .height(88)
          .padding(OfficialTokens.size.gapS)
          .backgroundColor(OfficialTokens.color.listCard)
          .borderRadius(OfficialTokens.radius.small)
          .onChange((value: string) => {
            this.notes = value;
            this.noteNotice = '';
          })
        Row({ space: OfficialTokens.metric.gapVp }) {
          if (this.noteNotice.length > 0) {
            Text(this.noteNotice)
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textTertiary)
              .layoutWeight(1)
          } else {
            Blank()
          }
          Text('存为速记')
            .id('chat_save_note')
            .fontSize(OfficialTokens.font.bodyM)
            .fontColor(OfficialTokens.color.brand)
            .constraintSize({ minHeight: OfficialTokens.size.touch })
            .onClick(() => {
              this.saveNotes();
            })
        }
        .width('100%')
      }
      .width('100%')
      .padding({ top: OfficialTokens.size.gapS })
    }
  }

  @Builder
  chatSendKey() {
    Column() {
      SymbolGlyph($r('sys.symbol.paperplane_fill'))
        .fontSize(18)
        .fontColor([this.sending ? OfficialTokens.color.textFourth : OfficialTokens.color.onBrand])
    }
    .width(52)
    .height(41)
    .justifyContent(FlexAlign.Center)
    .borderRadius(OfficialTokens.metric.radiusControlVp)
    .backgroundColor(this.sending ? OfficialTokens.color.skeleton : OfficialTokens.color.brand)
    .id('chat_send')
    .accessibilityText('发送')
    .onClick(() => {
      if (!this.sending && !this.sheetOpen()) {
        this.submit();
      }
    })
  }

  /** Three providers on one line; the chosen one is drawn in full ink. */
  @Builder
  providerTabs() {
    Row({ space: OfficialTokens.metric.gapLVp }) {
      ForEach(PROVIDER_TABS, (tab: ProviderTab) => {
        Text(tab.label)
          .id(`chat.provider.${tab.provider}`)
          .fontSize(OfficialTokens.font.bodyM)
          .fontColor(this.provider === tab.provider ? AppTheme.color.ink : AppTheme.color.inkQuiet)
          .constraintSize({ minHeight: OfficialTokens.size.touch })
          .onClick(() => {
            this.selectProvider(tab.provider);
          })
      }, (tab: ProviderTab) => tab.provider)
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  inputBar() {
    Column() {
      Row({ space: OfficialTokens.metric.gapVp }) {
        SymbolGlyph($r('sys.symbol.plus'))
          .id('chat_context_pick')
          .fontSize(16)
          .fontColor([OfficialTokens.color.iconSecondary])
          .onClick(() => {
            if (this.sheetOpen()) {
              return;
            }
            this.openMaterialPicker();
          })
        TextInput({ text: this.inputText, placeholder: '问一句…' })
          .id('chat_input')
          .fontSize(OfficialTokens.type.s16)
          .placeholderFont({ size: OfficialTokens.type.s16, weight: FontWeight.Regular })
          .placeholderColor(OfficialTokens.color.textTertiary)
          .layoutWeight(1)
          .height(57)
          .padding({ left: OfficialTokens.size.gapS, right: OfficialTokens.size.gapS })
          .backgroundColor(Color.Transparent)
          .enabled(!this.sending && !this.sheetOpen())
          .onChange((value: string) => {
            this.inputText = value;
            this.notice = '';
          })
        this.chatSendKey()
      }
      .width('100%')
      .height(57)
      .id('chat.input.bar')
      .padding({ left: 18, right: 8 })
      .backgroundColor(OfficialTokens.color.listCard)
      .borderRadius(23)
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .padding({ left: 16, right: 16, bottom: 21.9 })
  }

  @Builder
  body() {
    Column() {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        this.contextBar()
        if (this.turns.length === 0) {
          this.emptyState()
        } else {
          this.messageList()
        }
        this.notesArea()
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ left: OfficialTokens.size.pageStart, right: OfficialTokens.size.pageEnd, top: 6.7 })
      .alignItems(HorizontalAlign.Start)
      this.inputBar()
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  pageBody() {
    Stack() {
      this.body()
    }
    .width('100%')
    .height('100%')
    .bindSheet($$this.sheetVisible, this.sheetBody(), {
      height: this.sheetHeight(),
      dragBar: true,
      showClose: true,
      preferType: officialSheetType(this.getUIContext()),
      maskColor: OfficialTokens.color.mask,
      backgroundColor: sheetHex(),
      radius: {
        topLeft: AppTheme.radius.sheet,
        topRight: AppTheme.radius.sheet,
        bottomLeft: 0,
        bottomRight: 0
      }
    })
  }

  @Builder
  sheetBody() {
    if (this.sheetKind === 'confirm') {
      this.confirmSheet()
    } else if (this.sheetKind === 'pick') {
      this.pickSheet()
    } else {
      this.moreSheet()
    }
  }

  /** The ledger and the material that rides along, both one sheet away. */
  @Builder
  moreSheet() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Text('账本')
        .fontSize(OfficialTokens.font.captionL)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')
      Text(this.barText())
        .id('chat.ledger')
        .fontSize(OfficialTokens.font.bodyM)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textPrimary)
        .width('100%')
      if (this.truncated) {
        Text('上下文已截断。')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
      }
      Text('回应方式')
        .fontSize(OfficialTokens.font.captionL)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')
        .margin({ top: OfficialTokens.size.gapS })
      this.providerTabs()
      Text('上下文材料')
        .fontSize(OfficialTokens.font.captionL)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')
        .margin({ top: OfficialTokens.size.gapS })
      Column({ space: OfficialTokens.metric.tightGapVp }) {
        if (this.contextItems.length === 0) {
          Text('自由对话，没有带材料。')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
        } else {
          Text(this.contextBarLabel())
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textPrimary)
            .width('100%')
          ForEach(this.contextItems, (item: ChatContextItem) => {
            Text(`${contextKindLabel(item.kind)} · ${item.id} · ${securityLevelText(item.level)}`)
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
          }, (item: ChatContextItem) => `${item.kind}:${item.id}`)
        }
      }
      .id('chat.materials')
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      Text(this.pickedMaterialIds.length > 0 ? '改挑材料' : '挑材料带进来')
        .id('chat.more.pick')
        .fontSize(OfficialTokens.font.bodyM)
        .fontColor(OfficialTokens.color.brand)
        .constraintSize({ minHeight: OfficialTokens.size.touch })
        .margin({ top: OfficialTokens.size.gapS })
        .onClick(() => {
          this.closeSheet();
          this.openMaterialPicker();
        })
    }
    .id('chat.more.sheet')
    .width('100%')
    .padding(OfficialTokens.size.gapL)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  pickSheet() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Text('挑要带上的材料')
        .fontSize(OfficialTokens.font.bodyL)
        .fontWeight(FontWeight.Medium)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textPrimary)
        .width('100%')
      Text('勾选的材料会先按密级与关系边界筛选；对方自述不会进入。')
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textSecondary)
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
      Text('完成')
        .id('chat.pick.done')
        .fontSize(OfficialTokens.font.bodyM)
        .fontColor(OfficialTokens.color.brand)
        .constraintSize({ minHeight: OfficialTokens.size.touch })
        .onClick(() => {
          this.closeSheet();
        })
    }
    .id('chat.pick.sheet')
    .width('100%')
    .height('100%')
    .padding(OfficialTokens.size.gapL)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  confirmSheet() {
    RequestConfirmSheet({
      visible: this.sheetVisible,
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
        this.pageBody();
      },
      actionLabel: '更多',
      actionId: 'chat.more.entry',
      actionSymbol: $r('sys.symbol.more'),
      onAction: () => {
        this.openSheet('more');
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