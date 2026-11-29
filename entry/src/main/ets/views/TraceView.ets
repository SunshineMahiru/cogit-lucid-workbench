import { OfficialTokens } from '../theme/OfficialTokens';
import { officialSheetType } from '../components/OfficialSheets';
import { OfficialListRow, OfficialSectionTitle, OfficialSkeleton } from '../components/OfficialBlocks';
import { HdsPageHeader } from '../components/HdsPageHeader';
import { QuickCaptureBar } from '../components/QuickCaptureBar';
import { TextButton } from '../components/TextButton';
import { MoreSheet } from '../components/MoreSheet';
import { WhySheet } from '../components/WhySheet';
import { NoteListItem, QuickNoteService, securityLevelText } from '../note';
import { SecurityLevel } from '../model/SecurityLevel';
import { ROUTES } from '../navigation/Routes';
import { TabKey } from '../navigation/TabItems';
import { activeTab, subscribeTabRefresh, unsubscribeTabRefresh } from '../app/TabRefreshBus';
import { subscribeTabTop, unsubscribeTabTop } from '../app/TabTopBus';
import { GateService } from '../gate/GateService';
import { Gate, Inscription } from '../model/Gate';
import { dueGate } from '../analysis/time/GateDue';
import { firstDueLetter } from '../analysis/time/TimeGate';
import { GateEntryParams, NoteDetailParams, inscriptionDueParams } from '../navigation/RouteParams';

const TIMELINE_ROWS = 5;

/**
 * Trace root position: a large title with today's date, one sentence to write, and the last
 * five traces. Readings live on the Today page; every other entry lives in the More sheet.
 */
@ComponentV2
export struct TraceView {
  @Require @Param pathStack: NavPathStack;
  @Local notes: NoteListItem[] = [];
  @Local loading: boolean = true;
  @Local failed: boolean = false;
  /** At most one due prompt shows: a gate first, then the earliest reached letter. */
  @Local dueLine: Gate | null = null;
  @Local dueLetter: Inscription | null = null;
  @Local dueLetterCount: number = 0;
  @Local moreVisible: boolean = false;
  @Local whyVisible: boolean = false;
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
        this.loadDue();
      };
      subscribeTabRefresh(TabKey.TRACE, this.tabListener);
    }
    subscribeTabTop(TabKey.TRACE, this.topListener);
    this.loadNotes();
    this.loadDue();
  }

  aboutToDisappear(): void {
    unsubscribeTabTop(TabKey.TRACE, this.topListener);
    if (this.tabListener !== null) {
      unsubscribeTabRefresh(TabKey.TRACE, this.tabListener);
      this.tabListener = null;
    }
  }

  private async loadNotes(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.notes = [];
      this.loading = false;
      this.failed = false;
      return;
    }
    this.loading = true;
    this.failed = false;
    try {
      const service = await QuickNoteService.open(context);
      this.notes = await service.listRecentPage(TIMELINE_ROWS, 0);
    } catch (error) {
      this.notes = [];
      this.failed = true;
    } finally {
      this.loading = false;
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
      this.dueLine = null;
      this.dueLetter = null;
      this.dueLetterCount = 0;
    }
  }

  private dateLabel(): string {
    const now = new Date();
    return `${now.getMonth() + 1}.${now.getDate()}`;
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
    return this.moreVisible || this.whyVisible;
  }

  /** Today and More share one line above the timeline. */
  @Builder
  entryRow() {
    Row() {
      Text('今天')
        .id('trace.entry.today')
        .fontSize(OfficialTokens.font.bodyM)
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
        .fontSize(OfficialTokens.font.bodyM)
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
    .padding({ left: OfficialTokens.size.pageStart, right: OfficialTokens.size.pageEnd })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  dueRow() {
    Row({ space: OfficialTokens.metric.gapVp }) {
      Text(this.dueLabel())
        .fontSize(OfficialTokens.font.bodyM)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textPrimary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
      SymbolGlyph($r('sys.symbol.chevron_forward'))
        .fontSize(OfficialTokens.size.rowIcon)
        .fontColor([OfficialTokens.color.iconSecondary])
    }
    .id(this.dueLine !== null ? 'trace.gate.due' : 'trace.inscription.due')
    .width('100%')
    .constraintSize({ minHeight: OfficialTokens.size.touch })
    .padding({ left: OfficialTokens.size.pageStart, right: OfficialTokens.size.pageEnd })
    .accessibilityText(this.dueAccessibility())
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
      left: OfficialTokens.size.pageStart,
      right: OfficialTokens.size.pageEnd,
      top: OfficialTokens.size.gapL
    })
    .alignItems(HorizontalAlign.Start)
  }

  /** Row body inside the official card; the row primitive owns the card chrome and spacing. */
  @Builder
  timelineRowContent(item: NoteListItem) {
    if (item.level === SecurityLevel.SEALED) {
      // A sealed row states only that it exists, how it is held and when.
      Row({ space: OfficialTokens.metric.gapVp }) {
        SymbolGlyph($r('sys.symbol.lock'))
          .fontSize(OfficialTokens.size.rowIcon)
          .fontColor([OfficialTokens.color.textTertiary])
        Text(securityLevelText(item.level))
          .fontSize(OfficialTokens.font.captionL)
          .fontWeight(FontWeight.Medium)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
        Blank()
        Text(item.timeLabel)
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    } else {
      Row({ space: OfficialTokens.metric.gapVp }) {
        Text(item.timeLabel)
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .width(OfficialTokens.metric.timeColumnVp)
          .maxLines(1)
        Text(item.summary.length > 0 ? item.summary : item.title)
          .fontSize(OfficialTokens.font.bodyM)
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

  /** The timeline states as list items, so the whole trace page shares one scroll container. */
  @Builder
  timelineItems() {
    if (this.loading) {
      ListItem() {
        this.loadingRows()
      }
    } else if (this.failed) {
      ListItem() {
        Row({ space: OfficialTokens.metric.gapVp }) {
          Text('没有读出来。')
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textPrimary)
            .layoutWeight(1)
          TextButton({
            label: '重试',
            buttonId: 'trace.timeline.retry',
            muted: true,
            onTap: () => {
              this.loadNotes();
            }
          })
        }
        .width('100%')
        .padding({ left: OfficialTokens.size.pageStart, right: OfficialTokens.size.pageEnd })
        .alignItems(VerticalAlign.Center)
      }
    } else if (this.notes.length === 0) {
      ListItem() {
        Column() {
          Text('这里空着。写一句就算。')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
        }
        .width('100%')
        .padding(OfficialTokens.size.gapL)
        .margin({ left: OfficialTokens.size.pageStart, right: OfficialTokens.size.pageEnd })
        .backgroundColor(OfficialTokens.color.listCard)
        .borderRadius(OfficialTokens.radius.card)
        .alignItems(HorizontalAlign.Start)
      }
    } else {
      ForEach(this.notes, (item: NoteListItem) => {
        ListItem() {
          // Every row is its own white card: all four corners round, no hairline between rows.
          OfficialListRow({
            rowId: `trace.timeline.${item.id}`,
            roundTop: true,
            roundBottom: true,
            a11yText: this.rowAccessibility(item),
            onTap: () => {
              this.openNote(item);
            }
          }) {
            this.timelineRowContent(item)
          }
        }
        .padding({ left: OfficialTokens.size.pageStart, right: OfficialTokens.size.pageEnd })
      }, (item: NoteListItem) => item.id)
    }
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
    .backgroundColor(OfficialTokens.color.sheet)
    .borderRadius({ topLeft: OfficialTokens.radius.panel, topRight: OfficialTokens.radius.panel })
  }

  @Builder
  whySheet() {
    Column() {
      WhySheet()
    }
    .width('100%')
    .backgroundColor(OfficialTokens.color.sheet)
    .borderRadius({ topLeft: OfficialTokens.radius.panel, topRight: OfficialTokens.radius.panel })
  }

  build() {
    Stack() {
      Column() {
      HdsPageHeader({
        title: '痕迹',
        subtitle: this.dateLabel(),
        actionLabel: '为什么',
        actionId: 'trace.why',
        onAction: () => {
          if (this.whyVisible) {
            return;
          }
          if (this.moreVisible) {
            this.moreVisible = false;
          }
          this.whyVisible = true;
        }
      })

      List({ space: OfficialTokens.metric.gapMVp, scroller: this.listScroller }) {
        ListItem() {
          QuickCaptureBar({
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
              left: OfficialTokens.size.pageStart,
              right: OfficialTokens.size.pageEnd
            })
        }
        ListItem() {
          this.entryRow()
        }
        if (this.dueLine !== null || this.dueLetter !== null) {
          ListItem() {
            this.dueRow()
          }
        }
        ListItem() {
          Column() {
            OfficialSectionTitle({ title: '最近' })
          }
          .width('100%')
          .padding({
            left: OfficialTokens.size.pageStart,
            right: OfficialTokens.size.pageEnd,
            top: OfficialTokens.size.gapS
          })
        }
        this.timelineItems()
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ top: OfficialTokens.size.gapS, bottom: OfficialTokens.size.gapL })
      .scrollBar(BarState.Off)
      }
      .width('100%')
      .height('100%')
      .bindSheet($$this.whyVisible, this.whySheet(), {
        detents: [OfficialTokens.metric.shortSheetHeight],
        detentSelection: OfficialTokens.metric.shortSheetHeight,
        dragBar: true,
        showClose: true,
        preferType: officialSheetType(this.getUIContext()),
        maskColor: OfficialTokens.color.mask,
        backgroundColor: OfficialTokens.color.sheet
      })
    }
    .width('100%')
    .height('100%')
    .bindSheet($$this.moreVisible, this.moreSheet(), {
      detents: [OfficialTokens.metric.mediumSheetHeight, SheetSize.LARGE],
      detentSelection: OfficialTokens.metric.mediumSheetHeight,
      dragBar: true,
      showClose: true,
      preferType: officialSheetType(this.getUIContext()),
      maskColor: OfficialTokens.color.mask,
      backgroundColor: OfficialTokens.color.sheet
    })
  }
}
