import { AppTheme } from '../theme/AppTheme';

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
    return this.emphasized ? AppTheme.color.primary : Color.Transparent;
  }

  private labelColor(): ResourceColor {
    if (this.emphasized) {
      return AppTheme.color.onPrimary;
    }
    return this.muted ? AppTheme.color.textSecondary : AppTheme.color.inkQuiet;
  }

  build() {
    Row() {
      Text(this.label)
        .fontSize(AppTheme.font.body)
        .fontColor(this.labelColor())
        .opacity(this.disabled ? 0.4 : 1)
        .textAlign(TextAlign.Center)
    }
    .id(this.buttonId)
    .padding({
      left: AppTheme.spacing.s16,
      right: AppTheme.spacing.s16,
      top: AppTheme.spacing.s8,
      bottom: AppTheme.spacing.s8
    })
    .constraintSize({ minWidth: AppTheme.spacing.touch, minHeight: AppTheme.spacing.touch })
    .justifyContent(FlexAlign.Center)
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
