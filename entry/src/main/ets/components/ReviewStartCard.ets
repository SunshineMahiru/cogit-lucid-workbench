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
      Column({ space: 0 }) {
        Text(runEntryLabel(entry))
          .id(`run.start.${entry}.title`)
          .fontSize(OfficialTokens.type.s20)
          .lineHeight(OfficialTokens.metric.lineSubtitle)
          .fontColor(OfficialTokens.color.textPrimary)
          .width('100%')
        Text(this.hint(entry))
          .id(`run.start.${entry}.hint`)
          .fontSize(OfficialTokens.type.s14)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
      }
      .width('100%')
      .padding({ top: 20, bottom: 17.5 })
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
    Column({ space: 4 }) {
      Column({ space: 0 }) {
        Column({ space: 0 }) {
          Stack({ alignContent: Alignment.Center }) {
            Row()
              .width('100%')
              .height('100%')
              .backgroundColor(OfficialTokens.color.emphasize)
              .borderRadius(2)
            Text('现在')
              .id('review.home.chip.text')
              .fontSize(OfficialTokens.type.s14)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.onEmphasize)
          }
          .id('review.home.chip')
          .height(26)
          .width(58)

          Text('从一段现场开始')
            .id('review.home.title')
            .fontSize(OfficialTokens.type.s24)
            .fontWeight(FontWeight.Bold)
            .lineHeight(OfficialTokens.metric.lineTitle)
            .fontColor(OfficialTokens.color.textPrimary)
            .width('100%')
            .margin({ top: 29 })

          Text('选择起手，应用会带上相关材料。')
            .id('review.home.desc')
            .fontSize(OfficialTokens.type.s16)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
            .margin({ top: 50 })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        Column() {
          ForEach(RUN_ENTRIES, (entry: RunEntry, index: number) => {
            this.startRow(entry, index > 0)
          }, (entry: RunEntry) => entry)
        }
        .width('100%')
        .margin({ top: 21 })

        OfficialPrimaryButton({
          label: '开始省察',
          buttonId: 'review.home.start',
          labelId: 'review.home.start.text',
          fill: true,
          onTap: () => {
            this.onStart();
          }
        })
          .width('100%')
          .margin({ top: 6 })
      }
      .id('review.home.card')
      .width('100%')
      .padding({
        left: OfficialTokens.size.gapL,
        right: OfficialTokens.size.gapL,
        top: 20,
        bottom: 32.5
      })
      .backgroundColor(OfficialTokens.color.listCard)
      .borderRadius(OfficialTokens.metric.radiusCardVp)

      Text('三种起手都可以换材料')
        .id('run.start.change')
        .fontSize(OfficialTokens.type.s14)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')
        .height(OfficialTokens.metric.lineNote)
        .textAlign(TextAlign.Center)
        .accessibilityText('三种起手都可以换材料')
    }
    .width('100%')
  }
}
