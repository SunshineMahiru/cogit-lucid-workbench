import { AppTheme, FONT_WEIGHT, LINE_HEIGHT } from '../theme/AppTheme';
import { mediaquery } from '@kit.ArkUI';
import { SurfaceFace, ROLE_LINE_HEIGHT } from '../theme/Surface';
import { TabHeader } from '../components/TabHeader';
import { TodayReading } from '../components/TodayReading';
import { StatusOverview, StatusService, bodyAlertMessages } from '../status';
import { CostReport, CostService } from '../cost/CostService';
import { DimensionTotal, bearingSegments } from '../analysis/cost/CostLedger';
import { CostDimension, COST_DIMENSION_COLUMNS, costDimensionText } from '../model/CostNote';
import { GateService } from '../gate/GateService';
import { Gate } from '../model/Gate';
import { GateEntryParams } from '../navigation/RouteParams';
import { ROUTES } from '../navigation/Routes';
import { TabKey } from '../navigation/TabItems';
import { activeTab, subscribeTabRefresh, unsubscribeTabRefresh } from '../app/TabRefreshBus';
import { GRID_BREAKPOINTS, MD_MIN_VP, splitSpansFor } from '../theme/Breakpoints';
import { isReadingUnknown } from '../analysis/status/ReadingPresence';

const DAY_MS = 86400000;
const GATE_ROWS = 3;
/** Fixed reading column width, so the labels and numbers stay aligned across rows. */
const BODY_COLUMN_WIDTH = 88;
/** Who carried a cost, in the order the ledger counts them. */
const BEARER_COLUMNS: string[] = ['我', '对方', '双方', '说不清'];

const EMPTY_OVERVIEW: StatusOverview = {
  latest: null,
  summary: { days: 0, averageSleep: 0, sleepDays: 0, totalExercise: 0, totalAlerts: 0, unknownDays: 0, flaggedDays: 0 },
  recent: []
};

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
    try {
      const gate = await GateService.open(context);
      this.gates = await gate.list();
    } catch (error) {
      this.gates = [];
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

  /** Every gate row opens its own page, sealed and open alike. */
  private openGate(gate: Gate): void {
    const now = Date.now();
    if (now - this.lastPushAt < 600) {
      return;
    }
    this.lastPushAt = now;
    const params: GateEntryParams = { gateId: gate.id, inscriptionId: '' };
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

  private gateStateText(gate: Gate): string {
    if (gate.status === 'answered') {
      return '已结论';
    }
    if (Date.now() >= gate.earliestConclusionAt) {
      return '已到可结论时间';
    }
    const days = Math.max(1, Math.ceil((gate.earliestConclusionAt - Date.now()) / DAY_MS));
    return `还有 ${days} 天到期`;
  }

  private visibleGates(): Gate[] {
    return this.gates.slice(0, GATE_ROWS);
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
  sectionHeader(title: string, entryId: string, route: string) {
    Row({ space: AppTheme.spacing.s4 }) {
      Text(title)
        .fontSize(AppTheme.font.bodyStrong)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppTheme.color.text)
        .layoutWeight(1)
      Text('全部')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.primary)
      SymbolGlyph($r('sys.symbol.chevron_forward'))
        .fontSize(14)
        .fontColor([AppTheme.color.primary])
    }
    .id(entryId)
    .width('100%')
    .constraintSize({ minHeight: AppTheme.spacing.touchMin })
    .accessibilityText(`${title}全部`)
    .onClick(() => {
      this.open(route);
    })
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
      this.open(ROUTES.COST);
    })
  }

  /** A gate still kept by time shows its question, a lock and its day; the letter bodies stay out. */
  @Builder
  gateRow(gate: Gate) {
    if (gate.status !== 'answered' && gate.earliestConclusionAt > Date.now()) {
      Column() {
        SurfaceFace({ form: 'sealed', nodeId: 'limit.gate.sealed' }) {
          Column({ space: AppTheme.spacing.s2 }) {
            Text(gate.question)
              .id('limit.gate.sealed.question')
              .fontSize(AppTheme.font.body)
              .fontWeight(FONT_WEIGHT.body)
              .lineHeight(LINE_HEIGHT.body)
              .fontColor(AppTheme.color.ink)
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
            Row({ space: AppTheme.spacing.s6 }) {
              SymbolGlyph($r('sys.symbol.lock'))
                .id('limit.gate.sealed.lock')
                .fontSize(16)
                .fontColor([AppTheme.color.inkQuiet])
              Text(this.gateStateText(gate))
                .id('limit.gate.sealed.date')
                .fontSize(AppTheme.font.caption)
                .fontWeight(FONT_WEIGHT.caption)
                .lineHeight(ROLE_LINE_HEIGHT.label)
                .fontColor(AppTheme.color.inkQuiet)
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
      }
      .width('100%')
      .constraintSize({ minHeight: AppTheme.spacing.touch })
      .accessibilityText(`封存中的门，${gate.question}，${this.gateStateText(gate)}`)
      .onClick(() => {
        this.openGate(gate);
      })
    } else {
      Column() {
        SurfaceFace({ form: 'open', nodeId: 'limit.gate.open' }) {
          Column({ space: AppTheme.spacing.s2 }) {
            Text(gate.question)
              .fontSize(AppTheme.font.body)
              .fontWeight(FONT_WEIGHT.body)
              .lineHeight(LINE_HEIGHT.body)
              .fontColor(AppTheme.color.ink)
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
            Text(this.gateStateText(gate))
              .fontSize(AppTheme.font.caption)
              .fontWeight(FONT_WEIGHT.caption)
              .lineHeight(ROLE_LINE_HEIGHT.label)
              .fontColor(AppTheme.color.inkQuiet)
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
      }
      .width('100%')
      .constraintSize({ minHeight: AppTheme.spacing.touch })
      .accessibilityText(`门，${gate.question}`)
      .onClick(() => {
        this.openGate(gate);
      })
    }
  }

  @Builder
  gateBlock() {
    Column({ space: AppTheme.spacing.s4 }) {
      this.sectionHeader('门与刻字', 'limit.entry.gate', ROUTES.GATE)

      if (this.gates.length === 0) {
        Text('没有想不通的问题。也可能只是没有写下来。')
          .fontSize(AppTheme.font.body)
          .fontWeight(FONT_WEIGHT.body)
          .lineHeight(LINE_HEIGHT.body)
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
      } else {
        ForEach(this.visibleGates(), (gate: Gate) => {
          this.gateRow(gate)
        }, (gate: Gate) => `${gate.id}_${gate.status}_${gate.earliestConclusionAt}`)
      }
    }
    .id('limit.gate')
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    Column() {
      TabHeader({ title: '限度' })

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
  }
}