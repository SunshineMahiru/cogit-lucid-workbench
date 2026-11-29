import { OfficialTokens } from '../theme/OfficialTokens';
import { OfficialPrimaryButton } from './OfficialButtons';
import { RUN_ENTRIES, RunEntry, runEntryLabel } from '../model/RunTemplate';

/**
 * The single card that starts a run: the current opening, the three equal openings and the one
 * primary action. Every opening begins the same run, so the rows are plain choices, not forms.
 */
@ComponentV2
export struct ReviewStartCard {
  @Event onStart: () => void = () => {
  };

  /** The three openings keep the words of the design sheet. */
  private hint(entry: RunEntry): string {
    if (entry === 'act') {
      return '先写下准备做的决定';
    }
    if (entry === 'claim') {
      return '从一条到期判断开始';
    }
    return '从一段现场往回看';
  }

  @Builder
  startRow(entry: RunEntry, divider: boolean) {
    Column() {
      if (divider) {
        Divider()
          .strokeWidth(OfficialTokens.metric.hairlineVp)
          .color(OfficialTokens.color.divider)
      }
      Column({ space: OfficialTokens.metric.tightGapVp }) {
        Text(runEntryLabel(entry))
          .fontSize(OfficialTokens.font.subtitleL)
          .fontWeight(FontWeight.Medium)
          .lineHeight(OfficialTokens.metric.lineSubtitle)
          .fontColor(OfficialTokens.color.textPrimary)
          .width('100%')
        Text(this.hint(entry))
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
      }
      .width('100%')
      .padding({ top: OfficialTokens.size.gapM, bottom: OfficialTokens.size.gapM })
      .alignItems(HorizontalAlign.Start)
    }
    .id(`run.start.${entry}`)
    .width('100%')
    .accessibilityText(`${runEntryLabel(entry)}，${this.hint(entry)}`)
    .clickEffect({ level: ClickEffectLevel.LIGHT })
    .onClick(() => {
      this.onStart();
    })
  }

  build() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Column({ space: OfficialTokens.metric.gapVp }) {
        Column({ space: OfficialTokens.metric.gapVp }) {
          Stack({ alignContent: Alignment.Center }) {
            Row()
              .width('100%')
              .height('100%')
              .backgroundColor(OfficialTokens.color.brand)
              .opacity(0.12)
              .borderRadius(OfficialTokens.radius.small)
            Text('现在')
              .fontSize(OfficialTokens.font.bodyS)
              .fontWeight(FontWeight.Medium)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.brand)
          }
          .height(24)
          .width(56)

          Text('从一段现场开始')
            .id('review.home.title')
            .fontSize(OfficialTokens.font.titleM)
            .fontWeight(FontWeight.Bold)
            .lineHeight(OfficialTokens.metric.lineTitle)
            .fontColor(OfficialTokens.color.textPrimary)
            .width('100%')
            .margin({ top: OfficialTokens.size.gapS })

          Text('选择起手，应用会带上相关材料。')
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        Column() {
          ForEach(RUN_ENTRIES, (entry: RunEntry, index: number) => {
            this.startRow(entry, index > 0)
          }, (entry: RunEntry) => entry)
        }
        .width('100%')

        OfficialPrimaryButton({
          label: '开始省察',
          buttonId: 'review.home.start',
          fill: true,
          onTap: () => {
            this.onStart();
          }
        })
          .width('100%')
          .margin({ top: OfficialTokens.metric.gapVp })
      }
      .width('100%')
      .padding({
        left: OfficialTokens.size.gapL,
        right: OfficialTokens.size.gapL,
        top: OfficialTokens.size.gapL,
        bottom: OfficialTokens.size.gapS
      })
      .backgroundColor(OfficialTokens.color.listCard)
      .borderRadius(OfficialTokens.radius.card)

      Text('三种起手都可以换材料')
        .id('run.start.change')
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')
        .height(OfficialTokens.metric.captureActionVp)
        .textAlign(TextAlign.Center)
        .accessibilityText('三种起手都可以换材料')
    }
    .width('100%')
  }
}
