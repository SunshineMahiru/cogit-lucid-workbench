import { OfficialTokens } from '../../theme/OfficialTokens';

/** One labelled ratio bar with a right-hand caption; shared by every remote rate row. */
@ComponentV2
export struct MetricBar {
  @Param label: string = '';
  /** Fraction in 0..1; values outside the range are clamped. */
  @Param ratio: number = 0;
  @Param caption: string = '';

  private barWidth(): string {
    const clamped = Math.min(1, Math.max(0, this.ratio));
    return `${Math.round(clamped * 100)}%`;
  }

  build() {
    Row({ space: OfficialTokens.metric.gapVp }) {
      Text(this.label)
        .fontSize(OfficialTokens.font.bodyM)
        .fontColor(OfficialTokens.color.textSecondary)
        .layoutWeight(1)
      Stack({ alignContent: Alignment.Start }) {
        Row()
          .width('100%')
          .height(8)
          .backgroundColor(OfficialTokens.color.divider)
          .borderRadius(OfficialTokens.radius.small)
        Row()
          .width(this.barWidth())
          .height(8)
          .backgroundColor(OfficialTokens.color.brand)
          .borderRadius(OfficialTokens.radius.small)
      }
      .layoutWeight(2)
      Text(this.caption)
        .fontSize(OfficialTokens.font.bodyM)
        .fontColor(OfficialTokens.color.textTertiary)
        .layoutWeight(1)
        .textAlign(TextAlign.End)
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }
}
