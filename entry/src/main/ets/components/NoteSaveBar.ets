import { AppTheme } from '../theme/AppTheme';

/** Primary save action that reports its own progress state. */
@ComponentV2
export struct NoteSaveBar {
  @Param saving: boolean = false;
  @Event onSave: () => void = () => {};

  build() {
    Row({ space: 8 }) {
      if (this.saving) {
        LoadingProgress()
          .width(18)
          .height(18)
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
    .height(44)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(this.saving ? AppTheme.color.primaryDisabled : AppTheme.color.primary)
    .borderRadius(AppTheme.radius.md)
    .accessibilityText(this.saving ? '正在保存速记' : '保存速记')
    .onClick(() => {
      if (!this.saving) {
        this.onSave();
      }
    })
  }
}
