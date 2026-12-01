import { AppTheme } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { BackgroundImageSource } from '../settings/PageBackgroundService';

/** Bottom sheet listing the three places a background picture can come from. */
@ComponentV2
export struct ImageSourceSheet {
  @Event onPick: (source: BackgroundImageSource) => void = () => {
  };

  @Builder
  option(title: string, hint: string, source: BackgroundImageSource) {
    Column({ space: 2 }) {
      Text(title)
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.text)
      Text(hint)
        .fontSize(AppTheme.font.note)
        .fontColor(AppTheme.color.textMuted)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16, top: AppTheme.spacing.s10, bottom: AppTheme.spacing.s10 })
    .backgroundColor(AppTheme.color.surfaceAlt)
    .borderRadius(OfficialTokens.metric.radiusCardVp)
    .accessibilityText(title)
    .onClick(() => {
      this.onPick(source);
    })
  }

  build() {
    Column({ space: 10 }) {
      Text('图片从哪来')
        .fontSize(AppTheme.font.bodyStrong)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppTheme.color.text)
        .width('100%')
        .padding({ left: AppTheme.spacing.s4 })
      this.option('从相册选择', '挑一张已经存好的照片', BackgroundImageSource.GALLERY)
      this.option('拍一张', '打开系统相机，按快门后回到这里', BackgroundImageSource.CAMERA)
      this.option('选择文件', '从文件管理里挑 PNG、JPG、WEBP 或 HEIF', BackgroundImageSource.FILES)
    }
    .width('100%')
    .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16, top: AppTheme.spacing.s16, bottom: AppTheme.spacing.s24 })
    .alignItems(HorizontalAlign.Start)
  }
}
