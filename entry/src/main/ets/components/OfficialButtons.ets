import { OfficialTokens } from '../theme/OfficialTokens';

/**
 * Primary action: the official brand capsule at the recommended control height. The unavailable
 * state keeps the backboard and the size, fading only the label to forty percent.
 */
@ComponentV2
export struct OfficialPrimaryButton {
  @Param label: string = '';
  @Param buttonId: string = '';
  /** Element id of the label, for callers that compare the text box to a design node. */
  @Param labelId: string = '';
  @Param allowsTap: boolean = true;
  /** Fill the available width; the default keeps the capsule at its label width. */
  @Param fill: boolean = false;
  @Event onTap: () => void = () => {
  };

  build() {
    Button() {
      Text(this.label)
        .id(this.labelId)
        .fontSize(OfficialTokens.font.bodyM)
        .fontColor(OfficialTokens.color.onBrand)
        .opacity(this.allowsTap ? 1 : 0.4)
    }
    .id(this.buttonId)
    .type(ButtonType.Normal)
    .width(this.fill ? '100%' : 152)
    .height(48)
    .borderRadius(OfficialTokens.metric.radiusControlVp)
    .padding({ left: OfficialTokens.size.gapL, right: OfficialTokens.size.gapL })
    .backgroundColor(OfficialTokens.color.brand)
    .stateEffect(this.allowsTap)
    .clickEffect({ level: ClickEffectLevel.LIGHT })
    .onClick(() => {
      if (this.allowsTap) {
        this.onTap();
      }
    })
  }
}
