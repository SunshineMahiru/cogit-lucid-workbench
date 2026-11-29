import { OfficialTokens } from '../theme/OfficialTokens';

/**
 * Primary action: the official brand capsule at the recommended control height. The unavailable
 * state keeps the backboard and the size, fading only the label to forty percent.
 */
@ComponentV2
export struct OfficialPrimaryButton {
  @Param label: string = '';
  @Param buttonId: string = '';
  @Param allowsTap: boolean = true;
  @Event onTap: () => void = () => {
  };

  build() {
    Button() {
      Text(this.label)
        .fontSize(OfficialTokens.font.bodyL)
        .fontWeight(FontWeight.Medium)
        .fontColor(OfficialTokens.color.onBrand)
        .opacity(this.allowsTap ? 1 : 0.4)
    }
    .id(this.buttonId)
    .type(ButtonType.Capsule)
    .height(OfficialTokens.size.touch)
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
