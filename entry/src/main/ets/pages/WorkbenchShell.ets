import { SymbolGlyphModifier, window } from '@kit.ArkUI';
import { HdsTabs, HdsTabsController, DividerMode } from '@kit.UIDesignKit';
import { bottomBarStyle, tabBarStyle } from '../theme/HdsStyle';
import { reduceMotionOn } from '../theme/MotionState';
import { OfficialTokens } from '../theme/OfficialTokens';
import { AppTheme, isDarkMode, offThemeChanged, onThemeChanged, resolveColorHex, THEME_FALLBACK, withAlpha }
  from '../theme/AppTheme';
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
const BOTTOM_BAR = bottomBarStyle();

/** Cell ids of the self-drawn capsule, in content order. */
const TAB_CELL_IDS: string[] = ['trace', 'run', 'limit', 'mine'];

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
  /** Translucent page-colour tint under the capsule blur; recomputed when the theme flips. */
  @Local barTint: ResourceColor = Color.Transparent;
  /** Drives external switches, e.g. a page-level back press returning to the trace position. */
  private controller: HdsTabsController = new HdsTabsController();
  /** Recomputed when the lexicon changes, so the bottom labels need no restart. */
  private lexiconListener: () => void = (): void => {
    this.refreshLabels();
  };
  /** Recomputes the capsule tint so light and dark modes each keep a readable bar. */
  private themeListener: () => void = (): void => {
    this.barTint = this.computeBarTint();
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
    this.barTint = this.computeBarTint();
    onThemeChanged(this.themeListener);
    this.readBottomInset();
    this.loadLexicon();
    this.applyNavPlacement();
    subscribeTabRefresh(TabKey.TRACE, this.lexiconListener);
    subscribeTabRefresh(TabKey.RUN, this.lexiconListener);
    subscribeTabRefresh(TabKey.LIMIT, this.lexiconListener);
    subscribeTabRefresh(TabKey.MINE, this.lexiconListener);
  }

  aboutToDisappear(): void {
    offThemeChanged(this.themeListener);
    unsubscribeTabRefresh(TabKey.TRACE, this.lexiconListener);
    unsubscribeTabRefresh(TabKey.RUN, this.lexiconListener);
    unsubscribeTabRefresh(TabKey.LIMIT, this.lexiconListener);
    unsubscribeTabRefresh(TabKey.MINE, this.lexiconListener);
  }

  /** Page colour at the global bottom-bar tint alpha; falls back to the mode's page hex. */
  private computeBarTint(): ResourceColor {
    const context = this.getUIContext().getHostContext();
    const pageHex = resolveColorHex(AppTheme.color.page, context);
    const base = pageHex.length > 0 ? pageHex : (isDarkMode() ? THEME_FALLBACK.pageDark : THEME_FALLBACK.page);
    return withAlpha(base, BOTTOM_BAR.tintAlpha);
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
      const rect = host.getWindowProperties().windowRect;
      const screenVp = this.getUIContext().px2vp(rect.height);
      const indicatorTop = area.bottomRect.top > 0 ? this.getUIContext().px2vp(area.bottomRect.top) : screenVp;
      const reserve = screenVp - indicatorTop;
      this.bottomInset = reserve >= 0 && reserve < screenVp ? reserve : 0;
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

  /** The design's floating capsule, drawn by the shell so its bottom gap follows the sheet. */
  @Builder
  bottomCapsule() {
    Row() {
      ForEach(TAB_CELL_IDS, (id: string, index: number) => {
        Column({ space: 2 }) {
          SymbolGlyph(this.tabIcon(index))
            .fontSize(18)
            .fontColor([this.contentIndex === index ? OfficialTokens.color.brand : OfficialTokens.color.tabIconOff])
          Text(this.tabLabel(index))
            .fontSize(12)
            .fontColor(this.contentIndex === index ? OfficialTokens.color.brand : OfficialTokens.color.tabTextOff)
            .maxLines(1)
        }
        .id(`shell.tab.${id}`)
        .layoutWeight(1)
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .accessibilityText(this.tabLabel(index))
        .onClick(() => {
          if (index === this.contentIndex) {
            requestTabTop(keyAtContentIndex(index));
            return;
          }
          this.controller.changeIndex(index);
        })
      }, (id: string) => id)
    }
    .width(this.barWidthVp)
    .height(OfficialTokens.metric.tabBarVp)
    .backdropBlur(BOTTOM_BAR.blurRadius)
    .backgroundColor(this.barTint)
    .borderRadius(OfficialTokens.metric.tabBarVp / 2)
    .clip(true)
    .margin({ bottom: 19 })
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
        .barWidth(this.sideNav ? OfficialTokens.metric.sideTabWidth : 0)
        .barHeight(this.sideNav ? '100%' : 0)
        .barBackgroundColor(this.sideNav ? OfficialTokens.color.tabBar : Color.Transparent)
        .barMode(BarMode.Fixed)
        .barOverlap(false)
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

      if (!this.sideNav) {
        this.bottomCapsule()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(OfficialTokens.color.page)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
    .onAreaChange((_oldArea: Area, _newArea: Area) => {
      this.applyNavPlacement();
    })
  }
}
