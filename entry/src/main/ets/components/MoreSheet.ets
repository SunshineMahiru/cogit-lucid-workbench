import { AppTheme, LINE_HEIGHT } from '../theme/AppTheme';
import { ROUTES } from '../navigation/Routes';
import { AppSettings, SettingsStore, defaultAppSettings } from '../settings';

/** The places the trace screen hands off to; nothing else belongs in this sheet. */
interface MoreEntry {
  id: string;
  label: string;
  route: string;
}

const MORE_ENTRIES: MoreEntry[] = [
  { id: 'trace.more.prediction', label: '判断', route: ROUTES.PREDICTION_LIST },
  { id: 'trace.more.chat', label: '对话', route: ROUTES.CHAT },
  { id: 'trace.more.other', label: '他者', route: ROUTES.OTHER },
  { id: 'trace.more.rings', label: '年轮', route: ROUTES.YEAR_RINGS },
  { id: 'trace.more.note_list', label: '全部痕迹', route: ROUTES.NOTE_LIST },
  { id: 'trace.more.free_write', label: '随便想想', route: ROUTES.FREE_WRITE },
  { id: 'trace.more.mine', label: '我的', route: ROUTES.MINE }
];

@ComponentV2
export struct MoreSheet {
  @Param pathStack: NavPathStack = new NavPathStack();
  @Event onClose: () => void = () => {
  };
  /** Decoration switches; the sheet keeps the defaults when the store cannot be read. */
  @Local settings: AppSettings = defaultAppSettings();

  aboutToAppear(): void {
    this.loadSettings();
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
      this.settings = defaultAppSettings();
    }
  }

  /** Rows hidden by a switch leave the control tree instead of turning grey. */
  private entries(): MoreEntry[] {
    const visible: MoreEntry[] = [];
    for (const entry of MORE_ENTRIES) {
      if (entry.id === 'trace.more.rings' && !this.settings.ringsEnabled) {
        continue;
      }
      if (entry.id === 'trace.more.free_write' && !this.settings.freeThinkEnabled) {
        continue;
      }
      visible.push(entry);
    }
    return visible;
  }

  private open(route: string): void {
    this.onClose();
    this.pathStack.pushPathByName(route, null);
  }

  @Builder
  entryRow(entry: MoreEntry) {
    Row() {
      Text(entry.label)
        .fontSize(AppTheme.font.body)
        .lineHeight(LINE_HEIGHT.bodyStrong)
        .fontColor(AppTheme.color.ink)
        .width('100%')
    }
    .id(entry.id)
    .width('100%')
    .height(56)
    .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16 })
    .alignItems(VerticalAlign.Center)
    .accessibilityText(entry.label)
    .onClick(() => {
      this.open(entry.route);
    })
  }

  build() {
    Scroll() {
      Column({ space: AppTheme.spacing.s2 }) {
        ForEach(this.entries(), (entry: MoreEntry) => {
          this.entryRow(entry)
        }, (entry: MoreEntry) => entry.id)
      }
      .width('100%')
      .padding({ top: AppTheme.spacing.s8, bottom: AppTheme.spacing.s16 })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }
}
