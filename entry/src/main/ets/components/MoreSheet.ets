import { AppTheme, LINE_HEIGHT } from '../theme/AppTheme';
import { ROUTES } from '../navigation/Routes';

/** The five places the trace screen hands off to; nothing else belongs in this sheet. */
interface MoreEntry {
  id: string;
  label: string;
  route: string;
}

const MORE_ENTRIES: MoreEntry[] = [
  { id: 'trace.more.prediction', label: '判断', route: ROUTES.PREDICTION_LIST },
  { id: 'trace.more.chat', label: '对话', route: ROUTES.CHAT },
  { id: 'trace.more.other', label: '他者', route: ROUTES.RELATION },
  { id: 'trace.more.rings', label: '年轮', route: ROUTES.YEAR_RINGS },
  { id: 'trace.more.mine', label: '我的', route: ROUTES.MINE }
];

@ComponentV2
export struct MoreSheet {
  @Param pathStack: NavPathStack = new NavPathStack();
  @Event onClose: () => void = () => {
  };

  private open(route: string): void {
    this.onClose();
    this.pathStack.pushPathByName(route, null);
  }

  @Builder
  entryRow(entry: MoreEntry) {
    Row() {
      Text(entry.label)
        .fontSize(AppTheme.font.subtitle)
        .fontWeight(FontWeight.Medium)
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
    Column({ space: AppTheme.spacing.s2 }) {
      ForEach(MORE_ENTRIES, (entry: MoreEntry) => {
        this.entryRow(entry)
      }, (entry: MoreEntry) => entry.id)
    }
    .width('100%')
    .padding({ top: AppTheme.spacing.s8, bottom: AppTheme.spacing.s16 })
    .alignItems(HorizontalAlign.Start)
  }
}
