import { OfficialTokens } from '../theme/OfficialTokens';

/** One selectable chip with a touch target that never falls below the required minimum. */
@ComponentV2
export struct ChoiceChip {
  @Param label: string = '';
  @Param chipId: string = '';
  @Param selected: boolean = false;
  @Param disabledLook: boolean = false;
  @Event onTap: () => void = () => {
  };

  private tone(): ResourceColor {
    if (this.disabledLook) {
      return OfficialTokens.color.textTertiary;
    }
    return this.selected ? OfficialTokens.color.onBrand : OfficialTokens.color.onEmphasize;
  }

  private surface(): ResourceColor {
    if (this.disabledLook) {
      return OfficialTokens.color.secondary;
    }
    return this.selected ? OfficialTokens.color.brand : OfficialTokens.color.emphasize;
  }

  build() {
    Text(this.label)
      .id(this.chipId)
      .fontSize(OfficialTokens.font.bodyS)
      .fontColor(this.tone())
      .backgroundColor(this.surface())
      .padding({
        left: OfficialTokens.size.gapM,
        right: OfficialTokens.size.gapM
      })
      .constraintSize({ minHeight: OfficialTokens.metric.compactActionVp })
      .textAlign(TextAlign.Center)
      .borderRadius(OfficialTokens.metric.compactActionVp / 2)
      .margin({ right: OfficialTokens.size.gapS, bottom: OfficialTokens.size.gapS })
      .onClick(() => {
        this.onTap();
      })
  }
}