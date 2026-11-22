import { AppTheme } from '../theme/AppTheme';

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
      return AppTheme.color.textMuted;
    }
    return this.selected ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary;
  }

  private surface(): ResourceColor {
    if (this.disabledLook) {
      return AppTheme.color.surfaceAlt;
    }
    return this.selected ? AppTheme.color.tint : AppTheme.color.chip;
  }

  build() {
    Text(this.label)
      .id(this.chipId)
      .fontSize(AppTheme.font.caption)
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