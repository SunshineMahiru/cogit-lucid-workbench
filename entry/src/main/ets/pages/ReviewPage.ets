import { ReviewPeriod } from '../model/ReviewPeriod';
import { MetaStateStore } from '../settings/MetaStateStore';
import { ReviewForm } from '../components/ReviewForm';
import { OfficialTokens } from '../theme/OfficialTokens';
import { officialSheetType } from '../components/OfficialSheets';
import { AppDestination } from '../components/AppDestination';
import { ROUTES } from '../navigation/Routes';
import { ChatEntryParams, PlanNodeParams, ReviewRouteParams } from '../navigation/RouteParams';
import { RunTemplate } from '../model/RunTemplate';
import { RunTemplateService } from '../run/RunTemplateService';
import { ReviewEntryParams, compactEntryParams } from '../review/StepEntry';
import { term } from '../settings/Terms';

/**
 * Review session shell: one period at a time. The period, the walk arrangement and the run's
 * stopping actions live in one more sheet opened from the title bar; the form below owns the run.
 */
@ComponentV2
export struct ReviewPage {
  @Local period: ReviewPeriod = ReviewPeriod.WEEK;
  @Local actionsVisible: boolean = false;
  /** Host command for the form, e.g. terminate:... or discard:...; the suffix only makes it new. */
  @Local command: string = '';
  @Local planId: string = '';
  @Local planNodeId: string = '';
  @Local templates: RunTemplate[] = [];
  @Local chosen: RunTemplate | null = null;
  @Local monitorLevel: string = 'full';
  @Local noReasonMode: boolean = false;
  @Local walkScene: string = '';
  @Local walkMaterialId: string = '';
  @Local walkSample: boolean = false;
  /** Step the form opens on; -1 keeps the form's own first open step. */
  @Local startZone: number = -1;
  private navStack: NavPathStack | null = null;

  aboutToAppear(): void {
    this.loadTemplates();
    this.loadMeta();
  }

  /** The monitor strength decides what the form still renders; without a store the form stays full. */
  private async loadMeta(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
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

  private openRoute(route: string, params: ReviewEntryParams = {}): void {
    if (this.navStack === null) {
      return;
    }
    this.navStack.pushPathByName(route, compactEntryParams(params));
  }

  private openChat(runId: string): void {
    if (this.navStack === null) {
      return;
    }
    const params: ChatEntryParams = { kind: 'run', id: runId };
    this.navStack.pushPathByName(ROUTES.CHAT, params);
  }

  private openPlanNode(): void {
    if (this.navStack === null || this.planNodeId.length === 0) {
      return;
    }
    const names = this.navStack.getAllPathName();
    if (names.length > 1 && names[names.length - 2] === ROUTES.PLAN_NODE) {
      this.navStack.pop();
      return;
    }
    const params: PlanNodeParams = { nodeId: this.planNodeId };
    this.navStack.pushPathByName(ROUTES.PLAN_NODE, params);
  }

  private closeActions(): void {
    this.actionsVisible = false;
  }

  /** One command reaches the form through the monitored param; the suffix makes each value new. */
  private sendCommand(kind: string): void {
    this.command = `${kind}:${Date.now()}`;
    this.closeActions();
  }

  private togglePeriod(): void {
    this.period = this.period === ReviewPeriod.WEEK ? ReviewPeriod.MONTH : ReviewPeriod.WEEK;
    this.closeActions();
  }

  build() {
    AppDestination({
      route: 'review',
      title: term('review'),
      content: () => {
        this.reviewBody();
      },
      actionLabel: '更多',
      actionId: 'review.more.entry',
      actionSymbol: $r('sys.symbol.more'),
      onAction: () => {
        this.actionsVisible = true;
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
        this.planId = '';
        this.planNodeId = '';
        this.walkScene = '';
        this.walkMaterialId = '';
        this.walkSample = false;
        this.startZone = -1;
        if (context.pathInfo.param !== undefined) {
          const params = context.pathInfo.param as ReviewRouteParams;
          this.planId = params.planId ?? '';
          this.planNodeId = params.nodeId ?? '';
          this.walkScene = params.walkScene ?? '';
          this.walkMaterialId = params.walkMaterialId ?? '';
          this.walkSample = params.walkSample === true;
          this.startZone = params.startZone ?? -1;
        }
      }
    })
  }

  @Builder
  reviewBody() {
    Column() {
      if (this.period === ReviewPeriod.WEEK) {
        ReviewForm({
          period: ReviewPeriod.WEEK,
          monitorLevel: this.monitorLevel,
          noReasonMode: this.noReasonMode,
          planId: this.planId,
          planNodeId: this.planNodeId,
          template: this.chosen,
          walkScene: this.walkScene,
          walkMaterialId: this.walkMaterialId,
          walkSample: this.walkSample,
          startZone: this.startZone,
          command: this.command,
          onOpenRoute: (route: string) => {
            this.openRoute(route);
          },
          onOpenEntry: (route: string, params: ReviewEntryParams) => {
            this.openRoute(route, params);
          },
          onOpenChat: (runId: string) => {
            this.openChat(runId);
          }
        })
      } else {
        ReviewForm({
          period: ReviewPeriod.MONTH,
          monitorLevel: this.monitorLevel,
          noReasonMode: this.noReasonMode,
          template: this.chosen,
          startZone: this.startZone,
          command: this.command,
          onOpenRoute: (route: string) => {
            this.openRoute(route);
          },
          onOpenEntry: (route: string, params: ReviewEntryParams) => {
            this.openRoute(route, params);
          },
          onOpenChat: (runId: string) => {
            this.openChat(runId);
          }
        })
      }
    }
    .width('100%')
    .height('100%')
    .bindSheet($$this.actionsVisible, this.actionsSheet(), {
      detents: [SheetSize.LARGE],
      detentSelection: SheetSize.LARGE,
      dragBar: true,
      showClose: true,
      preferType: officialSheetType(this.getUIContext()),
      maskColor: OfficialTokens.color.mask,
      backgroundColor: OfficialTokens.color.sheet
    })
  }

  /** One sheet for the run's surroundings: period, arrangement, the stop keys and the other pages. */
  @Builder
  actionsSheet() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Text('更多')
        .fontSize(OfficialTokens.font.titleS)
        .fontWeight(FontWeight.Bold)
        .lineHeight(OfficialTokens.metric.lineTitle)
        .fontColor(OfficialTokens.color.textPrimary)
        .width('100%')
        .padding({ left: OfficialTokens.size.gapL, right: OfficialTokens.size.gapL })

      Scroll() {
        Column({ space: OfficialTokens.metric.gapVp }) {
          this.actionRow('review.menu.period',
            this.period === ReviewPeriod.WEEK ? '改做月运行' : '改做周运行', () => {
              this.togglePeriod();
            })

          Text('这次按什么走法')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textTertiary)
            .width('100%')
            .padding({ left: OfficialTokens.size.gapL, right: OfficialTokens.size.gapL, top: OfficialTokens.size.gapS })
          this.templateRow(null, '默认六步')
          ForEach(this.templates, (item: RunTemplate) => {
            this.templateRow(item, item.name)
          }, (item: RunTemplate) => item.id)
          this.actionRow('review.menu.templates', '编排走法', () => {
            this.closeActions();
            if (this.navStack !== null) {
              this.navStack.pushPathByName(ROUTES.RUN_TEMPLATE, null, () => {
                this.loadTemplates();
              });
            }
          })

          Divider()
            .strokeWidth(OfficialTokens.metric.hairlineVp)
            .color(OfficialTokens.color.divider)
            .margin({ left: OfficialTokens.size.gapL, right: OfficialTokens.size.gapL })

          this.actionRow('review.menu.terminate', '终止这次运行', () => {
            this.sendCommand('terminate');
          })
          this.actionRow('review.menu.discard', '舍弃这次运行', () => {
            this.sendCommand('discard');
          })
          this.actionRow('review.menu.more', '这步的深度与计数', () => {
            this.sendCommand('more');
          })

          Divider()
            .strokeWidth(OfficialTokens.metric.hairlineVp)
            .color(OfficialTokens.color.divider)
            .margin({ left: OfficialTokens.size.gapL, right: OfficialTokens.size.gapL })

          if (this.planNodeId.length > 0) {
            this.actionRow('review.menu.node', '返回计划节点', () => {
              this.closeActions();
              this.openPlanNode();
            })
          }
          this.actionRow('review.menu.weekly', '本周结算', () => {
            this.closeActions();
            if (this.navStack !== null) {
              this.navStack.pushPathByName(ROUTES.REVIEW_WEEKLY, null);
            }
          })
          this.actionRow('review.menu.history', '历史', () => {
            this.closeActions();
            if (this.navStack !== null) {
              this.navStack.pushPathByName(ROUTES.REVIEW_HISTORY, null);
            }
          })
          this.actionRow('review.menu.letgo', '已放下', () => {
            this.closeActions();
            if (this.navStack !== null) {
              this.navStack.pushPathByName(ROUTES.LET_GO, null);
            }
          })
          this.actionRow('review.menu.agent', 'Agent', () => {
            this.closeActions();
            if (this.navStack !== null) {
              this.navStack.pushPathByName(ROUTES.REVIEW_AGENT, null);
            }
          })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .padding({ top: OfficialTokens.size.gapM, bottom: OfficialTokens.size.gapL })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  actionRow(rowId: string, label: string, action: () => void) {
    Row() {
      Text(label)
        .fontSize(OfficialTokens.font.bodyL)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textPrimary)
        .layoutWeight(1)
    }
    .id(rowId)
    .width('100%')
    .height(OfficialTokens.metric.listRowVp)
    .padding({ left: OfficialTokens.size.gapL, right: OfficialTokens.size.gapL })
    .alignItems(VerticalAlign.Center)
    .accessibilityText(label)
    .clickEffect({ level: ClickEffectLevel.LIGHT })
    .onClick(() => {
      action();
    })
  }

  @Builder
  templateRow(template: RunTemplate | null, label: string) {
    Row({ space: OfficialTokens.metric.gapVp }) {
      Text(label)
        .fontSize(OfficialTokens.font.bodyM)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textPrimary)
        .layoutWeight(1)
      if ((template === null && this.chosen === null) ||
        (template !== null && this.chosen !== null && this.chosen.id === template.id)) {
        SymbolGlyph($r('sys.symbol.checkmark'))
          .fontSize(OfficialTokens.size.rowIcon)
          .fontColor([OfficialTokens.color.brand])
      }
    }
    .id(template === null ? 'review.template.default' : `review.template.${template.id}`)
    .width('100%')
    .height(OfficialTokens.metric.listRowVp)
    .padding({ left: OfficialTokens.size.gapL, right: OfficialTokens.size.gapL })
    .alignItems(VerticalAlign.Center)
    .accessibilityText(label)
    .clickEffect({ level: ClickEffectLevel.LIGHT })
    .onClick(() => {
      this.chosen = template;
      this.closeActions();
    })
  }

  private async loadTemplates(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await RunTemplateService.open(hostContext);
      this.templates = await service.list();
    } catch (error) {
      this.templates = [];
    }
  }
}
