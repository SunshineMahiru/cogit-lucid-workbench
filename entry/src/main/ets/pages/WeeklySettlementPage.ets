import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { OfficialPrimaryButton } from '../components/OfficialButtons';
import { SectionCard } from '../components/SectionCard';
import { ReviewPeriod, ReviewService, ReviewStats, emptyReviewStats } from '../review';
import { formatHitRate } from '../model/HomeModel';
import { ROUTES } from '../navigation/Routes';
import { PREVIEW_REVIEW_STATS } from '../preview/PreviewData';

const WEEK_MS = 7 * 24 * 60 * 60 * 1000;

/** Weekly settlement summary; this week and last week share the same projection. */
@ComponentV2
export struct WeeklySettlementPage {
  @Local stats: ReviewStats = emptyReviewStats();
  @Local weekOffset: number = 0;
  @Local isLoading: boolean = true;
  @Local isPreview: boolean = false;
  private service: ReviewService | null = null;
  private navStack: NavPathStack | null = null;

  async aboutToAppear(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.loadPreview();
      return;
    }
    try {
      this.service = await ReviewService.open(hostContext);
      await this.load();
    } catch (error) {
      this.loadPreview();
      showFeedback(this.getUIContext(), '周结算加载失败，已切换到演示数据');
    }
  }

  private loadPreview(): void {
    this.isPreview = true;
    this.stats = this.weekOffset === 0 ? PREVIEW_REVIEW_STATS : {
      rangeLabel: '上一周',
      noteCount: 0,
      decisionCount: 0,
      pendingPredictions: 2,
      settledPredictions: 3,
      hitRate: 67,
      anchorCount: 2
    };
    this.isLoading = false;
  }

  private async load(): Promise<void> {
    if (this.isPreview) {
      this.loadPreview();
      return;
    }
    if (this.service === null) {
      return;
    }
    this.isLoading = true;
    try {
      this.stats = await this.service.loadStatsFor(ReviewPeriod.WEEK, Date.now() + this.weekOffset * WEEK_MS);
    } catch (error) {
      showFeedback(this.getUIContext(), '周结算加载失败');
    } finally {
      this.isLoading = false;
    }
  }

  private selectOffset(offset: number): void {
    if (this.weekOffset === offset) {
      return;
    }
    this.weekOffset = offset;
    this.load();
  }

  private openReview(): void {
    if (this.navStack !== null) {
      this.navStack.pushPathByName(ROUTES.REVIEW, null);
    }
  }

  @Builder
  offsetChip(label: string, value: number) {
    Text(label)
      .fontSize(OfficialTokens.font.bodyM)
      .fontColor(this.weekOffset === value ? OfficialTokens.color.onBrand : OfficialTokens.color.textPrimary)
      .padding({
        left: OfficialTokens.size.gapM,
        right: OfficialTokens.size.gapM,
        top: OfficialTokens.size.gapS,
        bottom: OfficialTokens.size.gapS
      })
      .constraintSize({ minHeight: OfficialTokens.size.touch })
      .backgroundColor(this.weekOffset === value ? OfficialTokens.color.brand : OfficialTokens.color.secondary)
      .borderRadius(OfficialTokens.radius.button)
      .textAlign(TextAlign.Center)
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .onClick(() => {
        this.selectOffset(value);
      })
  }

  @Builder
  metric(value: string, label: string) {
    Column({ space: OfficialTokens.metric.tightGapVp }) {
      Text(value)
        .fontSize(OfficialTokens.font.titleM)
        .fontWeight(FontWeight.Medium)
        .lineHeight(OfficialTokens.metric.lineTitle)
        .fontColor(OfficialTokens.color.textPrimary)
      Text(label)
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textSecondary)
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center)
  }

  build() {
    AppDestination({
      route: 'review_weekly',
      title: '周结算',
      content: () => {
        this.weeklySettlementBody();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
      }
    })
  }

  @Builder
  weeklySettlementBody() {
      if (this.isLoading) {
        Column() {
          LoadingProgress()
            .width(OfficialTokens.size.tabIcon)
            .height(OfficialTokens.size.tabIcon)
            .color(OfficialTokens.color.brand)
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor(Color.Transparent)
      } else {
        Column() {
          Scroll() {
            Column({ space: OfficialTokens.metric.gapMVp }) {
              Row({ space: OfficialTokens.metric.gapVp }) {
                this.offsetChip('本周', 0)
                this.offsetChip('上周', -1)
                Blank()
                Text(this.stats.rangeLabel)
                  .fontSize(OfficialTokens.font.bodyS)
                  .lineHeight(OfficialTokens.metric.lineNote)
                  .fontColor(OfficialTokens.color.textTertiary)
              }
              .width('100%')

              SectionCard({ contentPadding: OfficialTokens.size.gapL }) {
                Column({ space: OfficialTokens.metric.gapMVp }) {
                  Row() {
                    this.metric(`${this.stats.noteCount}`, '速记')
                    this.metric(`${this.stats.decisionCount}`, '决策')
                  }
                  .width('100%')
                  Row() {
                    this.metric(`${this.stats.settledPredictions}`, '已结算预测')
                    this.metric(formatHitRate(this.stats.hitRate, this.stats.settledPredictions), '命中率')
                  }
                  .width('100%')
                }
                .width('100%')
              }

              SectionCard({ contentPadding: OfficialTokens.size.gapL }) {
                Column({ space: OfficialTokens.metric.gapVp }) {
                  Row() {
                    Text('待结算预测')
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textSecondary)
                    Blank()
                    Text(`${this.stats.pendingPredictions} 条`)
                      .fontSize(OfficialTokens.font.bodyL)
                      .fontWeight(FontWeight.Medium)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textPrimary)
                  }
                  .width('100%')
                  Row() {
                    Text('价值锚点')
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textSecondary)
                    Blank()
                    Text(`${this.stats.anchorCount} 条`)
                      .fontSize(OfficialTokens.font.bodyL)
                      .fontWeight(FontWeight.Medium)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textPrimary)
                  }
                  .width('100%')
                  Text('周结算只汇总本机记录，不写入新的结算表；复盘结果仍由四步表单保存。')
                    .fontSize(OfficialTokens.font.bodyS)
                    .lineHeight(OfficialTokens.metric.lineNote)
                    .fontColor(OfficialTokens.color.textTertiary)
                    .width('100%')
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }
            }
            .width('100%')
            .padding({
              left: OfficialTokens.size.pageStart,
              right: OfficialTokens.size.pageEnd,
              top: OfficialTokens.size.gapM,
              bottom: OfficialTokens.size.gapL
            })
          }
          .layoutWeight(1)
          .scrollBar(BarState.Off)
          .align(Alignment.Top)

          Row() {
            OfficialPrimaryButton({
              label: '开始周复盘',
              fill: true,
              onTap: () => {
                this.openReview();
              }
            })
          }
          .width('100%')
          .padding({
            left: OfficialTokens.size.pageStart,
            right: OfficialTokens.size.pageEnd,
            top: OfficialTokens.size.gapS,
            bottom: OfficialTokens.size.gapL
          })
        }
        .width('100%')
        .height('100%')
        .backgroundColor(Color.Transparent)
      }
  }
}
