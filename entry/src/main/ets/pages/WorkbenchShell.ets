import { SymbolGlyphModifier, window } from '@kit.ArkUI';
import { HdsTabs, HdsTabsController, DividerMode, hdsMaterial } from '@kit.UIDesignKit';
import { tabBarStyle } from '../theme/HdsStyle';
import { reduceMotionOn } from '../theme/MotionState';
import { OfficialTokens } from '../theme/OfficialTokens';
import { PageBackground } from '../components/PageBackground';
import { TAB_ITEMS, TabItem, TabKey, tabItemAt, tabIndex, tabKeyAt, contentIndexFor, keyAtContentIndex } from '../navigation/TabItems';
import { LexiconStore } from '../settings/LexiconStore';
import { term } from '../settings/Terms';
import { requestTabRefresh, setActiveTab, subscribeTabRefresh, unsubscribeTabRefresh } from '../app/TabRefreshBus';
import { requestTabTop } from '../app/TabTopBus';
import { TraceView } from '../views/TraceView';
import { ReviewHomeView } from '../views/ReviewHomeView';
import { LimitView } from '../views/LimitView';
import { MineView } from '../views/MineView';
import { floatingTabInset, LG_MIN_VP, navPlacementFor } from '../theme/Breakpoints';
import { windowBand } from '../theme/WindowMetrics';

const TAB_BAR = tabBarStyle();

/**
 * Shell of the four root positions: trace, review, limit and mine share the bottom bar equally.
 * Each position owns its page; the selected index is owned by the host so a page-level back press
 * can return to the trace position.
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
  /** Floating capsule width: the window width minus the design's 16 vp side margins. */
  @Local barWidthVp: number = 328;
  @Local tabLabels: string[] = TAB_ITEMS.map((item: TabItem): string => item.label);
  /** Content index of the two-content tab container, mirrored from the position index. */
  @Local contentIndex: number = 0;
  /** Fade-in of the content layer when the selected root position changes. */
  @Local contentOpacity: number = 1;
  @Local contentShiftVp: number = 0;
  /** Whether the root tab bar sits on the side; starts at the wide breakpoint. */
  @Local sideNav: boolean = false;
  /** Drives external switches, e.g. a page-level back press returning to the trace position. */
  private controller: HdsTabsController = new HdsTabsController();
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
    this.applyNavPlacement();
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
  }

  /** The tab bar moves to the side at the large band; the band is read from the live window. */
  private applyNavPlacement(): void {
    const band = windowBand(this.getUIContext());
    this.sideNav = navPlacementFor(band === 'lg' ? LG_MIN_VP : 0) === 'side';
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
      const rect = host.getWindowProperties().windowRect;
      const width = this.getUIContext().px2vp(rect.width);
      this.barWidthVp = width > 64 ? width - 32 : 328;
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

  /** One equal share of the bar, drawn by the platform: symbol pair, label and the frozen node id. */
  private tabCell(index: number, cellId: string): BottomTabBarStyle {
    const icon = this.tabIcon(index);
    return BottomTabBarStyle.of({
      normal: new SymbolGlyphModifier(icon)
        .fontSize(18)
        .fontColor([OfficialTokens.color.tabIconOff]),
      selected: new SymbolGlyphModifier(icon)
        .fontSize(18)
        .fontColor([OfficialTokens.color.brand])
    }, this.tabLabel(index))
      .id(cellId)
      .labelStyle({
        font: { size: 12, weight: FontWeight.Regular },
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

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      PageBackground({ route: this.backgroundKey })

      Column() {
        HdsTabs({ index: this.contentIndex, controller: this.controller }) {
          TabContent() {
            Stack() {
              TraceView({
                pathStack: this.pathStack,
                bottomInset: floatingTabInset(this.sideNav ? LG_MIN_VP : 0)
              })
            }
            .width('100%')
            .height('100%')
            .opacity(this.contentOpacity)
            .translate({ y: this.contentShiftVp })
          }
          .tabBar(this.tabCell(tabIndex(TabKey.TRACE), 'shell.tab.trace'))

          TabContent() {
            Stack() {
              ReviewHomeView({
                pathStack: this.pathStack,
                bottomInset: floatingTabInset(this.sideNav ? LG_MIN_VP : 0)
              })
            }
            .width('100%')
            .height('100%')
            .opacity(this.contentOpacity)
            .translate({ y: this.contentShiftVp })
          }
          .tabBar(this.tabCell(tabIndex(TabKey.RUN), 'shell.tab.run'))

          TabContent() {
            Stack() {
              LimitView({
                pathStack: this.pathStack,
                bottomInset: floatingTabInset(this.sideNav ? LG_MIN_VP : 0)
              })
            }
            .width('100%')
            .height('100%')
            .opacity(this.contentOpacity)
            .translate({ y: this.contentShiftVp })
          }
          .tabBar(this.tabCell(tabIndex(TabKey.LIMIT), 'shell.tab.limit'))

          TabContent() {
            Stack() {
              MineView({
                pathStack: this.pathStack,
                bottomInset: floatingTabInset(this.sideNav ? LG_MIN_VP : 0)
              })
            }
            .width('100%')
            .height('100%')
            .opacity(this.contentOpacity)
            .translate({ y: this.contentShiftVp })
          }
          .tabBar(this.tabCell(tabIndex(TabKey.MINE), 'shell.tab.mine'))
        }
        .barPosition(this.sideNav ? BarPosition.Start : BarPosition.End)
        .barWidth(this.sideNav ? OfficialTokens.metric.sideTabWidth : this.barWidthVp)
        .barHeight(OfficialTokens.metric.tabBarVp)
        .barBackgroundColor(this.sideNav ? OfficialTokens.color.tabBar : Color.Transparent)
        .barMode(BarMode.Fixed)
        .barOverlap(!this.sideNav)
        .barFloatingStyle(this.sideNav ? undefined : {
          barSideMargin: OfficialTokens.size.gapL,
          barBottomMargin: this.bottomInset + 19,
          barWidth: {
            smallWidth: this.barWidthVp,
            mediumWidth: this.barWidthVp,
            largeWidth: this.barWidthVp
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
    .onAreaChange((_oldArea: Area, _newArea: Area) => {
      this.applyNavPlacement();
    })
  }
}
