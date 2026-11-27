import { AppTheme, FONT_WEIGHT, LINE_HEIGHT, sheetHex } from '../theme/AppTheme';
import { curves, mediaquery, window } from '@kit.ArkUI';
import { HdsTabs, HdsTabsController, DividerMode } from '@kit.UIDesignKit';
import { tabBarStyle } from '../theme/HdsStyle';
import { reduceMotionOn } from '../theme/MotionState';
import { rootSwitchMotion, runKeyShadow } from '../theme/Motion';
import { roleLineHeight } from '../theme/SurfaceSpec';
import { PageBackground } from '../components/PageBackground';
import { TextButton } from '../components/TextButton';
import { TAB_ITEMS, TabItem, TabKey, tabItemAt, tabIndex, tabKeyAt, contentIndexFor, keyAtContentIndex } from '../navigation/TabItems';
import { LexiconStore } from '../settings/LexiconStore';
import { term } from '../settings/Terms';
import { requestTabRefresh, setActiveTab, subscribeTabRefresh, unsubscribeTabRefresh } from '../app/TabRefreshBus';
import { TraceView } from '../views/TraceView';
import { LimitView } from '../views/LimitView';
import { ROUTES } from '../navigation/Routes';
import { RUN_ENTRIES, RunEntry, runEntryLabel } from '../model/RunTemplate';
import { LG_MIN_VP, navPlacementFor } from '../theme/Breakpoints';
import { ReviewService } from '../review';
import { ExperienceMaterial } from '../model/ExperienceMaterial';
import { PlanService } from '../plan';
import { PlanItem } from '../model/PlanItem';
import { PredictionService, PredictionListItem, todayDateString } from '../prediction';
import { PredictionStatus } from '../model/PredictionStatus';
import {
  StartCandidate,
  StartCandidates,
  actCandidates,
  candidateAt,
  claimCandidates,
  emptyStartCandidates,
  sceneCandidates
} from '../model/StartCandidates';

const BAR_HEIGHT = 56;
const RUN_KEY_SIZE = 56;
const RUN_KEY_LIFT = 12;
/** Width of the side tab strip; each cell keeps at least the 48 vp touch target. */
const SIDE_BAR_WIDTH = 64;
const TAB_MIN_WIDTH = 48;
const TAB_BAR = tabBarStyle();
/** Height of the candidate block inside a start row; two note lines plus their source. */
const START_CANDIDATE_HEIGHT = 56;
const START_ROW_HEIGHT = 108;
const START_ROWS_HEIGHT = START_ROW_HEIGHT * RUN_ENTRIES.length + AppTheme.spacing.s8 * 2;
/** Compact detent built from the sheet's own content: header, three rows, actions and template. */
const START_SHEET_COMPACT = 600;
const START_SCENE_LIMIT = 8;
const START_CHECK_SIZE = 20;

/**
 * Shell of the three root positions: trace on the left, limit on the right, and a raised run key
 * in the middle. HdsTabs renders the tab bar; the run key rides a transparent overlay above it so
 * it can rise past the bar edge without becoming a tab. The selected index is owned by the host so
 * a page-level back press can return to the trace position.
 */
@ComponentV2
export struct WorkbenchShell {
  @Require @Param pathStack: NavPathStack;
  /** Currently selected position, mirrored from the host entry page. */
  @Param activeIndex: number = 0;
  @Event onActiveChange: (index: number) => void = () => {
  };
  @Local backgroundKey: string = tabItemAt(0).backgroundKey;
  /** Height of the bottom gesture bar in vp; the bar grows by it so labels stay above it. */
  @Local bottomInset: number = 0;
  @Local tabLabels: string[] = TAB_ITEMS.map((item: TabItem): string => item.label);
  /** Whether the start sheet (R1) is open. */
  @Local startVisible: boolean = false;
  /** True while the three candidates are read, so the rows keep their names and show skeletons. */
  @Local startLoading: boolean = false;
  /** True when the candidate read failed; the three rows stay usable. */
  @Local startFailed: boolean = false;
  /** One preselected candidate per start; the change action advances each row through its own list. */
  @Local startCandidates: StartCandidates = emptyStartCandidates();
  @Local startTurn: number = 0;
  /** Content index of the two-content tab container, mirrored from the position index. */
  @Local contentIndex: number = 0;
  /** Fade-in of the content layer when the selected root position changes. */
  @Local contentOpacity: number = 1;
  @Local contentShiftVp: number = 0;
  /** Whether the root tab bar sits on the side; starts at the wide breakpoint. */
  @Local sideNav: boolean = false;
  /** Drives external switches, e.g. a page-level back press returning to the trace position. */
  private controller: HdsTabsController = new HdsTabsController();
  /** The run key is drawn on a canvas so the play mark renders without a symbol font. */
  private runCanvas: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private navListener: mediaquery.MediaQueryListener | null = null;
  private lastPushAt: number = 0;
  /** Recomputed when the lexicon changes, so the bottom labels need no restart. */
  private lexiconListener: () => void = (): void => {
    this.refreshLabels();
  };

  @Monitor('activeIndex')
  onActiveIndexChanged(): void {
    const target = contentIndexFor(tabKeyAt(this.activeIndex));
    if (target >= 0) {
      this.contentIndex = target;
      this.controller.changeIndex(target);
    }
  }

  aboutToAppear(): void {
    this.readBottomInset();
    this.loadLexicon();
    this.watchNavPlacement();
    subscribeTabRefresh(TabKey.TRACE, this.lexiconListener);
    subscribeTabRefresh(TabKey.RUN, this.lexiconListener);
    subscribeTabRefresh(TabKey.LIMIT, this.lexiconListener);
  }

  aboutToDisappear(): void {
    unsubscribeTabRefresh(TabKey.TRACE, this.lexiconListener);
    unsubscribeTabRefresh(TabKey.RUN, this.lexiconListener);
    unsubscribeTabRefresh(TabKey.LIMIT, this.lexiconListener);
    if (this.navListener !== null) {
      this.navListener.off('change');
      this.navListener = null;
    }
  }

  /** The tab bar moves to the side at the wide breakpoint and stays at the bottom below it. */
  private watchNavPlacement(): void {
    const listener = this.getUIContext().getMediaQuery().matchMediaSync(`(min-width: ${LG_MIN_VP}vp)`);
    this.applyNavPlacement(listener.matches);
    listener.on('change', (result: mediaquery.MediaQueryResult) => {
      this.applyNavPlacement(result.matches);
    });
    this.navListener = listener;
  }

  private applyNavPlacement(matches: boolean): void {
    this.sideNav = navPlacementFor(matches ? LG_MIN_VP : 0) === 'side';
  }

  /** The interface speaks the author's words from the first frame it can. */
  private async loadLexicon(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      const store = await LexiconStore.open(context);
      await store.activate();
      this.refreshLabels();
    } catch (error) {
    }
  }

  /** The root tabs are not a NavDestination, so the bottom inset is read here rather than inherited. */
  private async readBottomInset(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      const host = await window.getLastWindow(context);
      const area = host.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      const height = this.getUIContext().px2vp(area.bottomRect.height);
      this.bottomInset = height > 0 ? height : 0;
    } catch (error) {
      this.bottomInset = 0;
    }
  }

  /** Resolves a position to its verified system symbol; only symbols already used in the app appear. */
  private tabIcon(index: number): Resource {
    const key = tabKeyAt(index);
    if (key === TabKey.LIMIT) {
      return $r('sys.symbol.diagnostic_analytics');
    }
    return $r('sys.symbol.calendar');
  }

  /** Reports a new selection to the host; the guard keeps repeated taps from re-reporting. */
  private selectIndex(index: number): void {
    if (index < 0 || index >= TAB_ITEMS.length) {
      return;
    }
    if (index !== this.activeIndex) {
      this.onActiveChange(index);
    }
  }

  private applyTab(index: number): void {
    const key = tabKeyAt(index);
    setActiveTab(key);
    this.backgroundKey = tabItemAt(index).backgroundKey;
    this.playRootSwitch();
    requestTabRefresh(key);
  }

  /** The tab content snaps over; this layer fades the new position in. The tab bar duration stays frozen. */
  private playRootSwitch(): void {
    const motion = rootSwitchMotion(reduceMotionOn());
    this.contentOpacity = motion.opacityFrom;
    this.contentShiftVp = motion.translateVp;
    this.getUIContext().animateTo({
      duration: motion.durationMs,
      curve: curves.cubicBezierCurve(motion.curve[0], motion.curve[1], motion.curve[2], motion.curve[3])
    }, () => {
      this.contentOpacity = 1;
      this.contentShiftVp = 0;
    });
  }

  /** One push per screen, so a repeated tap cannot open two copies of the same page. */
  private push(route: string): void {
    const now = Date.now();
    if (now - this.lastPushAt < 600) {
      return;
    }
    this.lastPushAt = now;
    this.pathStack.pushPathByName(route, null);
  }

  /** Opens the sheet at once, then reads the three candidates behind the rows. */
  private openStart(): void {
    this.startVisible = true;
    this.startTurn = 0;
    this.startFailed = false;
    this.startCandidates = emptyStartCandidates();
    this.loadStartCandidates();
  }

  /**
   * Reads one candidate source per start with the existing services. A failing read marks the
   * error line; the rows themselves never depend on it and stay tappable.
   */
  private async loadStartCandidates(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.startLoading = false;
      this.startFailed = true;
      return;
    }
    this.startLoading = true;
    this.startFailed = false;
    try {
      const materials: ExperienceMaterial[] = await (await ReviewService.open(context))
        .recentMaterials(50);
      const planService = await PlanService.open(context);
      let planTitle: string = '';
      let planItems: PlanItem[] = [];
      const plan = await planService.primaryPlan();
      if (plan !== null) {
        planTitle = plan.title;
        const node = await planService.currentNode(plan.id);
        if (node !== null) {
          planItems = await planService.listItems(node.id);
        }
      }
      const pending: PredictionListItem[] = await (await PredictionService.open(context))
        .list(PredictionStatus.PENDING);
      this.startCandidates = {
        scene: sceneCandidates(materials, START_SCENE_LIMIT),
        act: actCandidates(planItems, planTitle),
        claim: claimCandidates(pending, todayDateString())
      };
      this.startTurn = 0;
    } catch (error) {
      this.startCandidates = emptyStartCandidates();
      this.startFailed = true;
    } finally {
      this.startLoading = false;
    }
  }

  private candidatesFor(entry: RunEntry): StartCandidate[] {
    if (entry === 'act') {
      return this.startCandidates.act;
    }
    if (entry === 'claim') {
      return this.startCandidates.claim;
    }
    return this.startCandidates.scene;
  }

  private currentCandidate(entry: RunEntry): StartCandidate | null {
    return candidateAt(this.candidatesFor(entry), this.startTurn);
  }

  private hasCandidate(entry: RunEntry): boolean {
    return this.currentCandidate(entry) !== null;
  }

  /** Every row missing at once shows the sheet-level empty copy instead of three repeats. */
  private allCandidatesMissing(): boolean {
    return this.startCandidates.scene.length === 0 &&
      this.startCandidates.act.length === 0 &&
      this.startCandidates.claim.length === 0;
  }

  /** The change action only rewrites the rows' candidates; the detent and the row heights stay put. */
  private swapCandidates(): void {
    if (this.startLoading || this.startFailed) {
      return;
    }
    this.startTurn += 1;
  }

  private candidateSource(entry: RunEntry): string {
    const candidate = this.currentCandidate(entry);
    return candidate === null ? '' : candidate.source;
  }

  private candidateDate(entry: RunEntry): string {
    const candidate = this.currentCandidate(entry);
    return candidate === null ? '' : candidate.dateNote;
  }

  private candidateText(entry: RunEntry): string {
    const candidate = this.currentCandidate(entry);
    return candidate === null ? '' : candidate.text;
  }

  /** Where each start entry begins, from blueprint §5.1. */
  private startHint(entry: RunEntry): string {
    if (entry === 'act') {
      return '从要做的那个决定起手';
    }
    if (entry === 'claim') {
      return '从一条到期判断起手';
    }
    return '从一段现场起手';
  }

  @Builder
  tabCell(index: number, cellId: string) {
    Column({ space: AppTheme.spacing.s2 }) {
      SymbolGlyph(this.tabIcon(index))
        .fontSize(24)
        .fontColor([index === this.activeIndex ? AppTheme.color.primary : AppTheme.color.inkQuiet])
      Text(this.tabLabel(index))
        .fontSize(10)
        .fontColor(index === this.activeIndex ? AppTheme.color.primary : AppTheme.color.inkQuiet)
        .maxLines(1)
    }
    .id(cellId)
    .width('100%')
    .constraintSize({ minWidth: TAB_MIN_WIDTH })
    .height(BAR_HEIGHT)
    .justifyContent(FlexAlign.Center)
    .accessibilityText(this.tabLabel(index))
    .onClick(() => {
      this.selectIndex(index);
    })
  }

  /** The author's own word for each position, refreshed whenever the lexicon changes. */
  private tabLabel(index: number): string {
    const label = this.tabLabels[index];
    return label === undefined ? tabItemAt(index).label : label;
  }

  private refreshLabels(): void {
    this.tabLabels = TAB_ITEMS.map((item: TabItem): string => term(item.key));
  }

  /** The system floating shadow when available; the frozen options otherwise, converted from vp. */
  private runKeyShadowStyle(): ShadowStyle | ShadowOptions {
    const shadow = runKeyShadow();
    if (shadow.preferredStyle === 'FLOATING_SM') {
      return ShadowStyle.OUTER_FLOATING_SM;
    }
    const options = shadow.options;
    return {
      radius: this.getUIContext().vp2px(options.radius),
      offsetX: this.getUIContext().vp2px(options.offsetX),
      offsetY: this.getUIContext().vp2px(options.offsetY),
      color: options.color
    };
  }

  /** Primary disc plus a play mark; the label sits inside the 56 vp target. */
  private drawRunKey(): void {
    const context = this.runCanvas;
    const size = RUN_KEY_SIZE;
    context.clearRect(0, 0, size, size);
    context.fillStyle = AppTheme.color.primary;
    context.beginPath();
    context.arc(size / 2, size / 2, size / 2, 0, Math.PI * 2);
    context.fill();
    context.fillStyle = AppTheme.color.onPrimary;
    context.beginPath();
    context.moveTo(size * 0.40, size * 0.22);
    context.lineTo(size * 0.40, size * 0.46);
    context.lineTo(size * 0.62, size * 0.34);
    context.closePath();
    context.fill();
  }

  /** The raised key: a short press opens the start sheet, a long press opens the author's own walks. */
  @Builder
  runKey() {
    Stack() {
      Canvas(this.runCanvas)
        .width(RUN_KEY_SIZE)
        .height(RUN_KEY_SIZE)
        .onReady(() => {
          this.drawRunKey();
        })
      Text(this.tabLabel(tabIndex(TabKey.RUN)))
        .fontSize(12)
        .fontColor(AppTheme.color.onPrimary)
        .offset({ y: 14 })
    }
    .width(RUN_KEY_SIZE)
    .height(RUN_KEY_SIZE)
    .id('shell.runkey')
    .borderRadius(RUN_KEY_SIZE / 2)
    .offset({ y: -RUN_KEY_LIFT })
    .shadow(this.runKeyShadowStyle())
    .accessibilityText(this.tabLabel(tabIndex(TabKey.RUN)))
    .onClick(() => {
      if (this.startVisible) {
        return;
      }
      this.openStart();
    })
    .gesture(
      LongPressGesture({ repeat: false, duration: 500 })
        .onAction(() => {
          this.push(ROUTES.RUN_TEMPLATE);
        })
    )
  }

  /** Candidate area: source, date and one sentence; two hairlines while the read runs. */
  @Builder
  startCandidateBlock(entry: RunEntry) {
    Column({ space: AppTheme.spacing.s2 }) {
      if (this.startLoading) {
        Row()
          .width(96)
          .height(2)
          .backgroundColor(AppTheme.color.border)
          .borderRadius(1)
        Row()
          .width(152)
          .height(2)
          .backgroundColor(AppTheme.color.border)
          .borderRadius(1)
      } else if (this.hasCandidate(entry)) {
        Row({ space: AppTheme.spacing.s6 }) {
          Text(this.candidateSource(entry))
            .id(`run.start.${entry}.source`)
            .fontSize(AppTheme.font.caption)
            .fontWeight(FONT_WEIGHT.caption)
            .lineHeight(roleLineHeight('label'))
            .fontColor(AppTheme.color.inkQuiet)
          if (this.candidateDate(entry).length > 0) {
            Text(this.candidateDate(entry))
              .fontSize(AppTheme.font.note)
              .lineHeight(roleLineHeight('note'))
              .fontColor(AppTheme.color.inkQuiet)
          }
        }
        Text(this.candidateText(entry))
          .id(`run.start.${entry}.candidate`)
          .fontSize(AppTheme.font.note)
          .lineHeight(roleLineHeight('note'))
          .fontColor(AppTheme.color.inkQuiet)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
      } else if (!this.startFailed && !this.allCandidatesMissing()) {
        Text('没有可预选的材料。')
          .fontSize(AppTheme.font.note)
          .lineHeight(roleLineHeight('note'))
          .fontColor(AppTheme.color.inkQuiet)
      }
    }
    .width('100%')
    .height(START_CANDIDATE_HEIGHT)
    .alignItems(HorizontalAlign.Start)
  }

  /** One equal start row: name, explanation and the preselected candidate; the row is the target. */
  @Builder
  startRow(entry: RunEntry) {
    Row({ space: AppTheme.spacing.s8 }) {
      Column({ space: AppTheme.spacing.s2 }) {
        Text(runEntryLabel(entry))
          .fontSize(AppTheme.font.subtitle)
          .fontWeight(FONT_WEIGHT.subtitle)
          .lineHeight(roleLineHeight('claimHeld'))
          .fontColor(AppTheme.color.ink)
          .width('100%')
        Text(this.startHint(entry))
          .fontSize(AppTheme.font.body)
          .lineHeight(roleLineHeight('body'))
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
        this.startCandidateBlock(entry)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      if (!this.startLoading && this.hasCandidate(entry)) {
        SymbolGlyph($r('sys.symbol.checkmark_circle_fill'))
          .id(`run.start.${entry}.check`)
          .fontSize(START_CHECK_SIZE)
          .fontColor([AppTheme.color.primary])
      } else {
        Row()
          .width(START_CHECK_SIZE)
          .height(START_CHECK_SIZE)
      }
    }
    .id(`run.start.${entry}`)
    .width('100%')
    .constraintSize({ minHeight: AppTheme.spacing.touch })
    .alignItems(VerticalAlign.Center)
    .accessibilityText(runEntryLabel(entry))
    .onClick(() => {
      this.startVisible = false;
      this.push(ROUTES.REVIEW);
    })
  }

  /** Title, the three equal starts, 换材料 and the visible equivalent of the long press. */
  @Builder
  startSheet() {
    Column() {
      Text('从什么地方开始')
        .fontSize(AppTheme.font.title)
        .fontWeight(FONT_WEIGHT.title)
        .lineHeight(LINE_HEIGHT.title)
        .fontColor(AppTheme.color.ink)
        .width('100%')

      Text('三个起手都一样；点哪一行就从哪里开始。')
        .fontSize(AppTheme.font.note)
        .lineHeight(roleLineHeight('note'))
        .fontColor(AppTheme.color.inkQuiet)
        .width('100%')
        .margin({ top: AppTheme.spacing.s2 })

      if (this.startFailed) {
        Text('材料没有载入，可以直接写一句现场。')
          .id('run.start.error')
          .fontSize(AppTheme.font.body)
          .lineHeight(roleLineHeight('body'))
          .fontColor(AppTheme.color.ink)
          .width('100%')
          .margin({ top: AppTheme.spacing.s8 })
      } else if (!this.startLoading && this.allCandidatesMissing()) {
        Text('没有可预选的材料。可以从一句现场开始。')
          .id('run.start.empty')
          .fontSize(AppTheme.font.note)
          .lineHeight(roleLineHeight('note'))
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
          .margin({ top: AppTheme.spacing.s8 })
      }

      List({ space: AppTheme.spacing.s8 }) {
        ForEach(RUN_ENTRIES, (entry: RunEntry) => {
          ListItem() {
            this.startRow(entry)
          }
        }, (entry: RunEntry) => entry)
      }
      .width('100%')
      .height(START_ROWS_HEIGHT)
      .margin({ top: AppTheme.spacing.s16 })
      .scrollBar(BarState.Off)

      Row({ space: AppTheme.spacing.s8 }) {
        TextButton({
          label: '换材料',
          buttonId: 'run.start.change',
          onTap: () => {
            this.swapCandidates();
          }
        })
        if (this.startFailed) {
          TextButton({
            label: '重试',
            buttonId: 'run.start.retry',
            onTap: () => {
              this.loadStartCandidates();
            }
          })
        }
      }
      .width('100%')
      .margin({ top: AppTheme.spacing.s16 })

      Blank()

      Text('按自己的走法开始')
        .id('run.start.template')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.primary)
        .width('100%')
        .height(AppTheme.spacing.touch)
        .textAlign(TextAlign.Center)
        .margin({ top: AppTheme.spacing.s16 })
        .onClick(() => {
          this.startVisible = false;
          this.push(ROUTES.RUN_TEMPLATE);
        })
    }
    .width('100%')
    .height('100%')
    .padding({
      left: AppTheme.spacing.s16,
      right: AppTheme.spacing.s16,
      top: AppTheme.spacing.s16,
      bottom: AppTheme.spacing.s24
    })
    .backgroundColor(sheetHex())
    .borderRadius({ topLeft: AppTheme.radius.sheet, topRight: AppTheme.radius.sheet })
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      PageBackground({ route: this.backgroundKey })

      Column() {
        HdsTabs({ index: this.contentIndex, controller: this.controller }) {
          TabContent() {
            Stack() {
              TraceView({ pathStack: this.pathStack })
            }
            .width('100%')
            .height('100%')
            .opacity(this.contentOpacity)
            .translate({ y: this.contentShiftVp })
          }
          .tabBar(this.tabCell(tabIndex(TabKey.TRACE), 'shell.tab.trace'))

          TabContent() {
            Stack() {
              LimitView({ pathStack: this.pathStack })
            }
            .width('100%')
            .height('100%')
            .opacity(this.contentOpacity)
            .translate({ y: this.contentShiftVp })
          }
          .tabBar(this.tabCell(tabIndex(TabKey.LIMIT), 'shell.tab.limit'))
        }
        .barPosition(this.sideNav ? BarPosition.Start : BarPosition.End)
        .barWidth(this.sideNav ? SIDE_BAR_WIDTH : '100%')
        .barHeight(TAB_BAR.barHeightVp)
        .barBackgroundColor(AppTheme.color.surface)
        .barMode(BarMode.Fixed)
        .barOverlap(false)
        .divider({
          mode: DividerMode.VISIBLE,
          style: { strokeWidth: `${TAB_BAR.dividerWidthVp}vp`, color: AppTheme.color.border }
        })
        .scrollable(TAB_BAR.scrollable)
        .animationDuration(TAB_BAR.animationDuration)
        .onChange((index: number) => {
          const position = tabIndex(keyAtContentIndex(index));
          this.applyTab(position);
          this.selectIndex(position);
        })
        .width('100%')
        .layoutWeight(1)

        Row()
          .width('100%')
          .height(this.bottomInset)
          .backgroundColor(AppTheme.color.surface)
      }
      .width('100%')
      .height('100%')
      .id('shell.bar')

      Stack({ alignContent: Alignment.Top }) {
        this.runKey()
      }
      .width('100%')
      .height(BAR_HEIGHT + this.bottomInset)
      .padding({ bottom: this.bottomInset })
      .hitTestBehavior(HitTestMode.Transparent)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppTheme.color.page)
    .bindSheet($$this.startVisible, this.startSheet(), {
      height: START_SHEET_COMPACT,
      detents: [START_SHEET_COMPACT, SheetSize.LARGE],
      detentSelection: START_SHEET_COMPACT,
      dragBar: false,
      backgroundColor: sheetHex()
    })
  }
}