import { Anchor } from '../model/Anchor';
import { OfficialTokens } from '../theme/OfficialTokens';
import { OfficialListRow } from './OfficialBlocks';

/** One anchor row: version tag, plan shortcut and revision actions. */
@ComponentV2
export struct AnchorCard {
  @Param anchor: Anchor = { id: '', text: '', source: '', order: 0 };
  @Param index: number = 1;
  @Param showVersionsEntry: boolean = true;
  @Event onAttachPlan: () => void = () => {};
  @Event onRevise: () => void = () => {};
  @Event onRetire: () => void = () => {};
  @Event onVersions: () => void = () => {};

  /** Small brand text action; the capsule corner is half of the fixed height. */
  @Builder
  brandAction(label: string, actionId: string, action: () => void) {
    Text(label)
      .id(actionId)
      .fontSize(OfficialTokens.font.bodyM)
      .fontColor(OfficialTokens.color.brand)
      .padding({ left: OfficialTokens.size.gapM, right: OfficialTokens.size.gapM })
      .height(OfficialTokens.metric.compactActionVp)
      .backgroundColor(OfficialTokens.color.emphasize)
      .borderRadius(OfficialTokens.metric.compactActionVp / 2)
      .textAlign(TextAlign.Center)
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .onClick(() => {
        action();
      })
  }

  /** Small alert text action for the retire entry. */
  @Builder
  alertAction(label: string, actionId: string, action: () => void) {
    Text(label)
      .id(actionId)
      .fontSize(OfficialTokens.font.bodyM)
      .fontColor(OfficialTokens.color.alert)
      .padding({ left: OfficialTokens.size.gapM, right: OfficialTokens.size.gapM })
      .height(OfficialTokens.metric.compactActionVp)
      .backgroundColor(OfficialTokens.color.page)
      .borderRadius(OfficialTokens.metric.compactActionVp / 2)
      .textAlign(TextAlign.Center)
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .onClick(() => {
        action();
      })
  }

  build() {
    OfficialListRow({
      rowId: `anchor_card_${this.anchor.id}`,
      roundTop: true,
      roundBottom: true,
      a11yText: this.anchor.text
    }) {
      Column({ space: OfficialTokens.metric.gapVp }) {
        Row({ space: OfficialTokens.metric.gapMVp }) {
          Text(this.index < 10 ? `0${this.index}` : `${this.index}`)
            .fontSize(OfficialTokens.font.bodyM)
            .fontColor(OfficialTokens.color.brand)
            .width(OfficialTokens.size.titleIcon)
            .height(OfficialTokens.size.titleIcon)
            .textAlign(TextAlign.Center)
            .backgroundColor(OfficialTokens.color.emphasize)
            .borderRadius(OfficialTokens.radius.small)

          Column({ space: OfficialTokens.metric.tightGapVp }) {
            Text(this.anchor.text)
              .fontSize(OfficialTokens.font.bodyL)
              .fontWeight(FontWeight.Medium)
              .lineHeight(OfficialTokens.metric.lineBody)
              .fontColor(OfficialTokens.color.textPrimary)
              .width('100%')
            Text(this.anchor.source)
              .fontSize(OfficialTokens.font.bodyM)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .width('100%')
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Column({ space: OfficialTokens.metric.gapSVp }) {
            Text(`v${this.anchor.version ?? 1}`)
              .fontSize(OfficialTokens.font.captionL)
              .fontColor(OfficialTokens.color.textTertiary)
              .padding({
                left: OfficialTokens.size.gapS,
                right: OfficialTokens.size.gapS,
                top: OfficialTokens.metric.tightGapVp,
                bottom: OfficialTokens.metric.tightGapVp
              })
              .backgroundColor(OfficialTokens.color.page)
              .borderRadius(OfficialTokens.radius.small)
            if (this.anchor.synthetic === true) {
              Text('示例')
                .fontSize(OfficialTokens.font.captionL)
                .fontColor(OfficialTokens.color.warning)
                .padding({
                  left: OfficialTokens.size.gapS,
                  right: OfficialTokens.size.gapS,
                  top: OfficialTokens.metric.tightGapVp,
                  bottom: OfficialTokens.metric.tightGapVp
                })
                .backgroundColor(OfficialTokens.color.page)
                .borderRadius(OfficialTokens.radius.small)
            }
          }
          .alignItems(HorizontalAlign.End)
        }
        .width('100%')

        Row({ space: OfficialTokens.metric.gapVp }) {
          this.brandAction('关联计划', '', () => {
            this.onAttachPlan();
          })
          Blank()
          this.brandAction('修订', `anchor_revise_${this.anchor.id}`, () => {
            this.onRevise();
          })
          this.alertAction('停用', `anchor_retire_${this.anchor.id}`, () => {
            this.onRetire();
          })
          if (this.showVersionsEntry) {
            this.brandAction('查看版本', `anchor_versions_${this.anchor.id}`, () => {
              this.onVersions();
            })
          }
        }
        .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }
}
