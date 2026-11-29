import { OfficialTokens } from '../theme/OfficialTokens';
import { officialSheetType } from '../components/OfficialSheets';
import { OfficialListRow, OfficialSectionTitle, OfficialSkeleton } from '../components/OfficialBlocks';
import { mediaquery } from '@kit.ArkUI';
import { HdsPageHeader } from '../components/HdsPageHeader';
import { TodayReading } from '../components/TodayReading';
import { WhySheet, WHY_LIMIT_EVIDENCE } from '../components/WhySheet';
import { StatusOverview, StatusService, bodyAlertMessages } from '../status';
import { CostReport, CostService } from '../cost/CostService';
import { DimensionTotal, bearingSegments } from '../analysis/cost/CostLedger';
import { CostDimension, COST_DIMENSION_COLUMNS, costDimensionText } from '../model/CostNote';
import { GateService } from '../gate/GateService';
import { Gate } from '../model/Gate';
import { ROUTES } from '../navigation/Routes';
import { TabKey } from '../navigation/TabItems';
import { activeTab, subscribeTabRefresh, unsubscribeTabRefresh } from '../app/TabRefreshBus';
import { subscribeTabTop, unsubscribeTabTop } from '../app/TabTopBus';
import { GRID_BREAKPOINTS, MD_MIN_VP, splitSpansFor } from '../theme/Breakpoints';
import { isReadingUnknown } from '../analysis/status/ReadingPresence';

/** Who carried a cost, in the order the ledger counts them. */
const BEARER_COLUMNS: string[] = ['我', '对方', '双方', '说不清'];

const EMPTY_OVERVIEW: StatusOverview = {
  latest: null,
  summary: { days: 0, averageSleep: 0, sleepDays: 0, totalExercise: 0, totalAlerts: 0, unknownDays: 0, flaggedDays: 0 },
  recent: []
};

/** The gate card names one door on its way into the gate screen. */
interface GateCardParams {
  gateId: string;
}

/**
 * Limit root position: what may constrain how strong a conclusion becomes. Body readings, the
 * cost card folding six dimension totals and four bearer counts, and the gates still sealed by
 * time sit on one screen, each under its own section title and each with the page that holds its
 * detail. Every card degrades on its own, so one unreadable source never blanks the others.
 */
@ComponentV2
export struct LimitView {
  @Require @Param pathStack: NavPathStack;
  @Local overview: StatusOverview = EMPTY_OVERVIEW;
  @Local bodyLoading: boolean = true;
  @Local bodyError: boolean = false;
  @Local report: CostReport | null = null;
  @Local costLoading: boolean = true;
  @Local costError: boolean = false;
  @Local gates: Gate[] = [];
  @Local gateLoading: boolean = true;
  @Local gateError: boolean = false;
  @Local inscriptionCount: number = 0;
  @Local whyVisible: boolean = false;
  /** Bumped on every load, so the shared reading cells reread today's ratings. */
  @Local readingToken: number = 0;
  /** The document keeps one column on phones and the 5:7 split from 600 vp upward. */
  @Local splitWide: boolean = false;
  private tabListener: (() => void) | null = null;
  private splitListener: mediaquery.MediaQueryListener | null = null;
  private lastPushAt: number = 0;
  /** Page scroll source; a second tap on the position returns here. */
  private pageScroller: Scroller = new Scroller();
  private topListener: () => void = (): void => {
    this.pageScroller.scrollEdge(Edge.Top);
  };

  aboutToAppear(): void {
    this.watchSplit();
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
    if (this.splitListener !== null) {
      this.splitListener.off('change');
      this.splitListener = null;
    }
  }

  private watchSplit(): void {
    const listener = this.getUIContext().getMediaQuery().matchMediaSync(`(min-width: ${MD_MIN_VP}vp)`);
    this.splitWide = listener.matches;
    listener.on('change', (result: mediaquery.MediaQueryResult) => {
      this.splitWide = result.matches;
    });
    this.splitListener = listener;
  }

  /** Each source fails on its own; one unreadable source never blanks the rest of the screen. */
  private async load(): Promise<void> {
    this.readingToken += 1;
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.costLoading = false;
      this.costError = true;
      return;
    }
    await this.loadBody();
    await this.loadCost();
    await this.loadGates();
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
      this.inscriptionCount = (await gate.allInscriptions()).length;
    } catch (error) {
      this.gates = [];
      this.inscriptionCount = 0;
      this.gateError = true;
    } finally {
      this.gateLoading = false;
    }
  }

  private retryGates(): void {
    this.loadGates();
  }

  private bearingCount(index: number): number {
    return this.report === null ? 0 : bearingSegments(this.report.flow.value)[index];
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
    if (this.sheetOpen()) {
      return;
    }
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
      return this.overview.summary.averageSleep.toFixed(1);
    }
    if (kind === 'exercise') {
      return `${this.overview.summary.totalExercise}`;
    }
    return `${this.overview.summary.totalAlerts}`;
  }

  /** The card's second line: the count of observation prompts, or the plain state of today. */
  private bodyStateText(): string {
    if (this.overview.summary.days === 0) {
      return '还没有读数。';
    }
    const prompts = this.alertMessages().length;
    if (prompts === 1) {
      return '一项观察提示';
    }
    if (prompts === 2) {
      return '两项观察提示';
    }
    if (prompts > 2) {
      return `${prompts} 项观察提示`;
    }
    return '今天没有读数';
  }

  /** Any open half-modal owns the screen; the cards beneath it do not take taps. */
  private sheetOpen(): boolean {
    return this.whyVisible;
  }

  /** Gates whose day has not arrived and nobody has answered. */
  private pendingGates(): Gate[] {
    const now = Date.now();
    return this.gates.filter((gate: Gate): boolean =>
      gate.status !== 'answered' && gate.earliestConclusionAt > now);
  }

  /** Gates whose day has arrived and nobody has answered; these wait for a conclusion. */
  private dueGateCount(): number {
    const now = Date.now();
    let count = 0;
    for (const gate of this.gates) {
      if (gate.status !== 'answered' && gate.earliestConclusionAt <= now) {
        count += 1;
      }
    }
    return count;
  }

  private monthDay(timestamp: number): string {
    const date = new Date(timestamp);
    const day = date.getDate();
    return `${date.getMonth() + 1}月${day < 10 ? `0${day}` : `${day}`}日`;
  }

  /** First line: how many gates still wait, and the nearest day among them. */
  private gateHeadline(): string {
    const pending = this.pendingGates();
    if (pending.length === 0) {
      return '没有想不通的问题';
    }
    let nearest = pending[0].earliestConclusionAt;
    for (const gate of pending) {
      if (gate.earliestConclusionAt < nearest) {
        nearest = gate.earliestConclusionAt;
      }
    }
    return `${pending.length} 扇未到期 · 最近 ${this.monthDay(nearest)}`;
  }

  /** Second line: what is due now, or the letters already written, or the quiet case. */
  private gateSubline(): string {
    const due = this.dueGateCount();
    if (due > 0) {
      return `${due} 扇已到期`;
    }
    if (this.inscriptionCount > 0) {
      return `刻字 ${this.inscriptionCount} 封`;
    }
    return '也可能只是没有写下来';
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
        .fontWeight(FontWeight.Medium)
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

  /** One reading: its name above, its value on the same inner edge, columns share the width. */
  @Builder
  bodyReadingCell(label: string, kind: 'sleep' | 'exercise' | 'alert') {
    Column({ space: OfficialTokens.metric.tightGapVp }) {
      Text(label)
        .id('limit.body.reading.column')
        .fontSize(OfficialTokens.font.captionL)
        .fontWeight(FontWeight.Medium)
        .lineHeight(OfficialTokens.metric.lineCaption)
        .fontColor(OfficialTokens.color.textTertiary)
        .maxLines(1)
        .width('100%')
      Text(this.readingValue(kind))
        .fontSize(OfficialTokens.font.subtitleS)
        .fontWeight(FontWeight.Medium)
        .lineHeight(OfficialTokens.metric.lineReading)
        .fontColor(OfficialTokens.color.textPrimary)
        .maxLines(1)
        .width('100%')
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Start)
  }

  /** Two rows inside one card: the three readings, then one line of state. */
  @Builder
  bodyBlock() {
    OfficialListRow({
      rowId: 'limit.card.body',
      showChevron: true,
      roundTop: true,
      roundBottom: true,
      flush: true,
      a11yText: '身体，打开状态面板',
      onTap: () => {
        if (this.sheetOpen()) {
          return;
        }
        this.open(ROUTES.STATUS);
      }
    }) {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        if (this.bodyLoading) {
          OfficialSkeleton({ rowCount: 2, skeletonId: 'limit.card.body.skeleton' })
        } else if (this.bodyError) {
          this.cardRetry('limit.card.body.retry', () => {
            this.retryBody();
          })
        } else {
          Row({ space: OfficialTokens.metric.gapMVp }) {
            this.bodyReadingCell('平均睡眠', 'sleep')
            this.bodyReadingCell('运动次数', 'exercise')
            this.bodyReadingCell('报警', 'alert')
          }
          .width('100%')
          .justifyContent(FlexAlign.SpaceBetween)
          Text(this.bodyStateText())
            .id('limit.card.body.state')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(this.overview.summary.days > 0 && this.alertMessages().length > 0 ?
              OfficialTokens.color.warning : OfficialTokens.color.textSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  /** One dimension: its name above, its total aligned right, so six columns read as one row. */
  @Builder
  costColumn(dimension: CostDimension) {
    Column({ space: OfficialTokens.metric.tightGapVp }) {
      Text(costDimensionText(dimension))
        .fontSize(OfficialTokens.font.captionL)
        .fontWeight(FontWeight.Medium)
        .lineHeight(OfficialTokens.metric.lineCaption)
        .fontColor(OfficialTokens.color.textTertiary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
      Text(this.dimensionValue(dimension))
        .fontSize(OfficialTokens.font.subtitleS)
        .fontWeight(FontWeight.Medium)
        .lineHeight(OfficialTokens.metric.lineReading)
        .fontColor(OfficialTokens.color.textPrimary)
        .maxLines(1)
        .width('100%')
        .textAlign(TextAlign.End)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** One bearer: its name and recorded count on a single line, in the ledger's fixed order. */
  @Builder
  bearingColumn(index: number) {
    Text(`${BEARER_COLUMNS[index]} ${this.bearingCount(index)}`)
      .id(`limit.card.cost.bearer.${index}`)
      .fontSize(OfficialTokens.font.bodyS)
      .lineHeight(OfficialTokens.metric.lineNote)
      .fontColor(OfficialTokens.color.textTertiary)
      .maxLines(1)
      .width('100%')
  }

  /** Two rows inside one card: six dimension totals, then the four recorded bearers. */
  @Builder
  costBlock() {
    OfficialListRow({
      rowId: 'limit.card.cost',
      showChevron: true,
      roundTop: true,
      roundBottom: true,
      flush: true,
      a11yText: '代价，打开代价页',
      onTap: () => {
        if (this.sheetOpen()) {
          return;
        }
        this.open(ROUTES.COST);
      }
    }) {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        if (this.costLoading) {
          OfficialSkeleton({ rowCount: 2, skeletonId: 'limit.card.cost.skeleton' })
        } else if (this.costError) {
          this.cardRetry('limit.card.cost.retry', () => {
            this.retryCost();
          })
        } else {
          Grid() {
            ForEach(COST_DIMENSION_COLUMNS, (dimension: CostDimension) => {
              GridItem() {
                this.costColumn(dimension)
              }
            }, (dimension: CostDimension) => dimension)
          }
          .columnsTemplate('1fr 1fr 1fr 1fr 1fr 1fr')
          .columnsGap(OfficialTokens.metric.gapMVp)
          .width('100%')

          if (this.costEmpty()) {
            Text('还没有代价记录。')
              .id('limit.card.cost.empty')
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .maxLines(1)
              .width('100%')
          } else {
            Grid() {
              ForEach(BEARER_COLUMNS, (label: string, index: number) => {
                GridItem() {
                  this.bearingColumn(index)
                }
              }, (label: string, index: number) => `${label}_${index}`)
            }
            .columnsTemplate('1fr 1fr 1fr 1fr')
            .columnsGap(OfficialTokens.metric.gapMVp)
            .width('100%')
          }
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
      showChevron: true,
      roundTop: true,
      roundBottom: true,
      flush: true,
      a11yText: '门，打开门与刻字',
      onTap: () => {
        if (this.sheetOpen()) {
          return;
        }
        this.openGateCard();
      }
    }) {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        if (this.gateLoading) {
          OfficialSkeleton({ rowCount: 2, skeletonId: 'limit.card.gate.skeleton' })
        } else if (this.gateError) {
          this.cardRetry('limit.card.gate.retry', () => {
            this.retryGates();
          })
        } else {
          Text(this.gateHeadline())
            .id('limit.card.gate.headline')
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textPrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
          Text(this.gateSubline())
            .id('limit.card.gate.subline')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  whySheet() {
    Column() {
      WhySheet({ body: WHY_LIMIT_EVIDENCE })
    }
    .width('100%')
    .backgroundColor(OfficialTokens.color.sheet)
    .borderRadius({ topLeft: OfficialTokens.radius.panel, topRight: OfficialTokens.radius.panel })
  }

  build() {
    Column() {
      HdsPageHeader({
        title: '限度',
        actionLabel: '为什么',
        actionId: 'limit.why',
        onAction: () => {
          if (this.whyVisible) {
            return;
          }
          this.whyVisible = true;
        }
      })

      Scroll(this.pageScroller) {
        Column({ space: OfficialTokens.metric.gapMVp }) {
          TodayReading({ nodePrefix: 'limit.rate', refreshToken: this.readingToken })

          if (this.splitWide) {
            GridRow({
              columns: 12,
              gutter: { x: OfficialTokens.metric.gapMVp, y: OfficialTokens.metric.gapMVp },
              breakpoints: { value: GRID_BREAKPOINTS }
            }) {
              GridCol({ span: splitSpansFor('limit').left }) {
                Column({ space: OfficialTokens.metric.gapMVp }) {
                  OfficialSectionTitle({ title: '身体' })
                  this.bodyBlock()
                }
                .width('100%')
              }

              GridCol({ span: splitSpansFor('limit').right }) {
                Column({ space: OfficialTokens.metric.gapMVp }) {
                  OfficialSectionTitle({ title: '代价' })
                  this.costBlock()
                  OfficialSectionTitle({ title: '门' })
                  this.gateBlock()
                }
                .width('100%')
              }
            }
            .width('100%')
          } else {
            // Phones read top to bottom: readings, the cost card, then the gates.
            OfficialSectionTitle({ title: '身体' })
            this.bodyBlock()
            OfficialSectionTitle({ title: '代价' })
            this.costBlock()
            OfficialSectionTitle({ title: '门' })
            this.gateBlock()
          }
        }
        .width('100%')
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Auto)
      .align(Alignment.Top)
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
    .bindSheet($$this.whyVisible, this.whySheet(), {
      detents: [OfficialTokens.metric.shortSheetHeight],
      detentSelection: OfficialTokens.metric.shortSheetHeight,
      dragBar: true,
      showClose: true,
      preferType: officialSheetType(this.getUIContext()),
      maskColor: OfficialTokens.color.mask,
      backgroundColor: OfficialTokens.color.sheet
    })
  }
}
