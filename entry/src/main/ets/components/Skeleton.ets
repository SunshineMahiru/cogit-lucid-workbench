import { AppTheme } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { SkeletonRow, SkeletonSpec, skeletonSpec } from '../theme/SkeletonSpec';

/**
 * Static skeleton placeholder for first-load states: shape-only blocks without any
 * text or animation. Bars take the track colour, blocks the heat-empty colour.
 */
@ComponentV2
export struct Skeleton {
  /** Placeholder surface: 'list' renders card rows, 'remote' chart blocks, 'block' one card. */
  @Param surface: string = 'list';
  /** Node id used by milestone-level layout dumps. */
  @Param nodeId: string = '';

  private spec: SkeletonSpec = skeletonSpec(this.surface);

  @Builder
  cardRow(row: SkeletonRow) {
    Column({ space: AppTheme.spacing.s6 }) {
      Row()
        .width(`${row.titlePercent}%`)
        .height(14)
        .backgroundColor(AppTheme.color.track)
        .borderRadius(AppTheme.radius.xs)
      Row()
        .width(`${row.summaryPercent}%`)
        .height(10)
        .backgroundColor(AppTheme.color.track)
        .borderRadius(AppTheme.radius.xs)
      Row()
        .width(`${row.timePercent}%`)
        .height(20)
        .backgroundColor(AppTheme.color.track)
        .borderRadius(AppTheme.radius.sm)
    }
    .width('100%')
  }

  @Builder
  blockShape(name: string) {
    if (name === 'axis') {
      Row()
        .width('100%')
        .height(120)
        .backgroundColor(AppTheme.color.heatEmpty)
        .borderRadius(OfficialTokens.metric.radiusCardVp)
    } else if (name === 'bars') {
      Column({ space: AppTheme.spacing.s6 }) {
        Row()
          .width('90%')
          .height(8)
          .backgroundColor(AppTheme.color.track)
          .borderRadius(AppTheme.radius.xs)
        Row()
          .width('70%')
          .height(8)
          .backgroundColor(AppTheme.color.track)
          .borderRadius(AppTheme.radius.xs)
        Row()
          .width('82%')
          .height(8)
          .backgroundColor(AppTheme.color.track)
          .borderRadius(AppTheme.radius.xs)
      }
      .width('100%')
    } else if (name === 'scatter' || name === 'card') {
      Row()
        .width('100%')
        .height(name === 'scatter' ? 100 : 80)
        .backgroundColor(AppTheme.color.heatEmpty)
        .borderRadius(OfficialTokens.metric.radiusCardVp)
    }
  }

  build() {
    Column({ space: AppTheme.spacing.s8 }) {
      ForEach(this.spec.rows, (row: SkeletonRow) => {
        this.cardRow(row)
      }, (row: SkeletonRow, index: number) => `${index}`)
      ForEach(this.spec.blocks, (name: string) => {
        this.blockShape(name)
      }, (name: string, index: number) => `${index}`)
    }
    .id(this.nodeId)
    .width('100%')
  }
}