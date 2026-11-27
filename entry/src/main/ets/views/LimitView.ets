import { AppTheme, FONT_WEIGHT, LINE_HEIGHT } from '../theme/AppTheme';
import { mediaquery } from '@kit.ArkUI';
import { SurfaceFace, ROLE_LINE_HEIGHT } from '../theme/Surface';
import { TabHeader } from '../components/TabHeader';
import { TodayReading } from '../components/TodayReading';
import { ScissorChart } from '../components/charts/ScissorChart';
import { StatusOverview, StatusService, bodyAlertMessages } from '../status';
import { CostReport, CostService } from '../cost/CostService';
import {
  COST_BEARERS, CostBearer, DimensionTotal, bearingCountText, bearingSegments, bearerText
} from '../analysis/cost/CostLedger';
import { CostDimension, COST_DIMENSIONS, costDimensionText } from '../model/CostNote';
import { GateService } from '../gate/GateService';
import { Gate } from '../model/Gate';
import { MetaStateStore, MonitorLevel } from '../settings/MetaStateStore';
import { RenderDensity, renderDensity } from '../analysis/meta/Density';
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

const EMPTY_OVERVIEW: StatusOverview = {
  latest: null,
  summary: { days: 0, averageSleep: 0, sleepDays: 0, totalExercise: 0, totalAlerts: 0, unknownDays: 0, flaggedDays: 0 },
  recent: []
};

/**
 * Limit root position: what constrains how strong a conclusion may become. Body readings, the
 * scissor between function and pleasure, what the method cost, and the gates still sealed by time
 * sit on one screen, each with the page that holds its detail.
 */
@ComponentV2
export struct LimitView {
  @Require @Param pathStack: NavPathStack;
  @Local overview: StatusOverview = EMPTY_OVERVIEW;
  @Local bodyLoading: boolean = true;
  @Local bodyError: boolean = false;
  @Local report: CostReport | null = null;
  @Local gates: Gate[] = [];
  @Local monitorLevel: MonitorLevel = 'full';
  @Local noReasonMode: boolean = false;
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
      return;
    }
    await this.loadBody();
    try {
      const cost = await CostService.open(context);
      this.report = await cost.report();
    } catch (error) {
      this.report = null;
    }
    try {
      const gate = await GateService.open(context);
      this.gates = await gate.list();
    } catch (error) {
      this.gates = [];
    }
    try {
      const store = await MetaStateStore.open(context);
      const meta = await store.load();
      this.monitorLevel = meta.monitorLevel;
      this.noReasonMode = meta.noReasonMode;
    } catch (error) {
      this.monitorLevel = 'full';
      this.noReasonMode = false;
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

  /** What the monitor still shows on this screen at its current strength. */
  private density(): RenderDensity {
    return renderDensity(this.monitorLevel, this.noReasonMode);
  }

  private flowTotal(): number {
    if (this.report === null) {
      return 0;
    }
    const flow = this.report.flow.value;
    return flow.me + flow.other + flow.both + flow.unclear;
  }

  /** Column widths are the four recorded counts; a flat row keeps the labels readable at zero. */
  private bearingColumns(): string {
    if (this.report === null || this.flowTotal() === 0) {
      return '1fr 1fr 1fr 1fr';
    }
    const segments = bearingSegments(this.report.flow.value);
    return `${segments[0]}fr ${segments[1]}fr ${segments[2]}fr ${segments[3]}fr`;
  }

  /** Four recorded counts keep three inks; the labels and counts below tell the segments apart. */
  private bearingColor(index: number): string {
    if (index === 0) {
      return AppTheme.color.ink;
    }
    if (index === 1) {
      return AppTheme.color.inkQuiet;
    }
    return AppTheme.color.inkFaint;
  }

  private bearingCount(index: number): number {
    if (this.report === null) {
      return 0;
    }
    return bearingSegments(this.report.flow.value)[index];
  }

  private flowCountText(): string {
    return this.report === null ? '' : bearingCountText(this.report.flow.value);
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

  /** A line needs at least two days that rated both sides; fewer points draw nothing. */
  private hasScissorLine(): boolean {
    return this.report !== null && this.report.scissor.length >= 2;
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
  scissorBlock() {
    Column({ space: AppTheme.spacing.s8 }) {
      if (this.density().scissors) {
        if (this.hasScissorLine()) {
          SurfaceFace({ form: 'open', nodeId: 'limit.scissors' }) {
            Row() {
              Text('剪刀差')
                .fontSize(AppTheme.font.bodyStrong)
                .fontWeight(FONT_WEIGHT.bodyStrong)
                .fontColor(AppTheme.color.ink)
                .layoutWeight(1)
              Text(this.report === null ? '--' : this.report.gap.toFixed(2))
                .fontSize(AppTheme.font.reading)
                .fontWeight(FONT_WEIGHT.reading)
                .fontColor(AppTheme.color.ink)
            }
            .width('100%')

            ScissorChart({
              points: this.report === null ? [] : this.report.scissor,
              plotHeight: 140,
              showNote: false
            })

            Text(this.report === null ? '还不清楚：代价记录没读出来。' :
              `功能与愉悦的平均差值（${this.report.daySamples} 天同时评过两项）。`)
              .fontSize(AppTheme.font.note)
              .fontWeight(FONT_WEIGHT.note)
              .lineHeight(LINE_HEIGHT.note)
              .fontColor(AppTheme.color.inkQuiet)
              .width('100%')
          }
        } else {
          // No line yet: the title and the explanation stay, and the two ratings above are the entry.
          Column({ space: AppTheme.spacing.s8 }) {
            Text('剪刀差')
              .fontSize(AppTheme.font.bodyStrong)
              .fontWeight(FONT_WEIGHT.bodyStrong)
              .fontColor(AppTheme.color.ink)
              .width('100%')
            Text(this.report === null ? '还不清楚：代价记录没读出来。' :
              '还没有两天以上同时评过功能与愉悦的日子。')
              .fontSize(AppTheme.font.note)
              .fontWeight(FONT_WEIGHT.note)
              .lineHeight(LINE_HEIGHT.note)
              .fontColor(AppTheme.color.inkQuiet)
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
      } else if (this.density().scissorsEntry) {
        this.collapsedEntry('limit.scissors.entry', '剪刀差已收起，打开看详情', ROUTES.COST)
      }
      // The caveat sits on the page below the chart, never inside the strain wash of the gap.
      Text('这只描述本人记录的自评，不构成健康判断。')
        .id('limit.scissors.note')
        .fontSize(AppTheme.font.note)
        .fontWeight(FONT_WEIGHT.note)
        .lineHeight(LINE_HEIGHT.note)
        .fontColor(AppTheme.color.inkQuiet)
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  dimensionCell(dimension: CostDimension) {
    Column({ space: AppTheme.spacing.s2 }) {
      Text(this.dimensionValue(dimension))
        .fontSize(AppTheme.font.reading)
        .fontWeight(FONT_WEIGHT.reading)
        .lineHeight(LINE_HEIGHT.reading)
        .fontColor(AppTheme.color.ink)
        .maxLines(1)
        .width(96)
        .textAlign(TextAlign.End)
      Text(costDimensionText(dimension))
        .fontSize(AppTheme.font.caption)
        .fontWeight(FONT_WEIGHT.caption)
        .fontColor(AppTheme.color.inkQuiet)
        .maxLines(1)
    }
    .width('100%')
    .constraintSize({ minHeight: AppTheme.spacing.touch })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  costBlock() {
    Column({ space: AppTheme.spacing.s8 }) {
      this.sectionHeader('代价', 'limit.entry.cost', ROUTES.COST)

      SurfaceFace({ form: 'reading', nodeId: 'limit.cost.reading' }) {
        Grid() {
          ForEach(COST_DIMENSIONS, (dimension: CostDimension) => {
            GridItem() {
              this.dimensionCell(dimension)
            }
          }, (dimension: CostDimension) => dimension)
        }
        .columnsTemplate('1fr 1fr 1fr')
        .rowsGap(AppTheme.spacing.s8)
        .width('100%')

        if (this.report === null) {
          Text('代价账本没有读出来。')
            .fontSize(AppTheme.font.note)
            .fontWeight(FONT_WEIGHT.note)
            .lineHeight(LINE_HEIGHT.note)
            .fontColor(AppTheme.color.inkQuiet)
            .width('100%')
        } else if (this.density().costCount) {
          Text(`共 ${this.report.costSamples} 条代价记录；未标注的不按零计入。`)
            .id('limit.cost.count')
            .fontSize(AppTheme.font.reading)
            .fontWeight(FONT_WEIGHT.reading)
            .lineHeight(LINE_HEIGHT.reading)
            .fontColor(AppTheme.color.inkQuiet)
            .width('100%')
        }
      }
    }
    .id('limit.cost')
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  bearingFlowCell(index: number) {
    Column({ space: AppTheme.spacing.s6 }) {
      Row()
        .width('100%')
        .height(12)
        .backgroundColor(this.bearingColor(index))
        .borderRadius(AppTheme.radius.xs)
      Text(`${bearerText(COST_BEARERS[index])} ${this.bearingCount(index)}`)
        .fontSize(AppTheme.font.note)
        .fontWeight(FONT_WEIGHT.note)
        .lineHeight(LINE_HEIGHT.note)
        .fontColor(AppTheme.color.inkQuiet)
        .maxLines(2)
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** Four recorded counts side by side; the note below them belongs to the same face. */
  @Builder
  bearingBlock() {
    Column({ space: AppTheme.spacing.s8 }) {
      if (this.density().bearingEntry) {
        this.collapsedEntry('limit.bearing.entry', '承担流向已收起，打开看详情', ROUTES.COST)
      } else if (this.density().bearing) {
        if (this.report === null) {
          Text('代价账本没有读出来。')
            .fontSize(AppTheme.font.note)
            .fontWeight(FONT_WEIGHT.note)
            .lineHeight(LINE_HEIGHT.note)
            .fontColor(AppTheme.color.inkQuiet)
            .width('100%')
        } else {
          SurfaceFace({ form: 'open', nodeId: 'limit.bearing' }) {
            Column({ space: AppTheme.spacing.s8 }) {
              Text('承担流向')
                .fontSize(AppTheme.font.bodyStrong)
                .fontWeight(FONT_WEIGHT.bodyStrong)
                .fontColor(AppTheme.color.ink)
                .width('100%')
              Grid() {
                ForEach(COST_BEARERS, (bearer: CostBearer, index: number) => {
                  GridItem() {
                    this.bearingFlowCell(index)
                  }
                }, (bearer: CostBearer) => bearer)
              }
              .columnsTemplate(this.bearingColumns())
              .rowsTemplate('1fr')
              .columnsGap(AppTheme.spacing.s4)
              .height(56)
              .width('100%')
              Text(this.flowCountText())
                .id('limit.bearing.count')
                .fontSize(AppTheme.font.reading)
                .fontWeight(FONT_WEIGHT.reading)
                .lineHeight(LINE_HEIGHT.reading)
                .fontColor(AppTheme.color.inkQuiet)
                .width('100%')
              Text('这只表示已记录的承担次数，不表示关系质量、亲密程度或对方投入。')
                .id('limit.bearing.note')
                .fontSize(AppTheme.font.note)
                .fontWeight(FONT_WEIGHT.note)
                .lineHeight(LINE_HEIGHT.note)
                .fontColor(AppTheme.color.inkQuiet)
                .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
        }
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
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

  @Builder
  collapsedEntry(entryId: string, text: string, route: string) {
    Row({ space: AppTheme.spacing.s8 }) {
      Text(text)
        .fontSize(AppTheme.font.body)
        .fontWeight(FONT_WEIGHT.body)
        .lineHeight(LINE_HEIGHT.body)
        .fontColor(AppTheme.color.inkQuiet)
        .layoutWeight(1)
      SymbolGlyph($r('sys.symbol.chevron_forward'))
        .fontSize(16)
        .fontColor([AppTheme.color.inkQuiet])
    }
    .id(entryId)
    .width('100%')
    .constraintSize({ minHeight: AppTheme.spacing.touch })
    .padding({ left: AppTheme.spacing.s12, right: AppTheme.spacing.s12 })
    .backgroundColor(AppTheme.color.surface)
    .borderRadius(AppTheme.radius.card)
    .accessibilityText(text)
    .onClick(() => {
      this.open(route);
    })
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
                  this.scissorBlock()
                  this.costBlock()
                  this.bearingBlock()
                  this.gateBlock()
                }
                .width('100%')
              }
            }
            .width('100%')
          } else {
            // Phones read top to bottom: readings, the two charts, then the gates.
            this.bodyBlock()
            this.scissorBlock()
            this.costBlock()
            this.bearingBlock()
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