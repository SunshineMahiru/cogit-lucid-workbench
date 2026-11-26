import { AppTheme } from '../theme/AppTheme';

/** A text action with the recommended touch target and the official control radius. */
@ComponentV2
export struct TextButton {
  @Param label: string = '';
  @Param buttonId: string = '';
  @Param muted: boolean = false;
  @Event onTap: () => void = () => {
  };

  build() {
    Text(this.label)
      .id(this.buttonId)
      .fontSize(AppTheme.font.body)
      .fontColor(this.muted ? AppTheme.color.textSecondary : AppTheme.color.inkQuiet)
      .padding({
        left: AppTheme.spacing.s16,
        right: AppTheme.spacing.s16,
        top: AppTheme.spacing.s8,
        bottom: AppTheme.spacing.s8
      })
      .constraintSize({ minWidth: AppTheme.spacing.touch, minHeight: AppTheme.spacing.touch })
      .textAlign(TextAlign.Center)
      .borderRadius(AppTheme.radius.control)
      .onClick(() => {
        this.onTap();
      })
  }
}