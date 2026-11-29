import { AppTheme, FONT_WEIGHT, sheetHex } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { HdsPageHeader } from '../components/HdsPageHeader';
import { IdentityCard } from '../components/IdentityCard';
import { MyShapeCard } from '../components/MyShapeCard';
import { OfficialListCard, OfficialListRow, officialGroupDivider } from '../components/OfficialBlocks';
import { officialSheetType } from '../components/OfficialSheets';
import { ROUTES } from '../navigation/Routes';
import { AppSettings, SettingsStore, defaultAppSettings } from '../settings';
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

/** The grouped rows below the shortcuts; about carries no route and opens its own sheet. */
const MINE_ENTRIES: MineEntry[] = [
  { id: 'mine.entry.rings', label: '年轮', route: ROUTES.YEAR_RINGS },
  { id: 'mine.entry.lexicon', label: '我的词典', route: ROUTES.LEXICON },
  { id: 'mine.entry.data', label: '数据与导出', route: ROUTES.ANALYTICS },
  { id: 'mine.entry.settings', label: '设置', route: ROUTES.SETTINGS },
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
  /** Space under the last row so it clears the floating tab bar; zero with side tabs. */
  @Param bottomInset: number = 89;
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
    return 240;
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
      OfficialListCard({ cardId: 'mine.shape.card' }) {
        Column({ space: OfficialTokens.metric.gapVp }) {
          Text('由痕迹长成的图')
            .fontSize(OfficialTokens.font.bodyL)
            .fontWeight(FontWeight.Medium)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textPrimary)
            .width('100%')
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
        .width('100%')
        .padding({
          left: OfficialTokens.size.gapL,
          right: OfficialTokens.size.gapL,
          top: OfficialTokens.size.gapL,
          bottom: OfficialTokens.size.gapL
        })
        .alignItems(HorizontalAlign.Start)
      }
    }
  }

  /** The seven rows form one platform group: the card backboard and hairlines belong to the group. */
  @Builder
  entriesRow() {
    ListItemGroup() {
      ForEach(MINE_ENTRIES, (entry: MineEntry) => {
        ListItem() {
          OfficialListRow({
            rowId: entry.id,
            primaryText: entry.label,
            showChevron: true,
            officialCard: true,
            inGroup: true,
            a11yText: entry.label,
            onTap: () => {
              this.openEntry(entry);
            }
          })
        }
      }, (entry: MineEntry) => entry.id)
    }
    .divider(officialGroupDivider())
    .backgroundColor(OfficialTokens.color.listCard)
    .borderRadius(OfficialTokens.radius.card)
    .clip(true)
    .id('mine.entries')
  }

  /** One shortcut: a brand square with a white symbol over its label. */
  @Builder
  shortcut(shortcutId: string, label: string, icon: Resource, route: string) {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Column() {
        SymbolGlyph(icon)
          .fontSize(OfficialTokens.size.tabIcon)
          .fontColor([OfficialTokens.color.onBrand])
      }
      .width(48)
      .height(48)
      .justifyContent(FlexAlign.Center)
      .backgroundColor(OfficialTokens.color.brand)
      .borderRadius(OfficialTokens.radius.card)

      Text(label)
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textPrimary)
        .maxLines(1)
    }
    .id(shortcutId)
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .clickEffect({ level: ClickEffectLevel.LIGHT })
    .onClick(() => {
      if (this.sheetOpen()) {
        return;
      }
      this.push(route, false);
    })
  }

  /** Four usual ways in, one card, above the figure. */
  @Builder
  shortcutsBlock() {
    OfficialListCard({ cardId: 'mine.shortcuts' }) {
      Row() {
        this.shortcut('mine.shortcut.note', '速记', $r('sys.symbol.calendar'), ROUTES.NOTE_EDIT)
        this.shortcut('mine.shortcut.claim', '判断', $r('sys.symbol.checkmark_circle_fill'),
          ROUTES.PREDICTION_LIST)
        this.shortcut('mine.shortcut.plan', '计划', $r('sys.symbol.house'), ROUTES.PLAN)
        this.shortcut('mine.shortcut.settings', '设置', $r('sys.symbol.diagnostic_analytics'),
          ROUTES.SETTINGS)
      }
      .width('100%')
      .height(OfficialTokens.metric.shortcutCardVp)
      .padding({ left: OfficialTokens.size.gapL, right: OfficialTokens.size.gapL })
    }
  }

  @Builder
  identityBlock() {
    OfficialListCard({ cardId: 'mine.identity.card' }) {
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
  sheetBody() {
    Column() {
      this.aboutSheet()
    }
    .width('100%')
    .backgroundColor(sheetHex())
    .borderRadius({ topLeft: AppTheme.radius.sheet, topRight: AppTheme.radius.sheet })
  }

  build() {
    Column() {
      HdsPageHeader({
        title: term('mine')
      })

      List({ space: OfficialTokens.metric.gapMVp, scroller: this.pageScroller }) {
        ListItem() {
          this.identityBlock()
        }
        ListItem() {
          this.shortcutsBlock()
        }
        if (this.settings.shapeEnabled) {
          ListItem() {
            this.shapeBlock()
          }
        }
        this.entriesRow()
      }
      .width('100%')
      .layoutWeight(1)
      .padding({
        left: OfficialTokens.size.pageStart,
        right: OfficialTokens.size.pageEnd,
        top: OfficialTokens.size.gapM,
        bottom: this.bottomInset
      })
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      .scrollBar(BarState.Auto)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Transparent)
    .bindSheet($$this.sheetVisible, this.sheetBody(), {
      detents: [this.sheetHeight()],
      detentSelection: this.sheetHeight(),
      dragBar: true,
      showClose: true,
      preferType: officialSheetType(this.getUIContext()),
      maskColor: OfficialTokens.color.mask,
      backgroundColor: sheetHex(),
      onDisappear: () => {
        this.sheetKind = '';
      }
    })
  }
}
