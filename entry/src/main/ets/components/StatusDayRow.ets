import { OfficialTokens } from '../theme/OfficialTokens';
import { StatusDayRow as StatusRow } from '../status';
import { capacityText } from '../model/CapacityJudgment';
import { isReadingUnknown } from '../analysis/status/ReadingPresence';

/** One status day: date, sleep bar, reading counts, capacity judgment and body evidence. */
@ComponentV2
export struct StatusDayRow {
  @Param row: StatusRow = {
    id: '',
    date: '',
    sleepHours: 0,
    exerciseCount: 0,
    alertCount: 0,
    note: '',
    bodySignals: '',
    functionState: '',
    emotion: '',
    environment: '',
    capacity: '',
    functionGain: '',
    costPaid: '',
    unknownReadings: '',
    correctedAt: 0,
    revisions: [],
    flags: []
  };
  @Param compact: boolean = false;

  private sleepText(): string {
    return isReadingUnknown(this.row.unknownReadings, 'sleep') ? '睡眠未记录' : `${this.row.sleepHours} 小时`;
  }

  build() {
    Column({ space: OfficialTokens.metric.gapSVp }) {
      Row() {
        Text(this.row.date)
          .fontSize(OfficialTokens.font.bodyL)
          .fontColor(OfficialTokens.color.textSecondary)
        Blank()
        if (this.row.capacity.length > 0) {
          Text(capacityText(this.row.capacity))
            .fontSize(OfficialTokens.font.bodyS)
            .fontColor(OfficialTokens.color.brand)
            .padding({
              left: OfficialTokens.metric.gapSVp,
              right: OfficialTokens.metric.gapSVp,
              top: OfficialTokens.metric.tightGapVp,
              bottom: OfficialTokens.metric.tightGapVp
            })
            .backgroundColor(OfficialTokens.color.emphasize)
            .borderRadius(OfficialTokens.radius.small)
            .margin({ right: OfficialTokens.metric.gapSVp })
        }
        Text(this.sleepText())
          .fontSize(OfficialTokens.font.bodyL)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.row.flags.length > 0 ? OfficialTokens.color.warning :
            (isReadingUnknown(this.row.unknownReadings, 'sleep') ?
              OfficialTokens.color.textTertiary : OfficialTokens.color.textPrimary))
      }
      .width('100%')

      if (!isReadingUnknown(this.row.unknownReadings, 'sleep')) {
        Progress({ value: this.row.sleepHours, total: 10, type: ProgressType.Linear })
          .height(6)
          .color(this.row.flags.length > 0 ? OfficialTokens.color.warning : OfficialTokens.color.brand)
          .backgroundColor(OfficialTokens.color.secondary)
      }

      Row({ space: OfficialTokens.metric.gapMVp }) {
        Text(isReadingUnknown(this.row.unknownReadings, 'exercise') ? '运动未记录' : `运动 ${this.row.exerciseCount} 次`)
          .fontSize(OfficialTokens.font.bodyM)
          .fontColor(OfficialTokens.color.textSecondary)
        Text(isReadingUnknown(this.row.unknownReadings, 'alert') ? '报警未记录' : `报警 ${this.row.alertCount} 次`)
          .fontSize(OfficialTokens.font.bodyM)
          .fontColor(OfficialTokens.color.textSecondary)
        Blank()
        if (this.row.flags.length > 0) {
          Text(`${this.row.flags.length} 项观察提示`)
            .fontSize(OfficialTokens.font.bodyS)
            .fontColor(OfficialTokens.color.warning)
            .padding({
              left: OfficialTokens.metric.gapSVp,
              right: OfficialTokens.metric.gapSVp,
              top: OfficialTokens.metric.tightGapVp,
              bottom: OfficialTokens.metric.tightGapVp
            })
            .backgroundColor(OfficialTokens.color.secondary)
            .borderRadius(OfficialTokens.radius.small)
        }
      }
      .width('100%')

      if (this.row.correctedAt > 0) {
        Text('这一天改过读数，原读数保留在历史里')
          .fontSize(OfficialTokens.font.bodyS)
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
      }

      if (!this.compact && this.row.bodySignals.length > 0) {
        Text(`身体信号：${this.row.bodySignals}`)
          .fontSize(OfficialTokens.font.bodyM)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }

      if (!this.compact && this.row.note.length > 0) {
        Text(this.row.note)
          .fontSize(OfficialTokens.font.bodyM)
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}
