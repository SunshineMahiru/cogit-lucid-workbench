import { AppTheme } from '../theme/AppTheme';
import { window } from '@kit.ArkUI';
import { PageBackground } from '../components/PageBackground';
import { TAB_ITEMS, TabItem, TabKey, tabItemAt, tabIndex, tabKeyAt } from '../navigation/TabItems';
import { LexiconStore } from '../settings/LexiconStore';
import { term } from '../settings/Terms';
import { requestTabRefresh, setActiveTab } from '../app/TabRefreshBus';
import { WorkbenchView } from '../views/WorkbenchView';
import { MineView } from '../views/MineView';
import { LogsView } from '../views/LogsView';
import { DrawerView } from '../views/DrawerView';
import { PredictionTabView } from '../views/PredictionTabView';

/**
 * Shell of the five main tabs: the bottom bar stays visible, switching replaces the content
 * without any horizontal slide, and pushed pages cover the whole screen because Navigation lives
 * outside this component. The selected index is owned by the host so a page-level back press can
 * return to the workbench tab.
 */
@ComponentV2
export struct WorkbenchShell {
  @Require @Param pathStack: NavPathStack;
  /** Currently selected tab, mirrored from the host entry page. */
  @Param activeIndex: number = 0;
  @Event onActiveChange: (index: number) => void = () => {
  };
  @Local backgroundKey: string = tabItemAt(0).backgroundKey;
  /** Height of the bottom gesture bar in vp; the tab bar grows by it so labels stay above it. */
  @Local bottomInset: number = 0;
  @Local tabLabels: string[] = TAB_ITEMS.map((item: TabItem): string => item.label);
  /** Drives external switches, e.g. a page-level back press returning to the workbench. */
  private controller: TabsController = new TabsController();

  @Monitor('activeIndex')
  onActiveIndexChanged(): void {
    this.controller.changeIndex(this.activeIndex);
  }

  aboutToAppear(): void {
    this.readBottomInset();
    this.loadLexicon();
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

  /** Resolves a tab to its verified system symbol; only symbols already used in the app appear. */
  private tabIcon(index: number): Resource {
    const key = tabKeyAt(index);
    if (key === TabKey.LOGS) {
      return $r('sys.symbol.calendar');
    }
    if (key === TabKey.PREDICTION) {
      return $r('sys.symbol.scope');
    }
    if (key === TabKey.DRAWER) {
      return $r('sys.symbol.diagnostic_analytics');
    }
    if (key === TabKey.MINE) {
      return $r('sys.symbol.person_2');
    }
    return $r('sys.symbol.house');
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

  /** Switches to another tab from inside a view, e.g. a module card on the workbench. */
  private switchTab(key: TabKey): void {
    const index = tabIndex(key);
    if (index === this.activeIndex) {
      return;
    }
    setActiveTab(key);
    this.onActiveChange(index);
  }

  private applyTab(index: number): void {
    const key = tabKeyAt(index);
    setActiveTab(key);
    this.backgroundKey = tabItemAt(index).backgroundKey;
    requestTabRefresh(key);
  }

  @Builder
  tabBarItem(index: number) {
    Column({ space: AppTheme.spacing.s2 }) {
      SymbolGlyph(this.tabIcon(index))
        .fontSize(22)
        .fontColor([index === this.activeIndex ? AppTheme.color.primary : AppTheme.color.textMuted])
      Text(this.tabLabel(index))
        .fontSize(AppTheme.font.caption)
        .fontColor(index === this.activeIndex ? AppTheme.color.primary : AppTheme.color.textMuted)
        .maxLines(1)
    }
    .width('100%')
    .height('100%')
    .padding({ bottom: this.bottomInset })
    .justifyContent(FlexAlign.Center)
    .accessibilityText(this.tabLabel(index))
  }

  /** The author's own word for each position, refreshed whenever the lexicon changes. */
  private tabLabel(index: number): string {
    const label = this.tabLabels[index];
    return label === undefined ? tabItemAt(index).label : label;
  }

  private refreshLabels(): void {
    this.tabLabels = TAB_ITEMS.map((item: TabItem): string => term(item.key));
  }

  build() {
    Stack() {
      PageBackground({ route: this.backgroundKey })

      Tabs({ index: this.activeIndex, controller: this.controller }) {
        TabContent() {
          WorkbenchView({
            pathStack: this.pathStack,
            onSwitchTab: (key: TabKey) => {
              this.switchTab(key);
            }
          })
        }
        .tabBar(this.tabBarItem(0))

        TabContent() {
          LogsView({ pathStack: this.pathStack })
        }
        .tabBar(this.tabBarItem(1))

        TabContent() {
          PredictionTabView({ pathStack: this.pathStack })
        }
        .tabBar(this.tabBarItem(2))

        TabContent() {
          DrawerView({ pathStack: this.pathStack })
        }
        .tabBar(this.tabBarItem(3))

        TabContent() {
          MineView({ pathStack: this.pathStack })
        }
        .tabBar(this.tabBarItem(4))
      }
      .barPosition(BarPosition.End)
      .barMode(BarMode.Fixed)
      .barHeight(56 + this.bottomInset)
      .barBackgroundColor(AppTheme.color.surface)
      .animationMode(AnimationMode.NO_ANIMATION)
      .animationDuration(0)
      .scrollable(false)
      .onTabBarClick((index: number) => {
        // Highlight follows the tap at once; onChange only finalises the switch.
        setActiveTab(tabKeyAt(index));
        this.selectIndex(index);
      })
      .onChange((index: number) => {
        this.applyTab(index);
        this.selectIndex(index);
      })
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppTheme.color.page)
  }
}