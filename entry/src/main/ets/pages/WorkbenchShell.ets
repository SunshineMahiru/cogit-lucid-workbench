import { AppTheme } from '../theme/AppTheme';
import { window } from '@kit.ArkUI';
import { PageBackground } from '../components/PageBackground';
import { TAB_ITEMS, TabItem, TabKey, tabItemAt, tabIndex, tabKeyAt } from '../navigation/TabItems';
import { LexiconStore } from '../settings/LexiconStore';
import { term } from '../settings/Terms';
import { requestTabRefresh, setActiveTab } from '../app/TabRefreshBus';
import { TraceView } from '../views/TraceView';
import { LimitView } from '../views/LimitView';
import { ROUTES } from '../navigation/Routes';
import { RUN_ENTRIES, RunEntry, runEntryLabel } from '../model/RunTemplate';

const BAR_HEIGHT = 56;
const RUN_KEY_SIZE = 56;
const RUN_KEY_LIFT = 12;

/**
 * Shell of the three root positions: trace on the left, limit on the right, and a raised run key
 * in the middle. The bar is drawn as its own layer on top of the content so the run key can rise
 * above it. The selected index is owned by the host so a page-level back press can return to the
 * trace position.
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
  /** Drives external switches, e.g. a page-level back press returning to the trace position. */
  private controller: TabsController = new TabsController();
  private lastPushAt: number = 0;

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
    requestTabRefresh(key);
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

  /** The raised key: a short press opens the start sheet, a long press opens the author's own walks. */
  @Builder
  runKey() {
    Stack() {
      Circle({ width: RUN_KEY_SIZE, height: RUN_KEY_SIZE })
        .fill(AppTheme.color.primary)
        .shadow({ radius: 12, color: '#22000000', offsetX: 0, offsetY: 2 })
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

  @Builder
  bottomBar() {
    Column() {
      Stack({ alignContent: Alignment.Top }) {
        Row()
          .width('100%')
          .height(BAR_HEIGHT)
          .backgroundColor(AppTheme.color.surface)

        Grid() {
          GridItem() {
            this.tabCell(tabIndex(TabKey.TRACE), 'shell.tab.trace')
          }

          GridItem() {
          }

          GridItem() {
            this.tabCell(tabIndex(TabKey.LIMIT), 'shell.tab.limit')
          }
        }
        .columnsTemplate('1fr 1fr 1fr')
        .rowsTemplate('1fr')
        .width('100%')
        .height(BAR_HEIGHT)

        this.runKey()
      }
      .width('100%')
      .height(BAR_HEIGHT)
    }
    .id('shell.bar')
    .width('100%')
    .padding({ bottom: this.bottomInset })
    .backgroundColor(AppTheme.color.surface)
    .border({ width: { top: 0.5 }, color: AppTheme.color.border })
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      PageBackground({ route: this.backgroundKey })

      Tabs({ index: this.activeIndex, controller: this.controller }) {
        TabContent() {
          TraceView({ pathStack: this.pathStack })
        }

        TabContent() {
          Stack()
        }

        TabContent() {
          LimitView({ pathStack: this.pathStack })
        }
      }
      .barHeight(0)
      .barMode(BarMode.Fixed)
      .animationMode(AnimationMode.NO_ANIMATION)
      .animationDuration(0)
      .scrollable(false)
      .onChange((index: number) => {
        this.applyTab(index);
        this.selectIndex(index);
      })
      .width('100%')
      .height('100%')
      .padding({ bottom: BAR_HEIGHT + this.bottomInset })

      this.bottomBar()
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