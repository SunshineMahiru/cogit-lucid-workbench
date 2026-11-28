import { AppTheme } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { roleLineHeight } from '../theme/SurfaceSpec';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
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
      .fontSize(AppTheme.font.bodyStrong)
      .fontColor(this.weekOffset === value ? AppTheme.color.onPrimary : AppTheme.color.text)
      .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16, top: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
      .backgroundColor(this.weekOffset === value ? AppTheme.color.primary : AppTheme.color.chip)
      .borderRadius(AppTheme.radius.lg)
      .onClick(() => {
        this.selectOffset(value);
      })
  }

  @Builder
  metric(value: string, label: string) {
    Column({ space: 3 }) {
      Text(value)
        .fontSize(AppTheme.font.headline)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppTheme.color.text)
      Text(label)
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textSecondary)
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
            .color(AppTheme.color.primary)
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor(Color.Transparent)
      } else {
        Column() {
          Scroll() {
            Column({ space: 12 }) {
              Row({ space: 8 }) {
                this.offsetChip('本周', 0)
                this.offsetChip('上周', -1)
                Blank()
                Text(this.stats.rangeLabel)
                  .fontSize(AppTheme.font.caption)
                  .fontColor(AppTheme.color.textMuted)
              }
              .width('100%')

              SectionCard() {
                Column({ space: 12 }) {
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

              SectionCard() {
                Column({ space: 8 }) {
                  Row() {
                    Text('待结算预测')
                      .fontSize(AppTheme.font.body)
                      .fontColor(AppTheme.color.textSecondary)
                    Blank()
                    Text(`${this.stats.pendingPredictions} 条`)
                      .fontSize(AppTheme.font.bodyStrong)
                      .fontColor(AppTheme.color.text)
                  }
                  .width('100%')
                  Row() {
                    Text('价值锚点')
                      .fontSize(AppTheme.font.body)
                      .fontColor(AppTheme.color.textSecondary)
                    Blank()
                    Text(`${this.stats.anchorCount} 条`)
                      .fontSize(AppTheme.font.bodyStrong)
                      .fontColor(AppTheme.color.text)
                  }
                  .width('100%')
                  Text('周结算只汇总本机记录，不写入新的结算表；复盘结果仍由四步表单保存。')
                    .fontSize(AppTheme.font.caption)
                    .lineHeight(roleLineHeight('note'))
                    .fontColor(AppTheme.color.textMuted)
                    .width('100%')
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }
            }
            .width('100%')
            .padding(AppTheme.spacing.page)
          }
          .layoutWeight(1)
          .scrollBar(BarState.Off)
          .align(Alignment.Top)

          Column() {
            Text('开始周复盘')
              .fontSize(AppTheme.font.subtitle)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppTheme.color.onPrimary)
              .width('100%')
              .textAlign(TextAlign.Center)
              .padding({ top: AppTheme.spacing.s12, bottom: AppTheme.spacing.s12 })
              .backgroundColor(AppTheme.color.primary)
              .borderRadius(AppTheme.radius.control)
              .onClick(() => {
                this.openReview();
              })
          }
          .width('100%')
          .padding({ left: AppTheme.spacing.page, right: AppTheme.spacing.page, top: AppTheme.spacing.s8, bottom: AppTheme.spacing.s24 })
        }
        .width('100%')
        .height('100%')
        .backgroundColor(Color.Transparent)
      }
  }
}
