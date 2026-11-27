import { AppTheme, FONT_WEIGHT, LINE_HEIGHT, sheetHex } from '../theme/AppTheme';
import { mediaquery } from '@kit.ArkUI';
import { SurfaceFace } from '../theme/Surface';
import { TabHeader } from '../components/TabHeader';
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
import { GRID_BREAKPOINTS, MD_MIN_VP, splitSpansFor } from '../theme/Breakpoints';
import { isReadingUnknown } from '../analysis/status/ReadingPresence';

/** Fixed reading column width, so the labels and numbers stay aligned across rows. */
const BODY_COLUMN_WIDTH = 88;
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
 * time sit on one screen, each with the page that holds its detail.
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
    this.load();
  }

  aboutToDisappear(): void {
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

  @Builder
  bodyReadingCell(label: string, kind: 'sleep' | 'exercise' | 'alert') {
    Column({ space: AppTheme.spacing.s2 }) {
      Text(label)
        .id('limit.body.reading.column')
        .fontSize(AppTheme.font.caption)
        .fontWeight(FONT_WEIGHT.caption)
        .fontColor(AppTheme.color.inkQuiet)
        .maxLines(1)
        .width('100%')
      Text(this.readingValue(kind))
        .fontSize(AppTheme.font.reading)
        .fontWeight(FONT_WEIGHT.reading)
        .lineHeight(LINE_HEIGHT.reading)
        .fontColor(AppTheme.color.ink)
        .maxLines(1)
        .width('100%')
        .textAlign(TextAlign.End)
    }
    .width(BODY_COLUMN_WIDTH)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  bodySkeleton() {
    Column({ space: AppTheme.spacing.s8 }) {
      Row()
        .width('62%')
        .height(14)
        .backgroundColor(AppTheme.color.track)
        .borderRadius(AppTheme.radius.xs)
      Row()
        .width('38%')
        .height(12)
        .backgroundColor(AppTheme.color.track)
        .borderRadius(AppTheme.radius.xs)
    }
    .id('limit.card.body.skeleton')
    .width('100%')
  }

  /** Two rows inside one card: the three readings, then one line of state. */
  @Builder
  bodyBlock() {
    Column() {
      SurfaceFace({ form: 'open', nodeId: 'limit.card.body' }) {
        Column({ space: AppTheme.spacing.s12 }) {
          if (this.bodyLoading) {
            this.bodySkeleton()
          } else if (this.bodyError) {
            Row({ space: AppTheme.spacing.s8 }) {
              Text('没有读出来。')
                .fontSize(AppTheme.font.body)
                .fontWeight(FONT_WEIGHT.body)
                .lineHeight(LINE_HEIGHT.body)
                .fontColor(AppTheme.color.inkQuiet)
                .layoutWeight(1)
              Text('重试')
                .id('limit.card.body.retry')
                .fontSize(AppTheme.font.body)
                .fontWeight(FONT_WEIGHT.bodyStrong)
                .fontColor(AppTheme.color.primary)
                .constraintSize({ minHeight: AppTheme.spacing.touchMin })
                .onClick(() => {
                  this.retryBody();
                })
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
          } else {
            Row({ space: AppTheme.spacing.s12 }) {
              this.bodyReadingCell('平均睡眠', 'sleep')
              this.bodyReadingCell('运动次数', 'exercise')
              this.bodyReadingCell('报警', 'alert')
            }
            .width('100%')
            .justifyContent(FlexAlign.SpaceBetween)
            Text(this.bodyStateText())
              .id('limit.card.body.state')
              .fontSize(AppTheme.font.note)
              .fontWeight(FONT_WEIGHT.note)
              .lineHeight(LINE_HEIGHT.note)
              .fontColor(this.overview.summary.days > 0 && this.alertMessages().length > 0 ?
                AppTheme.color.strain : AppTheme.color.inkQuiet)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
    .width('100%')
    .constraintSize({ minHeight: AppTheme.spacing.touch })
    .accessibilityText('身体，打开状态面板')
    .onClick(() => {
      if (this.sheetOpen()) {
        return;
      }
      this.open(ROUTES.STATUS);
    })
  }

  @Builder
  costSkeleton() {
    Column({ space: AppTheme.spacing.s8 }) {
      Row()
        .width('72%')
        .height(14)
        .backgroundColor(AppTheme.color.track)
        .borderRadius(AppTheme.radius.xs)
      Row()
        .width('46%')
        .height(12)
        .backgroundColor(AppTheme.color.track)
        .borderRadius(AppTheme.radius.xs)
    }
    .id('limit.card.cost.skeleton')
    .width('100%')
  }

  /** One dimension: its name above, its total aligned right, so six columns read as one row. */
  @Builder
  costColumn(dimension: CostDimension) {
    Column({ space: AppTheme.spacing.s2 }) {
      Text(costDimensionText(dimension))
        .fontSize(AppTheme.font.caption)
        .fontWeight(FONT_WEIGHT.caption)
        .lineHeight(LINE_HEIGHT.caption)
        .fontColor(AppTheme.color.inkQuiet)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
      Text(this.dimensionValue(dimension))
        .fontSize(AppTheme.font.reading)
        .fontWeight(FONT_WEIGHT.reading)
        .lineHeight(LINE_HEIGHT.reading)
        .fontColor(AppTheme.color.ink)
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
      .fontSize(AppTheme.font.note)
      .fontWeight(FONT_WEIGHT.note)
      .lineHeight(LINE_HEIGHT.note)
      .fontColor(AppTheme.color.inkQuiet)
      .maxLines(1)
      .width('100%')
  }

  /** Two rows inside one card: six dimension totals, then the four recorded bearers. */
  @Builder
  costBlock() {
    Column() {
      SurfaceFace({ form: 'open', nodeId: 'limit.card.cost' }) {
        Column({ space: AppTheme.spacing.s12 }) {
          if (this.costLoading) {
            this.costSkeleton()
          } else if (this.costError) {
            Row({ space: AppTheme.spacing.s8 }) {
              Text('没有读出来。')
                .fontSize(AppTheme.font.body)
                .fontWeight(FONT_WEIGHT.body)
                .lineHeight(LINE_HEIGHT.body)
                .fontColor(AppTheme.color.inkQuiet)
                .layoutWeight(1)
              Text('重试')
                .id('limit.card.cost.retry')
                .fontSize(AppTheme.font.body)
                .fontWeight(FONT_WEIGHT.bodyStrong)
                .fontColor(AppTheme.color.primary)
                .constraintSize({ minHeight: AppTheme.spacing.touchMin })
                .onClick(() => {
                  this.retryCost();
                })
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
          } else {
            Grid() {
              ForEach(COST_DIMENSION_COLUMNS, (dimension: CostDimension) => {
                GridItem() {
                  this.costColumn(dimension)
                }
              }, (dimension: CostDimension) => dimension)
            }
            .columnsTemplate('1fr 1fr 1fr 1fr 1fr 1fr')
            .columnsGap(AppTheme.spacing.s4)
            .width('100%')

            if (this.costEmpty()) {
              Text('还没有代价记录。')
                .id('limit.card.cost.empty')
                .fontSize(AppTheme.font.note)
                .fontWeight(FONT_WEIGHT.note)
                .lineHeight(LINE_HEIGHT.note)
                .fontColor(AppTheme.color.inkQuiet)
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
              .columnsGap(AppTheme.spacing.s4)
              .width('100%')
            }
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
    .width('100%')
    .constraintSize({ minHeight: AppTheme.spacing.touch })
    .accessibilityText('代价，打开代价页')
    .onClick(() => {
      if (this.sheetOpen()) {
        return;
      }
      this.open(ROUTES.COST);
    })
  }

  @Builder
  gateSkeleton() {
    Column({ space: AppTheme.spacing.s8 }) {
      Row()
        .width('58%')
        .height(14)
        .backgroundColor(AppTheme.color.track)
        .borderRadius(AppTheme.radius.xs)
      Row()
        .width('34%')
        .height(12)
        .backgroundColor(AppTheme.color.track)
        .borderRadius(AppTheme.radius.xs)
    }
    .id('limit.card.gate.skeleton')
    .width('100%')
  }

  /** Two rows inside one card: the gates still waiting, then what is due or written. */
  @Builder
  gateBlock() {
    Column() {
      SurfaceFace({ form: 'open', nodeId: 'limit.card.gate' }) {
        Column({ space: AppTheme.spacing.s12 }) {
          if (this.gateLoading) {
            this.gateSkeleton()
          } else if (this.gateError) {
            Row({ space: AppTheme.spacing.s8 }) {
              Text('没有读出来。')
                .fontSize(AppTheme.font.body)
                .fontWeight(FONT_WEIGHT.body)
                .lineHeight(LINE_HEIGHT.body)
                .fontColor(AppTheme.color.inkQuiet)
                .layoutWeight(1)
              Text('重试')
                .id('limit.card.gate.retry')
                .fontSize(AppTheme.font.body)
                .fontWeight(FONT_WEIGHT.bodyStrong)
                .fontColor(AppTheme.color.primary)
                .constraintSize({ minHeight: AppTheme.spacing.touchMin })
                .onClick(() => {
                  this.retryGates();
                })
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
          } else {
            Text(this.gateHeadline())
              .id('limit.card.gate.headline')
              .fontSize(AppTheme.font.body)
              .fontWeight(FONT_WEIGHT.body)
              .lineHeight(LINE_HEIGHT.body)
              .fontColor(AppTheme.color.ink)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
            Text(this.gateSubline())
              .id('limit.card.gate.subline')
              .fontSize(AppTheme.font.note)
              .fontWeight(FONT_WEIGHT.note)
              .lineHeight(LINE_HEIGHT.note)
              .fontColor(AppTheme.color.inkQuiet)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
    .width('100%')
    .constraintSize({ minHeight: AppTheme.spacing.touch })
    .accessibilityText('门，打开门与刻字')
    .onClick(() => {
      if (this.sheetOpen()) {
        return;
      }
      this.openGateCard();
    })
  }

  @Builder
  whySheet() {
    Column() {
      WhySheet({ body: WHY_LIMIT_EVIDENCE })
    }
    .width('100%')
    .backgroundColor(sheetHex())
    .borderRadius({ topLeft: AppTheme.radius.sheet, topRight: AppTheme.radius.sheet })
  }

  build() {
    Column() {
      TabHeader({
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

      Scroll() {
        Column({ space: AppTheme.spacing.s12 }) {
          TodayReading({ nodePrefix: 'limit.rate', refreshToken: this.readingToken })

          if (this.splitWide) {
            GridRow({
              columns: 12,
              gutter: { x: AppTheme.spacing.s12, y: AppTheme.spacing.s12 },
              breakpoints: { value: GRID_BREAKPOINTS }
            }) {
              GridCol({ span: splitSpansFor('limit').left }) {
                Column({ space: AppTheme.spacing.s12 }) {
                  this.bodyBlock()
                }
                .width('100%')
              }

              GridCol({ span: splitSpansFor('limit').right }) {
                Column({ space: AppTheme.spacing.s12 }) {
                  this.costBlock()
                  this.gateBlock()
                }
                .width('100%')
              }
            }
            .width('100%')
          } else {
            // Phones read top to bottom: readings, the cost card, then the gates.
            this.bodyBlock()
            this.costBlock()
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
        left: AppTheme.spacing.s16,
        right: AppTheme.spacing.s16,
        top: AppTheme.spacing.s4,
        bottom: AppTheme.spacing.s24
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Transparent)
    .bindSheet($$this.whyVisible, this.whySheet(), {
      height: 220,
      detents: [220],
      detentSelection: 220,
      dragBar: true,
      backgroundColor: sheetHex()
    })
  }
}