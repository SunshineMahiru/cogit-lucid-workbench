import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from '../components/Feedback';
import {
  PredictionListItem,
  PredictionQuickFilter,
  PredictionService,
  PredictionSummary,
  filterPredictionItems,
  todayDateString
} from '../prediction';
import { PredictionStatus } from '../model/PredictionStatus';
import { formatHitRate, hitRateCaption } from '../model/HomeModel';
import { PredictionDetailParams, PredictionCreateParams } from '../navigation/RouteParams';
import { ROUTES } from '../navigation/Routes';
import { PredictionListCard } from '../components/PredictionListCard';
import { AnalyticsView } from './AnalyticsView';
import { previewStore } from '../preview/PreviewStore';
import { MetaStateStore, MonitorLevel } from '../settings/MetaStateStore';
import { reviewCalibrationNodeId } from '../analysis/meta/CalibrationNode';
import { OfficialListRow, OfficialSectionTitle, OfficialSkeleton } from '../components/OfficialBlocks';
import { TextButton } from '../components/TextButton';

const PAGE_SIZE = 20;
const QUICK_PAGE_SIZE = 1000;

/**
 * Prediction log body shared by the prediction tab and the prediction list route. One List is the
 * only scroll container: summary, filters, rows, load-more, the dashboard heading and the dashboard
 * itself are all items in the same stream.
 */
@ComponentV2
export struct PredictionLogView {
  @Require @Param pathStack: NavPathStack;
  /** Host-owned counter; every change reloads the first page and the summary. */
  @Param refreshToken: number = 0;
  /** Host-owned counter; every change scrolls to the embedded dashboard. */
  @Param scrollToStatsToken: number = 0;
  /** Hides each dashboard card's explanation behind its notes toggle. */
  @Param collapsibleNotes: boolean = true;
  /** Status selected when the page opens; null shows every prediction. */
  @Param initialFilter: PredictionStatus | null = null;
  /** The route host may hide the dashboard; the tab always shows it. */
  @Param showDashboard: boolean = true;
  @Local service: PredictionService | null = null;
  @Local items: PredictionListItem[] = [];
  @Local summary: PredictionSummary = { total: 0, pending: 0, settled: 0, hits: 0, hitRate: 0 };
  @Local filter: PredictionStatus | null = null;
  @Local quick: PredictionQuickFilter = 'all';
  @Local isLoading: boolean = true;
  /** True after the first successful load; later refreshes keep the rows on screen. */
  @Local hasLoaded: boolean = false;
  @Local isLoadingMore: boolean = false;
  @Local hasMore: boolean = false;
  @Local isPreview: boolean = false;
  @Local listVersion: number = 0;
  @Local monitorLevel: MonitorLevel = 'full';
  @Local noReasonMode: boolean = false;
  /** Bumped by the dashboard's own refresh so the embedded charts reload with the rows. */
  @Local analyticsToken: number = 0;
  /** A failed refresh keeps the rows and the charts on screen and reports it in place. */
  @Local refreshFailed: boolean = false;
  private scroller: Scroller = new Scroller();
  private loadToken: number = 0;
  private lastPushAt: number = 0;
  /** Scroll offset and row count captured on the way into a detail; both are restored on return. */
  private savedOffset: number = 0;
  private savedCount: number = 0;

  aboutToAppear(): void {
    this.filter = this.initialFilter;
    this.openService();
    this.loadMonitorStrength();
  }

  @Monitor('refreshToken')
  onRefreshToken(): void {
    this.analyticsToken += 1;
    this.refresh();
  }

  @Monitor('initialFilter')
  onInitialFilterChanged(): void {
    this.filter = this.initialFilter;
    this.quick = 'all';
    this.refresh();
  }

  @Monitor('scrollToStatsToken')
  onScrollToStats(): void {
    if (!this.showDashboard) {
      return;
    }
    this.scroller.scrollToIndex(this.dashboardIndex(), false, ScrollAlign.START);
  }

  /** Position of the dashboard heading in the list stream, mirroring the item order in build(). */
  private dashboardIndex(): number {
    let index = 2;
    if (this.refreshFailed) {
      index += 1;
    }
    if (this.isLoading && !this.hasLoaded) {
      index += 1;
    } else if (this.items.length === 0) {
      if (!this.refreshFailed) {
        index += 1;
      }
    } else {
      index += this.items.length;
    }
    if (this.hasMore) {
      index += 1;
    }
    return index;
  }

  /** A failed read keeps the fullest level, so a storage error never hides the chart. */
  private async loadMonitorStrength(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const store = await MetaStateStore.open(hostContext);
      const meta = await store.load();
      this.monitorLevel = meta.monitorLevel;
      this.noReasonMode = meta.noReasonMode;
    } catch (error) {
      this.monitorLevel = 'full';
      this.noReasonMode = false;
    }
  }

  private async openService(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.loadPreview();
      return;
    }
    try {
      this.service = await PredictionService.open(hostContext);
      await this.refresh();
    } catch (error) {
      this.loadPreview();
      this.refreshFailed = true;
      showFeedback(this.getUIContext(), '加载失败，已切换到演示数据');
    }
  }

  private retryRead(): void {
    if (this.service === null) {
      this.isPreview = false;
      this.openService();
      return;
    }
    this.refresh();
  }

  private loadPreview(): void {
    this.isPreview = true;
    this.items = this.applyQuick(previewStore.listPredictions(this.filter));
    this.listVersion += 1;
    this.summary = previewStore.predictionSummary();
    this.isLoading = false;
    this.hasLoaded = true;
    this.refreshFailed = false;
  }

  /** The dashboard's visible refresh: the rows, the summary and the embedded charts reload. */
  private refreshDashboard(): void {
    this.analyticsToken += 1;
    this.refresh();
  }

  /** `minRows` keeps a deeper page loaded when the list reloads after a detail visit. */
  async refresh(minRows: number = 0): Promise<void> {
    if (this.isPreview) {
      this.items = this.applyQuick(previewStore.listPredictions(this.filter));
      this.listVersion += 1;
      this.summary = previewStore.predictionSummary();
      this.isLoading = false;
      this.hasLoaded = true;
      this.refreshFailed = false;
      return;
    }
    if (this.service === null) {
      return;
    }
    const token = ++this.loadToken;
    this.isLoading = true;
    try {
      const limit = this.quick === 'all' ? Math.max(PAGE_SIZE, minRows) : QUICK_PAGE_SIZE;
      const rows = await this.service.listPage(this.filter, limit, 0);
      if (token !== this.loadToken) {
        return;
      }
      this.items = this.applyQuick(rows);
      this.listVersion += 1;
      this.hasMore = this.quick === 'all' && rows.length >= limit;
      // The rows are usable before the summary returns; a slow or failed summary must not blank them.
      this.hasLoaded = true;
      this.refreshFailed = false;
      const summary: PredictionSummary = await this.service.summary();
      if (token !== this.loadToken) {
        return;
      }
      this.summary = summary;
    } catch (error) {
      if (token !== this.loadToken) {
        return;
      }
      this.refreshFailed = true;
    } finally {
      if (token === this.loadToken) {
        this.isLoading = false;
      }
    }
  }

  private async loadMore(): Promise<void> {
    if (this.service === null || this.isLoadingMore || !this.hasMore) {
      return;
    }
    const token = this.loadToken;
    const filter = this.filter;
    this.isLoadingMore = true;
    try {
      const next = await this.service.listPage(filter, PAGE_SIZE, this.items.length);
      // A refresh or filter change while paging must not append the old page.
      if (token !== this.loadToken || filter !== this.filter) {
        return;
      }
      this.items = this.items.concat(next);
      this.listVersion += 1;
      this.hasMore = next.length >= PAGE_SIZE;
    } catch (error) {
      showFeedback(this.getUIContext(), '加载更多失败，请重试');
    } finally {
      this.isLoadingMore = false;
    }
  }

  private selectFilter(status: PredictionStatus | null): void {
    this.filter = status;
    this.quick = 'all';
    this.refresh();
  }

  private selectQuick(quick: PredictionQuickFilter): void {
    const next: PredictionQuickFilter = this.quick === quick ? 'all' : quick;
    this.quick = next;
    // Turning the quick filter off returns to the unfiltered list instead of keeping pending only.
    this.filter = next === 'all' ? null : PredictionStatus.PENDING;
    this.refresh();
  }

  private applyQuick(items: PredictionListItem[]): PredictionListItem[] {
    return filterPredictionItems(items, this.quick, todayDateString(Date.now()));
  }

  private openDetail(predictionId: string): void {
    const now = Date.now();
    if (now - this.lastPushAt < 600) {
      return;
    }
    this.lastPushAt = now;
    this.savedOffset = this.scroller.currentOffset().yOffset;
    this.savedCount = this.items.length;
    const params: PredictionDetailParams = { predictionId: predictionId };
    this.pathStack.pushPathByName(ROUTES.PREDICTION_DETAIL, params, () => {
      this.refresh(this.savedCount).then(() => {
        this.restoreOffset();
      });
    });
  }

  /** Returning from a detail keeps the reader where the row was; a first-page list already fits. */
  private restoreOffset(): void {
    if (this.savedOffset <= 0) {
      return;
    }
    this.scroller.scrollTo({ xOffset: 0, yOffset: this.savedOffset, animation: false });
  }

  private openCreate(): void {
    const now = Date.now();
    if (now - this.lastPushAt < 600) {
      return;
    }
    this.lastPushAt = now;
    const params: PredictionCreateParams = { sourcePredictionId: null };
    this.pathStack.pushPathByName(ROUTES.PREDICTION_CREATE, params, () => {
      this.refresh();
    });
  }

  private emptyTitle(): string {
    if (this.quick === 'due') {
      return '没有到期待结算的预测';
    }
    if (this.quick === 'revised') {
      return '没有待修订的预测';
    }
    if (this.filter === PredictionStatus.PENDING) {
      return '暂无待结算预测';
    }
    if (this.filter === PredictionStatus.SETTLED) {
      return '暂无已结算预测';
    }
    return '还没有判断记录。';
  }

  /** Filter chip: the brand capsule when selected, the quiet grey one otherwise. */
  @Builder
  filterChip(label: string, selected: boolean, action: () => void) {
    Text(label)
      .fontSize(OfficialTokens.font.bodyM)
      .fontColor(selected ? OfficialTokens.color.onBrand : OfficialTokens.color.textPrimary)
      .padding({
        left: OfficialTokens.size.gapM,
        right: OfficialTokens.size.gapM,
        top: OfficialTokens.size.gapS,
        bottom: OfficialTokens.size.gapS
      })
      .constraintSize({ minHeight: OfficialTokens.size.touch })
      .backgroundColor(selected ? OfficialTokens.color.brand : OfficialTokens.color.secondary)
      .borderRadius(OfficialTokens.radius.button)
      .textAlign(TextAlign.Center)
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .onClick(() => {
        action();
      })
  }

  /** A failed read reports itself above the rows it could not replace. */
  @Builder
  readErrorRow() {
    OfficialListRow({
      roundTop: true,
      roundBottom: true
    }) {
      Row({ space: OfficialTokens.metric.gapVp }) {
        Text('判断记录没有读出来，原因可能是存储暂时不可用。')
          .id('prediction.list.error')
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .layoutWeight(1)
        TextButton({
          label: '重试',
          buttonId: 'prediction.list.retry',
          muted: true,
          onTap: () => {
            this.retryRead();
          }
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
  }

  @Builder
  summaryCell(value: string, label: string, brandValue: boolean) {
    Column({ space: OfficialTokens.metric.tightGapVp }) {
      Text(value)
        .fontSize(OfficialTokens.font.titleM)
        .fontWeight(FontWeight.Medium)
        .lineHeight(OfficialTokens.metric.lineTitle)
        .fontColor(brandValue ? OfficialTokens.color.brand : OfficialTokens.color.textPrimary)
        .maxLines(1)
      Text(label)
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textSecondary)
        .maxLines(1)
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  summaryCard() {
    OfficialListRow({
      roundTop: true,
      roundBottom: true
    }) {
      Row() {
        this.summaryCell(formatHitRate(this.summary.hitRate, this.summary.settled),
          hitRateCaption(this.summary.settled), true)
        this.summaryCell(String(this.summary.pending), '待结算', false)
        this.summaryCell(String(this.summary.settled), '已结算', false)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)
    }
  }

  @Builder
  filterRow() {
    Scroll() {
      Row({ space: OfficialTokens.metric.gapVp }) {
        this.filterChip('全部', this.filter === null && this.quick === 'all', () => {
          this.selectFilter(null);
        })
        this.filterChip('待结算', this.filter === PredictionStatus.PENDING && this.quick === 'all', () => {
          this.selectFilter(PredictionStatus.PENDING);
        })
        this.filterChip('已结算', this.filter === PredictionStatus.SETTLED && this.quick === 'all', () => {
          this.selectFilter(PredictionStatus.SETTLED);
        })
        this.filterChip('到期待结算', this.quick === 'due', () => {
          this.selectQuick('due');
        })
        this.filterChip('待修订', this.quick === 'revised', () => {
          this.selectQuick('revised');
        })
      }
    }
    .scrollable(ScrollDirection.Horizontal)
    .scrollBar(BarState.Off)
    .width('100%')
  }

  /** One sentence and one secondary action; the filter row above still says what was filtered. */
  @Builder
  listEmpty() {
    OfficialListRow({
      roundTop: true,
      roundBottom: true
    }) {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        Text(this.emptyTitle())
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
          .textAlign(TextAlign.Center)
        Text('写一条')
          .id('prediction.list.empty_create')
          .fontSize(OfficialTokens.font.bodyM)
          .fontWeight(FontWeight.Medium)
          .fontColor(OfficialTokens.color.brand)
          .constraintSize({ minHeight: OfficialTokens.size.touch })
          .padding({ left: OfficialTokens.size.gapL, right: OfficialTokens.size.gapL })
          .textAlign(TextAlign.Center)
          .accessibilityText('新建一条判断')
          .onClick(() => {
            this.openCreate();
          })
      }
      .width('100%')
      .padding({ top: OfficialTokens.size.gapL, bottom: OfficialTokens.size.gapL })
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
    }
  }

  @Builder
  dashboardHeading() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      OfficialSectionTitle({
        title: '数据看板',
        actionLabel: '刷新',
        actionId: 'prediction.dashboard.refresh',
        onAction: () => {
          this.refreshDashboard();
        }
      })
      Text('看板说明默认收起，点卡片里的「说明」展开')
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')

      if (this.refreshFailed) {
        Row({ space: OfficialTokens.metric.gapVp }) {
          Text('刷新没有成功，已显示的内容还在。')
            .id('prediction.dashboard.refresh_error')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .layoutWeight(1)
          TextButton({
            label: '重试',
            buttonId: 'prediction.dashboard.retry',
            muted: true,
            onTap: () => {
              this.refreshDashboard();
            }
          })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }
    }
    .width('100%')
  }

  build() {
    List({ space: OfficialTokens.metric.gapMVp, scroller: this.scroller }) {
      ListItem() {
        this.summaryCard()
      }

      ListItem() {
        this.filterRow()
      }

      if (this.refreshFailed) {
        ListItem() {
          this.readErrorRow()
        }
      }

      if (this.isLoading && !this.hasLoaded) {
        ListItem() {
          Column() {
            OfficialSkeleton({ rowCount: 4, skeletonId: 'prediction.list.skeleton' })
          }
          .width('100%')
          .padding(OfficialTokens.size.gapM)
          .alignItems(HorizontalAlign.Start)
        }
      } else if (this.items.length === 0) {
        if (!this.refreshFailed) {
          ListItem() {
            this.listEmpty()
          }
        }
      } else {
        ForEach(this.items, (item: PredictionListItem) => {
          ListItem() {
            PredictionListCard({
              item: item,
              onTap: () => {
                this.openDetail(item.id);
              }
            })
          }
        }, (item: PredictionListItem) => `${item.id}_${this.listVersion}`)
      }

      if (this.hasMore) {
        ListItem() {
          Text(this.isLoadingMore ? '正在加载，请稍候…' : '加载更多')
            .fontSize(OfficialTokens.font.bodyM)
            .fontColor(OfficialTokens.color.brand)
            .width('100%')
            .textAlign(TextAlign.Center)
            .constraintSize({ minHeight: OfficialTokens.size.touch })
            .padding({ top: OfficialTokens.size.gapM, bottom: OfficialTokens.size.gapM })
            .onClick(() => {
              this.loadMore();
            })
            .accessibilityText(this.isLoadingMore ? '正在加载更多预测' : '加载更多预测')
        }
      }

      if (this.showDashboard) {
        ListItem() {
          this.dashboardHeading()
        }
        ListItem() {
          AnalyticsView({
            refreshToken: this.analyticsToken,
            collapsibleNotes: this.collapsibleNotes,
            idPrefix: 'prediction_analytics',
            monitorLevel: this.monitorLevel,
            noReasonMode: this.noReasonMode,
            calibrationNodeId: reviewCalibrationNodeId()
          })
        }
      }
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
    .padding({
      left: OfficialTokens.size.pageStart,
      right: OfficialTokens.size.pageEnd,
      top: OfficialTokens.size.gapM,
      bottom: OfficialTokens.size.pageEnd
    })
  }
}
