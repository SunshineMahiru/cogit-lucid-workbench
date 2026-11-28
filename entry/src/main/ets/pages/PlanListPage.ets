import { common } from '@kit.AbilityKit';
import { AppTheme } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { roleLineHeight } from '../theme/SurfaceSpec';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { OfficialListRow, OfficialSectionTitle } from '../components/OfficialBlocks';
import { OfficialStatusPill, OfficialStatusTone } from '../components/OfficialStatusPill';
import { SectionCard } from '../components/SectionCard';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { Plan } from '../model/Plan';
import { PlanStatus } from '../model/PlanStatus';
import { Direction } from '../model/Direction';
import { Anchor } from '../model/Anchor';
import { PlanService } from '../plan';
import { DirectionService } from '../plan/DirectionService';
import { AnchorService } from '../anchor/AnchorService';
import { PlanDetailParams, PlanEditParams } from '../navigation/RouteParams';
import { ROUTES } from '../navigation/Routes';
import { planPreviewStore } from '../preview/PlanPreviewStore';
import { PREVIEW_WRITE_BLOCKED } from '../preview/PreviewMode';
import { notifyHomeRefresh, subscribeHomeRefresh, unsubscribeHomeRefresh } from '../app/HomeRefreshBus';

/** Lists the single primary goal and the other plans. */
@ComponentV2
export struct PlanListPage {
  @Local plans: Plan[] = [];
  @Local directions: Direction[] = [];
  @Local anchors: Anchor[] = [];
  @Local editingDirection: Direction | null = null;
  @Local directionText: string = '';

  @Local directionAnchorId: string = '';
  @Local isLoading: boolean = true;
  @Local isPreview: boolean = false;
  @Local listVersion: number = 0;
  private service: PlanService | null = null;
  private directionService: DirectionService | null = null;
  private navStack: NavPathStack | null = null;
  private hasShownOnce: boolean = false;
  private listener: (() => void) | null = null;

  aboutToAppear(): void {
    this.load();
    if (this.listener === null) {
      this.listener = () => {
        this.refresh();
      };
      subscribeHomeRefresh(this.listener);
    }
  }

  aboutToDisappear(): void {
    if (this.listener !== null) {
      unsubscribeHomeRefresh(this.listener);
      this.listener = null;
    }
  }

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.isPreview = true;
      this.plans = planPreviewStore.list();
      this.isLoading = false;
      return;
    }
    try {
      this.service = await PlanService.open(hostContext);
      this.plans = await this.service.listPlans();
      await this.loadDirections(hostContext);
      this.isPreview = false;
    } catch (error) {
      this.isPreview = true;
      this.plans = planPreviewStore.list();
      showFeedback(this.getUIContext(), '计划数据加载失败，已切换到演示数据');
    } finally {
      this.isLoading = false;
    }
  }

  async refresh(): Promise<void> {
    this.plans = [];
    if (this.isPreview || this.service === null) {
      this.plans = planPreviewStore.list();
      this.listVersion += 1;
      return;
    }
    this.plans = await this.service.listPlans();
    if (this.directionService !== null) {
      this.directions = await this.directionService.list();
    }
    this.listVersion += 1;
  }

  private async loadDirections(hostContext: common.Context): Promise<void> {
    try {
      this.directionService = await DirectionService.open(hostContext);
      this.directions = await this.directionService.list();
      this.anchors = await (await AnchorService.open(hostContext)).list();
    } catch (error) {
      this.directions = [];
      this.anchors = [];
    }
  }


  private async saveDirection(): Promise<void> {
    const current = this.editingDirection;
    if (current === null || this.directionService === null) {
      return;
    }
    const saved: Direction = {
      id: current.id, text: this.directionText.trim(), goal: current.goal,
      anchorId: this.directionAnchorId, sourcePlanId: current.sourcePlanId,
      level: current.level, createdAt: current.createdAt
    };
    try {
      await this.directionService.save(saved);
      this.directions = await this.directionService.list();
      this.editingDirection = null;
    } catch (error) {
      showFeedback(this.getUIContext(), '方向保存失败');
    }
  }

  private primaryPlan(): Plan | null {
    for (const plan of this.plans) {
      if (plan.isPrimary && plan.status === PlanStatus.ACTIVE) {
        return plan;
      }
    }
    return null;
  }

  private primaryPlans(): Plan[] {
    const plan = this.primaryPlan();
    return plan === null ? [] : [plan];
  }

  private otherPlans(): Plan[] {
    const rows: Plan[] = [];
    for (const plan of this.plans) {
      if (!plan.isPrimary && plan.status === PlanStatus.ACTIVE) {
        rows.push(plan);
      }
    }
    return rows;
  }

  private archivedPlans(): Plan[] {
    const rows: Plan[] = [];
    for (const plan of this.plans) {
      if (plan.status === PlanStatus.ARCHIVED) {
        rows.push(plan);
      }
    }
    return rows;
  }

  private pausedPlans(): Plan[] {
    const rows: Plan[] = [];
    for (const plan of this.plans) {
      if (!plan.isPrimary && plan.status === PlanStatus.PAUSED) {
        rows.push(plan);
      }
    }
    return rows;
  }

  private async resume(planId: string): Promise<void> {
    if (this.isPreview) {
      showFeedback(this.getUIContext(), PREVIEW_WRITE_BLOCKED);
      return;
    }
    if (this.service === null) {
      return;
    }
    try {
      await this.service.resumePlan(planId);
      await this.refresh();
      notifyHomeRefresh();
      showFeedback(this.getUIContext(), '目标已恢复');
    } catch (error) {
      showFeedback(this.getUIContext(), '恢复失败，请重试');
    }
  }

  private async restore(planId: string): Promise<void> {
    if (this.isPreview) {
      planPreviewStore.restore(planId);
      await this.refresh();
      notifyHomeRefresh();
      return;
    }
    if (this.service === null) {
      return;
    }
    try {
      await this.service.restore(planId);
      await this.refresh();
      notifyHomeRefresh();
    } catch (error) {
      showFeedback(this.getUIContext(), '恢复失败，请重试');
    }
  }

  private openEditor(planId: string | null): void {
    if (this.navStack === null) {
      return;
    }
    const params: PlanEditParams = { planId: planId };
    this.navStack.pushPathByName(ROUTES.PLAN_EDIT, params, () => {
      this.refresh();
    });
  }

  private openDetail(planId: string): void {
    if (this.navStack === null) {
      return;
    }
    const params: PlanDetailParams = { planId: planId };
    this.navStack.pushPathByName(ROUTES.PLAN_DETAIL, params, () => {
      this.refresh();
    });
  }

  private async setPrimary(planId: string): Promise<void> {
    this.plans = [];
    if (this.isPreview) {
      planPreviewStore.setPrimary(planId);
      await this.refresh();
      notifyHomeRefresh();
      return;
    }
    if (this.service === null) {
      return;
    }
    try {
      await this.service.setPrimary(planId);
      await this.refresh();
      notifyHomeRefresh();
      showFeedback(this.getUIContext(), '已切换主目标');
    } catch (error) {
      showFeedback(this.getUIContext(), '切换失败，请重试');
    }
  }

  @Builder
  directionSection() {
    Column({ space: 8 }) {
      Text('方向').fontSize(AppTheme.font.subtitle).fontWeight(FontWeight.Medium)
        .fontColor(AppTheme.color.text).width('100%')
      if (this.directions.length === 0) {
        Text('还没有方向。').fontSize(AppTheme.font.body).fontColor(AppTheme.color.textMuted).width('100%')
      } else {
        ForEach(this.directions, (direction: Direction) => {
          Column({ space: 2 }) {
            Text(direction.text.length > 0 ? direction.text : '未命名方向')
              .id(`direction.row_${direction.id}`).fontSize(AppTheme.font.bodyStrong)
              .fontColor(AppTheme.color.text).width('100%')
            Text(direction.anchorId.length > 0 ? '已关联价值锚点' : '未关联价值锚点')
              .fontSize(AppTheme.font.caption).fontColor(AppTheme.color.primary).width('100%')
          }
          .width('100%').padding(AppTheme.spacing.s10).backgroundColor(AppTheme.color.surfaceAlt)
          .borderRadius(AppTheme.radius.sm).onClick(() => {
            this.editingDirection = direction;
            this.directionText = direction.text;
            this.directionAnchorId = direction.anchorId;
          })
        }, (direction: Direction) => direction.id)
      }
      if (this.editingDirection !== null) {
        TextInput({ text: this.directionText, placeholder: '方向写一句' })
          .id('direction.text').backgroundColor(AppTheme.color.surfaceAlt).onChange((value: string) => {
            this.directionText = value;
          })
        Scroll() {
          Row({ space: 6 }) {
            ForEach(this.anchors, (anchor: Anchor) => {
              Text(anchor.text).fontSize(AppTheme.font.caption)
                .fontColor(this.directionAnchorId === anchor.id ? AppTheme.color.onPrimary : AppTheme.color.textSecondary)
                .padding(AppTheme.spacing.s6)
                .backgroundColor(this.directionAnchorId === anchor.id ? AppTheme.color.primary : AppTheme.color.chip)
                .borderRadius(AppTheme.radius.md).onClick(() => {
                  this.directionAnchorId = anchor.id;
                })
            }, (anchor: Anchor) => anchor.id)
          }
        }.scrollable(ScrollDirection.Horizontal).width('100%')
        Text('保存').id('direction.save').fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.primary).onClick(() => {
            this.saveDirection();
          })
      }
    }
    .id('direction.list').width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder

  primaryCard(plan: Plan) {
    SectionCard() {
      Column({ space: 6 }) {
        Row({ space: 8 }) {
          Text('主目标')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.primaryDeep)
            .padding({ left: AppTheme.spacing.s8, right: AppTheme.spacing.s8, top: AppTheme.spacing.s2, bottom: AppTheme.spacing.s2 })
            .backgroundColor(AppTheme.color.tint)
            .borderRadius(AppTheme.radius.sm)
          Blank()
          Row({ space: 10 }) {
            Row({ space: 4 }) {
              Text('查看')
                .fontSize(AppTheme.font.body)
                .fontColor(AppTheme.color.primary)
              SymbolGlyph($r('sys.symbol.chevron_forward'))
                .fontSize(AppTheme.font.body)
                .fontColor([AppTheme.color.primary])
            }
            .onClick(() => {
              this.openDetail(plan.id);
            })

          }
        }
        .width('100%')

        Text(plan.title)
          .fontSize(AppTheme.font.headline)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppTheme.color.text)
          .width('100%')
          .maxLines(2)
        if (plan.goal.length > 0) {
          Text(plan.goal)
            .fontSize(AppTheme.font.bodyStrong)
            .lineHeight(roleLineHeight('body'))
            .fontColor(AppTheme.color.textSecondary)
            .width('100%')
            .maxLines(3)
        }
        Text(`起始 ${plan.startDate} · 七日节点按周推进`)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  planRow(plan: Plan) {
    OfficialListRow({
      rowId: `plan_row_${plan.id}`,
      roundTop: true,
      roundBottom: true,
      a11yText: plan.title,
      onTap: () => {
        this.openDetail(plan.id);
      }
    }) {
      Row({ space: AppTheme.spacing.s8 }) {
        Column({ space: AppTheme.spacing.s2 }) {
          Text(plan.title)
            .fontSize(AppTheme.font.bodyStrong)
            .fontColor(AppTheme.color.text)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
          Text(plan.goal.length > 0 ? plan.goal : '还没有目标说明')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        OfficialStatusPill({ label: '进行中', tone: OfficialStatusTone.ACTIVE })
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)
    }
  }

  @Builder
  archivedRow(plan: Plan) {
    OfficialListRow({
      rowId: `plan_archived_${plan.id}`,
      roundTop: true,
      roundBottom: true,
      a11yText: plan.title
    }) {
      Row({ space: AppTheme.spacing.s8 }) {
        Column({ space: AppTheme.spacing.s2 }) {
          Text(plan.title)
            .fontSize(AppTheme.font.bodyStrong)
            .fontColor(AppTheme.color.textSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
          Text(`归档 · 起始 ${plan.startDate}`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        OfficialStatusPill({ label: '已归档', tone: OfficialStatusTone.ENDED })
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)
    }
  }

  @Builder
  pausedRow(plan: Plan) {
    OfficialListRow({
      rowId: `plan_paused_${plan.id}`,
      roundTop: true,
      roundBottom: true,
      a11yText: plan.title
    }) {
      Row({ space: AppTheme.spacing.s8 }) {
        Column({ space: AppTheme.spacing.s2 }) {
          Text(plan.title)
            .fontSize(AppTheme.font.bodyStrong)
            .fontColor(AppTheme.color.textSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
          Text(plan.pauseReason !== undefined && plan.pauseReason.length > 0 ?
            `已暂停 · 原因：${plan.pauseReason}` : `已暂停 · 起始 ${plan.startDate}`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        OfficialStatusPill({ label: '已暂停', tone: OfficialStatusTone.ENDED })
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)
    }
  }

  @Builder
  listBody() {
    if (this.isLoading) {
      Column() {
        LoadingProgress()
          .width(OfficialTokens.size.tabIcon)
          .height(OfficialTokens.size.tabIcon)
          .color(AppTheme.color.primary)
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
    } else if (this.plans.length === 0) {
      Column({ space: 12 }) {
        this.directionSection()
        NoteEmptyState({
          title: '还没有旧计划',
          hint: '旧计划层只读保留；新的行动与方向在上方继续。',
          dashed: true
        })
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .padding({ left: AppTheme.spacing.page, right: AppTheme.spacing.pageEnd })
    } else {
      Scroll() {
        Column({ space: 12 }) {
          this.directionSection()
          SectionCard() {
            Column({ space: 4 }) {
              Text('旧计划层只读保留')
                .fontSize(AppTheme.font.bodyStrong)
                .fontWeight(FontWeight.Medium)
                .fontColor(AppTheme.color.text)
                .width('100%')
              Text('这里只保留旧计划、周节点与清单的查看；新的写入入口在行动与方向里。')
                .fontSize(AppTheme.font.body)
                .lineHeight(roleLineHeight('body'))
                .fontColor(AppTheme.color.textSecondary)
                .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          if (this.primaryPlans().length > 0) {
            ForEach(this.primaryPlans(), (plan: Plan) => {
              this.primaryCard(plan)
            }, (plan: Plan) => `${plan.id}_${this.listVersion}`)
          }

          if (this.otherPlans().length > 0) {
            OfficialSectionTitle({ title: '其他目标' })
            ForEach(this.otherPlans(), (plan: Plan) => {
              this.planRow(plan)
            }, (plan: Plan) => `${plan.id}_${this.listVersion}`)
          }

          if (this.pausedPlans().length > 0) {
            OfficialSectionTitle({ title: '已暂停' })
            ForEach(this.pausedPlans(), (plan: Plan) => {
              this.pausedRow(plan)
            }, (plan: Plan) => `${plan.id}_${this.listVersion}`)
          }

          if (this.archivedPlans().length > 0) {
            OfficialSectionTitle({ title: '已归档' })
            ForEach(this.archivedPlans(), (plan: Plan) => {
              this.archivedRow(plan)
            }, (plan: Plan) => `${plan.id}_${this.listVersion}`)
          }
        }
        .width('100%')
        .padding({ left: AppTheme.spacing.page, right: AppTheme.spacing.pageEnd, top: AppTheme.spacing.s10, bottom: AppTheme.spacing.s24 })
      }
      .width('100%')
      .height('100%')
      .align(Alignment.TopStart)
      .scrollBar(BarState.Off)
    }
  }

  build() {
    AppDestination({
      route: 'plan',
      title: '计划',
      content: () => {
        this.listBody()
      },
      menuItems: [],
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
      },
      onDestinationShown: () => {
        if (this.hasShownOnce) {
          this.refresh();
        } else {
          this.hasShownOnce = true;
        }
      }
    })
  }
}
