import { AppTheme, FONT_WEIGHT, sheetHex } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { HdsPageHeader } from '../components/HdsPageHeader';
import { IdentityCard } from '../components/IdentityCard';
import { MyShapeCard } from '../components/MyShapeCard';
import { OfficialListCard, OfficialListRow } from '../components/OfficialBlocks';
import { SectionCard } from '../components/SectionCard';
import { WhySheet, WHY_SHAPE_GROWS } from '../components/WhySheet';
import { ROUTES } from '../navigation/Routes';
import { AppSettings, SettingsStore, defaultAppSettings } from '../settings';
import { GRID_BREAKPOINTS, splitSpansFor } from '../theme/Breakpoints';
import { subscribeProfileRefresh, unsubscribeProfileRefresh } from '../app/ProfileRefreshBus';
import { subscribeTabTop, unsubscribeTabTop } from '../app/TabTopBus';
import { TabKey } from '../navigation/TabItems';
import { term } from '../settings/Terms';
import { bundleManager } from '@kit.AbilityKit';

interface MineEntry {
  id: string;
  label: string;
  route: string;
}

/** Three places leave this page; the about entry carries no route and opens its own sheet. */
const MINE_ENTRIES: MineEntry[] = [
  { id: 'mine.entry.settings', label: '设置', route: ROUTES.SETTINGS },
  { id: 'mine.entry.data', label: '数据', route: ROUTES.ANALYTICS },
  { id: 'mine.entry.about', label: '关于', route: '' }
];

/**
 * Mine tab: the figure the records grew into, three quiet entries and one identity line.
 * The figure and the about details open as half-modals; while one is open the page
 * beneath it takes no taps.
 */
@ComponentV2
export struct MineView {
  @Require @Param pathStack: NavPathStack;
  @Local identityVersion: number = 0;
  @Local shapeVersion: number = 0;
  @Local settings: AppSettings = defaultAppSettings();
  @Local versionName: string = '';
  @Local sheetKind: string = '';
  @Local sheetVisible: boolean = false;
  /** The figure owns its own sheet; the page hears about it so entries stand down. */
  @Local shapeSheetOpen: boolean = false;
  private lastPushAt: number = 0;
  private profileListener: () => void = () => {
    this.identityVersion += 1;
    this.shapeVersion += 1;
  };
  /** Page scroll source; a second tap on the position returns here. */
  private pageScroller: Scroller = new Scroller();
  private topListener: () => void = (): void => {
    this.pageScroller.scrollEdge(Edge.Top);
  };

  aboutToAppear(): void {
    subscribeProfileRefresh(this.profileListener);
    subscribeTabTop(TabKey.MINE, this.topListener);
    this.loadSettings();
    this.loadVersion();
  }

  aboutToDisappear(): void {
    unsubscribeTabTop(TabKey.MINE, this.topListener);
    unsubscribeProfileRefresh(this.profileListener);
  }

  private async loadSettings(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      const store = await SettingsStore.open(context);
      this.settings = await store.load();
    } catch (error) {
    }
  }

  private async loadVersion(): Promise<void> {
    try {
      const info = await bundleManager.getBundleInfoForSelf(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT);
      this.versionName = info.versionName;
    } catch (error) {
      this.versionName = '';
    }
  }

  /** Any open half-modal owns the screen; the entries beneath it do not take taps. */
  private sheetOpen(): boolean {
    return this.sheetVisible || this.shapeSheetOpen;
  }

  private openSheet(kind: string): void {
    if (this.sheetOpen()) {
      return;
    }
    this.sheetKind = kind;
    this.sheetVisible = true;
  }

  private sheetHeight(): number {
    return this.sheetKind === 'why' ? 220 : 240;
  }

  private push(route: string, reloadIdentity: boolean): void {
    const now = Date.now();
    if (now - this.lastPushAt < 600) {
      return;
    }
    this.lastPushAt = now;
    this.pathStack.pushPathByName(route, null, () => {
      if (reloadIdentity) {
        this.identityVersion += 1;
      }
    });
  }

  private openEntry(entry: MineEntry): void {
    if (this.sheetOpen()) {
      return;
    }
    if (entry.route.length === 0) {
      this.openSheet('about');
      return;
    }
    this.push(entry.route, false);
  }

  private openIdentity(): void {
    if (this.sheetOpen()) {
      return;
    }
    this.push(ROUTES.IDENTITY_EDIT, true);
  }

  @Builder
  shapeBlock() {
    if (this.settings.shapeEnabled) {
      MyShapeCard({
        refreshToken: this.shapeVersion,
        blocked: this.sheetVisible,
        onSheetChange: (open: boolean) => {
          this.shapeSheetOpen = open;
        },
        onPick: (section: string) => {
          this.pathStack.pushPathByName(ROUTES.SHAPE_PICK, { section: section }, () => {
            this.shapeVersion += 1;
          });
        }
      })
    }
  }

  @Builder
  entriesRow() {
    OfficialListCard({ cardId: 'mine.entries' }) {
      ForEach(MINE_ENTRIES, (entry: MineEntry, index: number) => {
        OfficialListRow({
          rowId: entry.id,
          primaryText: entry.label,
          showChevron: true,
          officialCard: true,
          inGroup: true,
          dividerTop: index > 0,
          a11yText: entry.label,
          onTap: () => {
            this.openEntry(entry);
          }
        })
      }, (entry: MineEntry) => entry.id)
    }
  }

  @Builder
  identityBlock() {
    SectionCard() {
      IdentityCard({
        showAvatar: true,
        refreshToken: this.identityVersion,
        onEdit: () => {
          this.openIdentity();
        }
      })
    }
  }

  @Builder
  aboutSheet() {
    Column({ space: AppTheme.spacing.s12 }) {
      Text('关于')
        .fontSize(AppTheme.font.subtitle)
        .fontWeight(FONT_WEIGHT.subtitle)
        .fontColor(AppTheme.color.ink)
        .width('100%')
      Row() {
        Text('版本')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.inkQuiet)
          .layoutWeight(1)
        Text(this.versionName.length > 0 ? this.versionName : '读不到版本号')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.ink)
      }
      .width('100%')
      Row() {
        Text('许可')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.inkQuiet)
          .layoutWeight(1)
        Text('AGPL-3.0')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.ink)
      }
      .width('100%')
      Text('所有记录留在本机，导出与备份由你逐次确认。')
        .fontSize(AppTheme.font.note)
        .fontColor(AppTheme.color.inkQuiet)
        .width('100%')
    }
    .id('mine.about.sheet')
    .width('100%')
    .padding(AppTheme.spacing.s16)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  whySheet() {
    WhySheet({ body: WHY_SHAPE_GROWS })
  }

  @Builder
  sheetBody() {
    Column() {
      if (this.sheetKind === 'why') {
        this.whySheet()
      } else {
        this.aboutSheet()
      }
    }
    .width('100%')
    .backgroundColor(sheetHex())
    .borderRadius({ topLeft: AppTheme.radius.sheet, topRight: AppTheme.radius.sheet })
  }

  build() {
    Column() {
      HdsPageHeader({
        title: term('mine'),
        actionLabel: '为什么',
        actionId: 'mine.why',
        onAction: () => {
          this.openSheet('why');
        }
      })

      Scroll(this.pageScroller) {
        GridRow({
          columns: 12,
          gutter: { x: AppTheme.spacing.s12, y: AppTheme.spacing.s16 },
          breakpoints: { value: GRID_BREAKPOINTS }
        }) {
          GridCol({ span: splitSpansFor('mine').left }) {
            Column() {
              this.shapeBlock()
            }
            .width('100%')
          }

          GridCol({ span: splitSpansFor('mine').right }) {
            Column({ space: AppTheme.spacing.s16 }) {
              this.entriesRow()
              this.identityBlock()
            }
            .width('100%')
          }
        }
        .width('100%')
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
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Transparent)
    .bindSheet($$this.sheetVisible, this.sheetBody(), {
      height: this.sheetHeight(),
      detents: [this.sheetHeight()],
      detentSelection: this.sheetHeight(),
      dragBar: true,
      backgroundColor: sheetHex(),
      onDisappear: () => {
        this.sheetKind = '';
      }
    })
  }
}
