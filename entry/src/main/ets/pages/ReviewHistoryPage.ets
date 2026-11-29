import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard, OfficialListRow, OfficialSectionTitle, OfficialSkeleton } from '../components/OfficialBlocks';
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
  /** The page scroll source; the system title bar blurs as it scrolls. */
  private pageScroller: Scroller = new Scroller();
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
      scroller: this.pageScroller,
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

  /** One filter chip: brand fill when chosen, grey backboard otherwise. */
  @Builder
  filterChip(chipId: string, label: string, chosen: boolean, onPick: () => void) {
    Text(label)
      .id(chipId)
      .fontSize(OfficialTokens.font.bodyM)
      .fontColor(chosen ? OfficialTokens.color.onBrand : OfficialTokens.color.textPrimary)
      .padding({
        left: OfficialTokens.size.gapM,
        right: OfficialTokens.size.gapM,
        top: OfficialTokens.size.gapS,
        bottom: OfficialTokens.size.gapS
      })
      .constraintSize({ minHeight: OfficialTokens.size.touch })
      .backgroundColor(chosen ? OfficialTokens.color.brand : OfficialTokens.color.secondary)
      .borderRadius(OfficialTokens.radius.button)
      .textAlign(TextAlign.Center)
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .onClick(() => {
        onPick();
      })
  }

  @Builder
  rangeChip(value: string, label: string, chipId: string) {
    this.filterChip(chipId, label, this.range === value, () => {
      this.range = value;
    })
  }

  @Builder
  periodChip(value: string, label: string, chipId: string) {
    this.filterChip(chipId, label, this.period === value, () => {
      this.period = value;
    })
  }

  @Builder
  decisionChip(value: string, label: string, chipId: string) {
    this.filterChip(chipId, label, this.decisionFilter === value, () => {
      this.selectDecision(value);
    })
  }

  @Builder
  materialScopeChip(value: string, label: string, chipId: string) {
    this.filterChip(chipId, label, this.materialScope === value, () => {
      this.materialScope = value;
    })
  }

  @Builder
  evidenceScopeChip(value: string, label: string, chipId: string) {
    this.filterChip(chipId, label, this.evidenceScope === value, () => {
      this.evidenceScope = value;
    })
  }

  @Builder
  reviewHistoryBody() {
    Column() {
      if (this.isLoading) {
        Column() {
          OfficialSkeleton({ rowCount: 5, skeletonId: 'history_loading' })
        }
        .width('100%')
        .layoutWeight(1)
        .padding({
          left: OfficialTokens.size.pageStart,
          right: OfficialTokens.size.pageEnd,
          top: OfficialTokens.size.gapL
        })
        .alignItems(HorizontalAlign.Start)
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
        .padding({
          left: OfficialTokens.size.pageStart,
          right: OfficialTokens.size.pageEnd
        })
      } else {
        Column() {
          Scroll(this.pageScroller) {
            Column({ space: OfficialTokens.metric.gapMVp }) {
              OfficialListRow({
                roundTop: true,
                roundBottom: true
              }) {
                Text(`共 ${this.filtered().length} 条 · 只含已保存的复盘，草稿与未完成的复盘不计入`)
                  .id('history_scope_note')
                  .fontSize(OfficialTokens.font.bodyS)
                  .lineHeight(OfficialTokens.metric.lineNote)
                  .fontColor(OfficialTokens.color.textSecondary)
                  .width('100%')
              }

              Column() {
                OfficialSectionTitle({ title: '周期' })
              }
              .width('100%')

              OfficialListRow({
                roundTop: true,
                roundBottom: true
              }) {
                Flex({ wrap: FlexWrap.Wrap }) {
                  this.periodChip('all', '全部周期', 'history_period_all')
                  this.periodChip('week', '周复盘', 'history_period_week')
                  this.periodChip('month', '月复盘', 'history_period_month')
                  this.rangeChip('all', '全部', 'history_range_all')
                  this.rangeChip('7d', '近七天', 'history_range_7d')
                  this.rangeChip('30d', '近三十天', 'history_range_30d')
                }
                .width('100%')
              }

              Column() {
                OfficialSectionTitle({ title: '材料与证据' })
              }
              .width('100%')

              OfficialListRow({
                roundTop: true,
                roundBottom: true
              }) {
                Column({ space: OfficialTokens.metric.gapVp }) {
                  Flex({ wrap: FlexWrap.Wrap }) {
                    this.materialScopeChip('all', '全部材料', 'history_material_all')
                    this.materialScopeChip('with', '有材料', 'history_material_with')
                    this.materialScopeChip('without', '无材料', 'history_material_without')
                  }
                  .width('100%')
                  Flex({ wrap: FlexWrap.Wrap }) {
                    this.evidenceScopeChip('all', '全部证据', 'history_evidence_all')
                    this.evidenceScopeChip('with', '有证据', 'history_evidence_with')
                    this.evidenceScopeChip('without', '无证据', 'history_evidence_without')
                  }
                  .width('100%')
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }

              Column() {
                OfficialSectionTitle({ title: '按涉及的决定筛选' })
              }
              .width('100%')

              OfficialListRow({
                roundTop: true,
                roundBottom: true
              }) {
                Scroll() {
                  Row({ space: OfficialTokens.metric.gapVp }) {
                    this.decisionChip('', '全部决定', 'history_decision_all')
                    ForEach(this.decisions, (decision: RecentDecisionItem) => {
                      this.decisionChip(decision.id, this.decisionLabel(decision.title), `history_decision_${decision.id}`)
                    }, (decision: RecentDecisionItem) => decision.id)
                  }
                  .width('100%')
                }
                .width('100%')
                .scrollable(ScrollDirection.Horizontal)
                .scrollBar(BarState.Off)
              }

              if (this.filtered().length === 0) {
                OfficialListRow({
                  roundTop: true,
                  roundBottom: true
                }) {
                  Text('当前条件下没有复盘')
                    .fontSize(OfficialTokens.font.bodyM)
                    .lineHeight(OfficialTokens.metric.lineBody)
                    .fontColor(OfficialTokens.color.textTertiary)
                    .width('100%')
                    .textAlign(TextAlign.Center)
                }
              } else {
                OfficialListCard() {
                  ForEach(this.filtered(), (item: ReviewHistoryItem, index: number) => {
                    OfficialListRow({
                      rowId: `history_row_${item.id}`,
                      inGroup: true,
                      dividerTop: index > 0,
                      primaryText: item.action.length > 0 ? item.action : '（未填写行动）',
                      secondaryText: `${item.periodLabel} · ${item.rangeLabel} · ${item.createdAtLabel}`,
                      description: item.anchorCount > 0 ? `对照 ${item.anchorCount} 条锚点` : '未选择锚点',
                      showChevron: true,
                      a11yText: `${item.periodLabel} ${item.rangeLabel} ${item.action}`,
                      onTap: () => {
                        this.openDetail(item.id);
                      }
                    })
                  }, (item: ReviewHistoryItem) => item.id)
                }
              }
            }
            .width('100%')
            .padding({
              left: OfficialTokens.size.pageStart,
              right: OfficialTokens.size.pageEnd,
              top: OfficialTokens.size.gapM,
              bottom: OfficialTokens.size.pageEnd
            })
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
          .layoutWeight(1)
          .scrollBar(BarState.Off)
          .align(Alignment.Top)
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
