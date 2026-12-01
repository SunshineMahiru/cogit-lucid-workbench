import { OfficialTokens } from '../../theme/OfficialTokens';
import { OfficialListCard } from '../OfficialBlocks';

/** Backup, restore, wipe and refresh actions; the page owns the busy and confirmation state. */
@ComponentV2
export struct DataManagementCard {
  @Param dataBusy: boolean = false;
  @Param clearArmed: boolean = false;
  @Param encryptionFallback: boolean = false;
  @Event onBackup: () => void = () => {};
  @Event onRestore: () => void = () => {};
  @Event onClear: () => void = () => {};
  @Event onRetryEncryption: () => void = () => {};
  @Event onRefreshHome: () => void = () => {};

  /** Small capsule action; brand text on the light emphasize backboard. */
  @Builder
  brandAction(label: string, a11y: string, action: () => void) {
    Text(label)
      .fontSize(OfficialTokens.font.bodyM)
      .fontColor(OfficialTokens.color.onEmphasize)
      .padding({ left: OfficialTokens.size.gapM, right: OfficialTokens.size.gapM })
      .height(OfficialTokens.metric.compactActionVp)
      .backgroundColor(OfficialTokens.color.emphasize)
      .borderRadius(OfficialTokens.metric.compactActionVp / 2)
      .textAlign(TextAlign.Center)
      .accessibilityText(a11y)
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .onClick(() => {
        action();
      })
  }

  /** Small capsule action; alert text on a neutral backboard. */
  @Builder
  alertAction(label: string, a11y: string, action: () => void) {
    Text(label)
      .fontSize(OfficialTokens.font.bodyM)
      .fontColor(OfficialTokens.color.alert)
      .padding({ left: OfficialTokens.size.gapM, right: OfficialTokens.size.gapM })
      .height(OfficialTokens.metric.compactActionVp)
      .backgroundColor(OfficialTokens.color.page)
      .borderRadius(OfficialTokens.metric.compactActionVp / 2)
      .textAlign(TextAlign.Center)
      .accessibilityText(a11y)
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .onClick(() => {
        action();
      })
  }

  build() {
    OfficialListCard() {
      Column({ space: OfficialTokens.metric.gapVp }) {
        Text('数据管理')
          .fontSize(OfficialTokens.font.subtitleM)
          .fontWeight(FontWeight.Medium)
          .lineHeight(OfficialTokens.metric.lineSubtitle)
          .fontColor(OfficialTokens.color.textPrimary)
          .width('100%')
        Text('备份包含记录、身份、设置与本地图片；封存内容只留本机，不进备份，恢复时也不会被覆盖。恢复需选择 .cogitbackup 文件。')
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
        Row({ space: OfficialTokens.metric.gapVp }) {
          this.brandAction(this.dataBusy ? '处理中…' : '备份并另存', '备份本地数据并另存', () => {
            this.onBackup();
          })
          this.brandAction('恢复备份', '从备份文件恢复数据', () => {
            this.onRestore();
          })
          this.alertAction(this.clearArmed ? '确认清空' : '清空全部数据',
            this.clearArmed ? '确认清空全部数据' : '清空全部数据，需要二次确认', () => {
              this.onClear();
            })
        }
        .width('100%')

        if (this.encryptionFallback) {
          Row({ space: OfficialTokens.metric.gapVp }) {
            this.alertAction('重新尝试加密', '清除加密失败标记，重启应用后再次尝试加密', () => {
              this.onRetryEncryption();
            })
          }
          .width('100%')
        }

        Row({ space: OfficialTokens.metric.gapVp }) {
          this.brandAction('刷新首页数据', '重新读取本地记录并刷新首页摘要', () => {
            this.onRefreshHome();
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
