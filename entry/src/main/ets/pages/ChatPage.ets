import { common } from '@kit.AbilityKit';
import { AppTheme } from '../theme/AppTheme';
import { AppDestination } from '../components/AppDestination';
import { ConfirmSheetItem, RequestConfirmSheet } from '../components/RequestConfirmSheet';
import { ROUTES } from '../navigation/Routes';
import { AppSettings, SettingsStore, defaultAppSettings } from '../settings';
import { term } from '../settings/Terms';
import { LlmProvider } from '../settings/AppSettings';
import {
  buildChatContext, ChatContextInput, ChatContextItem, ChatContextKind, CHAT_CONTEXT_CAP_CHARS
} from '../security/ChatContext';
import { ChatHistoryTurn, ChatService } from '../review/ChatService';

/** One visible message in the conversation; the author's turn and the answer alternate. */
interface ChatBubble {
  role: 'user' | 'assistant';
  text: string;
  /** Which provider answered; empty on the author's own turn. */
  label: string;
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
  private history: ChatHistoryTurn[] = [];
  private pendingTurn: string = '';
  private confirmedThisSession: boolean = false;
  private confirmedContextKey: string = '';
  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    this.readSettings(context).then((settings: AppSettings) => {
      this.providerLabel = providerLabelOf(settings.llmProvider);
    }).catch(() => {
    });
  }

  private async readSettings(context: common.Context): Promise<AppSettings> {
    try {
      const store = await SettingsStore.open(context);
      return await store.load();
    } catch (error) {
      return defaultAppSettings();
    }
  }

  /** The free conversation carries no material yet; linked contexts arrive through the entry pages. */
  private contextInput(): ChatContextInput {
    return {
      items: [],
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
      if (settings.llmProvider !== 'template' && !this.isSessionConfirmed()) {
        const built = buildChatContext(this.contextInput(), settings.llmProvider, CHAT_CONTEXT_CAP_CHARS);
        this.pendingTurn = text;
        this.confirmItems = this.sheetItems(built.allowed);
        this.confirmDropped = built.dropped.length;
        this.confirmProviderLabel = providerLabelOf(settings.llmProvider);
        this.confirmHost = settings.llmBaseUrl;
        this.confirmVisible = true;
        this.sending = false;
        return;
      }
      await this.runTurn(context, text, settings.llmProvider !== 'template');
    } catch (error) {
      this.sending = false;
      this.notice = EMPTY_REPLY;
    }
  }

  private async runTurn(context: common.Context, text: string, confirmed: boolean): Promise<void> {
    this.sending = true;
    this.inputText = '';
    this.turns = this.turns.concat([{ role: 'user', text: text, label: '' }]);
    this.scrollToBottom();
    try {
      const service = await ChatService.create(context);
      const outcome = await service.send(text, this.history, this.contextInput(), Date.now(), confirmed);
      this.providerLabel = providerLabelOf(outcome.provider);
      this.turns = this.turns.concat([{
        role: 'assistant',
        text: outcome.reply,
        label: providerLabelOf(outcome.provider)
      }]);
      this.history = this.history.concat([{ user: text, assistant: outcome.reply }]);
      if (outcome.fellBack) {
        this.notice = outcome.message;
      }
      this.scrollToBottom();
    } catch (error) {
      this.turns = this.turns.concat([{ role: 'assistant', text: EMPTY_REPLY, label: '' }]);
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
    this.confirmedThisSession = true;
    this.confirmedContextKey = this.contextKey();
    await this.runTurn(context, text, true);
  }

  private cancelSend(): void {
    this.confirmVisible = false;
    this.pendingTurn = '';
    this.sending = false;
  }

  @Builder
  contextBar() {
    Row({ space: AppTheme.spacing.s8 }) {
      Text(`自由对话 · ${this.providerLabel}`)
        .id('chat_context_bar')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textSecondary)
        .layoutWeight(1)
    }
    .width('100%')
    .padding({ top: AppTheme.spacing.s8, bottom: AppTheme.spacing.s8 })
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
        .lineHeight(18)
        .width('100%')
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  messageList() {
    List({ space: AppTheme.spacing.s10, scroller: this.scroller }) {
      ForEach(this.turns, (turn: ChatBubble, index: number) => {
        ListItem() {
          Column({ space: AppTheme.spacing.s4 }) {
            if (turn.label.length > 0) {
              Text(turn.label)
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.textMuted)
                .width('100%')
            }
            Text(turn.text)
              .fontSize(AppTheme.font.body)
              .fontColor(AppTheme.color.text)
              .lineHeight(22)
              .width('100%')
          }
          .id(`chat_turn_${index}`)
          .width('100%')
          .padding(AppTheme.spacing.s12)
          .backgroundColor(turn.role === 'assistant' ? AppTheme.color.surface : AppTheme.color.tint)
          .borderRadius(AppTheme.radius.md)
          .alignItems(HorizontalAlign.Start)
        }
      }, (turn: ChatBubble, index: number) => `${index}_${turn.role}`)
    }
    .width('100%')
    .layoutWeight(1)
    .scrollBar(BarState.Auto)
  }

  @Builder
  inputBar() {
    Column({ space: AppTheme.spacing.s6 }) {
      if (this.notice.length > 0) {
        Text(this.notice)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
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
        Text(this.sending ? '生成中' : '发送')
          .id('chat_send')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.onPrimary)
          .textAlign(TextAlign.Center)
          .height(AppTheme.spacing.touch)
          .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16 })
          .backgroundColor(AppTheme.color.primary)
          .borderRadius(AppTheme.radius.control)
          .accessibilityText('发送')
          .onClick(() => {
            this.submit();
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
      }
    })
  }

  build() {
    AppDestination({
      route: ROUTES.CHAT,
      title: term('chat'),
      content: () => {
        this.body();
      }
    })
  }
}