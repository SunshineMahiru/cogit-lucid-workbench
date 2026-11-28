import { AppTheme } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';

/** Primary save action that reports its own progress state. */
@ComponentV2
export struct NoteSaveBar {
  @Param saving: boolean = false;
  @Event onSave: () => void = () => {};

  build() {
    Row({ space: AppTheme.spacing.s8 }) {
      if (this.saving) {
        LoadingProgress()
          .width(OfficialTokens.size.tabIcon)
          .height(OfficialTokens.size.tabIcon)
          .color(AppTheme.color.onPrimaryDisabled)
        Text('保存中')
          .fontSize(AppTheme.font.subtitle)
          .fontColor(AppTheme.color.onPrimaryDisabled)
      } else {
        Text('保存')
          .fontSize(AppTheme.font.subtitle)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppTheme.color.onPrimary)
      }
    }
    .width('100%')
    .height(OfficialTokens.size.touch)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(this.saving ? AppTheme.color.primaryDisabled : AppTheme.color.primary)
    .borderRadius(AppTheme.radius.control)
    .clickEffect({ level: ClickEffectLevel.LIGHT })
    .accessibilityText(this.saving ? '正在保存速记' : '保存速记')
    .onClick(() => {
      if (!this.saving) {
        this.onSave();
      }
    })
  }
}
