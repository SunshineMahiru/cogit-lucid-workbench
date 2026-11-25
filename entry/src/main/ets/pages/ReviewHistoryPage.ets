import { AppTheme } from '../theme/AppTheme';
import { roleLineHeight } from '../theme/SurfaceSpec';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { SectionCard } from '../components/SectionCard';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { ReviewHistoryItem, ReviewService } from '../review';
import { RecentDecisionItem } from '../review/ReviewService';
import { ReviewDetailParams } from '../navigation/RouteParams';
import { ROUTES } from '../navigation/Routes';
import { previewStore } from '../preview/PreviewStore';

const DECISION_LABEL_LIMIT: number = 12;

/** Saved review sessions, newest first; taps open the read-only detail. */
@ComponentV2
export struct ReviewHistoryPage {
  @Local items: ReviewHistoryItem[] = [];
  @Local isLoading: boolean = true;
  @Local range: string = 'all';
  @Local period: string = 'all';
  @Local decisionFilter: string = '';
  @Local materialScope: string = 'all';
  @Local evidenceScope: string = 'all';
  @Local decisions: RecentDecisionItem[] = [];
  private navStack: NavPathStack | null = null;
  private hasShownOnce: boolean = false;

  aboutToAppear(): void {
    this.load();
  }

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.items = previewStore.reviewHistory();
      this.isLoading = false;
      return;
    }
    try {
      const service = await ReviewService.open(hostContext);
      this.items = await service.history();
      try {
        this.decisions = await service.recentDecisions(20);
      } catch (error) {
        this.decisions = [];
      }
      if (this.decisionFilter.length > 0) {
        this.items = await service.historyByDecision(this.decisionFilter);
      }
      this.isLoading = false;
    } catch (error) {
      this.items = previewStore.reviewHistory();
      this.isLoading = false;
      showFeedback(this.getUIContext(), '复盘历史加载失败，已切换到演示数据');
    }
  }

  /** Rows created inside the chosen range; all rows for 'all'. */
  private filtered(): ReviewHistoryItem[] {
    const byPeriod: ReviewHistoryItem[] = this.period === 'all' ? this.items :
      this.items.filter((item: ReviewHistoryItem) => item.period === this.period);
    let rows: ReviewHistoryItem[] = byPeriod;
    if (this.range !== 'all') {
      const days = this.range === '7d' ? 7 : 30;
      const since = Date.now() - days * 24 * 60 * 60 * 1000;
      rows = rows.filter((item: ReviewHistoryItem) => (item.createdAt ?? 0) >= since);
    }
    if (this.materialScope !== 'all') {
      rows = rows.filter((item: ReviewHistoryItem) => this.matchesCount(
        item.materialCount ?? 0, this.materialScope));
    }
    if (this.evidenceScope !== 'all') {
      rows = rows.filter((item: ReviewHistoryItem) => this.matchesCount(
        item.evidenceCount ?? 0, this.evidenceScope));
    }
    return rows;
  }

  /** True when a count matches the with/without bucket; 'all' always matches. */
  private matchesCount(count: number, filter: string): boolean {
    if (filter === 'with') {
      return count > 0;
    }
    if (filter === 'without') {
      return count === 0;
    }
    return true;
  }

  /** Narrow Chip label for one decision; long titles are cut to 12 characters. */
  private decisionLabel(title: string): string {
    const trimmed = title.trim();
    if (trimmed.length === 0) {
      return '未填写标题';
    }
    return trimmed.length > DECISION_LABEL_LIMIT ? trimmed.substring(0, DECISION_LABEL_LIMIT) : trimmed;
  }

  /** Replaces the rows with those citing the chosen decision; an empty id restores the full list. */
  private async selectDecision(id: string): Promise<void> {
    if (this.decisionFilter === id) {
      return;
    }
    this.decisionFilter = id;
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await ReviewService.open(hostContext);
      this.items = id.length === 0 ? await service.history() : await service.historyByDecision(id);
    } catch (error) {
      showFeedback(this.getUIContext(), '按决定筛选失败，请重试');
    }
  }

  private openDetail(reviewId: string): void {
    if (this.navStack === null) {
      return;
    }
    const params: ReviewDetailParams = { reviewId: reviewId };
    this.navStack.pushPathByName(ROUTES.REVIEW_DETAIL, params);
  }

  build() {
    AppDestination({
      route: 'review_history',
      title: '复盘历史',
      content: () => {
        this.reviewHistoryBody();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
      },
      onDestinationShown: () => {
        if (this.hasShownOnce) {
          this.load();
        } else {
          this.hasShownOnce = true;
        }
      }
    })
  }

  @Builder
  rangeChip(value: string, label: string, chipId: string) {
    Text(label)
      .id(chipId)
      .fontSize(AppTheme.font.caption)
      .fontColor(this.range === value ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
      .padding({ left: AppTheme.spacing.s10, right: AppTheme.spacing.s10, top: AppTheme.spacing.s4, bottom: AppTheme.spacing.s4 })
      .backgroundColor(this.range === value ? AppTheme.color.tint : AppTheme.color.chip)
      .borderRadius(AppTheme.radius.sm)
      .onClick(() => {
        this.range = value;
      })
  }

  @Builder
  periodChip(value: string, label: string, chipId: string) {
    Text(label)
      .id(chipId)
      .fontSize(AppTheme.font.caption)
      .fontColor(this.period === value ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
      .padding({ left: AppTheme.spacing.s10, right: AppTheme.spacing.s10, top: AppTheme.spacing.s4, bottom: AppTheme.spacing.s4 })
      .backgroundColor(this.period === value ? AppTheme.color.tint : AppTheme.color.chip)
      .borderRadius(AppTheme.radius.sm)
      .onClick(() => {
        this.period = value;
      })
  }

  @Builder
  decisionChip(value: string, label: string, chipId: string) {
    Text(label)
      .id(chipId)
      .fontSize(AppTheme.font.caption)
      .fontColor(this.decisionFilter === value ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
      .padding({ left: AppTheme.spacing.s10, right: AppTheme.spacing.s10, top: AppTheme.spacing.s4, bottom: AppTheme.spacing.s4 })
      .backgroundColor(this.decisionFilter === value ? AppTheme.color.tint : AppTheme.color.chip)
      .borderRadius(AppTheme.radius.sm)
      .onClick(() => {
        this.selectDecision(value);
      })
  }

  @Builder
  materialScopeChip(value: string, label: string, chipId: string) {
    Text(label)
      .id(chipId)
      .fontSize(AppTheme.font.caption)
      .fontColor(this.materialScope === value ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
      .padding({ left: AppTheme.spacing.s10, right: AppTheme.spacing.s10, top: AppTheme.spacing.s4, bottom: AppTheme.spacing.s4 })
      .backgroundColor(this.materialScope === value ? AppTheme.color.tint : AppTheme.color.chip)
      .borderRadius(AppTheme.radius.sm)
      .onClick(() => {
        this.materialScope = value;
      })
  }

  @Builder
  evidenceScopeChip(value: string, label: string, chipId: string) {
    Text(label)
      .id(chipId)
      .fontSize(AppTheme.font.caption)
      .fontColor(this.evidenceScope === value ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
      .padding({ left: AppTheme.spacing.s10, right: AppTheme.spacing.s10, top: AppTheme.spacing.s4, bottom: AppTheme.spacing.s4 })
      .backgroundColor(this.evidenceScope === value ? AppTheme.color.tint : AppTheme.color.chip)
      .borderRadius(AppTheme.radius.sm)
      .onClick(() => {
        this.evidenceScope = value;
      })
  }

  @Builder
  reviewHistoryBody() {
      Column() {
        if (this.isLoading) {
          Column() {
            LoadingProgress()
              .width(32)
              .height(32)
              .color(AppTheme.color.primary)
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else if (this.items.length === 0 && this.decisionFilter.length === 0) {
          Column() {
            NoteEmptyState({
              title: '还没有复盘记录',
              hint: '完成一次周复盘或月复盘后，会在这里留下锚点对照',
              dashed: true
            })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
          .padding({ left: AppTheme.spacing.page, right: AppTheme.spacing.page })
        } else {
          Column() {
            Text(`共 ${this.filtered().length} 条 · 只含已保存的复盘，草稿与未完成的复盘不计入`)
              .id('history_scope_note')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
              .padding({ left: AppTheme.spacing.page, right: AppTheme.spacing.page, top: AppTheme.spacing.page })

            Row({ space: 8 }) {
              this.periodChip('all', '全部周期', 'history_period_all')
              this.periodChip('week', '周复盘', 'history_period_week')
              this.periodChip('month', '月复盘', 'history_period_month')
            }
            .width('100%')
            .padding({ left: AppTheme.spacing.page, right: AppTheme.spacing.page, top: AppTheme.spacing.s8 })

            Row({ space: 8 }) {
              this.rangeChip('all', '全部', 'history_range_all')
              this.rangeChip('7d', '近七天', 'history_range_7d')
              this.rangeChip('30d', '近三十天', 'history_range_30d')
            }
            .width('100%')
            .padding({ left: AppTheme.spacing.page, right: AppTheme.spacing.page, top: AppTheme.spacing.s8 })

            Row({ space: 6 }) {
              this.materialScopeChip('all', '全部材料', 'history_material_all')
              this.materialScopeChip('with', '有材料', 'history_material_with')
              this.materialScopeChip('without', '无材料', 'history_material_without')
            }
            .width('100%')
            .padding({ left: AppTheme.spacing.page, right: AppTheme.spacing.page, top: AppTheme.spacing.s8 })

            Row({ space: 6 }) {
              this.evidenceScopeChip('all', '全部证据', 'history_evidence_all')
              this.evidenceScopeChip('with', '有证据', 'history_evidence_with')
              this.evidenceScopeChip('without', '无证据', 'history_evidence_without')
            }
            .width('100%')
            .padding({ left: AppTheme.spacing.page, right: AppTheme.spacing.page, top: AppTheme.spacing.s8 })

            Scroll() {
              Row({ space: 6 }) {
                this.decisionChip('', '全部决定', 'history_decision_all')
                ForEach(this.decisions, (decision: RecentDecisionItem) => {
                  this.decisionChip(decision.id, this.decisionLabel(decision.title), `history_decision_${decision.id}`)
                }, (decision: RecentDecisionItem) => decision.id)
              }
            }
            .width('100%')
            .padding({ left: AppTheme.spacing.page, right: AppTheme.spacing.page, top: AppTheme.spacing.s8 })
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)

            if (this.filtered().length === 0) {
              Column() {
                Text('当前条件下没有复盘')
                  .fontSize(AppTheme.font.body)
                  .fontColor(AppTheme.color.textMuted)
              }
              .width('100%')
              .layoutWeight(1)
              .justifyContent(FlexAlign.Center)
            } else {
              Scroll() {
                Column({ space: 8 }) {
                  ForEach(this.filtered(), (item: ReviewHistoryItem) => {
                    SectionCard({ contentPadding: 0 }) {
                      Column({ space: 5 }) {
                        Row({ space: 6 }) {
                          Text(item.periodLabel)
                            .fontSize(AppTheme.font.caption)
                            .fontColor(AppTheme.color.primaryDeep)
                            .padding({ left: AppTheme.spacing.s6, right: AppTheme.spacing.s6, top: AppTheme.spacing.s2, bottom: AppTheme.spacing.s2 })
                            .backgroundColor(AppTheme.color.tint)
                            .borderRadius(AppTheme.radius.sm)
                          Text(item.rangeLabel)
                            .fontSize(AppTheme.font.body)
                            .fontColor(AppTheme.color.textSecondary)
                            .layoutWeight(1)
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                          Text(item.createdAtLabel)
                            .fontSize(AppTheme.font.caption)
                            .fontColor(AppTheme.color.textMuted)
                        }
                        .width('100%')

                        Text(item.action.length > 0 ? item.action : '（未填写行动）')
                          .fontSize(AppTheme.font.bodyStrong)
                          .lineHeight(roleLineHeight('body'))
                          .fontColor(AppTheme.color.text)
                          .width('100%')
                          .maxLines(2)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })

                        Text(item.anchorCount > 0 ? `对照 ${item.anchorCount} 条锚点` : '未选择锚点')
                          .fontSize(AppTheme.font.caption)
                          .fontColor(AppTheme.color.textMuted)
                          .width('100%')
                      }
                      .width('100%')
                      .padding(AppTheme.spacing.s16)
                      .onClick(() => {
                        this.openDetail(item.id);
                      })
                    }
                  }, (item: ReviewHistoryItem) => item.id)
                }
                .width('100%')
                .padding(AppTheme.spacing.page)
              }
              .layoutWeight(1)
              .scrollBar(BarState.Off)
              .align(Alignment.Top)
            }
          }
          .width('100%')
          .height('100%')
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(Color.Transparent)
  }
}
