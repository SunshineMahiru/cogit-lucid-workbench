import { common } from '@kit.AbilityKit';
import { showFeedback } from '../components/Feedback';
import { OfficialTokens } from '../theme/OfficialTokens';
import { HdsNavigationMenuItemOptions, TextStyleMode } from '@kit.UIDesignKit';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard, OfficialListRow } from '../components/OfficialBlocks';
import { OfficialPrimaryButton } from '../components/OfficialButtons';
import { Plan } from '../model/Plan';
import { PlanService } from '../plan';
import { formatPlanDate, mondayOf } from '../plan/PlanFactory';
import { validatePlanDraft } from '../plan/PlanValidation';
import { WorkDepth, WORK_DEPTHS, workDepthText } from '../model/WorkDepth';
import { PlanEditParams } from '../navigation/RouteParams';
import { planPreviewStore } from '../preview/PlanPreviewStore';
import { notifyHomeRefresh } from '../app/HomeRefreshBus';

/** Creates or edits one plan goal; the first week is created together with a new goal. */
@ComponentV2
export struct PlanEditPage {
  @Local title: string = '';
  @Local goal: string = '';
  @Local startDate: string = '';
  @Local targetDate: string = '';
  @Local depth: WorkDepth = 'normal';
  @Local timeBudgetText: string = '';
  @Local doneStandard: string = '';
  @Local impact: string = '';
  @Local planMoreOpen: boolean = false;
  @Local beneficiary: string = '';
  @Local costBearer: string = '';
  @Local errorText: string = '';
  @Local isSaving: boolean = false;
  @Local isDirty: boolean = false;
  @Local isPreview: boolean = false;
  @Local planId: string | null = null;
  private navStack: NavPathStack | null = null;

  aboutToAppear(): void {
    this.startDate = formatPlanDate(new Date());
  }

  private async load(planId: string | null): Promise<void> {
    this.planId = planId;
    if (planId === null) {
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      const preview = planPreviewStore.find(planId);
      if (preview !== null) {
        this.apply(preview);
      }
      this.isPreview = true;
      return;
    }
    try {
      const service = await PlanService.open(hostContext);
      const plan = await service.findPlan(planId);
      if (plan !== null) {
        this.apply(plan);
      } else {
        this.errorText = '计划不存在';
      }
    } catch (error) {
      this.errorText = '计划读取失败';
    }
  }

  private apply(plan: Plan): void {
    this.title = plan.title;
    this.goal = plan.goal;
    this.startDate = plan.startDate;
    this.targetDate = plan.targetDate ?? '';
    this.depth = plan.depth ?? 'normal';
    this.timeBudgetText = plan.timeBudget !== undefined && plan.timeBudget > 0 ? String(plan.timeBudget) : '';
    this.doneStandard = plan.doneStandard ?? '';
    this.impact = plan.impact ?? '';
    this.beneficiary = plan.beneficiary ?? '';
    this.costBearer = plan.costBearer ?? '';
    this.planMoreOpen = (this.doneStandard.length + this.impact.length + this.beneficiary.length + this.costBearer.length) > 0;
  }

  private budgetValue(): number {
    const value = Number(this.timeBudgetText.trim());
    return Number.isFinite(value) && value > 0 ? Math.round(value) : 0;
  }

  private async save(): Promise<void> {
    const check = validatePlanDraft(this.title, this.startDate, this.targetDate);
    if (!check.ok) {
      this.errorText = check.message;
      return;
    }
    const target = this.targetDate.trim();
    if (this.isSaving) {
      return;
    }
    this.isSaving = true;
    this.errorText = '';
    const monday = mondayOf(this.startDate);
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.isPreview) {
      if (this.planId === null) {
        const created = planPreviewStore.create(this.title, monday, target, this.depth, this.budgetValue());
        created.doneStandard = this.doneStandard.trim();
        created.impact = this.impact.trim();
        created.beneficiary = this.beneficiary.trim();
        created.costBearer = this.costBearer.trim();
      } else {
        const plan = planPreviewStore.find(this.planId);
        if (plan !== null) {
          plan.title = this.title.trim();
          plan.goal = this.goal.trim();
          plan.startDate = monday;
          plan.targetDate = target.length > 0 ? target : undefined;
          plan.depth = this.depth;
          plan.timeBudget = this.budgetValue();
          plan.doneStandard = this.doneStandard.trim();
          plan.impact = this.impact.trim();
    plan.beneficiary = this.beneficiary.trim();
    plan.costBearer = this.costBearer.trim();
          planPreviewStore.update(plan);
        }
      }
      showFeedback(this.getUIContext(), '演示模式：计划已保存');
      notifyHomeRefresh();
      this.isDirty = false;
      this.pop();
      this.isSaving = false;
      return;
    }
    try {
      if (this.planId === null) {
        await this.createInStore(hostContext);
      } else {
        await this.updateInStore(hostContext);
      }
      showFeedback(this.getUIContext(), '计划已保存');
      notifyHomeRefresh();
      this.isDirty = false;
      this.pop();
    } catch (error) {
      this.errorText = '保存失败，请重试';
    } finally {
      this.isSaving = false;
    }
  }

  private async createInStore(context: common.Context): Promise<void> {
    const service = await PlanService.open(context);
    const plan = await service.createPlan(this.title, mondayOf(this.startDate), this.targetDate.trim(),
      this.depth, this.budgetValue());
    plan.doneStandard = this.doneStandard.trim();
    plan.impact = this.impact.trim();
    plan.beneficiary = this.beneficiary.trim();
    plan.costBearer = this.costBearer.trim();
    await service.updatePlan(plan);
  }

  private async updateInStore(context: common.Context): Promise<void> {
    const service = await PlanService.open(context);
    const plan = await service.findPlan(this.planId as string);
    if (plan === null) {
      throw new Error('plan missing');
    }
    plan.title = this.title.trim();
    plan.goal = this.goal.trim();
    plan.startDate = mondayOf(this.startDate);
    const target = this.targetDate.trim();
    plan.targetDate = target.length > 0 ? target : undefined;
    plan.depth = this.depth;
    plan.timeBudget = this.budgetValue();
    plan.doneStandard = this.doneStandard.trim();
    plan.impact = this.impact.trim();
    plan.beneficiary = this.beneficiary.trim();
    plan.costBearer = this.costBearer.trim();
    await service.updatePlan(plan);
  }

  private pop(): void {
    if (this.navStack !== null) {
      this.navStack.pop(true);
    }
  }

  @Builder
  depthChip(value: WorkDepth) {
    Text(workDepthText(value))
      .id(`plan_depth_${value}`)
      .fontSize(OfficialTokens.font.bodyS)
      .fontColor(this.depth === value ? OfficialTokens.color.onBrand : OfficialTokens.color.textPrimary)
      .padding({
        left: OfficialTokens.size.gapM,
        right: OfficialTokens.size.gapM,
        top: OfficialTokens.size.gapS,
        bottom: OfficialTokens.size.gapS
      })
      .constraintSize({ minHeight: OfficialTokens.size.touch })
      .margin({ right: OfficialTokens.metric.gapVp, bottom: OfficialTokens.metric.gapVp })
      .backgroundColor(this.depth === value ? OfficialTokens.color.brand : OfficialTokens.color.secondary)
      .borderRadius(OfficialTokens.radius.button)
      .textAlign(TextAlign.Center)
      .onClick(() => {
        this.depth = value;
        this.isDirty = true;
      })
  }

  @Builder
  fieldLabel(label: string) {
    Text(label)
      .fontSize(OfficialTokens.font.bodyS)
      .lineHeight(OfficialTokens.metric.lineNote)
      .fontColor(OfficialTokens.color.textSecondary)
      .width('100%')
  }

  @Builder
  fieldHint(hint: string) {
    Text(hint)
      .fontSize(OfficialTokens.font.bodyS)
      .lineHeight(OfficialTokens.metric.lineNote)
      .fontColor(OfficialTokens.color.textTertiary)
      .width('100%')
  }

  private saveMenuItems(): Array<HdsNavigationMenuItemOptions> {
    return [{
      content: {
        label: this.isSaving ? '保存中' : '保存',
        type: TextStyleMode.NORMAL,
        componentId: 'plan_save',
        isEnabled: !this.isSaving,
        action: () => {
          this.save();
        }
      }
    }];
  }

  @Builder
  editBody() {
    Scroll() {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        OfficialListRow({
          roundTop: true,
          roundBottom: true
        }) {
          Column({ space: OfficialTokens.metric.tightGapVp }) {
            Text('先写目标，再排周期')
              .fontSize(OfficialTokens.font.bodyL)
              .fontWeight(FontWeight.Medium)
              .lineHeight(OfficialTokens.metric.lineBody)
              .fontColor(OfficialTokens.color.textPrimary)
              .width('100%')
            Text('目标名称要能一眼看出这段时期要推进什么；起始日期会自动归到所在周的周一。')
              .fontSize(OfficialTokens.font.bodyM)
              .lineHeight(OfficialTokens.metric.lineBody)
              .fontColor(OfficialTokens.color.textSecondary)
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        OfficialListRow({
          roundTop: true,
          roundBottom: true
        }) {
          Column({ space: OfficialTokens.metric.gapVp }) {
            this.fieldLabel('目标名称')
            TextInput({ text: this.title, placeholder: '例如：把计划模块接入首页' })
              .id('plan_title')
              .maxLength(40)
              .fontSize(OfficialTokens.font.bodyM)
              .backgroundColor(OfficialTokens.color.secondary)
              .onChange((value: string) => {
                this.title = value;
                this.isDirty = true;
              })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        OfficialListCard() {
          OfficialListRow({
            inGroup: true
          }) {
            Column({ space: OfficialTokens.metric.gapVp }) {
              this.fieldLabel('目标说明')
              TextArea({ text: this.goal, placeholder: '这段时间要推进什么' })
                .id('plan_goal')
                .height(100)
                .maxLength(300)
                .fontSize(OfficialTokens.font.bodyM)
                .backgroundColor(OfficialTokens.color.secondary)
                .onChange((value: string) => {
                  this.goal = value;
                  this.isDirty = true;
                })
              Row({ space: OfficialTokens.metric.gapVp }) {
                Text(this.planMoreOpen ? '收起完成标准与影响对象' : '完成标准与影响对象（可选）')
                  .fontSize(OfficialTokens.font.bodyM)
                  .fontColor(OfficialTokens.color.brand)
                  .layoutWeight(1)
                SymbolGlyph($r('sys.symbol.chevron_down'))
                  .fontSize(OfficialTokens.size.rowIcon)
                  .fontColor([OfficialTokens.color.iconSecondary])
                  .rotate({ angle: this.planMoreOpen ? 180 : 0 })
              }
              .id('plan_more_toggle')
              .width('100%')
              .constraintSize({ minHeight: OfficialTokens.size.touch })
              .alignItems(VerticalAlign.Center)
              .onClick(() => {
                this.planMoreOpen = !this.planMoreOpen;
              })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          if (this.planMoreOpen) {
            OfficialListRow({
              inGroup: true,
              dividerTop: true
            }) {
              Column({ space: OfficialTokens.metric.gapVp }) {
                this.fieldLabel('完成标准')
                TextArea({ text: this.doneStandard, placeholder: '看到什么就算完成（可空）' })
                  .id('plan_done_standard')
                  .height(72)
                  .maxLength(200)
                  .fontSize(OfficialTokens.font.bodyM)
                  .backgroundColor(OfficialTokens.color.secondary)
                  .onChange((value: string) => {
                    this.doneStandard = value;
                    this.isDirty = true;
                  })
                this.fieldLabel('影响对象')
                TextInput({ text: this.impact, placeholder: '这件事影响谁或什么（可空）' })
                  .id('plan_impact')
                  .maxLength(120)
                  .fontSize(OfficialTokens.font.bodyM)
                  .backgroundColor(OfficialTokens.color.secondary)
                  .onChange((value: string) => {
                    this.impact = value;
                    this.isDirty = true;
                  })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            OfficialListRow({
              inGroup: true,
              dividerTop: true
            }) {
              Column({ space: OfficialTokens.metric.gapVp }) {
                this.fieldLabel('服务谁')
                TextInput({ text: this.beneficiary, placeholder: '这个目标服务谁（可空）' })
                  .id('plan_beneficiary')
                  .maxLength(120)
                  .fontSize(OfficialTokens.font.bodyM)
                  .backgroundColor(OfficialTokens.color.secondary)
                  .onChange((value: string) => {
                    this.beneficiary = value;
                    this.isDirty = true;
                  })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            OfficialListRow({
              inGroup: true,
              dividerTop: true
            }) {
              Column({ space: OfficialTokens.metric.gapVp }) {
                this.fieldLabel('成本由谁承担')
                TextInput({ text: this.costBearer, placeholder: '代价落在谁身上（可空）' })
                  .id('plan_cost_bearer')
                  .maxLength(120)
                  .fontSize(OfficialTokens.font.bodyM)
                  .backgroundColor(OfficialTokens.color.secondary)
                  .onChange((value: string) => {
                    this.costBearer = value;
                    this.isDirty = true;
                  })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
          }
        }

        OfficialListRow({
          roundTop: true,
          roundBottom: true
        }) {
          Column({ space: OfficialTokens.metric.gapVp }) {
            this.fieldLabel('起始日期')
            TextInput({ text: this.startDate, placeholder: 'YYYY-MM-DD' })
              .id('plan_start')
              .maxLength(10)
              .fontSize(OfficialTokens.font.bodyM)
              .backgroundColor(OfficialTokens.color.secondary)
              .onChange((value: string) => {
                this.startDate = value;
                this.isDirty = true;
              })
            this.fieldHint('保存后按周一至周日生成第一个七日节点。')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        OfficialListRow({
          roundTop: true,
          roundBottom: true
        }) {
          Column({ space: OfficialTokens.metric.gapVp }) {
            this.fieldLabel('结束日期（可选）')
            TextInput({ text: this.targetDate, placeholder: '留空表示不设结束日' })
              .id('plan_target')
              .maxLength(10)
              .fontSize(OfficialTokens.font.bodyM)
              .backgroundColor(OfficialTokens.color.secondary)
              .onChange((value: string) => {
                this.targetDate = value;
                this.isDirty = true;
              })
            this.fieldHint('设了结束日，目标详情才会显示剩余天数与完成百分比。')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        OfficialListCard() {
          OfficialListRow({
            inGroup: true
          }) {
            Column({ space: OfficialTokens.metric.gapVp }) {
              this.fieldLabel('本次深度')
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(WORK_DEPTHS, (value: WorkDepth) => {
                  this.depthChip(value)
                }, (value: WorkDepth) => value)
              }
              .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          OfficialListRow({
            inGroup: true,
            dividerTop: true
          }) {
            Column({ space: OfficialTokens.metric.gapVp }) {
              this.fieldLabel('时间预算（分钟，可空）')
              TextInput({ text: this.timeBudgetText, placeholder: '例如 30；留空表示不设预算' })
                .id('plan_budget')
                .type(InputType.Number)
                .fontSize(OfficialTokens.font.bodyM)
                .backgroundColor(OfficialTokens.color.secondary)
                .onChange((value: string) => {
                  this.timeBudgetText = value;
                  this.isDirty = true;
                })
              this.fieldHint('预算只作提示，不参与评分。')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
        }

        if (this.errorText.length > 0) {
          Text(this.errorText)
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.warning)
            .width('100%')
        }

        Row() {
          Blank()
          OfficialPrimaryButton({
            label: this.isSaving ? '正在保存，请稍候…' : '保存计划',
            allowsTap: !this.isSaving,
            onTap: () => {
              this.save();
            }
          })
          Blank()
        }
        .width('100%')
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
    .scrollBar(BarState.Off)
  }

  build() {
    AppDestination({
      route: 'plan_edit',
      title: this.planId === null ? '新建目标' : '编辑目标',
      content: () => {
        this.editBody()
      },
      menuItems: this.saveMenuItems(),
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
        const params = context.pathInfo.param === undefined ? null : context.pathInfo.param as PlanEditParams;
        this.load(params === null ? null : params.planId);
      },
      onDestinationBackPressed: () => {
        if (!this.isDirty) {
          return false;
        }
        this.getUIContext().showAlertDialog({
          title: '放弃这个目标？',
          message: '已填写的内容不会保存。',
          primaryButton: {
            value: '继续编辑',
            action: () => {
            }
          },
          secondaryButton: {
            value: '放弃',
            action: () => {
              this.isDirty = false;
              if (this.navStack !== null) {
                this.navStack.pop();
              }
            }
          }
        });
        return true;
      }
    })
  }
}
