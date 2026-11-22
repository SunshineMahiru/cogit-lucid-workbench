import { AppTheme } from '../../theme/AppTheme';

/** One day on the coverage calendar. */
export interface CalendarDay {
  date: string;
  count: number;
}

/**
 * Coverage calendar: one square per day, shaded by how much was recorded.
 * An empty square is a day without a record, never a broken streak.
 */
@ComponentV2
export struct YearCalendar {
  @Param days: CalendarDay[] = [];
  @Param maxValue: number = 1;
  @Param idPrefix: string = 'calendar';
  @Event onPick: (date: string) => void = () => {};

  private shade(day: CalendarDay): ResourceColor {
    if (day.count <= 0) {
      return AppTheme.color.heatEmpty;
    }
    const ratio = Math.min(1, day.count / Math.max(1, this.maxValue));
    if (ratio <= 0.34) {
      return AppTheme.color.heatLow;
    }
    if (ratio <= 0.67) {
      return AppTheme.color.heatMid;
    }
    return AppTheme.color.heatHigh;
  }

  private spoken(day: CalendarDay): string {
    return day.count > 0 ? `${day.date} 记录 ${day.count} 条` : `${day.date} 没有记录`;
  }

  build() {
    if (this.days.length === 0) {
      Text('还没有可显示的日子')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.textSecondaryStrong)
        .width('100%')
        .padding({ top: AppTheme.spacing.s16, bottom: AppTheme.spacing.s16 })
    } else {
      Column({ space: AppTheme.spacing.s6 }) {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.days, (day: CalendarDay) => {
            Row()
              .id(`${this.idPrefix}_${day.date}`)
              .width(12)
              .height(12)
              .margin({ right: AppTheme.spacing.s2, bottom: AppTheme.spacing.s2 })
              .backgroundColor(this.shade(day))
              .accessibilityText(this.spoken(day))
              .onClick(() => {
                this.onPick(day.date);
              })
          }, (day: CalendarDay) => day.date)
        }
        .width('100%')

        Row({ space: AppTheme.spacing.s10 }) {
          Text('空白格是没有记录的日子，不是中断，也不需要补齐。')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .layoutWeight(1)
          Row({ space: AppTheme.spacing.s2 }) {
            Text('少').fontSize(AppTheme.font.caption).fontColor(AppTheme.color.textMuted)
            Row().width(9).height(9).backgroundColor(AppTheme.color.heatEmpty)
            Row().width(9).height(9).backgroundColor(AppTheme.color.heatLow)
            Row().width(9).height(9).backgroundColor(AppTheme.color.heatMid)
            Row().width(9).height(9).backgroundColor(AppTheme.color.heatHigh)
            Text('多').fontSize(AppTheme.font.caption).fontColor(AppTheme.color.textMuted)
          }
        }
        .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }
}