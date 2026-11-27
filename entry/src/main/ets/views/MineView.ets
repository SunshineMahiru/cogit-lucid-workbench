import { AppTheme } from '../theme/AppTheme';
import { TabHeader } from '../components/TabHeader';
import { IdentityCard } from '../components/IdentityCard';
import { MyShapeCard } from '../components/MyShapeCard';
import { SectionCard } from '../components/SectionCard';
import { ROUTES } from '../navigation/Routes';
import { AppSettings, SettingsStore, defaultAppSettings } from '../settings';
import { GRID_BREAKPOINTS, splitSpansFor } from '../theme/Breakpoints';
import { subscribeProfileRefresh, unsubscribeProfileRefresh } from '../app/ProfileRefreshBus';
import { term } from '../settings/Terms';

/**
 * Mine tab: the identity card moved here from the old home page, plus the profile, settings and
 * background entries. Every entry pushes a full-screen page and returns to this tab.
 */
@ComponentV2
export struct MineView {
  @Require @Param pathStack: NavPathStack;
  @Local identityVersion: number = 0;
  @Local shapeVersion: number = 0;
  @Local settings: AppSettings = defaultAppSettings();
  private lastPushAt: number = 0;
  /** The figure follows the records behind it, so a demo load or a wipe reloads it. */
  private profileListener: () => void = () => {
    this.identityVersion += 1;
    this.shapeVersion += 1;
  };

  aboutToAppear(): void {
    subscribeProfileRefresh(this.profileListener);
    this.loadSettings();
  }

  aboutToDisappear(): void {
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

  @Builder
  entryRow(rowId: string, label: string, hint: string, route: string, reloadIdentity: boolean, divider: boolean) {
    Row({ space: AppTheme.spacing.s12 }) {
      Column({ space: AppTheme.spacing.s2 }) {
        Text(label)
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.ink)
          .width('100%')
        Text(hint)
          .fontSize(AppTheme.font.note)
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      SymbolGlyph($r('sys.symbol.chevron_forward'))
        .fontSize(16)
        .fontColor([AppTheme.color.textSecondary])
    }
    .id(rowId)
    .width('100%')
    .constraintSize({ minHeight: AppTheme.spacing.touch })
    .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16 })
    .alignItems(VerticalAlign.Center)
    .border({ width: divider ? { bottom: 0.5 } : { bottom: 0 }, color: AppTheme.color.border })
    .accessibilityText(label)
    .onClick(() => {
      this.push(route, reloadIdentity);
    })
  }

  build() {
    Column() {
      TabHeader({ title: term('mine') })

      Scroll() {
        GridRow({
          columns: 12,
          gutter: { x: AppTheme.spacing.s12, y: AppTheme.spacing.s12 },
          breakpoints: { value: GRID_BREAKPOINTS }
        }) {
          GridCol({ span: splitSpansFor('mine').left }) {
            Column({ space: AppTheme.spacing.s12 }) {
              if (this.settings.shapeEnabled) {
                MyShapeCard({
                  refreshToken: this.shapeVersion,
                  onPick: (section: string) => {
                    this.pathStack.pushPathByName(ROUTES.SHAPE_PICK, { section: section }, () => {
                      this.shapeVersion += 1;
                    });
                  }
                })
              }
            }
            .width('100%')
          }

          GridCol({ span: splitSpansFor('mine').right }) {
            Column({ space: AppTheme.spacing.s12 }) {
              SectionCard() {
                IdentityCard({
                  showAvatar: true,
                  refreshToken: this.identityVersion,
                  onEdit: () => {
                    this.push(ROUTES.IDENTITY_EDIT, true);
                  }
                })
              }

              Column() {
                this.entryRow('mine_entry_identity', '身份编辑', '头像、昵称与签名', ROUTES.IDENTITY_EDIT, true, true)
                this.entryRow('mine_entry_settings', '设置', '模型、密级与数据导出', ROUTES.SETTINGS, false, true)
                this.entryRow('mine_entry_background', '页面背景', '按页面分组设置本机图片', ROUTES.BACKGROUND_APPLY, false, true)
                this.entryRow('mine_entry_lexicon', '我的词典', '改应用里的称呼', ROUTES.LEXICON, false, true)
                this.entryRow('mine_entry_relation', '旧关系', '只读历史', ROUTES.RELATION, false, true)
                this.entryRow('mine_entry_rule', '规则', '五档位置与试用', ROUTES.RULE, false, true)
                if (this.settings.encounterEnabled) {
                  this.entryRow('mine_entry_encounter', '偶然相遇', '两条旧痕迹并置', ROUTES.ENCOUNTER, false, false)
                }
              }
              .width('100%')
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
  }
}