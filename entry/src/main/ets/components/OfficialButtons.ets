import { OfficialTokens } from '../theme/OfficialTokens';

/**
 * Primary action: the official brand capsule at the recommended control height. A disabled
 * button keeps its size and only changes backboard and label, so nothing shifts.
 */
@ComponentV2
export struct OfficialPrimaryButton {
  @Param label: string = '';
  @Param buttonId: string = '';
  @Param allowsTap: boolean = true;
  @Event onTap: () => void = () => {
  };

  build() {
    Button(this.label)
      .id(this.buttonId)
      .type(ButtonType.Capsule)
      .height(OfficialTokens.size.touch)
      .padding({ left: OfficialTokens.size.gapL, right: OfficialTokens.size.gapL })
      .fontSize(OfficialTokens.font.bodyL)
      .fontWeight(FontWeight.Medium)
      .backgroundColor(this.allowsTap ? OfficialTokens.color.brand : OfficialTokens.color.skeleton)
      .fontColor(this.allowsTap ? OfficialTokens.color.onBrand : OfficialTokens.color.textFourth)
      .enabled(this.allowsTap)
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .onClick(() => {
        if (this.allowsTap) {
          this.onTap();
        }
      })
  }
}
