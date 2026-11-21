import { AppTheme } from '../../theme/AppTheme';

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
    Row({ space: AppTheme.spacing.s8 }) {
      Text(this.label)
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textSecondary)
        .layoutWeight(1)
      Stack({ alignContent: Alignment.Start }) {
        Row()
          .width('100%')
          .height(8)
          .backgroundColor(AppTheme.color.track)
          .borderRadius(AppTheme.radius.xs)
        Row()
          .width(this.barWidth())
          .height(8)
          .backgroundColor(AppTheme.color.primary)
          .borderRadius(AppTheme.radius.xs)
      }
      .layoutWeight(2)
      Text(this.caption)
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .layoutWeight(1)
        .textAlign(TextAlign.End)
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }
}