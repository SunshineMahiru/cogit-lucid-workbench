import { AppTheme } from '../theme/AppTheme';

/** Single pill tag shared by every module; tone/surface come from the caller. */
@ComponentV2
export struct TagChip {
  @Param label: string = '';
  @Param chipId: string = '';
  @Param tone: ResourceColor = AppTheme.color.primary;
  @Param surface: ResourceColor = AppTheme.color.evPracticeSurface;
  @Param selected: boolean = false;
  @Event onTap: () => void = () => {
  };

  build() {
    Text(this.label)
      .id(this.chipId)
      .fontSize(AppTheme.font.caption)
      .fontColor(this.selected ? this.tone : AppTheme.color.textSecondary)
      .fontWeight(this.selected ? FontWeight.Medium : FontWeight.Regular)
      .padding({ left: AppTheme.spacing.s12, right: AppTheme.spacing.s12, top: AppTheme.spacing.s4, bottom: AppTheme.spacing.s4 })
      .constraintSize({ minWidth: AppTheme.spacing.touchMin, minHeight: AppTheme.spacing.touchMin })
      .textAlign(TextAlign.Center)
      .backgroundColor(this.selected ? this.surface : AppTheme.color.chip)
      .borderRadius(AppTheme.radius.badge)
      .border({ width: this.selected ? 1 : 0, color: this.tone })
      .onClick(() => {
        this.onTap();
      })
  }
}