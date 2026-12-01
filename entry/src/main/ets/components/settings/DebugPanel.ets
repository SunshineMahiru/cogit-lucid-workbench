import { OfficialTokens } from '../../theme/OfficialTokens';
import { OfficialListCard } from '../OfficialBlocks';

/** Debug-only fault switches; the settings page decides when to show it. */
@ComponentV2
export struct DebugPanel {
  @Event onSimulateEncryption: () => void = () => {};
  @Event onSimulateRestore: () => void = () => {};
  @Event onClearFlags: () => void = () => {};

  /** Small capsule action; alert text on a neutral backboard. */
  @Builder
  alertAction(label: string, action: () => void) {
    Text(label)
      .fontSize(OfficialTokens.font.bodyM)
      .fontColor(OfficialTokens.color.alert)
      .padding({ left: OfficialTokens.size.gapM, right: OfficialTokens.size.gapM })
      .height(OfficialTokens.metric.compactActionVp)
      .backgroundColor(OfficialTokens.color.page)
      .borderRadius(OfficialTokens.metric.compactActionVp / 2)
      .textAlign(TextAlign.Center)
      .maxLines(1)
      .textOverflow({ overflow: TextOverflow.Ellipsis })
      .margin({ right: OfficialTokens.metric.gapVp, bottom: OfficialTokens.metric.gapVp })
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .onClick(() => {
        action();
      })
  }

  /** Small capsule action; brand text on the light emphasize backboard. */
  @Builder
  brandAction(label: string, action: () => void) {
    Text(label)
      .fontSize(OfficialTokens.font.bodyM)
      .fontColor(OfficialTokens.color.onEmphasize)
      .padding({ left: OfficialTokens.size.gapM, right: OfficialTokens.size.gapM })
      .height(OfficialTokens.metric.compactActionVp)
      .backgroundColor(OfficialTokens.color.emphasize)
      .borderRadius(OfficialTokens.metric.compactActionVp / 2)
      .textAlign(TextAlign.Center)
      .maxLines(1)
      .textOverflow({ overflow: TextOverflow.Ellipsis })
      .margin({ right: OfficialTokens.metric.gapVp, bottom: OfficialTokens.metric.gapVp })
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .onClick(() => {
        action();
      })
  }

  build() {
    OfficialListCard() {
      Column({ space: OfficialTokens.metric.gapVp }) {
        Text('调试（仅 debug 构建）')
          .fontSize(OfficialTokens.font.subtitleM)
          .fontWeight(FontWeight.Medium)
          .lineHeight(OfficialTokens.metric.lineSubtitle)
          .fontColor(OfficialTokens.color.textPrimary)
          .width('100%')
        Text('故障开关用来验证失败分支，正式构建不读取这些标记。')
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textSecondary)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        Flex({ wrap: FlexWrap.Wrap }) {
          this.alertAction('模拟加密失败', () => {
            this.onSimulateEncryption();
          })
          this.alertAction('模拟恢复部分失败', () => {
            this.onSimulateRestore();
          })
          this.brandAction('清除调试标记', () => {
            this.onClearFlags();
          })
        }
        .width('100%')
      }
      .width('100%')
      .padding(OfficialTokens.size.gapL)
      .alignItems(HorizontalAlign.Start)
    }
  }
}
