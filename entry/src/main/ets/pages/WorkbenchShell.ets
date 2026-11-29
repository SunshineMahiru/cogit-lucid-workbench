import { mediaquery, SymbolGlyphModifier, window } from '@kit.ArkUI';
import { HdsTabs, HdsTabsController, DividerMode, hdsMaterial } from '@kit.UIDesignKit';
import { tabBarStyle } from '../theme/HdsStyle';
import { reduceMotionOn } from '../theme/MotionState';
import { OfficialTokens } from '../theme/OfficialTokens';
import { OfficialSkeleton } from '../components/OfficialBlocks';
import { officialSheetType } from '../components/OfficialSheets';
import { PageBackground } from '../components/PageBackground';
import { TextButton } from '../components/TextButton';
import { TAB_ITEMS, TabItem, TabKey, tabItemAt, tabIndex, tabKeyAt, contentIndexFor, keyAtContentIndex } from '../navigation/TabItems';
import { LexiconStore } from '../settings/LexiconStore';
import { term } from '../settings/Terms';
import { requestTabRefresh, setActiveTab, subscribeTabRefresh, unsubscribeTabRefresh } from '../app/TabRefreshBus';
import { requestTabTop } from '../app/TabTopBus';
import { TraceView } from '../views/TraceView';
import { ReviewHomeView } from '../views/ReviewHomeView';
import { LimitView } from '../views/LimitView';
import { MineView } from '../views/MineView';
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

const TAB_BAR = tabBarStyle();
const START_SCENE_LIMIT = 8;

/**
 * Shell of the four root positions: trace, review, limit and mine share the bottom bar equally.
 * The review position carries the way into a run on its own card; the start sheet below belongs
 * to this shell, so the three starts and their candidates stay in one place. The selected index
 * is owned by the host so a page-level back press can return to the trace position.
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
    subscribeTabRefresh(TabKey.MINE, this.lexiconListener);
  }

  aboutToDisappear(): void {
    unsubscribeTabRefresh(TabKey.TRACE, this.lexiconListener);
    unsubscribeTabRefresh(TabKey.RUN, this.lexiconListener);
    unsubscribeTabRefresh(TabKey.LIMIT, this.lexiconListener);
    unsubscribeTabRefresh(TabKey.MINE, this.lexiconListener);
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
    if (key === TabKey.RUN) {
      return $r('sys.symbol.play_fill');
    }
    if (key === TabKey.LIMIT) {
      return $r('sys.symbol.diagnostic_analytics');
    }
    if (key === TabKey.MINE) {
      return $r('sys.symbol.person_2');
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

  /** The new position fades in over the official motion length; reduce-motion snaps to the end. */
  private playRootSwitch(): void {
    if (reduceMotionOn()) {
      this.contentOpacity = 1;
      this.contentShiftVp = 0;
      return;
    }
    this.contentOpacity = 0;
    this.contentShiftVp = OfficialTokens.metric.gapVp;
    this.getUIContext().animateTo({
      duration: OfficialTokens.metric.contentFadeMs,
      curve: Curve.FastOutSlowIn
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

  /** One equal share of the bar, drawn by the platform: symbol pair, label and the frozen node id. */
  private tabCell(index: number, cellId: string): BottomTabBarStyle {
    const icon = this.tabIcon(index);
    return BottomTabBarStyle.of({
      normal: new SymbolGlyphModifier(icon)
        .fontSize(OfficialTokens.size.tabIcon)
        .fontColor([OfficialTokens.color.tabIconOff]),
      selected: new SymbolGlyphModifier(icon)
        .fontSize(OfficialTokens.size.tabIcon)
        .fontColor([OfficialTokens.color.brand])
    }, this.tabLabel(index))
      .id(cellId)
      .labelStyle({
        font: { size: OfficialTokens.size.tabLabel, weight: FontWeight.Regular },
        selectedColor: OfficialTokens.color.brand,
        unselectedColor: OfficialTokens.color.tabTextOff
      })
      .padding({ bottom: 0 });
  }

  /** The author's own word for each position, refreshed whenever the lexicon changes. */
  private tabLabel(index: number): string {
    const label = this.tabLabels[index];
    return label === undefined ? tabItemAt(index).label : label;
  }

  private refreshLabels(): void {
    this.tabLabels = TAB_ITEMS.map((item: TabItem): string => term(item.termKey));
  }

  /** Candidate area: source, date and one sentence; two official skeleton bars while the read runs. */
  @Builder
  startCandidateBlock(entry: RunEntry) {
    Column({ space: OfficialTokens.metric.tightGapVp }) {
      if (this.startLoading) {
        OfficialSkeleton({ rowCount: 2 })
      } else if (this.hasCandidate(entry)) {
        Row({ space: OfficialTokens.metric.gapVp }) {
          Text(this.candidateSource(entry))
            .id(`run.start.${entry}.source`)
            .fontSize(OfficialTokens.font.captionL)
            .fontWeight(FontWeight.Medium)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textTertiary)
          if (this.candidateDate(entry).length > 0) {
            Text(this.candidateDate(entry))
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textTertiary)
          }
        }
        Text(this.candidateText(entry))
          .id(`run.start.${entry}.candidate`)
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
      } else if (!this.startFailed && !this.allCandidatesMissing()) {
        Text('没有可预选的材料。')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
      }
    }
    .width('100%')
    .height(OfficialTokens.metric.startCandidateHeight)
    .alignItems(HorizontalAlign.Start)
  }

  /** One equal start row: name, explanation and the preselected candidate; the row is the target. */
  @Builder
  startRow(entry: RunEntry) {
    Row({ space: OfficialTokens.metric.gapVp }) {
      Column({ space: OfficialTokens.metric.tightGapVp }) {
        Text(runEntryLabel(entry))
          .fontSize(OfficialTokens.font.subtitleL)
          .fontWeight(FontWeight.Medium)
          .lineHeight(OfficialTokens.metric.lineSubtitle)
          .fontColor(OfficialTokens.color.textPrimary)
          .width('100%')
        Text(this.startHint(entry))
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
        this.startCandidateBlock(entry)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      if (!this.startLoading && this.hasCandidate(entry)) {
        SymbolGlyph($r('sys.symbol.checkmark_circle_fill'))
          .id(`run.start.${entry}.check`)
          .fontSize(OfficialTokens.metric.startCheck)
          .fontColor([OfficialTokens.color.brand])
      } else {
        Row()
          .width(OfficialTokens.metric.startCheck)
          .height(OfficialTokens.metric.startCheck)
      }
    }
    .id(`run.start.${entry}`)
    .width('100%')
    .constraintSize({ minHeight: OfficialTokens.size.touch })
    .padding({
      left: OfficialTokens.size.gapM,
      right: OfficialTokens.size.gapM,
      top: OfficialTokens.size.gapS,
      bottom: OfficialTokens.size.gapS
    })
    .backgroundColor(!this.startLoading && this.hasCandidate(entry) ?
      OfficialTokens.color.selected : Color.Transparent)
    .borderRadius(OfficialTokens.radius.small)
    .alignItems(VerticalAlign.Center)
    .accessibilityText(runEntryLabel(entry))
    .clickEffect({ level: ClickEffectLevel.LIGHT })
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
        .fontSize(OfficialTokens.size.sheetTitle)
        .fontWeight(FontWeight.Bold)
        .lineHeight(OfficialTokens.metric.lineTitle)
        .fontColor(OfficialTokens.color.sheetTitle)
        .width('100%')

      Text('三个起手都一样；点哪一行就从哪里开始。')
        .fontSize(OfficialTokens.size.sheetSubtitle)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textSecondary)
        .width('100%')
        .margin({ top: OfficialTokens.size.gapS })

      if (this.startFailed) {
        Text('材料没有载入，可以直接写一句现场。')
          .id('run.start.error')
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .width('100%')
          .margin({ top: OfficialTokens.size.gapS })
      } else if (!this.startLoading && this.allCandidatesMissing()) {
        Text('没有可预选的材料。可以从一句现场开始。')
          .id('run.start.empty')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
          .margin({ top: OfficialTokens.size.gapS })
      }

      List({ space: OfficialTokens.metric.gapVp }) {
        ForEach(RUN_ENTRIES, (entry: RunEntry) => {
          ListItem() {
            this.startRow(entry)
          }
        }, (entry: RunEntry) => entry)
      }
      .width('100%')
      .height(OfficialTokens.metric.startRowsHeight)
      .margin({ top: OfficialTokens.size.gapL })
      .scrollBar(BarState.Off)

      Row({ space: OfficialTokens.size.gapS }) {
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
      .margin({ top: OfficialTokens.size.gapL })

      Blank()

      Text('按自己的走法开始')
        .id('run.start.template')
        .fontSize(OfficialTokens.font.bodyM)
        .fontColor(OfficialTokens.color.brand)
        .width('100%')
        .height(OfficialTokens.size.touch)
        .textAlign(TextAlign.Center)
        .margin({ top: OfficialTokens.size.gapL })
        .clickEffect({ level: ClickEffectLevel.LIGHT })
        .onClick(() => {
          this.startVisible = false;
          this.push(ROUTES.RUN_TEMPLATE);
        })
    }
    .width('100%')
    .height('100%')
    .padding({
      left: OfficialTokens.size.gapL,
      right: OfficialTokens.size.gapL,
      top: OfficialTokens.size.gapL,
      bottom: OfficialTokens.size.gapL
    })
    .backgroundColor(OfficialTokens.color.sheet)
    .borderRadius({ topLeft: OfficialTokens.radius.panel, topRight: OfficialTokens.radius.panel })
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
            .padding({ bottom: this.sideNav ? 0 : 64 })
            .opacity(this.contentOpacity)
            .translate({ y: this.contentShiftVp })
          }
          .tabBar(this.tabCell(tabIndex(TabKey.TRACE), 'shell.tab.trace'))

          TabContent() {
            Stack() {
              ReviewHomeView({
                pathStack: this.pathStack,
                onStart: () => {
                  if (this.startVisible) {
                    return;
                  }
                  this.openStart();
                }
              })
            }
            .width('100%')
            .height('100%')
            .padding({ bottom: this.sideNav ? 0 : 64 })
            .opacity(this.contentOpacity)
            .translate({ y: this.contentShiftVp })
          }
          .tabBar(this.tabCell(tabIndex(TabKey.RUN), 'shell.tab.run'))

          TabContent() {
            Stack() {
              LimitView({ pathStack: this.pathStack })
            }
            .width('100%')
            .height('100%')
            .padding({ bottom: this.sideNav ? 0 : 64 })
            .opacity(this.contentOpacity)
            .translate({ y: this.contentShiftVp })
          }
          .tabBar(this.tabCell(tabIndex(TabKey.LIMIT), 'shell.tab.limit'))

          TabContent() {
            Stack() {
              MineView({ pathStack: this.pathStack })
            }
            .width('100%')
            .height('100%')
            .padding({ bottom: this.sideNav ? 0 : 64 })
            .opacity(this.contentOpacity)
            .translate({ y: this.contentShiftVp })
          }
          .tabBar(this.tabCell(tabIndex(TabKey.MINE), 'shell.tab.mine'))
        }
        .barPosition(this.sideNav ? BarPosition.Start : BarPosition.End)
        .barWidth(this.sideNav ? OfficialTokens.metric.sideTabWidth : 328)
        .barHeight(OfficialTokens.size.tabBarHeight)
        .barBackgroundColor(this.sideNav ? OfficialTokens.color.tabBar : Color.Transparent)
        .barMode(BarMode.Fixed)
        .barOverlap(!this.sideNav)
        .barFloatingStyle(this.sideNav ? undefined : {
          barSideMargin: OfficialTokens.size.gapL,
          barBottomMargin: this.bottomInset + OfficialTokens.metric.gapVp,
          barWidth: {
            smallWidth: 328,
            mediumWidth: 328,
            largeWidth: 328
          },
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.IMMERSIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        })
        .divider({
          mode: DividerMode.VISIBLE,
          style: { strokeWidth: OfficialTokens.size.hairline, color: OfficialTokens.color.divider }
        })
        .scrollable(TAB_BAR.scrollable)
        .animationDuration(TAB_BAR.animationDuration)
        .onTabBarClick((index: number) => {
          // A second tap on the active position returns that page to the top.
          if (index === this.contentIndex) {
            requestTabTop(keyAtContentIndex(index));
          }
        })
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
          .backgroundColor(this.sideNav ? OfficialTokens.color.tabBar : Color.Transparent)
      }
      .width('100%')
      .height('100%')
      .id('shell.bar')
    }
    .width('100%')
    .height('100%')
    .backgroundColor(OfficialTokens.color.page)
    .bindSheet($$this.startVisible, this.startSheet(), {
      detents: [OfficialTokens.metric.startSheetHeight, SheetSize.LARGE],
      detentSelection: OfficialTokens.metric.startSheetHeight,
      dragBar: false,
      showClose: true,
      preferType: officialSheetType(this.getUIContext()),
      maskColor: OfficialTokens.color.mask,
      backgroundColor: Color.Transparent
    })
  }
}
