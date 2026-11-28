import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from '../components/Feedback';
import { HdsNavigationMenuItemOptions, TextStyleMode } from '@kit.UIDesignKit';
import { AppDestination } from '../components/AppDestination';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { OfficialListCard, OfficialListRow, OfficialSectionTitle, OfficialSkeleton } from '../components/OfficialBlocks';
import { TextButton } from '../components/TextButton';
import { PlanLinkModule } from '../model/PlanLinkModule';
import { PlanLink } from '../model/PlanLink';
import { PlanStatus } from '../model/PlanStatus';
import { PlanService } from '../plan';
import { createPlanLink } from '../plan/PlanFactory';
import { planLinkModuleLabel } from '../plan/PlanLinkCatalog';
import { PlanAttachParams } from '../navigation/RouteParams';
import { planPreviewStore } from '../preview/PlanPreviewStore';

interface AttachTarget {
  planId: string;
  nodeId: string;
  title: string;
  weekIndex: number;
  startDate: string;
  selected: boolean;
}

/** Reverse entry: attach one existing record to any plan node. */
@ComponentV2
export struct PlanAttachPage {
  @Local targets: AttachTarget[] = [];
  @Local isLoading: boolean = true;
  @Local isSaving: boolean = false;
  @Local errorText: string = '';
  private module: PlanLinkModule = PlanLinkModule.NOTE;
  private targetId: string = '';
  private label: string = '';
  private service: PlanService | null = null;
  private navStack: NavPathStack | null = null;

  private async load(module: PlanLinkModule, targetId: string, label: string): Promise<void> {
    this.module = module;
    this.targetId = targetId;
    this.label = label;
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.targets = this.previewTargets();
      this.isLoading = false;
      return;
    }
    try {
      const service = await PlanService.open(hostContext);
      this.service = service;
      const links = await service.listLinksByTarget(module, targetId);
      const linkedNodeIds: string[] = [];
      for (const link of links) {
        if (link.nodeId !== undefined) {
          linkedNodeIds.push(link.nodeId);
        }
      }
      const rows: AttachTarget[] = [];
      for (const plan of await service.listPlans()) {
        if (plan.status === PlanStatus.ARCHIVED) {
          continue;
        }
        const nodes = await service.listNodes(plan.id);
        for (const node of nodes) {
          rows.push({
            planId: plan.id,
            nodeId: node.id,
            title: plan.title,
            weekIndex: node.weekIndex,
            startDate: node.startDate,
            selected: linkedNodeIds.includes(node.id)
          });
        }
      }
      this.targets = rows;
    } catch (error) {
      this.errorText = '计划节点加载失败';
      this.targets = [];
    } finally {
      this.isLoading = false;
    }
  }

  private previewTargets(): AttachTarget[] {
    const rows: AttachTarget[] = [];
    for (const plan of planPreviewStore.list()) {
      if (plan.status === PlanStatus.ARCHIVED) {
        continue;
      }
      for (const node of planPreviewStore.nodes(plan.id)) {
        rows.push({
          planId: plan.id,
          nodeId: node.id,
          title: plan.title,
          weekIndex: node.weekIndex,
          startDate: node.startDate,
          selected: false
        });
      }
    }
    return rows;
  }

  private toggle(index: number): void {
    const next: AttachTarget[] = [];
    for (let i = 0; i < this.targets.length; i += 1) {
      const row = this.targets[i];
      next.push({
        planId: row.planId,
        nodeId: row.nodeId,
        title: row.title,
        weekIndex: row.weekIndex,
        startDate: row.startDate,
        selected: i === index ? !row.selected : row.selected
      });
    }
    this.targets = next;
  }

  private async save(): Promise<void> {
    if (this.isSaving) {
      return;
    }
    this.isSaving = true;
    try {
      const links: PlanLink[] = [];
      for (const row of this.targets) {
        if (row.selected) {
          links.push(createPlanLink(row.planId, row.nodeId, this.module, this.targetId, this.label));
        }
      }
      if (this.service === null) {
        planPreviewStore.replaceLinksForTarget(this.module, this.targetId, links);
        showFeedback(this.getUIContext(), '预览器仅展示关联列表');
        this.isSaving = false;
        return;
      }
      await this.service.replaceLinksByTarget(this.module, this.targetId, links);
      if (this.navStack !== null) {
        this.navStack.pop(true);
      }
    } catch (error) {
      showFeedback(this.getUIContext(), '关联保存失败，请重试');
    } finally {
      this.isSaving = false;
    }
  }

  private saveMenuItems(): Array<HdsNavigationMenuItemOptions> {
    return [{
      content: {
        label: this.isSaving ? '保存中' : '保存',
        type: TextStyleMode.NORMAL,
        componentId: 'plan_attach_save',
        isEnabled: !this.isSaving,
        action: () => {
          this.save();
        }
      }
    }];
  }

  @Builder
  targetRow(row: AttachTarget, index: number) {
    OfficialListRow({
      inGroup: true,
      dividerTop: index > 0,
      a11yText: `${row.title}，第 ${row.weekIndex} 周`,
      onTap: () => {
        this.toggle(index);
      }
    }) {
      Row({ space: OfficialTokens.metric.gapMVp }) {
        Text(row.selected ? '✓' : '○')
          .fontSize(OfficialTokens.font.titleS)
          .fontColor(row.selected ? OfficialTokens.color.brand : OfficialTokens.color.textTertiary)
          .width(OfficialTokens.size.rowIcon)
          .textAlign(TextAlign.Center)
        Column({ space: OfficialTokens.metric.tightGapVp }) {
          Text(row.title)
            .fontSize(OfficialTokens.font.bodyL)
            .fontWeight(FontWeight.Medium)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textPrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
          Text(`第 ${row.weekIndex} 周 · ${row.startDate}`)
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .constraintSize({ minHeight: OfficialTokens.size.touch })
      .alignItems(VerticalAlign.Center)
    }
  }

  @Builder
  body() {
    if (this.isLoading) {
      Column() {
        OfficialSkeleton({ rowCount: 4, skeletonId: 'plan_attach_loading' })
      }
      .width('100%')
      .height('100%')
      .padding({
        left: OfficialTokens.size.pageStart,
        right: OfficialTokens.size.pageEnd,
        top: OfficialTokens.size.gapL
      })
      .alignItems(HorizontalAlign.Start)
      .backgroundColor(Color.Transparent)
    } else if (this.errorText.length > 0) {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        Text(this.errorText)
          .id('plan_attach_error')
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.warning)
          .textAlign(TextAlign.Center)
          .width('100%')
        Text('请稍后重试，或返回上一页。')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .textAlign(TextAlign.Center)
          .width('100%')
        TextButton({
          label: '重试',
          buttonId: 'plan_attach_retry',
          muted: true,
          onTap: () => {
            this.errorText = '';
            this.isLoading = true;
            this.load(this.module, this.targetId, this.label);
          }
        })
      }
      .width('100%')
      .height('100%')
      .padding({
        left: OfficialTokens.size.pageStart,
        right: OfficialTokens.size.pageEnd
      })
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .backgroundColor(Color.Transparent)
    } else if (this.targets.length === 0) {
      Column() {
        NoteEmptyState({
          title: '还没有计划节点',
          hint: '先在首页创建目标与第一周，再回来关联',
          dashed: true
        })
      }
      .width('100%')
      .height('100%')
      .padding({
        left: OfficialTokens.size.pageStart,
        right: OfficialTokens.size.pageEnd
      })
      .justifyContent(FlexAlign.Center)
      .backgroundColor(Color.Transparent)
    } else {
      Scroll() {
        Column({ space: OfficialTokens.metric.gapMVp }) {
          Column() {
            OfficialSectionTitle({ title: `把${planLinkModuleLabel(this.module)}关联到计划` })
          }
          .width('100%')

          OfficialListRow({
            roundTop: true,
            roundBottom: true
          }) {
            Column({ space: OfficialTokens.metric.tightGapVp }) {
              Text(`当前记录：${this.label}`)
                .fontSize(OfficialTokens.font.bodyM)
                .lineHeight(OfficialTokens.metric.lineBody)
                .fontColor(OfficialTokens.color.textPrimary)
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')
              Text('勾选要关联的周节点；保存后这条记录会出现在对应节点下。')
                .fontSize(OfficialTokens.font.bodyS)
                .lineHeight(OfficialTokens.metric.lineNote)
                .fontColor(OfficialTokens.color.textTertiary)
                .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          OfficialListCard() {
            ForEach(this.targets, (row: AttachTarget, index: number) => {
              this.targetRow(row, index)
            }, (row: AttachTarget) => `${row.nodeId}_${row.selected ? 1 : 0}`)
          }
        }
        .width('100%')
        .padding({
          left: OfficialTokens.size.pageStart,
          right: OfficialTokens.size.pageEnd,
          top: OfficialTokens.size.gapM,
          bottom: OfficialTokens.size.pageEnd
        })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .height('100%')
      .align(Alignment.TopStart)
      .scrollBar(BarState.Off)
      .backgroundColor(Color.Transparent)
    }
  }

  build() {
    AppDestination({
      route: 'plan_attach',
      title: '关联计划',
      content: () => {
        this.body()
      },
      menuItems: this.saveMenuItems(),
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
        if (context.pathInfo.param === undefined) {
          this.isLoading = false;
          return;
        }
        const params = context.pathInfo.param as PlanAttachParams;
        this.load(params.module, params.targetId, params.label);
      }
    })
  }
}
