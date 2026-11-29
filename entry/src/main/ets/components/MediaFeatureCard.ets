import { OfficialTokens } from '../theme/OfficialTokens';

/**
 * One image record with a title, a short explanation and a single brand action. The card shows a
 * neutral synthetic placeholder until a picture is supplied or when the picture fails; it never
 * chooses the record itself.
 */
@ComponentV2
export struct MediaFeatureCard {
  @Param cardId: string = '';
  @Param title: string = '';
  @Param description: string = '';
  @Param actionLabel: string = '';
  @Param actionId: string = '';
  @Param image: Resource | undefined = undefined;
  @Param actionEnabled: boolean = true;
  @Event onAction: () => void = () => {
  };
  @Local imageFailed: boolean = false;

  @Builder
  placeholder() {
    Column() {
      Text('合成旧照')
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textTertiary)
        .maxLines(1)
    }
    .width(112)
    .height(116)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(OfficialTokens.color.secondary)
    .borderRadius(OfficialTokens.radius.small)
  }

  @Builder
  figure() {
    if (this.image !== undefined && !this.imageFailed) {
      Image(this.image)
        .width(112)
        .height(116)
        .objectFit(ImageFit.Cover)
        .borderRadius(OfficialTokens.radius.small)
        .onError(() => {
          this.imageFailed = true;
        })
    } else {
      this.placeholder()
    }
  }

  build() {
    Row({ space: OfficialTokens.size.gapM }) {
      this.figure()

      Column({ space: OfficialTokens.metric.gapVp }) {
        Text(this.title)
          .id(`${this.cardId}_title`)
          .fontSize(OfficialTokens.font.bodyL)
          .fontWeight(FontWeight.Medium)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')

        if (this.description.length > 0) {
          Text(this.description)
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
        }

        Blank()

        if (this.actionLabel.length > 0) {
          Button() {
            Text(this.actionLabel)
              .fontSize(OfficialTokens.font.bodyM)
              .fontWeight(FontWeight.Medium)
              .fontColor(OfficialTokens.color.onBrand)
              .opacity(this.actionEnabled ? 1 : 0.4)
          }
          .id(this.actionId)
          .type(ButtonType.Capsule)
          .height(OfficialTokens.metric.compactActionVp)
          .padding({ left: OfficialTokens.size.gapM, right: OfficialTokens.size.gapM })
          .backgroundColor(OfficialTokens.color.brand)
          .clickEffect({ level: ClickEffectLevel.LIGHT })
          .onClick(() => {
            if (this.actionEnabled) {
              this.onAction();
            }
          })
        }
      }
      .height(116)
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding(OfficialTokens.size.gapM)
    .backgroundColor(OfficialTokens.color.listCard)
    .borderRadius(OfficialTokens.radius.card)
    .id(this.cardId)
    .alignItems(VerticalAlign.Top)
  }
}
