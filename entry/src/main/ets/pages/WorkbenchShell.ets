import { AppTheme } from '../theme/AppTheme';
import { curves, mediaquery, window } from '@kit.ArkUI';
import { HdsTabs, HdsTabsController, DividerMode } from '@kit.UIDesignKit';
import { tabBarStyle } from '../theme/HdsStyle';
import { reduceMotionOn } from '../theme/MotionState';
import { rootSwitchMotion, runKeyShadow } from '../theme/Motion';
import { PageBackground } from '../components/PageBackground';
import { TAB_ITEMS, TabItem, TabKey, tabItemAt, tabIndex, tabKeyAt, contentIndexFor, keyAtContentIndex } from '../navigation/TabItems';
import { LexiconStore } from '../settings/LexiconStore';
import { term } from '../settings/Terms';
import { requestTabRefresh, setActiveTab, subscribeTabRefresh, unsubscribeTabRefresh } from '../app/TabRefreshBus';
import { TraceView } from '../views/TraceView';
import { LimitView } from '../views/LimitView';
import { ROUTES } from '../navigation/Routes';
import { RUN_ENTRIES, RunEntry, runEntryLabel } from '../model/RunTemplate';
import { LG_MIN_VP, navPlacementFor } from '../theme/Breakpoints';

const BAR_HEIGHT = 56;
const RUN_KEY_SIZE = 56;
const RUN_KEY_LIFT = 12;
/** Width of the side tab strip; each cell keeps at least the 48 vp touch target. */
const SIDE_BAR_WIDTH = 64;
const TAB_MIN_WIDTH = 48;
const TAB_BAR = tabBarStyle();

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
    if (key === TabKey.RUN) {
      return $r('sys.symbol.scope');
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

  private openStart(): void {
    this.startVisible = true;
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
        .fontSize(22)
        .fontColor([index === this.activeIndex ? AppTheme.color.primary : AppTheme.color.textMuted])
      Text(this.tabLabel(index))
        .fontSize(AppTheme.font.caption)
        .fontColor(index === this.activeIndex ? AppTheme.color.primary : AppTheme.color.textMuted)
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

  /** The raised key: a short press opens the start sheet, a long press opens the author's own walks. */
  @Builder
  runKey() {
    Stack() {
      Circle({ width: RUN_KEY_SIZE, height: RUN_KEY_SIZE })
        .fill(AppTheme.color.primary)
        .shadow(this.runKeyShadowStyle())
      SymbolGlyph($r('sys.symbol.scope'))
        .fontSize(24)
        .fontColor([AppTheme.color.onPrimary])
    }
    .width(RUN_KEY_SIZE)
    .height(RUN_KEY_SIZE)
    .id('shell.runkey')
    .offset({ y: -RUN_KEY_LIFT })
    .accessibilityText(this.tabLabel(tabIndex(TabKey.RUN)))
    .onClick(() => {
      this.openStart();
    })
    .gesture(
      LongPressGesture({ repeat: false, duration: 500 })
        .onAction(() => {
          this.push(ROUTES.RUN_TEMPLATE);
        })
    )
  }

  /** Three start lines and the visible equivalent of the long press. */
  @Builder
  startSheet() {
    Column({ space: AppTheme.spacing.s12 }) {
      Text('从哪一处起手')
        .fontSize(AppTheme.font.title)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppTheme.color.text)
        .width('100%')

      ForEach(RUN_ENTRIES, (entry: RunEntry) => {
        Column({ space: AppTheme.spacing.s2 }) {
          Text(runEntryLabel(entry))
            .fontSize(AppTheme.font.bodyStrong)
            .fontWeight(FontWeight.Medium)
            .fontColor(AppTheme.color.text)
            .width('100%')
          Text(this.startHint(entry))
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
        }
        .id(`run.start.${entry}`)
        .width('100%')
        .constraintSize({ minHeight: AppTheme.spacing.touch })
        .padding(AppTheme.spacing.s12)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.md)
        .accessibilityText(runEntryLabel(entry))
        .onClick(() => {
          this.startVisible = false;
          this.push(ROUTES.REVIEW);
        })
      }, (entry: RunEntry) => entry)

      Blank()

      Text('按自己的走法开始')
        .id('run.start.template')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.primary)
        .width('100%')
        .height(AppTheme.spacing.touch)
        .textAlign(TextAlign.Center)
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
      height: 380,
      dragBar: false,
      backgroundColor: AppTheme.color.surface
    })
  }
}