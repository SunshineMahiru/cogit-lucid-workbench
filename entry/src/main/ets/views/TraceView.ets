import { OfficialTokens } from '../theme/OfficialTokens';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { officialSheetType } from '../components/OfficialSheets';
import { OfficialListCard, OfficialSkeleton } from '../components/OfficialBlocks';
import { HdsPageHeader } from '../components/HdsPageHeader';
import { QuickCaptureBar } from '../components/QuickCaptureBar';
import { MediaFeatureCard } from '../components/MediaFeatureCard';
import { TextButton } from '../components/TextButton';
import { MoreSheet } from '../components/MoreSheet';
import { NoteListItem, QuickNoteService, securityLevelText } from '../note';
import { previewStore } from '../preview/PreviewStore';
import { isDatabaseUnsupported } from '../app/AppHealth';
import { DailyLine, pickDailyLine } from '../analysis/note/DailyLine';
import { todayDateString } from '../prediction/PredictionValidation';
import { DbHelper } from '../db/DbHelper';
import { ExperienceMaterialDao } from '../db/dao/ExperienceMaterialDao';
import { SettingsStore } from '../settings';
import { term } from '../settings/Terms';
import { SecurityLevel } from '../model/SecurityLevel';
import { BusinessError } from '@kit.BasicServicesKit';
import { ROUTES } from '../navigation/Routes';
import { TabKey } from '../navigation/TabItems';
import { activeTab, subscribeTabRefresh, unsubscribeTabRefresh } from '../app/TabRefreshBus';
import { subscribeTabTop, unsubscribeTabTop } from '../app/TabTopBus';
import { GateService } from '../gate/GateService';
import { Gate, Inscription } from '../model/Gate';
import { dueGate } from '../analysis/time/GateDue';
import { firstDueLetter } from '../analysis/time/TimeGate';
import { GateEntryParams, NoteDetailParams, inscriptionDueParams } from '../navigation/RouteParams';

const TIMELINE_ROWS = 3;
const DOMAIN = 0x0000;
const TAG = 'CogitLucidTrace';

/**
 * Trace root position: a large title with today's date, one sentence to write, and the last
 * three traces. Readings live on the Today page; every other entry lives in the More sheet.
 */
@ComponentV2
export struct TraceView {
  @Require @Param pathStack: NavPathStack;
  /** Space under the last row so it clears the floating tab bar; zero with side tabs. */
  @Param bottomInset: number = 89;
  @Local notes: NoteListItem[] = [];
  /** One of the author's own old traces, fixed for the whole day; hidden when no line qualifies. */
  @Local dailyLine: DailyLine | null = null;
  /** One record from before today, shown only when the author taps the reread entry. */
  @Local oldNote: NoteListItem | null = null;
  @Local loading: boolean = true;
  @Local failed: boolean = false;
  /** At most one due prompt shows: a gate first, then the earliest reached letter. */
  @Local dueLine: Gate | null = null;
  @Local dueLetter: Inscription | null = null;
  @Local dueLetterCount: number = 0;
  @Local moreVisible: boolean = false;
  private tabListener: (() => void) | null = null;
  /** Timeline scroll source; a second tap on the position returns here. */
  private listScroller: Scroller = new Scroller();
  private lastPushAt: number = 0;
  private topListener: () => void = (): void => {
    this.listScroller.scrollEdge(Edge.Top);
  };

  aboutToAppear(): void {
    if (this.tabListener === null) {
      this.tabListener = () => {
        if (activeTab() !== TabKey.TRACE) {
          return;
        }
        this.loadNotes();
        this.loadDailyLine();
        this.loadDue();
      };
      subscribeTabRefresh(TabKey.TRACE, this.tabListener);
    }
    subscribeTabTop(TabKey.TRACE, this.topListener);
    this.loadNotes();
    this.loadDailyLine();
    this.loadDue();
  }

  aboutToDisappear(): void {
    unsubscribeTabTop(TabKey.TRACE, this.topListener);
    if (this.tabListener !== null) {
      unsubscribeTabRefresh(TabKey.TRACE, this.tabListener);
      this.tabListener = null;
    }
  }

  /** The list rules shared by the database and the in-session preview source. */
  private applyRecent(recent: NoteListItem[]): void {
    const todayStart = new Date();
    todayStart.setHours(0, 0, 0, 0);
    this.notes = recent.slice(0, TIMELINE_ROWS);
    this.oldNote = recent.find((item: NoteListItem) =>
      item.timestamp < todayStart.getTime() && item.level !== SecurityLevel.SEALED) ?? null;
  }

  /** The Previewer has no relationalStore, so it reads the notes captured this session. */
  private loadPreviewNotes(): void {
    this.applyRecent(previewStore.recentNotes(20));
    this.loading = false;
    this.failed = false;
  }

  private async loadNotes(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.loadPreviewNotes();
      return;
    }
    this.loading = true;
    this.failed = false;
    try {
      const service = await QuickNoteService.open(context);
      const recent = await service.listRecent(20);
      this.applyRecent(recent);
    } catch (error) {
      const failure = error as BusinessError;
      if (isDatabaseUnsupported(failure.code ?? 0)) {
        this.loadPreviewNotes();
      } else {
        hilog.error(DOMAIN, TAG, 'load notes failed: %{private}s', failure.message);
        this.notes = [];
        this.oldNote = null;
        this.failed = true;
      }
    } finally {
      this.loading = false;
    }
  }

  /** One of the author's own old traces, fixed for the whole day; hidden for sealed material. */
  private async loadDailyLine(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.dailyLine = null;
      return;
    }
    try {
      const settings = await (await SettingsStore.open(context)).load();
      if (!settings.dailyLineEnabled) {
        this.dailyLine = null;
        return;
      }
      const store = await DbHelper.init(context);
      const materials = await new ExperienceMaterialDao(store).queryOldestVisible(200);
      const now = Date.now();
      this.dailyLine = pickDailyLine(materials, now, todayDateString(now));
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'load daily line failed: %{private}s', (error as Error).message);
      this.dailyLine = null;
    }
  }

  private async loadDue(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      const service = await GateService.open(context);
      const now = Date.now();
      const gates = await service.list();
      this.dueLine = dueGate(gates, now);
      const letters = await service.dueLetters(now);
      this.dueLetterCount = letters.length;
      this.dueLetter = firstDueLetter(letters, now);
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'load due prompts failed: %{private}s', (error as Error).message);
      this.dueLine = null;
      this.dueLetter = null;
      this.dueLetterCount = 0;
    }
  }

  private dateLabel(): string {
    const now = new Date();
    const weekdays: string[] = ['星期日', '星期一', '星期二', '星期三', '星期四', '星期五', '星期六'];
    return `${now.getMonth() + 1}月${now.getDate()}日 · ${weekdays[now.getDay()]}`;
  }

  private open(route: string): void {
    const now = Date.now();
    if (now - this.lastPushAt < 600) {
      return;
    }
    this.lastPushAt = now;
    this.pathStack.pushPathByName(route, null);
  }

  private openGate(gate: Gate): void {
    const now = Date.now();
    if (now - this.lastPushAt < 600) {
      return;
    }
    this.lastPushAt = now;
    const params: GateEntryParams = { gateId: gate.id };
    this.pathStack.pushPathByName(ROUTES.GATE, params);
  }

  private openDueLetter(letter: Inscription): void {
    const now = Date.now();
    if (now - this.lastPushAt < 600) {
      return;
    }
    this.lastPushAt = now;
    const params: GateEntryParams = inscriptionDueParams(letter);
    this.pathStack.pushPathByName(ROUTES.GATE, params);
  }

  private openNote(item: NoteListItem): void {
    const now = Date.now();
    if (now - this.lastPushAt < 600) {
      return;
    }
    this.lastPushAt = now;
    const params: NoteDetailParams = { noteId: item.id };
    this.pathStack.pushPathByName(ROUTES.NOTE_DETAIL, params);
  }

  private dueLabel(): string {
    if (this.dueLine !== null) {
      return `门『${(this.dueLine as Gate).question}』已到可结论时间`;
    }
    return this.dueLetterCount > 1 ? `有 ${this.dueLetterCount} 封到期的刻字` : '有一封到期的刻字';
  }

  private dueAccessibility(): string {
    if (this.dueLine !== null) {
      return `门${(this.dueLine as Gate).question}已到可结论时间`;
    }
    return this.dueLabel();
  }

  /** Screen readers get the visible sentence of a row, sealed or open. */
  private rowAccessibility(item: NoteListItem): string {
    if (item.level === SecurityLevel.SEALED) {
      return securityLevelText(item.level);
    }
    return item.summary.length > 0 ? item.summary : item.title;
  }

  /** Any open half-modal owns the screen; the entries beneath it do not take taps. */
  private sheetOpen(): boolean {
    return this.moreVisible;
  }

  /** Today's one line from the author's own old traces; absent when the switch is off. */
  @Builder
  dailyLineRow() {
    Column({ space: OfficialTokens.metric.tightGapVp }) {
      Text('今日一签')
        .fontSize(OfficialTokens.type.s14)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textSecondary)
        .width('100%')
      Text((this.dailyLine as DailyLine).text)
        .id('trace.daily.text')
        .fontSize(OfficialTokens.type.s16)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textPrimary)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
    }
    .id('trace.daily.line')
    .width('100%')
    .padding({
      left: OfficialTokens.size.gapL,
      right: OfficialTokens.size.gapL,
      top: 12,
      bottom: 12
    })
    .alignItems(HorizontalAlign.Start)
  }

  /** Today and More share one line above the timeline. */
  @Builder
  entryRow() {
    Row() {
      Text('今天')
        .id('trace.entry.today')
        .fontSize(OfficialTokens.type.s16)
        .fontColor(OfficialTokens.color.textSecondary)
        .height(OfficialTokens.size.touch)
        .accessibilityText('今天的读数')
        .onClick(() => {
          if (this.sheetOpen()) {
            return;
          }
          this.open(ROUTES.TODAY);
        })
      Blank()
      Text('更多')
        .id('trace.entry.more')
        .fontSize(OfficialTokens.type.s16)
        .fontColor(OfficialTokens.color.textSecondary)
        .height(OfficialTokens.size.touch)
        .accessibilityText('更多入口')
        .onClick(() => {
          if (this.sheetOpen()) {
            return;
          }
          this.moreVisible = true;
        })
    }
    .width('100%')
    .padding({ left: 24, right: 24 })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  dueRow() {
    Row({ space: OfficialTokens.metric.gapVp }) {
      Text(this.dueLabel())
        .id('trace.due.text')
        .fontSize(OfficialTokens.type.s16)
        .fontWeight(FontWeight.Medium)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textPrimary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
    }
    .id(this.dueLine !== null ? 'trace.gate.due' : 'trace.inscription.due')
    .width('100%')
    .height(54)
    .padding({
      left: OfficialTokens.size.gapL,
      right: OfficialTokens.size.gapL,
      top: 12
    })
    .alignItems(VerticalAlign.Top)
    .accessibilityText(this.dueAccessibility())
    .clickEffect({ level: ClickEffectLevel.LIGHT })
    .onClick(() => {
      if (this.sheetOpen()) {
        return;
      }
      if (this.dueLine !== null) {
        this.openGate(this.dueLine as Gate);
      } else if (this.dueLetter !== null) {
        this.openDueLetter(this.dueLetter as Inscription);
      }
    })
  }

  @Builder
  loadingRows() {
    Column() {
      OfficialSkeleton({ rowCount: 3, skeletonId: 'trace.timeline.skeleton' })
    }
    .width('100%')
    .padding({
      left: OfficialTokens.size.gapL,
      right: OfficialTokens.size.gapL,
      top: OfficialTokens.size.gapS,
      bottom: OfficialTokens.size.gapL
    })
    .alignItems(HorizontalAlign.Start)
  }

  /** Row body inside the recent card; the card owns the backboard and the hairlines. */
  @Builder
  timelineRowContent(item: NoteListItem, index: number) {
    if (item.level === SecurityLevel.SEALED) {
      // A sealed row states only that it exists, how it is held and when.
      Row({ space: OfficialTokens.metric.gapVp }) {
        SymbolGlyph($r('sys.symbol.lock'))
          .fontSize(OfficialTokens.size.rowIcon)
          .fontColor([OfficialTokens.color.textTertiary])
        Text(`${securityLevelText(item.level)} · 仅显示日期`)
          .id(`trace.row.${index}.text`)
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
        Blank()
        Text(item.timeLabel)
          .id(`trace.row.${index}.date`)
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .margin({ top: 2 })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    } else {
      Row({ space: OfficialTokens.metric.gapVp }) {
        Text(item.timeLabel)
          .id(`trace.row.${index}.date`)
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .margin({ top: 5 })
          .width(OfficialTokens.metric.timeColumnVp)
          .maxLines(1)
        Text(item.summary.length > 0 ? item.summary : item.title)
          .id(`trace.row.${index}.text`)
          .fontSize(OfficialTokens.type.s16)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
  }

  @Builder
  timelineRow(item: NoteListItem, divider: boolean, index: number) {
    Column() {
      if (divider) {
        Divider()
          .strokeWidth(OfficialTokens.metric.hairlineVp)
          .color(OfficialTokens.color.divider)
          .margin({ left: OfficialTokens.size.gapL, right: OfficialTokens.size.gapL })
      }
      Row() {
        this.timelineRowContent(item, index)
      }
      .id(`trace.timeline.${item.id}`)
      .width('100%')
      .height(52)
      .padding({
        left: OfficialTokens.size.gapL,
        right: OfficialTokens.size.gapL,
        top: 11
      })
      .alignItems(VerticalAlign.Top)
      .accessibilityText(this.rowAccessibility(item))
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .onClick(() => {
        if (this.sheetOpen()) {
          return;
        }
        this.openNote(item);
      })
    }
    .width('100%')
  }

  @Builder
  timelineFailure() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Text('没有读出来。')
        .fontSize(OfficialTokens.font.bodyM)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textPrimary)
        .width('100%')
      Row({ space: OfficialTokens.size.gapS }) {
        TextButton({
          label: '重试',
          buttonId: 'trace.timeline.retry',
          muted: true,
          onTap: () => {
            this.loadNotes();
          }
        })
        TextButton({
          label: '备份与导出',
          buttonId: 'trace.timeline.storage',
          muted: true,
          onTap: () => {
            if (this.sheetOpen()) {
              return;
            }
            this.open(ROUTES.SETTINGS);
          }
        })
      }
      .width('100%')
    }
    .width('100%')
    .padding({
      left: OfficialTokens.size.gapL,
      right: OfficialTokens.size.gapL,
      top: OfficialTokens.size.gapS,
      bottom: OfficialTokens.size.gapL
    })
    .alignItems(HorizontalAlign.Start)
  }

  /** The recent five records and the one due prompt share one white group card. */
  @Builder
  recentCard() {
    OfficialListCard({ cardId: 'trace.recent' }) {
      Column() {
        Row() {
          Text('最近痕迹')
            .id('trace.recent.title')
            .fontSize(OfficialTokens.type.s18)
            .fontWeight(FontWeight.Medium)
            .lineHeight(OfficialTokens.metric.lineSubtitle)
            .fontColor(OfficialTokens.color.textPrimary)
            .width('100%')
        }
        .width('100%')
        .padding({
          left: OfficialTokens.size.gapL,
          right: OfficialTokens.size.gapL,
          top: OfficialTokens.size.gapM,
          bottom: 0
        })

        if (this.loading) {
          this.loadingRows()
        } else if (this.failed) {
          this.timelineFailure()
        } else if (this.notes.length === 0) {
          Text('这里空着。写一句就算。')
            .id('trace.timeline.empty')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
            .padding({
              left: OfficialTokens.size.gapL,
              right: OfficialTokens.size.gapL,
              bottom: OfficialTokens.size.gapL
            })
        } else {
          ForEach(this.notes.slice(0, 3), (item: NoteListItem, index: number) => {
            this.timelineRow(item, index > 0, index)
          }, (item: NoteListItem) => item.id)
        }

        if (this.dueLine !== null) {
          this.dueRow()
        }

        if (this.dueLine === null && this.dueLetterCount > 0) {
          Text(this.dueLabel())
            .id('trace.due.letter')
            .fontSize(OfficialTokens.type.s16)
            .fontWeight(FontWeight.Medium)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textPrimary)
            .width('100%')
            .padding({
              left: OfficialTokens.size.gapL,
              right: OfficialTokens.size.gapL,
              top: 12,
              bottom: 20
            })
        }
      }
      .width('100%')
    }
  }

  /** One older record to read again; the card never ranks or recommends it. */
  @Builder
  reReadCard() {
    MediaFeatureCard({
      cardId: 'trace.reread',
      title: '重新读一条旧痕迹',
      description: this.oldNote === null ? '今天以前还没有可回看的痕迹。' : '从今天以前的内容里，选一条回看',
      actionLabel: this.oldNote === null ? '' : '回看',
      actionId: 'trace.reread.open',
      actionEnabled: this.oldNote !== null,
      onAction: () => {
        if (this.oldNote !== null) {
          this.openNote(this.oldNote as NoteListItem);
        }
      }
    })
  }

  @Builder
  moreSheet() {
    Column() {
      MoreSheet({
        pathStack: this.pathStack,
        onClose: () => {
          this.moreVisible = false;
        }
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(OfficialTokens.color.sheet)
    .borderRadius({ topLeft: OfficialTokens.radius.panel, topRight: OfficialTokens.radius.panel })
  }

  build() {
    Stack() {
      Scroll(this.listScroller) {
        Column() {
          Row() {
            Text(this.dateLabel())
              .id('trace.header.date')
              .fontSize(OfficialTokens.type.s14)
              .lineHeight(24)
              .fontColor(OfficialTokens.color.textSecondary)
          }
          .width('100%')
          .padding({
            left: OfficialTokens.metric.contentInsetVp,
            right: OfficialTokens.metric.contentInsetVp
          })
          QuickCaptureBar({
            cardId: 'trace.capture.card',
            inputId: 'trace_capture_input',
            saveId: 'trace_capture_save',
            actionLabel: '记下',
            placeholder: '此刻发生了什么',
            hint: '',
            onSaved: () => {
              this.loadNotes();
            }
          })
            .margin({
              left: OfficialTokens.metric.contentInsetVp,
              right: OfficialTokens.metric.contentInsetVp,
              top: 12
            })
          if (this.dailyLine !== null) {
            Column() {
              this.dailyLineRow()
            }
            .width('100%')
            .padding({ left: OfficialTokens.metric.contentInsetVp, right: OfficialTokens.metric.contentInsetVp })
            .margin({ top: 12 })
          }
          Column() {
            this.entryRow()
          }
          .width('100%')
          .margin({ top: 6 })
          Column() {
            this.recentCard()
          }
          .width('100%')
          .padding({ left: OfficialTokens.metric.contentInsetVp, right: OfficialTokens.metric.contentInsetVp })
          .margin({ top: 8 })
          Column() {
            this.reReadCard()
          }
          .width('100%')
          .padding({ left: OfficialTokens.metric.contentInsetVp, right: OfficialTokens.metric.contentInsetVp })
          .margin({ top: 16 })
        }
        .width('100%')
        // Bottom spacing lives in the scroll content so the last card clears the floating tab
        // bar at the scroll end while the header stays translucent.
        .padding({ bottom: this.bottomInset })
      }
      .width('100%')
      .height('100%')
      // Top padding reserves the first-row offset; a Scroll bounces on pull so rows travel under
      // the translucent title and bottom bars, matching the review and limit pages.
      .padding({ top: 58 })
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      .scrollBar(BarState.Off)
      .align(Alignment.Top)

      HdsPageHeader({
        title: term('trace')
      })
    }
    .width('100%')
    .height('100%')
    .alignContent(Alignment.Top)
    .bindSheet($$this.moreVisible, this.moreSheet(), {
      detents: [OfficialTokens.metric.mediumSheetHeight, SheetSize.LARGE],
      detentSelection: SheetSize.LARGE,
      dragBar: true,
      showClose: true,
      preferType: officialSheetType(this.getUIContext()),
      maskColor: OfficialTokens.color.mask,
      backgroundColor: OfficialTokens.color.sheet
    })
  }
}
