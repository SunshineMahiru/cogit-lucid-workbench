import { PredictionItem } from '../model/HomeModel';
import { todayDateString } from '../prediction';
import { AppTheme } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { OfficialStatusPill, OfficialStatusTone } from './OfficialStatusPill';

/**
 * Pending prediction card. The parent passes the item through @Param and the card holds no
 * mutable state, so the list can reuse it freely.
 */
@ComponentV2
export struct PredictionCard {
  @Param item: PredictionItem = { id: '', title: '', confidence: 0, dueDate: '' };
  @Event onTap: () => void = () => {};

  private dueLabel(): string {
    const today = todayDateString();
    if (this.item.dueDate < today) {
      return '已到期';
    }
    if (this.item.dueDate === today) {
      return '今日到期';
    }
    return '待结算';
  }

  /** A pending prediction is active whatever its due date; the date line keeps the urgency. */
  private dueTone(): OfficialStatusTone {
    return OfficialStatusTone.ACTIVE;
  }

  build() {
    Column({ space: 10 }) {
      Row() {
        OfficialStatusPill({
          label: this.dueLabel(),
          tone: this.dueTone(),
          pillId: `prediction_due_${this.item.id}`
        })
          .margin({ right: AppTheme.spacing.s6 })
        Text(this.item.title)
          .fontSize(AppTheme.font.subtitle)
          .fontColor(AppTheme.color.text)
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(`${this.item.confidence}%`)
          .fontSize(AppTheme.font.subtitle)
          .fontColor(AppTheme.color.primary)
          .margin({ left: AppTheme.spacing.s8 })
      }
      .width('100%')

      Row() {
        Text('置信度')
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.textSecondary)
        Blank()
        Text(this.item.dueDate)
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.textSecondary)
      }
      .width('100%')
    }
    .width('100%')
    .padding(AppTheme.spacing.s16)
    .backgroundColor(AppTheme.color.surface)
    .borderRadius(OfficialTokens.metric.radiusCardVp)
    .onClick(() => {
      this.onTap();
    })
  }
}
