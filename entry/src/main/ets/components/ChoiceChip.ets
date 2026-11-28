import { AppTheme } from '../theme/AppTheme';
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
    return this.selected ? OfficialTokens.color.onBrand : OfficialTokens.color.textPrimary;
  }

  private surface(): ResourceColor {
    if (this.disabledLook) {
      return OfficialTokens.color.secondary;
    }
    return this.selected ? OfficialTokens.color.brand : OfficialTokens.color.secondary;
  }

  build() {
    Text(this.label)
      .id(this.chipId)
      .fontSize(OfficialTokens.font.bodyM)
      .fontColor(this.tone())
      .backgroundColor(this.surface())
      .padding({
        left: AppTheme.spacing.s12,
        right: AppTheme.spacing.s12,
        top: AppTheme.spacing.s4,
        bottom: AppTheme.spacing.s4
      })
      .constraintSize({ minHeight: AppTheme.spacing.touchMin })
      .textAlign(TextAlign.Center)
      .borderRadius(AppTheme.radius.badge)
      .margin({ right: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
      .onClick(() => {
        this.onTap();
      })
  }
}