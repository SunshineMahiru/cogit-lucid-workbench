import { AppTheme } from '../theme/AppTheme';

/**
 * The two official button forms: a primary button filled with the brand colour and a text
 * button that keeps the page calm. Both keep the 48 vp touch target and the control radius;
 * an unavailable primary takes the official disabled fill instead of dimming its backboard.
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

  /** Primary fill; the disabled form is the official grey rather than a translucent brand. */
  private fillColor(): ResourceColor {
    if (!this.emphasized) {
      return Color.Transparent;
    }
    return this.disabled ? AppTheme.color.primaryDisabled : AppTheme.color.primary;
  }

  private labelColor(): ResourceColor {
    if (this.emphasized) {
      return this.disabled ? AppTheme.color.onPrimaryDisabled : AppTheme.color.onPrimary;
    }
    if (this.disabled) {
      return AppTheme.color.textMuted;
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
