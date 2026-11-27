import { AppTheme, withAlpha } from '../theme/AppTheme';

/**
 * The two official button forms: a text button that keeps the page calm, and an emphasized
 * button for the current action. Both keep the 48 vp touch target and the 20 vp control radius;
 * an unavailable button dims only its label to 40%, leaving the backboard as it is.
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

  private labelColor(): ResourceColor {
    if (this.emphasized) {
      return this.disabled ? withAlpha(AppTheme.color.onPrimary, 0.4) : AppTheme.color.onPrimary;
    }
    if (this.disabled) {
      return withAlpha(AppTheme.color.inkQuiet, 0.4);
    }
    return this.muted ? AppTheme.color.textSecondary : AppTheme.color.inkQuiet;
  }

  build() {
    Text(this.label)
      .id(this.buttonId)
      .fontSize(AppTheme.font.body)
      .fontColor(this.labelColor())
      .padding({
        left: AppTheme.spacing.s16,
        right: AppTheme.spacing.s16,
        top: AppTheme.spacing.s8,
        bottom: AppTheme.spacing.s8
      })
      .constraintSize({ minWidth: AppTheme.spacing.touch, minHeight: AppTheme.spacing.touch })
      .textAlign(TextAlign.Center)
      .borderRadius(AppTheme.radius.control)
      .backgroundColor(this.emphasized ? AppTheme.color.primary : Color.Transparent)
      .onClick(() => {
        if (this.disabled) {
          return;
        }
        this.onTap();
      })
  }
}
