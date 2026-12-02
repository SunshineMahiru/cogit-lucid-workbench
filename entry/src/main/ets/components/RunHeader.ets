import { OfficialTokens } from '../theme/OfficialTokens';

/**
 * One line above the step rail: the step being answered, the whole run's remaining time in the
 * middle, and the rest key on the right. Stopping the run and leaving it are menu actions, so
 * this bar stays a calm three-part line.
 */
@ComponentV2
export struct RunHeader {
  /** Step label: the numeral and the short step name, e.g. "one · scene". */
  @Param stepLabel: string = '';
  @Param elapsedSeconds: number = 0;
  @Param budgetSeconds: number = 0;
  @Param idPrefix: string = 'run';
  /** The author may run without a visible clock; the rest key stays either way. */
  @Param showTimer: boolean = true;
  @Param paused: boolean = false;
  @Param loweredByBody: boolean = false;
  @Event onRest: () => void = () => {
  };
  @Event onResume: () => void = () => {
  };

  private clock(): string {
    if (this.budgetSeconds <= 0) {
      return '未设预算';
    }
    const left = Math.max(0, this.budgetSeconds - this.elapsedSeconds);
    const minutes = Math.floor(left / 60);
    const seconds = left % 60;
    return `${minutes}:${seconds < 10 ? '0' : ''}${seconds}`;
  }

  build() {
    Column({ space: OfficialTokens.metric.gapSVp }) {
      Row({ space: OfficialTokens.metric.gapVp }) {
        Text(this.stepLabel)
          .id(`${this.idPrefix}_step_label`)
          .fontSize(OfficialTokens.font.bodyM)
          .fontWeight(FontWeight.Medium)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.brand)
          .maxLines(1)
          .layoutWeight(1)
          .offset({ y: 2.7 })

        if (this.showTimer) {
          Text(this.clock())
            .id(`${this.idPrefix}_clock`)
            .fontSize(OfficialTokens.font.bodyM)
            .fontWeight(FontWeight.Bold)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textPrimary)
            .maxLines(1)
            .textAlign(TextAlign.Center)
            .layoutWeight(1)
        } else {
          Text('这次不看时间')
            .id(`${this.idPrefix}_no_timer`)
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textTertiary)
            .textAlign(TextAlign.Center)
            .layoutWeight(1)
        }

        Row() {
          Text(this.paused ? '继续' : '休息')
            .id(this.paused ? `${this.idPrefix}_resume` : `${this.idPrefix}_rest`)
            .fontSize(OfficialTokens.font.bodyL)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(this.paused ? OfficialTokens.color.brand : OfficialTokens.color.textSecondary)
            .textAlign(TextAlign.End)
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.End)
        .constraintSize({ minHeight: OfficialTokens.size.touch })
        .clickEffect({ level: ClickEffectLevel.LIGHT })
        .onClick(() => {
          if (this.paused) {
            this.onResume();
          } else {
            this.onRest();
          }
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (this.loweredByBody) {
        Text('身体读数紧张，已默认降一档并减半预算；可以改回去。')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
      }
    }
    .width('100%')
    .margin({ top: -6.5 })
    .padding({ left: OfficialTokens.size.pageStart, right: OfficialTokens.size.pageEnd })
    .alignItems(HorizontalAlign.Start)
  }
}
