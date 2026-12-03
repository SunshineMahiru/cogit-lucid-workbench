import { OfficialTokens } from '../theme/OfficialTokens';
import { HdsPageHeader } from '../components/HdsPageHeader';
import { IdentityCard } from '../components/IdentityCard';
import { MyShapeCard } from '../components/MyShapeCard';
import { OfficialListCard, OfficialListRow } from '../components/OfficialBlocks';
import { ROUTES } from '../navigation/Routes';
import { AppSettings, SettingsStore, defaultAppSettings } from '../settings';
import { subscribeProfileRefresh, unsubscribeProfileRefresh } from '../app/ProfileRefreshBus';
import { activeTab, subscribeTabRefresh, unsubscribeTabRefresh } from '../app/TabRefreshBus';
import { subscribeTabTop, unsubscribeTabTop } from '../app/TabTopBus';
import { TabKey } from '../navigation/TabItems';
import { term } from '../settings/Terms';

interface MineEntry {
  id: string;
  label: string;
  route: string;
}

/**
 * Mine tab: the figure the records grew into, three quiet entries and one identity line.
 * The figure opens as a half-modal; while it is open the page beneath it takes no taps.
 */
@ComponentV2
export struct MineView {
  @Require @Param pathStack: NavPathStack;
  /** Space under the last row so it clears the floating tab bar; zero with side tabs. */
  @Param bottomInset: number = 89;
  @Local identityVersion: number = 0;
  @Local shapeVersion: number = 0;
  @Local settings: AppSettings = defaultAppSettings();
  /** The figure owns its own sheet; the page hears about it so entries stand down. */
  @Local shapeSheetOpen: boolean = false;
  private lastPushAt: number = 0;
  private profileListener: () => void = () => {
    this.identityVersion += 1;
    this.shapeVersion += 1;
  };
  private tabListener: (() => void) | null = null;
  /** Page scroll source; a second tap on the position returns here. */
  private pageScroller: Scroller = new Scroller();
  private topListener: () => void = (): void => {
    this.pageScroller.scrollEdge(Edge.Top);
  };

  aboutToAppear(): void {
    subscribeProfileRefresh(this.profileListener);
    subscribeTabTop(TabKey.MINE, this.topListener);
    if (this.tabListener === null) {
      this.tabListener = () => {
        if (activeTab() !== TabKey.MINE) {
          return;
        }
        this.loadSettings();
      };
      subscribeTabRefresh(TabKey.MINE, this.tabListener);
    }
    this.loadSettings();
  }

  aboutToDisappear(): void {
    unsubscribeTabTop(TabKey.MINE, this.topListener);
    unsubscribeProfileRefresh(this.profileListener);
    if (this.tabListener !== null) {
      unsubscribeTabRefresh(TabKey.MINE, this.tabListener);
      this.tabListener = null;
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
    } catch (error) {
    }
  }

  /** Any open half-modal owns the screen; the entries beneath it do not take taps. */
  private sheetOpen(): boolean {
    return this.shapeSheetOpen;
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
        Column({ space: OfficialTokens.metric.gapLVp }) {
          Text('由痕迹长成的图')
            .id('mine.shape.title')
            .fontSize(OfficialTokens.type.s18)
            .fontWeight(FontWeight.Medium)
            .lineHeight(OfficialTokens.metric.lineSubtitle)
            .fontColor(OfficialTokens.color.textPrimary)
            .width('100%')
          MyShapeCard({
            refreshToken: this.shapeVersion,
            blocked: false,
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
          top: 12,
          bottom: 40
        })
        .alignItems(HorizontalAlign.Start)
      }
    }
  }

  /** The grouped rows below the shortcuts; hidden switches leave the control tree. */
  private entries(): MineEntry[] {
    const rows: MineEntry[] = [];
    if (this.settings.ringsEnabled) {
      rows.push({ id: 'mine.entry.rings', label: '年轮', route: ROUTES.YEAR_RINGS });
    }
    rows.push({ id: 'mine.entry.lexicon', label: '我的词典', route: ROUTES.LEXICON });
    rows.push({ id: 'mine.entry.analytics', label: '数据看板', route: ROUTES.ANALYTICS });
    rows.push({ id: 'mine.entry.export', label: '导出与备份', route: ROUTES.SETTINGS });
    if (this.settings.encounterEnabled) {
      rows.push({ id: 'mine.entry.encounter', label: '偶然相遇', route: ROUTES.ENCOUNTER });
    }
    return rows;
  }

  /** The three rows form one platform group: the card backboard and hairlines belong to the group. */
  @Builder
  entriesColumn() {
    Column() {
      ForEach(this.entries(), (entry: MineEntry, index: number) => {
        Column() {
          if (index > 0) {
            Divider()
              .strokeWidth(OfficialTokens.metric.hairlineVp)
              .color(OfficialTokens.color.divider)
              .margin({
                left: OfficialTokens.metric.groupDividerStartVp,
                right: OfficialTokens.metric.groupDividerEndVp
              })
          }
          OfficialListRow({
            rowId: entry.id,
            rowHeight: OfficialTokens.metric.listRowVp,
            showChevron: true,
            inGroup: true,
            a11yText: entry.label,
            onTap: () => {
              this.openEntry(entry);
            }
          }) {
            Text(entry.label)
              .id(`${entry.id}.label`)
              .fontSize(OfficialTokens.type.s18)
              .lineHeight(OfficialTokens.metric.lineBody)
              .fontColor(OfficialTokens.color.textPrimary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
          }
        }
        .width('100%')
      }, (entry: MineEntry) => entry.id)
    }
    .width('100%')
    .backgroundColor(OfficialTokens.color.listCard)
    .borderRadius(OfficialTokens.metric.radiusCardVp)
    .clip(true)
    .id('mine.entries')
  }

  /** One shortcut: a brand square with a white symbol over its label. */
  @Builder
  shortcut(shortcutId: string, label: string, icon: Resource, route: string) {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Column() {
        SymbolGlyph(icon)
          // The design glyph box measures 17 vp inside the 36 vp backboard.
          .fontSize(20)
          .fontColor([OfficialTokens.color.onBrand])
      }
      .width(36)
      .height(36)
      .id(`${shortcutId}.icon`)
      .justifyContent(FlexAlign.Center)
      .backgroundColor(OfficialTokens.color.brand)
      .borderRadius(9)

      Text(label)
        .id(`${shortcutId}.label`)
        .fontSize(OfficialTokens.font.bodyM)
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

  build() {
    Stack() {
      Scroll(this.pageScroller) {
        Column({ space: OfficialTokens.metric.gapLVp }) {
          this.identityBlock()
          this.shortcutsBlock()
          if (this.settings.shapeEnabled) {
            this.shapeBlock()
          }
          this.entriesColumn()
        }
        .width('100%')
        // Bottom spacing lives in the scroll content so the last row clears the floating tab
        // bar at the scroll end while the header stays translucent.
        .padding({ bottom: this.bottomInset })
      }
      .width('100%')
      .height('100%')
      // The sheet puts the identity card at 116 vp under its 40 vp status band; the window's
      // 39 vp band leaves this top inset. A Scroll bounces on pull so rows travel under the
      // translucent title and bottom bars, matching the review and limit pages.
      .padding({
        left: OfficialTokens.size.pageStart,
        right: OfficialTokens.size.pageEnd,
        top: 75
      })
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      .scrollBar(BarState.Auto)
      .align(Alignment.Top)

      HdsPageHeader({
        title: term('mine')
      })
    }
    .width('100%')
    .height('100%')
    .alignContent(Alignment.Top)
    .backgroundColor(Color.Transparent)
  }
}
