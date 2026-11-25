import { AppTheme, FONT_WEIGHT, LINE_HEIGHT } from '../theme/AppTheme';
import { SurfaceFace } from '../theme/Surface';
import { TabHeader } from '../components/TabHeader';
import { ScissorChart } from '../components/charts/ScissorChart';
import { StatusOverview, StatusService, bodyAlertMessages } from '../status';
import { CostReport, CostService } from '../cost/CostService';
import {
  COST_BEARERS, CostBearer, DimensionTotal, bearingCountText, bearingSegments, bearerText
} from '../analysis/cost/CostLedger';
import { CostDimension, COST_DIMENSIONS, costDimensionText } from '../model/CostNote';
import { GateService } from '../gate/GateService';
import { Gate } from '../model/Gate';
import { MetaStateStore, MonitorLevel, monitorLevelText } from '../settings/MetaStateStore';
import { monitorAfterSelect } from '../analysis/meta/MonitorLevels';
import { RenderDensity, renderDensity } from '../analysis/meta/Density';
import { showFeedback } from '../components/Feedback';
import { FatigueCondition, REDUCTION_ACTIONS } from '../analysis/meta/Fatigue';
import { SELF_REVIEW_NOTICE, SELF_REVIEW_WINDOW_MS } from '../analysis/meta/SelfReview';
import { FatigueReduction, FatigueService } from '../meta/FatigueService';
import { SelfReviewService } from '../meta/SelfReviewService';
import { NoteDetailParams } from '../navigation/RouteParams';
import { ROUTES } from '../navigation/Routes';
import { TabKey } from '../navigation/TabItems';
import { activeTab, subscribeTabRefresh, unsubscribeTabRefresh } from '../app/TabRefreshBus';
import { GRID_BREAKPOINTS, splitSpansFor } from '../theme/Breakpoints';

const DAY_MS = 86400000;
const GATE_ROWS = 3;
const MONITOR_LEVELS: MonitorLevel[] = ['full', 'reduced', 'silent'];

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
  @Local report: CostReport | null = null;
  @Local gates: Gate[] = [];
  @Local monitorLevel: MonitorLevel = 'full';
  @Local noReasonMode: boolean = false;
  @Local fatigue: FatigueReduction | null = null;
  @Local lastSelfReviewNoteId: string = '';
  @Local selfReviewFresh: boolean = false;
  private tabListener: (() => void) | null = null;
  private lastPushAt: number = 0;

  aboutToAppear(): void {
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
  }

  /** Each source fails on its own; one unreadable source never blanks the rest of the screen. */
  private async load(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      const status = await StatusService.open(context);
      this.overview = await status.overview();
    } catch (error) {
    }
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
    // The fatigue evaluation runs before the level is read, so this screen shows the new level.
    try {
      this.fatigue = await FatigueService.reduceIfTriggered(context);
      await SelfReviewService.review(context);
    } catch (error) {
      this.fatigue = null;
    }
    try {
      const store = await MetaStateStore.open(context);
      const meta = await store.load();
      this.monitorLevel = meta.monitorLevel;
      this.noReasonMode = meta.noReasonMode;
      this.lastSelfReviewNoteId = meta.lastSelfReviewNoteId;
      this.selfReviewFresh = meta.lastSelfReviewNoteId.length > 0 &&
        Date.now() - meta.lastSelfReviewAt < SELF_REVIEW_WINDOW_MS;
    } catch (error) {
      this.monitorLevel = 'full';
      this.noReasonMode = false;
      this.lastSelfReviewNoteId = '';
      this.selfReviewFresh = false;
    }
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

  private bearingColor(index: number): string {
    if (index === 0) {
      return AppTheme.color.ink;
    }
    if (index === 1) {
      return AppTheme.color.inkQuiet;
    }
    if (index === 2) {
      return AppTheme.color.inkFaint;
    }
    return AppTheme.color.hatch;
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

  /** A strength change leaves no-reason mode; local state moves only after the store accepted it. */
  private async selectMonitor(level: MonitorLevel): Promise<void> {
    if (this.monitorLevel === level && !this.noReasonMode) {
      return;
    }
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      const store = await MetaStateStore.open(context);
      const next = monitorAfterSelect(level);
      await store.setMonitorLevel(next.monitorLevel);
      await store.setNoReasonMode(next.noReasonMode);
      this.monitorLevel = next.monitorLevel;
      this.noReasonMode = next.noReasonMode;
      showFeedback(this.getUIContext(), `监控强度已切到${monitorLevelText(next.monitorLevel)}`);
    } catch (error) {
      showFeedback(this.getUIContext(), '切换失败，仍保留原档');
    }
  }

  private open(route: string): void {
    const now = Date.now();
    if (now - this.lastPushAt < 600) {
      return;
    }
    this.lastPushAt = now;
    this.pathStack.pushPathByName(route, null);
  }

  private alertMessages(): string[] {
    return bodyAlertMessages(this.overview);
  }

  private sleepText(): string {
    const summary = this.overview.summary;
    return summary.sleepDays === 0 ? '--' : summary.averageSleep.toFixed(1);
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
  readingCell(label: string, value: string) {
    Column({ space: AppTheme.spacing.s2 }) {
      Text(value)
        .fontSize(AppTheme.font.reading)
        .fontWeight(FONT_WEIGHT.reading)
        .lineHeight(LINE_HEIGHT.reading)
        .fontColor(AppTheme.color.ink)
        .maxLines(1)
        .width('100%')
        .textAlign(TextAlign.End)
      Text(label)
        .id('limit.body.reading.column')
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
  bodyBlock() {
    Column({ space: AppTheme.spacing.s8 }) {
      this.sectionHeader('身体', 'limit.entry.status', ROUTES.STATUS)

      // A reading has no container: the numbers sit on the page and line up by their column names.
      SurfaceFace({ form: 'reading', nodeId: 'limit.body.reading' }) {
        Grid() {
          GridItem() {
            this.readingCell('平均睡眠', this.sleepText())
          }
          GridItem() {
            this.readingCell('运动次数', `${this.overview.summary.totalExercise}`)
          }
          GridItem() {
            this.readingCell('报警', `${this.overview.summary.totalAlerts}`)
          }
          GridItem() {
            this.readingCell('已记天数', `${this.overview.summary.days}`)
          }
        }
        .columnsTemplate('1fr 1fr 1fr 1fr')
        .rowsTemplate('1fr')
        .width('100%')
        .height(AppTheme.spacing.touch)

        if (this.overview.summary.days === 0) {
          Text('还没有身体读数。记下睡眠、运动与报警，限度才看得到。')
            .fontSize(AppTheme.font.note)
            .fontWeight(FONT_WEIGHT.note)
            .lineHeight(LINE_HEIGHT.note)
            .fontColor(AppTheme.color.inkFaint)
            .width('100%')
        }
      }

      if (this.density().bodyAlert && this.alertMessages().length > 0) {
        Column({ space: AppTheme.spacing.s4 }) {
          Text('观察提示（只描述数据条件）')
            .fontSize(AppTheme.font.caption)
            .fontWeight(FONT_WEIGHT.caption)
            .lineHeight(LINE_HEIGHT.caption)
            .fontColor(AppTheme.color.inkQuiet)
            .width('100%')
          ForEach(this.alertMessages(), (message: string, index: number) => {
            Text(message)
              .id(`limit.body.alert.line.${index}`)
              .fontSize(AppTheme.font.body)
              .fontWeight(FONT_WEIGHT.body)
              .lineHeight(LINE_HEIGHT.body)
              .fontColor(AppTheme.color.strain)
              .width('100%')
          }, (message: string, index: number) => `${index}_${message}`)
        }
        .id('limit.body.alert')
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
    .id('limit.body')
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  scissorBlock() {
    Column({ space: AppTheme.spacing.s8 }) {
      if (this.density().scissors) {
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

          ScissorChart({ points: this.report === null ? [] : this.report.scissor, plotHeight: 140, showNote: false })

          Text(this.report === null ? '还不清楚：代价记录没读出来。' :
            `功能与愉悦的平均差值（${this.report.daySamples} 天同时评过两项）。`)
            .fontSize(AppTheme.font.note)
            .fontWeight(FONT_WEIGHT.note)
            .lineHeight(LINE_HEIGHT.note)
            .fontColor(AppTheme.color.inkFaint)
            .width('100%')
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
        .fontColor(AppTheme.color.inkFaint)
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  fatigueAction(rowId: string, text: string) {
    Text(text)
      .id(rowId)
      .fontSize(AppTheme.font.note)
      .lineHeight(LINE_HEIGHT.note)
      .fontColor(AppTheme.color.inkQuiet)
      .width('100%')
  }

  /** Five conditions, the count, the state line and the six things the app removes. */
  @Builder
  fatigueBlock() {
    if (this.fatigue !== null) {
      SurfaceFace({ form: 'open', nodeId: 'limit.fatigue' }) {
        Column({ space: AppTheme.spacing.s6 }) {
          Text('方法自身的消耗')
            .fontSize(AppTheme.font.bodyStrong)
            .fontWeight(FONT_WEIGHT.bodyStrong)
            .fontColor(AppTheme.color.ink)
            .width('100%')

          ForEach(this.fatigue.signal.conditions, (item: FatigueCondition) => {
            Row({ space: AppTheme.spacing.s8 }) {
              Text(item.label)
                .fontSize(AppTheme.font.body)
                .fontColor(AppTheme.color.ink)
                .layoutWeight(1)
              Text(item.fired ? '命中' : '未命中')
                .fontSize(AppTheme.font.caption)
                .fontColor(item.fired ? AppTheme.color.warning : AppTheme.color.inkQuiet)
            }
            .width('100%')
            Text(item.detail)
              .id(`limit.fatigue.condition.${item.key}`)
              .fontSize(AppTheme.font.caption)
              .fontWeight(FONT_WEIGHT.caption)
              .fontColor(AppTheme.color.inkQuiet)
              .width('100%')
          }, (item: FatigueCondition) => item.key)

          Text(`命中 ${this.fatigue.signal.firedCount} / ${this.fatigue.thresholds.reduceAt} 条，不显示合成分数。`)
            .id('limit.fatigue.count')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.inkQuiet)
            .width('100%')

          if (this.fatigue.signal.suggestReduction) {
            Text(this.fatigue.decision.notice)
              .id('limit.fatigue.notice')
              .fontSize(AppTheme.font.body)
              .fontColor(AppTheme.color.ink)
              .width('100%')
          }

          this.fatigueAction('limit.fatigue.action.counts', REDUCTION_ACTIONS[0])
          this.fatigueAction('limit.fatigue.action.scene', REDUCTION_ACTIONS[1])
          this.fatigueAction('limit.fatigue.action.noreason', REDUCTION_ACTIONS[2])
          this.fatigueAction('limit.fatigue.action.strength', REDUCTION_ACTIONS[3])
          if (this.fatigue.anchor !== null) {
            Column({ space: AppTheme.spacing.s2 }) {
              Text(REDUCTION_ACTIONS[4])
                .id('limit.fatigue.action.anchor')
                .fontSize(AppTheme.font.note)
                .lineHeight(LINE_HEIGHT.note)
                .fontColor(AppTheme.color.inkQuiet)
                .width('100%')
              Text(this.fatigue.anchor.text)
                .fontSize(AppTheme.font.body)
                .lineHeight(LINE_HEIGHT.body)
                .fontColor(AppTheme.color.ink)
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')
            }
            .width('100%')
            .constraintSize({ minHeight: AppTheme.spacing.touch })
            .alignItems(HorizontalAlign.Start)
            .onClick(() => {
              this.open(ROUTES.ANCHOR);
            })
          }
          this.fatigueAction('limit.fatigue.action.quiet', REDUCTION_ACTIONS[5])

          Row({ space: AppTheme.spacing.s4 }) {
            Text('门槛可改')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.primary)
              .layoutWeight(1)
            SymbolGlyph($r('sys.symbol.chevron_forward'))
              .fontSize(14)
              .fontColor([AppTheme.color.primary])
          }
          .id('limit.fatigue.thresholds.entry')
          .width('100%')
          .constraintSize({ minHeight: AppTheme.spacing.touchMin })
          .accessibilityText('门槛可改，进入设置')
          .onClick(() => {
            this.open(ROUTES.SETTINGS);
          })

          ForEach(this.fatigue.decision.cannotSay, (line: string) => {
            Text(`· ${line}`)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.inkFaint)
              .width('100%')
          }, (line: string) => line)

          if (this.selfReviewFresh) {
            Text(SELF_REVIEW_NOTICE)
              .id('limit.selfreview.notice')
              .fontSize(AppTheme.font.note)
              .lineHeight(LINE_HEIGHT.note)
              .fontColor(AppTheme.color.ink)
              .width('100%')
            Row({ space: AppTheme.spacing.s4 }) {
              Text('看这次暂停行动')
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.primary)
                .layoutWeight(1)
              SymbolGlyph($r('sys.symbol.chevron_forward'))
                .fontSize(14)
                .fontColor([AppTheme.color.primary])
            }
            .id('limit.selfreview.trace')
            .width('100%')
            .constraintSize({ minHeight: AppTheme.spacing.touchMin })
            .accessibilityText('看这次暂停行动')
            .onClick(() => {
              const params: NoteDetailParams = { noteId: this.lastSelfReviewNoteId };
              this.pathStack.pushPathByName(ROUTES.NOTE_DETAIL, params);
            })
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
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
            .fontColor(AppTheme.color.inkFaint)
            .width('100%')
        } else if (this.density().costCount) {
          Text(`共 ${this.report.costSamples} 条代价记录；未标注的不按零计入。`)
            .id('limit.cost.count')
            .fontSize(AppTheme.font.reading)
            .fontWeight(FONT_WEIGHT.reading)
            .lineHeight(LINE_HEIGHT.reading)
            .fontColor(AppTheme.color.inkFaint)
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
        .fontColor(AppTheme.color.inkFaint)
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
            .fontColor(AppTheme.color.inkFaint)
            .width('100%')
        } else {
          SurfaceFace({ form: 'open', nodeId: 'limit.bearing' }) {
            Column({ space: AppTheme.spacing.s6 }) {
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
                .fontColor(AppTheme.color.inkFaint)
                .width('100%')
              Text('这只表示已记录的承担次数，不表示关系质量、亲密程度或对方投入。')
                .id('limit.bearing.note')
                .fontSize(AppTheme.font.note)
                .fontWeight(FONT_WEIGHT.note)
                .lineHeight(LINE_HEIGHT.note)
                .fontColor(AppTheme.color.inkFaint)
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

  /** A gate still kept by time shows a lock and its day; the question stays out of the tree. */
  @Builder
  gateRow(gate: Gate) {
    if (gate.status !== 'answered' && gate.earliestConclusionAt > Date.now()) {
      SurfaceFace({ form: 'sealed', nodeId: 'limit.gate.sealed' }) {
        Row({ space: AppTheme.spacing.s8 }) {
          SymbolGlyph($r('sys.symbol.lock'))
            .id('limit.gate.sealed.lock')
            .fontSize(16)
            .fontColor([AppTheme.color.inkQuiet])
          Text(this.gateStateText(gate))
            .id('limit.gate.sealed.date')
            .fontSize(AppTheme.font.body)
            .fontWeight(FONT_WEIGHT.body)
            .fontColor(AppTheme.color.ink)
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }
    } else {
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
            .fontColor(AppTheme.color.inkQuiet)
            .width('100%')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
  }

  @Builder
  gateBlock() {
    Column({ space: AppTheme.spacing.s4 }) {
      this.sectionHeader('门与刻字', 'limit.entry.gate', ROUTES.GATE)

      if (this.gates.length === 0) {
        Text('还没有想不通的问题。也可能只是还没写下来。')
          .fontSize(AppTheme.font.note)
          .fontWeight(FONT_WEIGHT.note)
          .lineHeight(LINE_HEIGHT.note)
          .fontColor(AppTheme.color.inkFaint)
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

  @Builder
  levelOption(level: MonitorLevel) {
    Row() {
      Text(monitorLevelText(level))
        .fontSize(AppTheme.font.body)
        .fontWeight(this.monitorLevel === level ? FONT_WEIGHT.bodyStrong : FONT_WEIGHT.body)
        .fontColor(this.monitorLevel === level ? AppTheme.color.ink : AppTheme.color.inkQuiet)
    }
    .id(`limit.monitor.level.${level}`)
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .constraintSize({ minHeight: AppTheme.spacing.touch })
    .backgroundColor(this.monitorLevel === level ? AppTheme.color.tint : AppTheme.color.chip)
    .borderRadius(AppTheme.radius.control)
    .accessibilityText(monitorLevelText(level))
    .onClick(() => {
      this.selectMonitor(level);
    })
  }

  /** The three strengths plus the line that says how to come back to the fullest one. */
  @Builder
  monitorBlock() {
    Column({ space: AppTheme.spacing.s8 }) {
      Text(`监控强度：${monitorLevelText(this.monitorLevel)}`)
        .id('limit.monitor.current')
        .fontSize(AppTheme.font.bodyStrong)
        .fontWeight(FONT_WEIGHT.bodyStrong)
        .fontColor(AppTheme.color.ink)
        .width('100%')
      Row({ space: AppTheme.spacing.s6 }) {
        ForEach(MONITOR_LEVELS, (level: MonitorLevel) => {
          this.levelOption(level)
        }, (level: MonitorLevel) => level)
      }
      .width('100%')
      this.collapsedEntry('limit.monitor.recover', '恢复完整监控会重新显示计数与图表；在承诺页也可恢复', ROUTES.VOW)
    }
    .id('limit.monitor')
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  entryRow(title: string, hint: string, entryId: string, route: string) {
    Row({ space: AppTheme.spacing.s12 }) {
      Column({ space: AppTheme.spacing.s2 }) {
        Text(title)
          .fontSize(AppTheme.font.bodyStrong)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppTheme.color.text)
          .width('100%')
        Text(hint)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      SymbolGlyph($r('sys.symbol.chevron_forward'))
        .fontSize(16)
        .fontColor([AppTheme.color.textMuted])
    }
    .id(entryId)
    .width('100%')
    .constraintSize({ minHeight: AppTheme.spacing.touch })
    .padding(AppTheme.spacing.s12)
    .backgroundColor(AppTheme.color.surface)
    .borderRadius(AppTheme.radius.card)
    .accessibilityText(title)
    .onClick(() => {
      this.open(route);
    })
  }

  build() {
    Column() {
      TabHeader({ title: '限度' })

      Scroll() {
        GridRow({
          columns: 12,
          gutter: { x: AppTheme.spacing.s12, y: AppTheme.spacing.s12 },
          breakpoints: { value: GRID_BREAKPOINTS }
        }) {
          GridCol({ span: splitSpansFor('limit').left }) {
            Column({ space: AppTheme.spacing.s12 }) {
              this.bodyBlock()
              this.monitorBlock()
              this.fatigueBlock()
            }
            .width('100%')
          }

          GridCol({ span: splitSpansFor('limit').right }) {
            Column({ space: AppTheme.spacing.s12 }) {
              this.scissorBlock()
              this.costBlock()
              this.bearingBlock()
              this.gateBlock()
              this.entryRow('他者', '自述与我的推断分开记，一屏一个人', 'limit.entry.other', ROUTES.OTHER)
              this.entryRow('承诺', '六步与疲惫信号，承诺落空时看得到', 'limit.entry.vow', ROUTES.VOW)
            }
            .width('100%')
          }
        }
        .width('100%')
        .padding({
          left: AppTheme.spacing.s16,
          right: AppTheme.spacing.s16,
          top: AppTheme.spacing.s4,
          bottom: AppTheme.spacing.s24
        })
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Auto)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Transparent)
  }
}