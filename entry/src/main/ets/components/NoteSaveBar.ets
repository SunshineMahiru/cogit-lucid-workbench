import { OfficialTokens } from '../theme/OfficialTokens';

/** Primary save action that reports its own progress state. */
@ComponentV2
export struct NoteSaveBar {
  @Param saving: boolean = false;
  @Event onSave: () => void = () => {};

  build() {
    Row({ space: OfficialTokens.size.gapS }) {
      if (this.saving) {
        LoadingProgress()
          .width(OfficialTokens.size.tabIcon)
          .height(OfficialTokens.size.tabIcon)
          .color(OfficialTokens.color.onBrand)
          .opacity(this.saving ? 0.4 : 1)
        Text('保存中')
          .fontSize(OfficialTokens.font.bodyL)
          .fontColor(OfficialTokens.color.onBrand)
          .opacity(this.saving ? 0.4 : 1)
      } else {
        Text('保存')
          .fontSize(OfficialTokens.font.bodyL)
          .fontWeight(FontWeight.Medium)
          .fontColor(OfficialTokens.color.onBrand)
      }
    }
    .width('100%')
    .height(48)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(OfficialTokens.color.brand)
    .borderRadius(OfficialTokens.metric.radiusControlVp)
    .clickEffect({ level: ClickEffectLevel.LIGHT })
    .accessibilityText(this.saving ? '正在保存速记' : '保存速记')
    .onClick(() => {
      if (!this.saving) {
        this.onSave();
      }
    })
  }
}
