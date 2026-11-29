import { OfficialTokens } from '../theme/OfficialTokens';

/**
 * The two official button forms: a primary button filled with the brand colour and a text
 * button that keeps the page calm. Both keep the 48 vp touch target and the control radius;
 * an unavailable button keeps its backboard and fades only the label to forty percent.
 */
@ComponentV2
export struct TextButton {
  @Param label: string = '';
  @Param buttonId: string = '';
  @Param muted: boolean = false;
  @Param emphasized: boolean = false;
  @Param disabled: boolean = false;
  @Event onTap: () => void = () => {
  };

  private fillColor(): ResourceColor {
    return this.emphasized ? OfficialTokens.color.brand : Color.Transparent;
  }

  private labelColor(): ResourceColor {
    if (this.emphasized) {
      return OfficialTokens.color.onBrand;
    }
    return this.muted ? OfficialTokens.color.textSecondary : OfficialTokens.color.brand;
  }

  build() {
    Row() {
      Text(this.label)
        .fontSize(OfficialTokens.font.bodyL)
        .fontColor(this.labelColor())
        .opacity(this.disabled ? 0.4 : 1)
        .textAlign(TextAlign.Center)
    }
    .id(this.buttonId)
    .padding({
      left: OfficialTokens.size.gapL,
      right: OfficialTokens.size.gapL,
      top: OfficialTokens.size.gapS,
      bottom: OfficialTokens.size.gapS
    })
    .constraintSize({ minWidth: OfficialTokens.size.touch, minHeight: 48 })
    .justifyContent(FlexAlign.Center)
    .borderRadius(OfficialTokens.metric.radiusControlVp)
    .backgroundColor(this.fillColor())
    .clickEffect({ level: ClickEffectLevel.LIGHT })
    .onClick(() => {
      if (this.disabled) {
        return;
      }
      this.onTap();
    })
  }
}
