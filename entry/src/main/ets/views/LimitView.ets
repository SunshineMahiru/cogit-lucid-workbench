import { OfficialTokens } from '../theme/OfficialTokens';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { OfficialListRow, OfficialSkeleton } from '../components/OfficialBlocks';
import { HdsPageHeader } from '../components/HdsPageHeader';
import { StatusOverview, StatusService, bodyAlertMessages } from '../status';
import { CostReport, CostService } from '../cost/CostService';
import { DimensionTotal } from '../analysis/cost/CostLedger';
import { CostDimension, COST_DIMENSION_COLUMNS, costDimensionText } from '../model/CostNote';
import { GateService } from '../gate/GateService';
import { Gate } from '../model/Gate';
import { ROUTES } from '../navigation/Routes';
import { TabKey } from '../navigation/TabItems';
import { activeTab, subscribeTabRefresh, unsubscribeTabRefresh } from '../app/TabRefreshBus';
import { subscribeTabTop, unsubscribeTabTop } from '../app/TabTopBus';
import { GRID_BREAKPOINTS, isSplitWindow, splitSpansFor } from '../theme/Breakpoints';
import { windowBand } from '../theme/WindowMetrics';
import { isReadingUnknown } from '../analysis/status/ReadingPresence';
import { MetaState, MetaStateStore, monitorLevelText } from '../settings/MetaStateStore';
import { term } from '../settings/Terms';
import { PREVIEW_STATUS_OVERVIEW } from '../preview/PreviewData';
import { common } from '@kit.AbilityKit';

const EMPTY_OVERVIEW: StatusOverview = {
  latest: null,
  summary: { days: 0, averageSleep: 0, sleepDays: 0, totalExercise: 0, totalAlerts: 0, unknownDays: 0, flaggedDays: 0 },
  recent: []
};
const DOMAIN = 0x0000;
const TAG = 'CogitLucidLimit';

/** The gate card names one door on its way into the gate screen. */
interface GateCardParams {
  gateId: string;
}

/**
 * Limit root position: what may constrain how strong a conclusion becomes. The body readings, the
 * cost card and the gates still sealed by time sit on one screen, each card degrading on its own;
 * the monitor-strength line below them opens the page that holds the app's own settings.
 */
@ComponentV2
export struct LimitView {
  @Require @Param pathStack: NavPathStack;
  /** Space under the last row so it clears the floating tab bar; zero with side tabs. */
  @Param bottomInset: number = 89;
  @Local overview: StatusOverview = EMPTY_OVERVIEW;
  @Local bodyLoading: boolean = true;
  @Local bodyError: boolean = false;
  @Local report: CostReport | null = null;
  @Local costLoading: boolean = true;
  @Local costError: boolean = false;
  @Local gates: Gate[] = [];
  @Local gateLoading: boolean = true;
  @Local gateError: boolean = false;
  @Local meta: MetaState | null = null;
  /** The document keeps one column on phones and the 5:7 split from 600 vp upward. */
  @Local splitWide: boolean = false;
  private tabListener: (() => void) | null = null;
  private lastPushAt: number = 0;
  /** Page scroll source; a second tap on the position returns here. */
  private pageScroller: Scroller = new Scroller();
  private topListener: () => void = (): void => {
    this.pageScroller.scrollEdge(Edge.Top);
  };

  aboutToAppear(): void {
    this.applyWindowBand();
    if (this.tabListener === null) {
      this.tabListener = () => {
        if (activeTab() !== TabKey.LIMIT) {
          return;
        }
        this.load();
      };
      subscribeTabRefresh(TabKey.LIMIT, this.tabListener);
    }
    subscribeTabTop(TabKey.LIMIT, this.topListener);
    this.load();
  }

  aboutToDisappear(): void {
    unsubscribeTabTop(TabKey.LIMIT, this.topListener);
    if (this.tabListener !== null) {
      unsubscribeTabRefresh(TabKey.LIMIT, this.tabListener);
      this.tabListener = null;
    }
  }

  /** One column on phones, the 5:7 split from the medium band on; the band comes from the window. */
  private applyWindowBand(): void {
    this.splitWide = isSplitWindow(windowBand(this.getUIContext()));
  }

  /** Each source fails on its own; one unreadable source never blanks the rest of the screen. */
  private async load(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      // The Previewer has no relationalStore: show preview readings and let the other cards
      // settle on their empty state instead of leaving skeletons up forever.
      this.overview = PREVIEW_STATUS_OVERVIEW;
      this.bodyLoading = false;
      this.bodyError = false;
      this.report = null;
      this.costLoading = false;
      this.costError = false;
      this.gates = [];
      this.gateLoading = false;
      this.gateError = false;
      return;
    }
    await this.loadBody();
    await this.loadCost();
    await this.loadGates();
    await this.loadMonitor(context);
  }

  /** Monitor strength is a local setting; a failed read leaves the line at its default. */
  private async loadMonitor(context: common.Context): Promise<void> {
    try {
      this.meta = await (await MetaStateStore.open(context)).load();
    } catch (error) {
      this.meta = null;
    }
  }

  /** The body card reads the status source alone; its failure leaves the other blocks untouched. */
  private async loadBody(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.bodyLoading = false;
      this.bodyError = true;
      return;
    }
    if (this.overview.latest === null && this.overview.summary.days === 0) {
      this.bodyLoading = true;
    }
    this.bodyError = false;
    try {
      const status = await StatusService.open(context);
      this.overview = await status.overview();
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'load body readings failed: %{private}s', (error as Error).message);
      this.bodyError = true;
    } finally {
      this.bodyLoading = false;
    }
  }

  private retryBody(): void {
    this.loadBody();
  }

  /** The cost card reads the ledger alone; its failure leaves the body and gate cards untouched. */
  private async loadCost(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.costLoading = false;
      this.costError = true;
      return;
    }
    if (this.report === null) {
      this.costLoading = true;
    }
    this.costError = false;
    try {
      const cost = await CostService.open(context);
      this.report = await cost.report();
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'load cost report failed: %{private}s', (error as Error).message);
      this.report = null;
      this.costError = true;
    } finally {
      this.costLoading = false;
    }
  }

  private retryCost(): void {
    this.loadCost();
  }

  /** The gate card reads gates and letters together; its failure leaves the other cards alone. */
  private async loadGates(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.gateLoading = false;
      this.gateError = true;
      return;
    }
    if (this.gates.length === 0) {
      this.gateLoading = true;
    }
    this.gateError = false;
    try {
      const gate = await GateService.open(context);
      this.gates = await gate.list();
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'load gates failed: %{private}s', (error as Error).message);
      this.gates = [];
      this.gateError = true;
    } finally {
      this.gateLoading = false;
    }
  }

  private retryGates(): void {
    this.loadGates();
  }

  /** No ledger rows: the six totals show a dash and the second row states the empty case. */
  private costEmpty(): boolean {
    return this.report === null || this.report.costSamples === 0;
  }

  private open(route: string): void {
    const now = Date.now();
    if (now - this.lastPushAt < 600) {
      return;
    }
    this.lastPushAt = now;
    this.pathStack.pushPathByName(route, null);
  }

  /** The gate the card names: the nearest waiting door, else the earliest due one. */
  private gateCardTarget(): Gate | null {
    let waiting: Gate | null = null;
    for (const gate of this.pendingGates()) {
      if (waiting === null || gate.earliestConclusionAt < waiting.earliestConclusionAt) {
        waiting = gate;
      }
    }
    if (waiting !== null) {
      return waiting;
    }
    const now = Date.now();
    let due: Gate | null = null;
    for (const gate of this.gates) {
      if (gate.status === 'answered' || gate.earliestConclusionAt > now) {
        continue;
      }
      if (due === null || gate.earliestConclusionAt < due.earliestConclusionAt) {
        due = gate;
      }
    }
    return due;
  }

  /** The card opens on the one door it names instead of the first of the list. */
  private openGateCard(): void {
    const now = Date.now();
    if (now - this.lastPushAt < 600) {
      return;
    }
    this.lastPushAt = now;
    const target = this.gateCardTarget();
    if (target === null) {
      this.pathStack.pushPathByName(ROUTES.GATE, null);
      return;
    }
    const params: GateCardParams = { gateId: target.id };
    this.pathStack.pushPathByName(ROUTES.GATE, params);
  }

  private alertMessages(): string[] {
    return bodyAlertMessages(this.overview);
  }

  /** A field counts as known when at least one of the recent days did not mark it unknown. */
  private readingKnown(kind: 'sleep' | 'exercise' | 'alert'): boolean {
    for (const row of this.overview.recent) {
      if (!isReadingUnknown(row.unknownReadings, kind)) {
        return true;
      }
    }
    return false;
  }

  /** Read inside each cell's text node, so a late overview still updates the numbers. */
  private readingValue(kind: 'sleep' | 'exercise' | 'alert'): string {
    if (!this.readingKnown(kind)) {
      return '不清楚';
    }
    if (kind === 'sleep') {
      return `${this.overview.summary.averageSleep.toFixed(1)} 小时`;
    }
    if (kind === 'exercise') {
      return `${this.overview.summary.totalExercise} 次`;
    }
    return `${this.overview.summary.totalAlerts} 次`;
  }

  /** The crossed line: the first observation prompt, prefixed with the warning that it is crossed. */
  private bodyAlertLine(): string {
    const messages = this.alertMessages();
    if (messages.length === 0) {
      return '';
    }
    return `身体越线 · ${messages[0]}`;
  }

  /** Gates whose day has not arrived and nobody has answered. */
  private pendingGates(): Gate[] {
    const now = Date.now();
    return this.gates.filter((gate: Gate): boolean =>
      gate.status !== 'answered' && gate.earliestConclusionAt > now);
  }

  private monthDay(timestamp: number): string {
    const date = new Date(timestamp);
    const day = date.getDate();
    return `${date.getMonth() + 1}月${day < 10 ? `0${day}` : `${day}`}日`;
  }

  /** First line: how many gates still wait for their day. */
  private gateHeadline(): string {
    const pending = this.pendingGates();
    return pending.length === 0 ? '没有未到期的门' : `${pending.length} 扇未到期的门`;
  }

  /** Second line: the nearest day among the pending gates. */
  private gateSubline(): string {
    const pending = this.pendingGates();
    if (pending.length === 0) {
      return '现在没有门在等';
    }
    let nearest = pending[0].earliestConclusionAt;
    for (const gate of pending) {
      if (gate.earliestConclusionAt < nearest) {
        nearest = gate.earliestConclusionAt;
      }
    }
    return `最近 ${this.monthDay(nearest)}`;
  }

  private dimensionTotal(dimension: CostDimension): DimensionTotal | null {
    if (this.report === null) {
      return null;
    }
    for (const item of this.report.dimensions) {
      if (item.dimension === dimension) {
        return item;
      }
    }
    return null;
  }

  private dimensionValue(dimension: CostDimension): string {
    if (this.costEmpty()) {
      return '--';
    }
    const total: DimensionTotal | null = this.dimensionTotal(dimension);
    return total === null ? '--' : `${total.total}`;
  }

  /** One retry line inside a card; only the failed block draws it. */
  @Builder
  cardRetry(retryId: string, action: () => void) {
    Row({ space: OfficialTokens.metric.gapVp }) {
      Text('没有读出来。')
        .fontSize(OfficialTokens.font.bodyM)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textSecondary)
        .layoutWeight(1)
      Text('重试')
        .id(retryId)
        .fontSize(OfficialTokens.font.bodyM)
        .fontColor(OfficialTokens.color.brand)
        .constraintSize({ minHeight: OfficialTokens.size.touch })
        .clickEffect({ level: ClickEffectLevel.LIGHT })
        .onClick(() => {
          action();
        })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }

  /** One reading: the number first, its name below, columns share the width. */
  @Builder
  bodyReadingCell(label: string, kind: 'sleep' | 'exercise' | 'alert') {
    Column({ space: 0 }) {
      Text(this.readingValue(kind))
        .id(`limit.body.${kind}.value`)
        .fontSize(OfficialTokens.type.s16)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textPrimary)
        .maxLines(1)
        .width('100%')
      Text(label)
        .id(`limit.body.${kind}.label`)
        .fontSize(OfficialTokens.type.s16)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textPrimary)
        .maxLines(1)
        .width('100%')
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Start)
  }

  /** One card: its title, the three readings, and the crossed line when a threshold is passed. */
  @Builder
  bodyBlock() {
    OfficialListRow({
      rowId: 'limit.card.body',
      roundTop: true,
      roundBottom: true,
      flush: true,
      contentTop: 12,
      contentBottom: 24.5,
      a11yText: '身体，打开状态面板',
      onTap: () => {
        this.open(ROUTES.STATUS);
      }
    }) {
      Column({ space: 0 }) {
        Text('身体')
          .id('limit.card.body.title')
          .fontSize(OfficialTokens.type.s18)
          .fontWeight(FontWeight.Medium)
          .lineHeight(OfficialTokens.metric.lineSubtitle)
          .fontColor(OfficialTokens.color.textPrimary)
          .width('100%')
        if (this.bodyLoading) {
          OfficialSkeleton({ rowCount: 2, skeletonId: 'limit.card.body.skeleton' })
        } else if (this.bodyError) {
          this.cardRetry('limit.card.body.retry', () => {
            this.retryBody();
          })
        } else {
          Row({ space: OfficialTokens.metric.gapMVp }) {
            this.bodyReadingCell('平均睡眠', 'sleep')
            this.bodyReadingCell('本周运动', 'exercise')
            this.bodyReadingCell('身体报警', 'alert')
          }
          .width('100%')
          .justifyContent(FlexAlign.SpaceBetween)
          .margin({ top: 16.85 })

          if (this.overview.summary.days === 0) {
            Text('还没有读数。')
              .id('limit.card.body.empty')
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .width('100%')
              .margin({ top: 22.6 })
          } else if (this.bodyAlertLine().length > 0) {
            Row() {
              Text(this.bodyAlertLine())
                .id('limit.card.body.alert')
                .fontSize(OfficialTokens.type.s14)
                .lineHeight(OfficialTokens.metric.lineBody)
                .fontColor(OfficialTokens.color.alert)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
            .margin({ top: 22.6 })
          }
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  /** One dimension: its name on the left and its total on the right, two columns per row. */
  @Builder
  costColumn(dimension: CostDimension) {
    Row({ space: OfficialTokens.metric.gapVp }) {
      Text(costDimensionText(dimension))
        .id(`limit.cost.${dimension}.name`)
        .fontSize(OfficialTokens.type.s16)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textPrimary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text(this.dimensionValue(dimension))
        .fontSize(OfficialTokens.type.s16)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textPrimary)
        .maxLines(1)
    }
    .width('100%')
    .height(OfficialTokens.metric.dimensionRowVp)
    .alignItems(VerticalAlign.Center)
  }

  /** Two rows inside one card: six dimension totals, then the four recorded bearers. */
  @Builder
  costBlock() {
    OfficialListRow({
      rowId: 'limit.card.cost',
      roundTop: true,
      roundBottom: true,
      flush: true,
      contentTop: 12,
      contentBottom: 20.2,
      a11yText: '代价，打开代价页',
      onTap: () => {
        this.open(ROUTES.COST);
      }
    }) {
      Column({ space: 0 }) {
        Text('代价')
          .id('limit.card.cost.title')
          .fontSize(OfficialTokens.type.s18)
          .fontWeight(FontWeight.Medium)
          .lineHeight(OfficialTokens.metric.lineSubtitle)
          .fontColor(OfficialTokens.color.textPrimary)
          .width('100%')
        if (this.costLoading) {
          OfficialSkeleton({ rowCount: 2, skeletonId: 'limit.card.cost.skeleton' })
        } else if (this.costError) {
          this.cardRetry('limit.card.cost.retry', () => {
            this.retryCost();
          })
        } else {
          if (this.costEmpty()) {
            Text('还没有代价记录。')
              .id('limit.card.cost.empty')
              .fontSize(OfficialTokens.font.bodyM)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .maxLines(1)
              .width('100%')
              .margin({ top: 8.55 })
          } else {
            Text(`本周 ${this.report === null ? 0 : this.report.weekSamples} 条记录 · 只描述已写下的承担`)
              .id('limit.card.cost.subline')
              .fontSize(OfficialTokens.font.bodyM)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .maxLines(1)
              .width('100%')
              .margin({ top: 8.55 })
          }

          Grid() {
            ForEach(COST_DIMENSION_COLUMNS, (dimension: CostDimension) => {
              GridItem() {
                this.costColumn(dimension)
              }
            }, (dimension: CostDimension) => dimension)
          }
          .columnsTemplate('1fr 1fr')
          .columnsGap(OfficialTokens.metric.gapMVp)
          .rowsGap(OfficialTokens.metric.gapSVp)
          .width('100%')
          .margin({ top: 17.25 })
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  /** Two rows inside one card: the gates still waiting, then what is due or written. */
  @Builder
  gateBlock() {
    OfficialListRow({
      rowId: 'limit.card.gate',
      roundTop: true,
      roundBottom: true,
      flush: true,
      contentTop: 14,
      contentBottom: 21.5,
      a11yText: '门，打开门与刻字',
      onTap: () => {
        this.openGateCard();
      }
    }) {
      Column({ space: 0 }) {
        if (this.gateLoading) {
          OfficialSkeleton({ rowCount: 2, skeletonId: 'limit.card.gate.skeleton' })
        } else if (this.gateError) {
          this.cardRetry('limit.card.gate.retry', () => {
            this.retryGates();
          })
        } else {
          Row({ space: 18.3 }) {
            SymbolGlyph($r('sys.symbol.lock'))
              .fontSize(OfficialTokens.font.bodyM)
              .fontColor([OfficialTokens.color.iconSecondary])
              .margin({ left: 3.7 })
            Text(this.gateHeadline())
              .id('limit.card.gate.headline')
              .fontSize(OfficialTokens.type.s18)
              .fontWeight(FontWeight.Medium)
              .lineHeight(OfficialTokens.metric.lineSubtitle)
              .fontColor(OfficialTokens.color.textPrimary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          Text(this.gateSubline())
            .id('limit.card.gate.subline')
            .fontSize(OfficialTokens.type.s14)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .margin({ top: 8.55, left: 36.6 })

          Text('到期后会出现在痕迹里')
            .id('limit.card.gate.note')
            .fontSize(OfficialTokens.type.s14)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textTertiary)
            .maxLines(1)
            .width('100%')
            .margin({ top: 12, left: 36.6 })
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  /** The monitor-strength line: the current level on the right, the app settings behind it. */
  @Builder
  monitorEntry() {
    Row({ space: OfficialTokens.metric.gapVp }) {
      Text('监控强度')
        .id('limit.monitor.label')
        .fontSize(OfficialTokens.type.s16)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textSecondary)
        .layoutWeight(1)
      Text(this.meta === null ? '完整' : monitorLevelText(this.meta.monitorLevel))
        .id('limit.monitor.level')
        .fontSize(OfficialTokens.type.s16)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.brand)
    }
    .id('limit.monitor.entry')
    .width('100%')
    .height(OfficialTokens.metric.listRowVp)
    .margin({ top: -4 })
    .alignItems(VerticalAlign.Top)
    .accessibilityText('监控强度，打开设置')
    .clickEffect({ level: ClickEffectLevel.LIGHT })
    .onClick(() => {
      this.open(ROUTES.VOW);
    })
  }

  build() {
    Stack() {
      Scroll(this.pageScroller) {
        Column({ space: OfficialTokens.metric.gapLVp }) {
          Text('先看清现在还能承受多少')
            .id('limit.header.note')
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
          if (this.splitWide) {
            GridRow({
              columns: 12,
              gutter: { x: OfficialTokens.metric.gapMVp, y: OfficialTokens.metric.gapMVp },
              breakpoints: { value: GRID_BREAKPOINTS }
            }) {
              GridCol({ span: splitSpansFor('limit').left }) {
                Column({ space: OfficialTokens.metric.gapLVp }) {
                  this.bodyBlock()
                  this.monitorEntry()
                }
                .width('100%')
              }

              GridCol({ span: splitSpansFor('limit').right }) {
                Column({ space: OfficialTokens.metric.gapLVp }) {
                  this.costBlock()
                  this.gateBlock()
                }
                .width('100%')
              }
            }
            .width('100%')
          } else {
            // Phones read top to bottom: body, cost, the waiting gates, then monitor strength.
            this.bodyBlock()
            this.costBlock()
            this.gateBlock()
            this.monitorEntry()
          }
        }
        .width('100%')
        // Bottom spacing lives in the scroll content so the last card clears the floating tab
        // bar at the scroll end while the scroll itself stays full height and rows pass behind it.
        .padding({ bottom: this.bottomInset })
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Auto)
      .align(Alignment.Top)
      .padding({
        left: OfficialTokens.size.pageStart,
        right: OfficialTokens.size.pageEnd,
        top: 60
      })
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })

      HdsPageHeader({
        title: term('limit')
      })
    }
    .width('100%')
    .height('100%')
    .alignContent(Alignment.Top)
    .backgroundColor(Color.Transparent)
    .onAreaChange((_oldArea: Area, _newArea: Area) => {
      this.applyWindowBand();
    })
  }
}
