import { StatusDayRow } from '../status/StatusListItem';
import { OfficialTokens } from '../theme/OfficialTokens';

/** Seven-day sleep trend rendered with simple bars, no chart dependency. */
@ComponentV2
export struct StatusTrendCard {
  @Param rows: StatusDayRow[] = [];

  private chronological(): StatusDayRow[] {
    return this.rows.slice().reverse();
  }

  private barHeight(sleepHours: number): number {
    return Math.max(6, Math.min(72, Math.round(sleepHours * 9)));
  }

  build() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Row() {
        Text('睡眠趋势')
          .fontSize(OfficialTokens.font.bodyL)
          .fontWeight(FontWeight.Medium)
          .fontColor(OfficialTokens.color.textPrimary)
        Blank()
        Text('最近 7 次')
          .fontSize(OfficialTokens.font.bodyS)
          .fontColor(OfficialTokens.color.textTertiary)
      }
      .width('100%')

      Row({ space: OfficialTokens.metric.gapSVp }) {
        ForEach(this.chronological(), (row: StatusDayRow) => {
          Column({ space: OfficialTokens.metric.gapSVp }) {
            Blank()
            Column()
              .width(OfficialTokens.size.tabIcon)
              .height(this.barHeight(row.sleepHours))
              .backgroundColor(row.sleepHours < 6.5 ?
                OfficialTokens.color.warning : OfficialTokens.color.brand)
              .borderRadius(OfficialTokens.radius.small)
            Text(row.date.length >= 5 ? row.date.slice(5) : row.date)
              .fontSize(OfficialTokens.font.bodyS)
              .fontColor(OfficialTokens.color.textTertiary)
          }
          .layoutWeight(1)
          .height(98)
          .alignItems(HorizontalAlign.Center)
          .accessibilityText(`${row.date} 睡眠 ${row.sleepHours} 小时`)
        }, (row: StatusDayRow) => row.id)
      }
      .width('100%')
      .height(100)

      Row({ space: OfficialTokens.metric.gapMVp }) {
        Text('低于 6.5 小时')
          .fontSize(OfficialTokens.font.bodyS)
          .fontColor(OfficialTokens.color.warning)
        Text('其余记录')
          .fontSize(OfficialTokens.font.bodyS)
          .fontColor(OfficialTokens.color.brand)
      }
      .width('100%')
    }
    .width('100%')
    .padding(OfficialTokens.size.gapL)
    .backgroundColor(OfficialTokens.color.card)
    .borderRadius(OfficialTokens.metric.radiusCardVp)
    .alignItems(HorizontalAlign.Start)
  }
}
