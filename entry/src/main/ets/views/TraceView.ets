import { AppTheme, FONT_WEIGHT, LINE_HEIGHT } from '../theme/AppTheme';
import { mediaquery } from '@kit.ArkUI';
import { HdsTabs, DividerMode } from '@kit.UIDesignKit';
import { ROLE_LINE_HEIGHT } from '../theme/SurfaceSpec';
import { tabBarStyle } from '../theme/HdsStyle';
import { showFeedback } from '../components/Feedback';
import { TabHeader } from '../components/TabHeader';
import { QuickCaptureBar } from '../components/QuickCaptureBar';
import { NoteListView } from './NoteListView';
import { NoteDetailFace } from '../components/NoteDetailFace';
import { QuickNoteService } from '../note';
import { StatusService } from '../status';
import { formatDate } from '../analysis/time/DateTime';
import { ROUTES } from '../navigation/Routes';
import { TabKey } from '../navigation/TabItems';
import { activeTab, requestTabRefresh, subscribeTabRefresh, unsubscribeTabRefresh } from '../app/TabRefreshBus';
import { PREVIEW_WRITE_BLOCKED } from '../preview/PreviewMode';
import { AppSettings, SettingsStore, defaultAppSettings, tracePageTabs } from '../settings';
import { MetaStateStore, MonitorLevel } from '../settings/MetaStateStore';
import { RenderDensity, renderDensity } from '../analysis/meta/Density';
import { traceCountText } from '../analysis/note/TraceCount';
import { dueGate } from '../analysis/time/GateDue';
import { firstDueLetter } from '../analysis/time/TimeGate';
import { GateService } from '../gate/GateService';
import { Gate, Inscription } from '../model/Gate';
import { GateEntryParams, NoteDetailParams, inscriptionDueParams } from '../navigation/RouteParams';
import { GRID_BREAKPOINTS, LG_MIN_VP, splitSpansFor, traceRowAction } from '../theme/Breakpoints';

const SCORE_STEPS: number[] = [0, 1, 2, 3, 4];
const MONTH_LABELS: string[] = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '10', '11', '12'];
const YEAR_COLUMNS = '1fr 1fr 1fr 1fr 1fr 1fr 1fr 1fr 1fr 1fr 1fr 1fr';
const CELL_HEIGHT = 18;

/**
 * Trace root position: the first screen is the action. A one-line input and two self-ratings sit
 * below the timeline, so a trace is saved without leaving the screen. The page tabs switch to the
 * year calendar and to the rings.
 */
@ComponentV2
export struct TraceView {
  @Require @Param pathStack: NavPathStack;
  @Local pageTab: number = 0;
  /** Free mode: the input keeps what is written and produces nothing. */
  @Local freeMode: boolean = false;
  @Local refreshToken: number = 0;
  @Local todayFunction: number | null = null;
  @Local todayPleasure: number | null = null;
  @Local traceYear: number = new Date().getFullYear();
  @Local yearDensity: number[] = [];
  @Local saving: boolean = false;
  @Local settings: AppSettings = defaultAppSettings();
  @Local monitorLevel: MonitorLevel = 'full';
  @Local noReasonMode: boolean = false;
  /** Live note roots; negative means the count could not be read. */
  @Local traceCount: number = -1;
  /** The one gate the timeline may point at; null when nothing is due. */
  @Local dueLine: Gate | null = null;
  /** The one reached letter the timeline may point at; null when nothing is due. */
  @Local dueLetter: Inscription | null = null;
  @Local dueLetterCount: number = 0;
  /** Wide windows show the row beside the timeline; narrow windows keep the full page push. */
  @Local splitWide: boolean = false;
  @Local selectedNoteId: string = '';
  private tabListener: (() => void) | null = null;
  private splitListener: mediaquery.MediaQueryListener | null = null;
  private lastPushAt: number = 0;

  aboutToAppear(): void {
    this.watchTraceSplit();
    if (this.tabListener === null) {
      this.tabListener = () => {
        if (activeTab() !== TabKey.TRACE) {
          return;
        }
        this.refreshToken += 1;
        this.loadToday();
        this.loadYear();
        this.loadSettings();
this.loadMonitorAndCount();
        this.loadDueGates();
      };
      subscribeTabRefresh(TabKey.TRACE, this.tabListener);
    }
    this.loadToday();
    this.loadYear();
    this.loadSettings();
    this.loadMonitorAndCount();
    this.loadDueGates();
  }

  aboutToDisappear(): void {
    if (this.tabListener !== null) {
      unsubscribeTabRefresh(TabKey.TRACE, this.tabListener);
      this.tabListener = null;
    }
    if (this.splitListener !== null) {
      this.splitListener.off('change');
      this.splitListener = null;
    }
  }

  /** The two-column timeline follows the same 840 vp boundary as the shell. */
  private watchTraceSplit(): void {
    const listener = this.getUIContext().getMediaQuery().matchMediaSync(`(min-width: ${LG_MIN_VP}vp)`);
    this.applyTraceSplit(listener.matches);
    listener.on('change', (result: mediaquery.MediaQueryResult) => {
      this.applyTraceSplit(result.matches);
    });
    this.splitListener = listener;
  }

  private applyTraceSplit(matches: boolean): void {
    this.splitWide = traceRowAction(matches ? LG_MIN_VP : 0) === 'inline';
  }

  private density(): RenderDensity {
    return renderDensity(this.monitorLevel, this.noReasonMode);
  }

  /** The stored strength decides the count; a failed read leaves only the node out. */
  private async loadMonitorAndCount(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      const store = await MetaStateStore.open(context);
      const meta = await store.load();
      this.monitorLevel = meta.monitorLevel;
      this.noReasonMode = meta.noReasonMode;
    } catch (error) {
      this.monitorLevel = 'full';
      this.noReasonMode = false;
    }
    if (!this.density().traceCount) {
      this.traceCount = -1;
      return;
    }
    try {
      const service = await QuickNoteService.open(context);
      this.traceCount = await service.countVisible();
    } catch (error) {
      this.traceCount = -1;
    }
  }

  /** Gates feed the timeline's due line; a failed read hides only that line. */
  private async loadDueGates(): Promise<void> {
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

  private async loadSettings(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      const store = await SettingsStore.open(context);
      this.settings = await store.load();
      if (!this.settings.freeThinkEnabled) {
        this.freeMode = false;
      }
      if (!this.settings.ringsEnabled && this.pageTab >= 2) {
        this.pageTab = 0;
      }
    } catch (error) {
    }
  }

  private async loadToday(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      const service = await StatusService.open(context);
      const record = await service.findRecord(formatDate(Date.now()));
      this.todayFunction = record === null ? null : record.functionScore ?? null;
      this.todayPleasure = record === null ? null : record.pleasureScore ?? null;
    } catch (error) {
      this.todayFunction = null;
      this.todayPleasure = null;
    }
  }

  /** One count per day of the current year, laid out month by month. */
  private async loadYear(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    const now = Date.now();
    const year = new Date(now).getFullYear();
    this.traceYear = year;
    if (context === undefined) {
      this.yearDensity = [];
      return;
    }
    try {
      const service = await QuickNoteService.open(context);
      const start = new Date(year, 0, 1).getTime();
      const end = new Date(year + 1, 0, 1).getTime();
      const stamps = await service.timestampsBetween(start, end);
      const density: number[] = [];
      for (let index = 0; index < 372; index += 1) {
        density.push(0);
      }
      for (const stamp of stamps) {
        const day = new Date(stamp);
        const slot = day.getMonth() * 31 + day.getDate() - 1;
        if (slot >= 0 && slot < 372) {
          density[slot] = density[slot] + 1;
        }
      }
      this.yearDensity = density;
    } catch (error) {
      this.yearDensity = [];
    }
  }

  private densityAt(month: number, day: number): number {
    const slot = month * 31 + day - 1;
    if (slot < 0 || slot >= this.yearDensity.length) {
      return 0;
    }
    return this.yearDensity[slot];
  }

  private densityColor(month: number, day: number): ResourceColor {
    const count = this.densityAt(month, day);
    if (count === 0) {
      return AppTheme.color.heatEmpty;
    }
    if (count === 1) {
      return AppTheme.color.heatLow;
    }
    if (count === 2) {
      return AppTheme.color.heatMid;
    }
    return AppTheme.color.heatHigh;
  }

  private daysInMonth(month: number): number {
    return new Date(this.traceYear, month + 1, 0).getDate();
  }

  private isSelected(kind: string, step: number): boolean {
    const current = kind === 'function' ? this.todayFunction : this.todayPleasure;
    return current === step;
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

  /** Carries both ids so the gate page can locate the reached letter instead of stopping at the list. */
  private openDueLetter(letter: Inscription): void {
    const now = Date.now();
    if (now - this.lastPushAt < 600) {
      return;
    }
    this.lastPushAt = now;
    const params: GateEntryParams = inscriptionDueParams(letter);
    this.pathStack.pushPathByName(ROUTES.GATE, params);
  }

  /** The complete detail keeps every editing path; the side face only reports the row. */
  private openFullDetail(): void {
    if (this.selectedNoteId.length === 0) {
      return;
    }
    const now = Date.now();
    if (now - this.lastPushAt < 600) {
      return;
    }
    this.lastPushAt = now;
    const params: NoteDetailParams = { noteId: this.selectedNoteId };
    this.pathStack.pushPathByName(ROUTES.NOTE_DETAIL, params);
  }

  private afterCapture(): void {
    this.refreshToken += 1;
    this.loadYear();
    requestTabRefresh(TabKey.LIMIT);
  }

  /** One tap on one cell; tapping the same cell again clears the rating, which is not zero. */
  private async rate(kind: 'function' | 'pleasure', step: number): Promise<void> {
    if (this.saving) {
      return;
    }
    const current = kind === 'function' ? this.todayFunction : this.todayPleasure;
    const next = current === step ? null : step;
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      showFeedback(this.getUIContext(), PREVIEW_WRITE_BLOCKED);
      return;
    }
    this.saving = true;
    if (kind === 'function') {
      this.todayFunction = next;
    } else {
      this.todayPleasure = next;
    }
    try {
      const service = await StatusService.open(context);
      await service.rateToday(kind, next);
      requestTabRefresh(TabKey.LIMIT);
    } catch (error) {
      if (kind === 'function') {
        this.todayFunction = current;
      } else {
        this.todayPleasure = current;
      }
      showFeedback(this.getUIContext(), '读数没有存上，请重试');
    } finally {
      this.saving = false;
    }
  }

  @Builder
  linkText(label: string, entryId: string, route: string) {
    Row() {
      Text(label)
        .fontSize(AppTheme.font.caption)
        .lineHeight(ROLE_LINE_HEIGHT.label)
        .fontColor(AppTheme.color.primary)
    }
    .id(entryId)
    .height(AppTheme.spacing.touch)
    .alignItems(VerticalAlign.Center)
    .accessibilityText(label)
    .onClick(() => {
      this.open(route);
    })
  }

  /** The timeline's own entries: past runs, what was let go, and the free mode of the input. */
  @Builder
  timelineLinks() {
    Row({ space: AppTheme.spacing.s16 }) {
      this.linkText('对话', 'trace.entry.chat', ROUTES.CHAT)
      this.linkText('复盘历史', 'trace.entry.review_history', ROUTES.REVIEW_HISTORY)
      this.linkText('已放下', 'trace.entry.let_go', ROUTES.LET_GO)
      if (this.settings.freeThinkEnabled) {
        Text('随便想想')
          .id('trace.mode.free')
          .fontSize(AppTheme.font.caption)
          .fontColor(this.freeMode ? AppTheme.color.primaryDeep : AppTheme.color.textMuted)
          .height(AppTheme.spacing.touchMin)
          .accessibilityText('随便想想')
          .onClick(() => {
            this.freeMode = !this.freeMode;
          })
      }
    }
    .width('100%')
    .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16 })
  }

  /** One line, no badge: the timeline points at the open gate when its day has come. */
  @Builder
  dueGateRow(gate: Gate) {
    Row({ space: AppTheme.spacing.s8 }) {
      Text(`门『${gate.question}』已到可结论时间`)
        .fontSize(AppTheme.font.body)
        .fontWeight(FontWeight.Regular)
        .fontColor(AppTheme.color.ink)
        .layoutWeight(1)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      SymbolGlyph($r('sys.symbol.chevron_forward'))
        .fontSize(16)
        .fontColor([AppTheme.color.inkQuiet])
    }
    .id('trace.gate.due')
    .width('100%')
    .constraintSize({ minHeight: AppTheme.spacing.touchMin })
    .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16 })
    .accessibilityText(`门${gate.question}已到可结论时间`)
    .onClick(() => {
      this.openGate(gate);
    })
  }

  /** One line, no badge: a reached letter the author can open, read and answer. */
  @Builder
  dueInscriptionRow(letter: Inscription) {
    Row({ space: AppTheme.spacing.s8 }) {
      Text(this.dueLetterCount > 1 ? `有 ${this.dueLetterCount} 封到期的刻字` : '有一封到期的刻字')
        .fontSize(AppTheme.font.body)
        .fontWeight(FontWeight.Regular)
        .fontColor(AppTheme.color.ink)
        .layoutWeight(1)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      SymbolGlyph($r('sys.symbol.chevron_forward'))
        .fontSize(16)
        .fontColor([AppTheme.color.inkQuiet])
    }
    .id('trace.inscription.due')
    .width('100%')
    .constraintSize({ minHeight: AppTheme.spacing.touchMin })
    .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16 })
    .accessibilityText(this.dueLetterCount > 1 ?
      `有 ${this.dueLetterCount} 封到期的刻字` : '有一封到期的刻字')
    .onClick(() => {
      this.openDueLetter(letter);
    })
  }

  private tabs(): string[] {
    return tracePageTabs(this.settings.ringsEnabled);
  }

  @Builder
  pageTabCell(label: string, index: number) {
    Column({ space: AppTheme.spacing.s4 }) {
      Text(label)
        .fontSize(AppTheme.font.caption)
        .fontWeight(FONT_WEIGHT.caption)
        .lineHeight(ROLE_LINE_HEIGHT.label)
        .fontColor(this.pageTab === index ? AppTheme.color.ink : AppTheme.color.inkQuiet)
      Row()
        .width(20)
        .height(2)
        .borderRadius(1)
        .backgroundColor(this.pageTab === index ? AppTheme.color.primary : Color.Transparent)
    }
    .id(index === 0 ? 'trace.tab.timeline' : (index === 1 ? 'trace.tab.calendar' : 'trace.tab.rings'))
    .width('100%')
    .height(AppTheme.spacing.touch)
    .borderRadius(AppTheme.radius.control)
    .justifyContent(FlexAlign.Center)
    .accessibilityText(label)
  }

  @Builder
  pageTabs() {
    HdsTabs({ index: this.pageTab }) {
      TabContent() {
        Column()
      }
      .tabBar(this.pageTabCell(this.tabs()[0], 0))

      TabContent() {
        Column()
      }
      .tabBar(this.pageTabCell(this.tabs()[1], 1))

      if (this.tabs().length > 2) {
        TabContent() {
          Column()
        }
        .tabBar(this.pageTabCell(this.tabs()[2], 2))
      }
    }
    .barPosition(BarPosition.Start)
    .barMode(BarMode.Fixed)
    .barHeight(AppTheme.spacing.touch)
    .barBackgroundColor(AppTheme.color.surface)
    .barOverlap(false)
    .scrollable(tabBarStyle().scrollable)
    .animationDuration(tabBarStyle().animationDuration)
    .divider({ mode: DividerMode.NONE })
    .onChange((index: number) => {
      this.pageTab = index;
    })
    .width('100%')
    .height(AppTheme.spacing.touch)
  }

  @Builder
  scoreCell(kind: 'function' | 'pleasure', step: number) {
    Row({ space: AppTheme.spacing.s2 }) {
      Text(`${step}`)
        .fontSize(AppTheme.font.reading)
        .fontWeight(FONT_WEIGHT.reading)
        .lineHeight(LINE_HEIGHT.reading)
        .fontColor(this.isSelected(kind, step) ? AppTheme.color.primary : AppTheme.color.ink)
      if (this.isSelected(kind, step)) {
        SymbolGlyph($r('sys.symbol.checkmark_circle_fill'))
          .fontSize(14)
          .fontColor([AppTheme.color.primary])
      }
    }
    .id(`trace.rate.${kind}.${step}`)
    .width('100%')
    .height(AppTheme.spacing.touch)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(this.isSelected(kind, step) ? AppTheme.color.tint : Color.Transparent)
    .borderRadius(AppTheme.radius.control)
    .accessibilityText(`${kind === 'function' ? '功能' : '愉悦'} ${step}`)
    .onClick(() => {
      this.rate(kind, step);
    })
  }

  /** Two rows of five cells on the page itself: a reading has no container. */
  @Builder
  todayReading() {
    Grid() {
      GridItem() {
        Text('功能')
          .fontSize(AppTheme.font.caption)
          .fontWeight(FONT_WEIGHT.caption)
          .lineHeight(ROLE_LINE_HEIGHT.label)
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
      }
      ForEach(SCORE_STEPS, (step: number) => {
        GridItem() {
          this.scoreCell('function', step)
        }
      }, (step: number) => `function_${step}`)

      GridItem() {
        Text('愉悦')
          .fontSize(AppTheme.font.caption)
          .fontWeight(FONT_WEIGHT.caption)
          .lineHeight(ROLE_LINE_HEIGHT.label)
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
      }
      ForEach(SCORE_STEPS, (step: number) => {
        GridItem() {
          this.scoreCell('pleasure', step)
        }
      }, (step: number) => `pleasure_${step}`)
    }
    .columnsTemplate('1.2fr 1fr 1fr 1fr 1fr 1fr')
    .rowsTemplate('1fr 1fr')
    .columnsGap(AppTheme.spacing.s4)
    .rowsGap(AppTheme.spacing.s6)
    .width('100%')
    .height(102)
    .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16, top: AppTheme.spacing.s16 })
  }

  @Builder
  captureBlock() {
    Column() {
      QuickCaptureBar({
        inputId: 'trace_capture_input',
        saveId: 'trace_capture_save',
        unproductive: this.freeMode,
        placeholder: this.freeMode ? '随便想想，不产出任何东西' : '此刻发生了什么',
        hint: this.freeMode ? '写下的字留在这里，不算完成任何事。' :
          '一句现场、一种感受、一个身体信号都可以。不必解释。',
        onSaved: () => {
          this.afterCapture();
        }
      })
    }
    .width('100%')
    .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16, bottom: AppTheme.spacing.s8 })
  }

  @Builder
  calendarTab() {
    Scroll() {
      Column({ space: AppTheme.spacing.s6 }) {
        Text(`${this.traceYear} 年的痕迹`)
          .fontSize(AppTheme.font.bodyStrong)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppTheme.color.text)
          .width('100%')
        Text('一天一格，格子的深浅是那天的记录条数。')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
        this.linkText('这一周的结算', 'trace.entry.weekly', ROUTES.REVIEW_WEEKLY)

        Grid() {
          ForEach(MONTH_LABELS, (label: string) => {
            GridItem() {
              Text(label)
                .fontSize(AppTheme.font.caption)
                .fontWeight(FONT_WEIGHT.caption)
                .lineHeight(ROLE_LINE_HEIGHT.label)
                .fontColor(AppTheme.color.inkQuiet)
                .width('100%')
                .textAlign(TextAlign.Center)
            }
          }, (label: string) => `month_${label}`)

          ForEach(this.yearCells(), (cell: YearCell) => {
            GridItem() {
              if (cell.day <= cell.days) {
                Text('')
                  .width('100%')
                  .height(CELL_HEIGHT)
                  .backgroundColor(this.densityColor(cell.month, cell.day))
                  .borderRadius(2)
              }
            }
          }, (cell: YearCell) => `${cell.month}_${cell.day}`)
        }
        .columnsTemplate(YEAR_COLUMNS)
        .rowsGap(2)
        .columnsGap(2)
        .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({
        left: AppTheme.spacing.s16,
        right: AppTheme.spacing.s16,
        top: AppTheme.spacing.s4,
        bottom: AppTheme.spacing.s24
      })
    }
    .width('100%')
    .layoutWeight(1)
    .scrollBar(BarState.Auto)
    .align(Alignment.Top)
  }

  /** Twelve months of thirty-one slots; a slot past the month's last day stays blank. */
  private yearCells(): YearCell[] {
    const cells: YearCell[] = [];
    for (let month = 0; month < 12; month += 1) {
      const days = this.daysInMonth(month);
      for (let day = 1; day <= 31; day += 1) {
        cells.push({ month: month, day: day, days: days });
      }
    }
    return cells;
  }

  @Builder
  ringsTab() {
    Column({ space: AppTheme.spacing.s12 }) {
      Text('年轮')
        .fontSize(AppTheme.font.bodyStrong)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppTheme.color.text)
        .width('100%')
      Text(`${this.traceYear} 年共 ${this.recordedDays()} 天有记录。年轮把一年画成同心圆，一圈一周。`)
        .fontSize(AppTheme.font.caption)
        .lineHeight(ROLE_LINE_HEIGHT.label)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
      Text('打开年轮')
        .id('trace.entry.rings')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.primary)
        .width('100%')
        .height(AppTheme.spacing.touch)
        .textAlign(TextAlign.Center)
        .backgroundColor(AppTheme.color.surface)
        .borderRadius(AppTheme.radius.md)
        .onClick(() => {
          this.open(ROUTES.YEAR_RINGS);
        })
      Text('我的')
        .id('trace.entry.mine')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.primary)
        .width('100%')
        .height(AppTheme.spacing.touch)
        .textAlign(TextAlign.Center)
        .backgroundColor(AppTheme.color.surface)
        .borderRadius(AppTheme.radius.md)
        .onClick(() => {
          this.open(ROUTES.MINE);
        })
    }
    .width('100%')
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Start)
    .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16, top: AppTheme.spacing.s4 })
  }

  private recordedDays(): number {
    let days = 0;
    for (const count of this.yearDensity) {
      if (count > 0) {
        days += 1;
      }
    }
    return days;
  }

  build() {
    Column() {
      TabHeader({ title: '痕迹' })

      this.pageTabs()

      if (this.pageTab === 0) {
        GridRow({
          columns: 12,
          gutter: { x: AppTheme.spacing.s12, y: AppTheme.spacing.s12 },
          breakpoints: { value: GRID_BREAKPOINTS }
        }) {
          GridCol({ span: splitSpansFor('trace').left }) {
            Column() {
              this.todayReading()
              this.timelineLinks()
              if (this.density().traceCount && this.traceCount >= 0) {
                Text(traceCountText(this.traceCount))
                  .id('trace.count')
                  .fontSize(AppTheme.font.note)
                  .fontWeight(FontWeight.Regular)
                  .fontColor(AppTheme.color.inkFaint)
                  .width('100%')
                  .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16 })
              }
              if (this.dueLine !== null) {
                this.dueGateRow(this.dueLine as Gate)
              }
              if (this.density().inscriptionDue && this.dueLetter !== null) {
                this.dueInscriptionRow(this.dueLetter as Inscription)
              }
              NoteListView({
                pathStack: this.pathStack,
                refreshToken: this.refreshToken,
                initialFilter: '',
                showFab: false,
                bareEmptyLine: '这里空着。写一句就算。',
                inlineSelect: this.splitWide,
                onInlineSelect: (noteId: string) => {
                  this.selectedNoteId = noteId;
                }
              })
                .layoutWeight(1)
            }
            .id('trace.split.left')
            .width('100%')
            .height('100%')
          }
          if (this.splitWide) {
            GridCol({ span: splitSpansFor('trace').right }) {
              NoteDetailFace({
                noteId: this.selectedNoteId,
                onOpenFull: () => {
                  this.openFullDetail();
                }
              })
            }
          }
        }
        .width('100%')
        .layoutWeight(1)
      } else if (this.pageTab === 1) {
        this.calendarTab()
      } else {
        this.ringsTab()
      }

      this.captureBlock()
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Transparent)
  }
}

/** One calendar slot: a month, a day, and how many days that month actually has. */
interface YearCell {
  month: number;
  day: number;
  days: number;
}