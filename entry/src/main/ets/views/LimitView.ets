import { AppTheme } from '../theme/AppTheme';
import { TabHeader } from '../components/TabHeader';
import { ROUTES } from '../navigation/Routes';

/** One limit object: what it constrains and the page that shows it. */
interface LimitEntry {
  id: string;
  title: string;
  hint: string;
  route: string;
}

const LIMIT_ENTRIES: LimitEntry[] = [
  { id: 'limit.body', title: '身体', hint: '睡眠、运动与越线记录', route: ROUTES.STATUS },
  { id: 'limit.cost', title: '代价', hint: '六维账本与剪刀差', route: ROUTES.COST },
  { id: 'limit.gate', title: '门与刻字', hint: '到期才可读的结论', route: ROUTES.GATE },
  { id: 'limit.vow', title: '承诺', hint: '六步与疲惫信号', route: ROUTES.VOW },
  { id: 'limit.other', title: '他者', hint: '自述与我的记录分开', route: ROUTES.OTHER }
];

/** Limit root position: what constrains how strong a conclusion may become. */
@ComponentV2
export struct LimitView {
  @Require @Param pathStack: NavPathStack;
  private lastPushAt: number = 0;

  private open(route: string): void {
    const now = Date.now();
    if (now - this.lastPushAt < 600) {
      return;
    }
    this.lastPushAt = now;
    this.pathStack.pushPathByName(route, null);
  }

  @Builder
  entryRow(entry: LimitEntry) {
    Row({ space: AppTheme.spacing.s12 }) {
      Column({ space: AppTheme.spacing.s2 }) {
        Text(entry.title)
          .fontSize(AppTheme.font.bodyStrong)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppTheme.color.text)
          .width('100%')
        Text(entry.hint)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      SymbolGlyph($r('sys.symbol.chevron_forward'))
        .fontSize(16)
        .fontColor([AppTheme.color.textMuted])
    }
    .id(entry.id)
    .width('100%')
    .constraintSize({ minHeight: AppTheme.spacing.touch })
    .padding(AppTheme.spacing.s12)
    .backgroundColor(AppTheme.color.surfaceAlt)
    .borderRadius(AppTheme.radius.md)
    .accessibilityText(entry.title)
    .onClick(() => {
      this.open(entry.route);
    })
  }

  build() {
    Column() {
      TabHeader({ title: '限度' })

      List({ space: AppTheme.spacing.s8 }) {
        ListItem() {
          Text('这些在限制你能得出多强的结论：身体的余量、付出的代价、还没到期的门，以及别人自己说的话。')
            .fontSize(AppTheme.font.caption)
            .lineHeight(18)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
            .padding({ bottom: AppTheme.spacing.s4 })
        }

        ForEach(LIMIT_ENTRIES, (entry: LimitEntry) => {
          ListItem() {
            this.entryRow(entry)
          }
        }, (entry: LimitEntry) => entry.id)
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Auto)
      .padding({
        left: AppTheme.spacing.s16,
        right: AppTheme.spacing.s16,
        top: AppTheme.spacing.s4,
        bottom: AppTheme.spacing.s24
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Transparent)
  }
}