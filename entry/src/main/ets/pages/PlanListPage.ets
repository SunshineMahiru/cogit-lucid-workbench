import { common } from '@kit.AbilityKit';
import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard, OfficialListRow, OfficialSectionTitle, OfficialSkeleton } from '../components/OfficialBlocks';
import { OfficialStatusPill, OfficialStatusTone } from '../components/OfficialStatusPill';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { TextButton } from '../components/TextButton';
import { Plan } from '../model/Plan';
import { PlanStatus } from '../model/PlanStatus';
import { Direction } from '../model/Direction';
import { SecurityLevel } from '../model/SecurityLevel';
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
    const text = this.directionText.trim();
    if (text.length === 0) {
      showFeedback(this.getUIContext(), '方向不能为空');
      return;
    }
    try {
      if (current.id.length === 0) {
        const created = await this.directionService.create(text);
        if (this.directionAnchorId.length > 0) {
          await this.directionService.save({
            id: created.id, text: created.text, goal: created.goal,
            anchorId: this.directionAnchorId, sourcePlanId: created.sourcePlanId,
            level: created.level, createdAt: created.createdAt
          });
        }
      } else {
        await this.directionService.save({
          id: current.id, text: text, goal: current.goal,
          anchorId: this.directionAnchorId, sourcePlanId: current.sourcePlanId,
          level: current.level, createdAt: current.createdAt
        });
      }
      this.directions = await this.directionService.list();
      this.editingDirection = null;
    } catch (error) {
      showFeedback(this.getUIContext(), '方向保存失败');
    }
  }

  /** Opens the editor on an empty direction; the save path creates it on first save. */
  private startNewDirection(): void {
    if (this.editingDirection !== null) {
      return;
    }
    this.editingDirection = {
      id: '', text: '', goal: '', anchorId: '', sourcePlanId: '',
      level: SecurityLevel.LOCAL_ONLY, createdAt: 0
    };
    this.directionText = '';
    this.directionAnchorId = '';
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
  anchorChip(anchor: Anchor) {
    Text(anchor.text)
      .fontSize(OfficialTokens.font.bodyS)
      .fontColor(this.directionAnchorId === anchor.id ?
        OfficialTokens.color.onBrand : OfficialTokens.color.textPrimary)
      .padding({
        left: OfficialTokens.size.gapM,
        right: OfficialTokens.size.gapM,
        top: OfficialTokens.size.gapS,
        bottom: OfficialTokens.size.gapS
      })
      .constraintSize({ minHeight: OfficialTokens.size.touch })
      .backgroundColor(this.directionAnchorId === anchor.id ?
        OfficialTokens.color.brand : OfficialTokens.color.secondary)
      .borderRadius(OfficialTokens.radius.button)
      .textAlign(TextAlign.Center)
      .onClick(() => {
        this.directionAnchorId = anchor.id;
      })
  }

  @Builder
  directionSection() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      OfficialSectionTitle({ title: '方向' })
      OfficialListCard() {
        OfficialListRow({
          inGroup: true
        }) {
          Row({ space: OfficialTokens.metric.gapVp }) {
            Text('方向写一句长期要守住的东西，可以关联一条价值锚点。')
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .layoutWeight(1)
            if (this.editingDirection === null) {
              Text('新增方向')
                .id('direction.add')
                .fontSize(OfficialTokens.font.bodyS)
                .fontColor(OfficialTokens.color.brand)
                .onClick(() => {
                  this.startNewDirection();
                })
            }
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
        }

        if (this.directions.length === 0) {
          OfficialListRow({
            inGroup: true,
            dividerTop: true
          }) {
            Text('还没有方向。')
              .fontSize(OfficialTokens.font.bodyM)
              .lineHeight(OfficialTokens.metric.lineBody)
              .fontColor(OfficialTokens.color.textTertiary)
              .width('100%')
          }
        } else {
          ForEach(this.directions, (direction: Direction, index: number) => {
            OfficialListRow({
              inGroup: true,
              dividerTop: index > 0,
              showChevron: true,
              onTap: () => {
                this.editingDirection = direction;
                this.directionText = direction.text;
                this.directionAnchorId = direction.anchorId;
              }
            }) {
              Column({ space: OfficialTokens.metric.tightGapVp }) {
                Text(direction.text.length > 0 ? direction.text : '未命名方向')
                  .fontSize(OfficialTokens.font.bodyL)
                  .fontWeight(FontWeight.Medium)
                  .lineHeight(OfficialTokens.metric.lineBody)
                  .fontColor(OfficialTokens.color.textPrimary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
                Text(direction.anchorId.length > 0 ? '已关联价值锚点' : '未关联价值锚点')
                  .fontSize(OfficialTokens.font.bodyS)
                  .lineHeight(OfficialTokens.metric.lineNote)
                  .fontColor(OfficialTokens.color.textSecondary)
                  .width('100%')
              }
              .id(`direction.row_${direction.id}`)
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
          }, (direction: Direction) => direction.id)
        }

        if (this.editingDirection !== null) {
          OfficialListRow({
            inGroup: true,
            dividerTop: true
          }) {
            Column({ space: OfficialTokens.metric.gapVp }) {
              TextInput({ text: this.directionText, placeholder: '方向写一句' })
                .id('direction.text')
                .fontSize(OfficialTokens.font.bodyM)
                .backgroundColor(OfficialTokens.color.secondary)
                .onChange((value: string) => {
                  this.directionText = value;
                })
              Scroll() {
                Row({ space: OfficialTokens.metric.gapVp }) {
                  ForEach(this.anchors, (anchor: Anchor) => {
                    this.anchorChip(anchor)
                  }, (anchor: Anchor) => anchor.id)
                }
              }
              .scrollable(ScrollDirection.Horizontal)
              .scrollBar(BarState.Off)
              .width('100%')
              TextButton({
                label: '保存',
                buttonId: 'direction.save',
                onTap: () => {
                  this.saveDirection();
                }
              })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
        }
      }
    }
    .id('direction.list')
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  primaryCard(plan: Plan) {
    OfficialListRow({
      roundTop: true,
      roundBottom: true,
      showChevron: true,
      a11yText: plan.title,
      onTap: () => {
        this.openDetail(plan.id);
      }
    }) {
      Column({ space: OfficialTokens.metric.gapVp }) {
        Row({ space: OfficialTokens.metric.gapVp }) {
          Text('主目标')
            .fontSize(OfficialTokens.font.captionL)
            .fontWeight(FontWeight.Medium)
            .fontColor(OfficialTokens.color.onBrand)
            .padding({
              left: OfficialTokens.size.gapS,
              right: OfficialTokens.size.gapS,
              top: OfficialTokens.metric.gapSVp,
              bottom: OfficialTokens.metric.gapSVp
            })
            .backgroundColor(OfficialTokens.color.brand)
            .borderRadius(OfficialTokens.radius.small)
          Blank()
          Text('查看')
            .fontSize(OfficialTokens.font.bodyM)
            .fontColor(OfficialTokens.color.brand)
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        Text(plan.title)
          .fontSize(OfficialTokens.font.titleS)
          .fontWeight(FontWeight.Bold)
          .lineHeight(OfficialTokens.metric.lineTitle)
          .fontColor(OfficialTokens.color.textPrimary)
          .width('100%')
          .maxLines(2)
        if (plan.goal.length > 0) {
          Text(plan.goal)
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
            .maxLines(3)
        }
        Text(`起始 ${plan.startDate} · 七日节点按周推进`)
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  planRow(plan: Plan, index: number) {
    OfficialListRow({
      rowId: `plan_row_${plan.id}`,
      inGroup: true,
      dividerTop: index > 0,
      a11yText: plan.title,
      onTap: () => {
        this.openDetail(plan.id);
      }
    }) {
      Row({ space: OfficialTokens.metric.gapVp }) {
        Column({ space: OfficialTokens.metric.tightGapVp }) {
          Text(plan.title)
            .fontSize(OfficialTokens.font.bodyL)
            .fontWeight(FontWeight.Medium)
            .fontColor(OfficialTokens.color.textPrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
          Text(plan.goal.length > 0 ? plan.goal : '还没有目标说明')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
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
  archivedRow(plan: Plan, index: number) {
    OfficialListRow({
      rowId: `plan_archived_${plan.id}`,
      inGroup: true,
      dividerTop: index > 0,
      a11yText: plan.title
    }) {
      Row({ space: OfficialTokens.metric.gapVp }) {
        Column({ space: OfficialTokens.metric.tightGapVp }) {
          Text(plan.title)
            .fontSize(OfficialTokens.font.bodyM)
            .fontColor(OfficialTokens.color.textSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
          Text(`归档 · 起始 ${plan.startDate}`)
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textTertiary)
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
  pausedRow(plan: Plan, index: number) {
    OfficialListRow({
      rowId: `plan_paused_${plan.id}`,
      inGroup: true,
      dividerTop: index > 0,
      a11yText: plan.title
    }) {
      Row({ space: OfficialTokens.metric.gapVp }) {
        Column({ space: OfficialTokens.metric.tightGapVp }) {
          Text(plan.title)
            .fontSize(OfficialTokens.font.bodyM)
            .fontColor(OfficialTokens.color.textSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
          Text(plan.pauseReason !== undefined && plan.pauseReason.length > 0 ?
            `已暂停 · 原因：${plan.pauseReason}` : `已暂停 · 起始 ${plan.startDate}`)
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textTertiary)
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
        OfficialSkeleton({ rowCount: 4, skeletonId: 'plan.list.skeleton' })
      }
      .width('100%')
      .height('100%')
      .padding({
        left: OfficialTokens.size.pageStart,
        right: OfficialTokens.size.pageEnd,
        top: OfficialTokens.size.gapL
      })
      .alignItems(HorizontalAlign.Start)
    } else if (this.plans.length === 0) {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        this.directionSection()
        NoteEmptyState({
          title: '还没有旧计划',
          hint: '旧计划层只读保留；需要时可以新建一条目标，新的行动与方向在上方继续。',
          dashed: true
        })
        TextButton({
          label: '新建计划',
          buttonId: 'plan.add',
          onTap: () => {
            this.openEditor(null);
          }
        })
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .padding({
        left: OfficialTokens.size.pageStart,
        right: OfficialTokens.size.pageEnd
      })
    } else {
      Scroll() {
        Column({ space: OfficialTokens.metric.gapMVp }) {
          this.directionSection()

          OfficialListRow({
            roundTop: true,
            roundBottom: true
          }) {
            Column({ space: OfficialTokens.metric.tightGapVp }) {
              Text('旧计划层只读保留')
                .fontSize(OfficialTokens.font.bodyL)
                .fontWeight(FontWeight.Medium)
                .lineHeight(OfficialTokens.metric.lineBody)
                .fontColor(OfficialTokens.color.textPrimary)
                .width('100%')
              Text('这里只保留旧计划的查看与新建；新的行动与方向在上方继续。')
                .fontSize(OfficialTokens.font.bodyM)
                .lineHeight(OfficialTokens.metric.lineBody)
                .fontColor(OfficialTokens.color.textSecondary)
                .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          TextButton({
            label: '新建计划',
            buttonId: 'plan.add',
            onTap: () => {
              this.openEditor(null);
            }
          })

          if (this.primaryPlans().length > 0) {
            Column() {
              OfficialSectionTitle({ title: '主目标' })
            }
            .width('100%')

            ForEach(this.primaryPlans(), (plan: Plan) => {
              this.primaryCard(plan)
            }, (plan: Plan) => `${plan.id}_${this.listVersion}`)
          }

          if (this.otherPlans().length > 0) {
            Column() {
              OfficialSectionTitle({ title: '其他目标' })
            }
            .width('100%')

            OfficialListCard() {
              ForEach(this.otherPlans(), (plan: Plan, index: number) => {
                this.planRow(plan, index)
              }, (plan: Plan) => `${plan.id}_${this.listVersion}`)
            }
          }

          if (this.pausedPlans().length > 0) {
            Column() {
              OfficialSectionTitle({ title: '已暂停' })
            }
            .width('100%')

            OfficialListCard() {
              ForEach(this.pausedPlans(), (plan: Plan, index: number) => {
                this.pausedRow(plan, index)
              }, (plan: Plan) => `${plan.id}_${this.listVersion}`)
            }
          }

          if (this.archivedPlans().length > 0) {
            Column() {
              OfficialSectionTitle({ title: '已归档' })
            }
            .width('100%')

            OfficialListCard() {
              ForEach(this.archivedPlans(), (plan: Plan, index: number) => {
                this.archivedRow(plan, index)
              }, (plan: Plan) => `${plan.id}_${this.listVersion}`)
            }
          }
        }
        .width('100%')
        .padding({
          left: OfficialTokens.size.pageStart,
          right: OfficialTokens.size.pageEnd,
          top: OfficialTokens.size.gapM,
          bottom: OfficialTokens.size.pageEnd
        })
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
