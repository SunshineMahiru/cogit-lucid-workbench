import { ReviewPeriod } from '../model/ReviewPeriod';
import { MetaStateStore } from '../settings/MetaStateStore';
import { ReviewForm } from '../components/ReviewForm';
import { OfficialTokens } from '../theme/OfficialTokens';
import { HdsNavigationMenuItemOptions, TextStyleMode } from '@kit.UIDesignKit';
import { AppDestination } from '../components/AppDestination';
import { ChoiceChip } from '../components/ChoiceChip';
import { ROUTES } from '../navigation/Routes';
import { ChatEntryParams, PlanNodeParams, ReviewRouteParams } from '../navigation/RouteParams';
import { RunTemplate } from '../model/RunTemplate';
import { RunTemplateService } from '../run/RunTemplateService';
import { ReviewEntryParams, compactEntryParams } from '../review/StepEntry';
import { term } from '../settings/Terms';

/** Review session shell: week and month tabs, each owning its own draft. */
@ComponentV2
export struct ReviewPage {
  @Local activeTab: number = 0;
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

  private actionsMenuItems(): Array<HdsNavigationMenuItemOptions> {
    const items: Array<HdsNavigationMenuItemOptions> = [];
    if (this.planNodeId.length > 0) {
      items.push({ content: { label: '返回节点', type: TextStyleMode.NORMAL, componentId: 'review_menu_node', action: () => { this.openPlanNode(); } } });
    }
    items.push({ content: { label: '已放下', type: TextStyleMode.NORMAL, componentId: 'review_open_let_go', action: () => { if (this.navStack !== null) { this.navStack.pushPathByName(ROUTES.LET_GO, null); } } } });
    items.push({ content: { label: '历史', type: TextStyleMode.NORMAL, componentId: 'review_menu_history', action: () => { if (this.navStack !== null) { this.navStack.pushPathByName(ROUTES.REVIEW_HISTORY, null); } } } });
    items.push({ content: { label: 'Agent', type: TextStyleMode.NORMAL, componentId: 'review_menu_agent', action: () => { if (this.navStack !== null) { this.navStack.pushPathByName(ROUTES.REVIEW_AGENT, null); } } } });
    return items;
  }

  /** Opens a page named by the step that uses it; the step keeps its draft on return. */
  private openRoute(route: string, params: ReviewEntryParams = {}): void {
    if (this.navStack === null) {
      return;
    }
    this.navStack.pushPathByName(route, compactEntryParams(params));
  }

  /** Carries the saved run into a conversation; an empty id opens the free conversation. */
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

  build() {
    AppDestination({
      route: 'review',
      title: term('review'),
      content: () => {
        this.reviewBody();
      },
      menuItems: this.actionsMenuItems(),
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
      this.templateBar()
      Tabs({ barPosition: BarPosition.Start, index: this.activeTab }) {
        TabContent() {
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
            onBackToPlan: () => {
              this.openPlanNode();
            },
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
        .tabBar(`周${term('review')}`)

        TabContent() {
          ReviewForm({
            period: ReviewPeriod.MONTH,
            monitorLevel: this.monitorLevel,
            noReasonMode: this.noReasonMode,
            template: this.chosen,
            startZone: this.startZone,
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
        .tabBar(`月${term('review')}`)
      }
      .barMode(BarMode.Fixed)
      .barHeight(44)
      .onChange((index: number) => {
        this.activeTab = index;
      })
      .width('100%')
      .layoutWeight(1)
      .backgroundColor(Color.Transparent)
    }
    .width('100%')
    .height('100%')
  }

  /** The author's own arrangements; picking one is optional and the app never recommends one. */
  @Builder
  templateBar() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Row({ space: OfficialTokens.metric.gapVp }) {
        Text('按自己的走法开始')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
        Blank().layoutWeight(1)
        Text('编排走法')
          .id('review_open_templates')
          .fontSize(OfficialTokens.font.bodyM)
          .fontColor(OfficialTokens.color.brand)
          .padding({ left: OfficialTokens.size.gapS, right: OfficialTokens.size.gapS })
          .constraintSize({ minHeight: OfficialTokens.size.touch })
          .onClick(() => {
            if (this.navStack !== null) {
              this.navStack.pushPathByName(ROUTES.RUN_TEMPLATE, null, () => {
                this.loadTemplates();
              });
            }
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      if (this.templates.length === 0) {
        Text('还没有自己的走法，这次按默认六步。')
          .id('review_no_template')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
      } else {
        Flex({ wrap: FlexWrap.Wrap }) {
          ChoiceChip({
            label: '默认六步',
            chipId: 'review_template_default',
            selected: this.chosen === null,
            onTap: () => {
              this.chosen = null;
            }
          })
          ForEach(this.templates, (item: RunTemplate) => {
            ChoiceChip({
              label: item.name,
              chipId: `review_template_${item.id}`,
              selected: this.chosen !== null && this.chosen.id === item.id,
              onTap: () => {
                this.chosen = item;
              }
            })
          }, (item: RunTemplate) => item.id)
        }
        .width('100%')
      }
    }
    .width('100%')
    .padding({
      left: OfficialTokens.size.pageStart,
      right: OfficialTokens.size.pageEnd,
      top: OfficialTokens.size.gapM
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
