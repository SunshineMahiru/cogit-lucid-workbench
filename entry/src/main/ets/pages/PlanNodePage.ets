import { common } from '@kit.AbilityKit';
import { showFeedback } from '../components/Feedback';
import { AppTheme, canvasArgb, THEME_FALLBACK } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { officialSheetType } from '../components/OfficialSheets';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard, OfficialListRow, OfficialSectionTitle, OfficialSkeleton } from '../components/OfficialBlocks';
import { OfficialPrimaryButton } from '../components/OfficialButtons';
import { OfficialStatusPill, OfficialStatusTone } from '../components/OfficialStatusPill';
import { TextButton } from '../components/TextButton';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { Plan } from '../model/Plan';
import { PlanNode } from '../model/PlanNode';
import { PlanProject } from '../model/PlanProject';
import { PlanItem } from '../model/PlanItem';
import { PlanLink } from '../model/PlanLink';
import { PlanLinkModule } from '../model/PlanLinkModule';
import { PlanNodeStatus } from '../model/PlanStatus';
import { PlanService } from '../plan';
import { ItemDecision } from '../plan/PlanService';
import { buildPlanReviewFacts, writePlanReviewDraft } from '../plan/PlanReviewDraft';
import { planLinkModuleLabel } from '../plan/PlanLinkCatalog';
import { NodeDays, NodeProgress, buildNodeProgress, nodeDays } from '../plan/PlanInsights';
import { WeekAgendaGroup, WeekAgendaRow, buildWeekAgenda } from '../plan/WeekAgendaMapper';
import { PredictionListItem, PredictionService } from '../prediction';
import { PREVIEW_RELATION_ITEMS } from '../preview/PreviewData';
import { previewStore } from '../preview/PreviewStore';
import { RelationListItem, RelationService } from '../relation';
import { ReviewHistoryItem, ReviewService } from '../review';
import { PlanLinkPickerParams, PlanNodeParams } from '../navigation/RouteParams';
import {
  NoteDetailParams,
  PlanReviewParams,
  PredictionDetailParams,
  PredictionSettleParams,
  RelationDetailParams,
  ReviewDetailParams,
  StatusEditParams
} from '../navigation/RouteParams';
import { ROUTES } from '../navigation/Routes';
import { planPreviewStore } from '../preview/PlanPreviewStore';
import { notifyHomeRefresh } from '../app/HomeRefreshBus';

/** How one pending item leaves the week that is being closed. */
type CloseAction = 'carry' | 'pause' | 'discard';

/** One pending item's choice on the close-week panel. */
@ObservedV2
class CloseDecisionRow {
  itemId: string;
  text: string;
  @Trace action: CloseAction;
  @Trace reason: string;

  constructor(itemId: string, text: string) {
    this.itemId = itemId;
    this.text = text;
    this.action = 'carry';
    this.reason = '';
  }
}

/** One seven-day node: checklist, carry-over marks and closing action. */
@ComponentV2
export struct PlanNodePage {
  @Local node: PlanNode | null = null;
  @Local plan: Plan | null = null;
  @Local items: PlanItem[] = [];
  @Local links: PlanLink[] = [];
  @Local projects: PlanProject[] = [];
  @Local selectedProjectId: string = '';
  @Local newText: string = '';
  @Local isLoading: boolean = true;
  @Local isSaving: boolean = false;
  @Local isPreview: boolean = false;
  @Local closePanelVisible: boolean = false;
  @Local closeRows: CloseDecisionRow[] = [];
  @Local weekPredictions: WeekAgendaRow[] = [];
  @Local weekRelations: WeekAgendaRow[] = [];
  @Local weekReviews: WeekAgendaRow[] = [];
  private nodeId: string = '';
  private service: PlanService | null = null;
  private navStack: NavPathStack | null = null;

  private async load(nodeId: string): Promise<void> {
    this.nodeId = nodeId;
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.loadPreview();
      return;
    }
    try {
      const service = await PlanService.open(hostContext);
      this.service = service;
      const node = await service.findNode(nodeId);
      if (node === null) {
        this.isLoading = false;
        return;
      }
      this.node = node;
      this.plan = await service.findPlan(node.planId);
      this.projects = await service.listProjects(node.planId);
      this.selectedProjectId = node.projectId ?? '';
      this.items = await service.listItems(nodeId);
      this.links = await service.listLinks(nodeId);
      await this.loadWeekAgenda(hostContext, node);
    } catch (error) {
      this.loadPreview();
    } finally {
      this.isLoading = false;
    }
  }

  private loadPreview(): void {
    this.isPreview = true;
    this.node = planPreviewStore.findNode(this.nodeId);
    if (this.node !== null) {
      this.plan = planPreviewStore.find(this.node.planId);
      this.projects = planPreviewStore.projects(this.node.planId);
      this.selectedProjectId = this.node.projectId ?? '';
      this.items = planPreviewStore.listItems(this.nodeId);
      this.links = planPreviewStore.links(this.nodeId);
      this.applyWeekAgenda(this.node, previewStore.listPredictions(null),
        PREVIEW_RELATION_ITEMS, previewStore.reviewHistory());
    }
    this.isLoading = false;
  }

  private async loadWeekAgenda(context: common.Context, node: PlanNode): Promise<void> {
    try {
      const predictionService = await PredictionService.open(context);
      const predictions = await predictionService.list(null);
      const relationService = await RelationService.open(context);
      const relations = await relationService.list(null);
      const reviewService = await ReviewService.open(context);
      const reviews = await reviewService.history(60);
      this.applyWeekAgenda(node, predictions, relations, reviews);
    } catch (error) {
      this.weekPredictions = [];
      this.weekRelations = [];
      this.weekReviews = [];
    }
  }

  private applyWeekAgenda(node: PlanNode, predictions: PredictionListItem[],
    relations: RelationListItem[], reviews: ReviewHistoryItem[]): void {
    const agenda = buildWeekAgenda({
      node: node,
      predictions: predictions,
      relations: relations,
      reviews: reviews
    });
    this.weekPredictions = agenda.predictions;
    this.weekRelations = agenda.relations;
    this.weekReviews = agenda.reviews;
  }

  private async addItem(): Promise<void> {
    if (this.newText.trim().length === 0 || this.isSaving) {
      return;
    }
    this.isSaving = true;
    try {
      if (this.isPreview) {
        planPreviewStore.addItem(this.nodeId, this.newText);
        this.items = planPreviewStore.listItems(this.nodeId);
      } else if (this.service !== null) {
        await this.service.addItem(this.nodeId, this.newText);
        this.items = await this.service.listItems(this.nodeId);
      }
      this.newText = '';
    } catch (error) {
      showFeedback(this.getUIContext(), '添加失败，请重试');
    } finally {
      this.isSaving = false;
    }
  }

  private async toggle(item: PlanItem): Promise<void> {
    const next = !item.done;
    if (this.isPreview) {
      planPreviewStore.setItemDone(item.id, next);
      this.items = planPreviewStore.listItems(this.nodeId);
      return;
    }
    if (this.service === null) {
      return;
    }
    try {
      await this.service.setItemDone(item.id, next);
      this.items = await this.service.listItems(this.nodeId);
    } catch (error) {
      showFeedback(this.getUIContext(), '更新失败，请重试');
    }
  }

  private async remove(item: PlanItem): Promise<void> {
    if (this.isPreview) {
      planPreviewStore.removeItem(item.id);
      this.items = planPreviewStore.listItems(this.nodeId);
      return;
    }
    if (this.service === null) {
      return;
    }
    try {
      await this.service.removeItem(item.id);
      this.items = await this.service.listItems(this.nodeId);
    } catch (error) {
      showFeedback(this.getUIContext(), '删除失败，请重试');
    }
  }

  private async assignProject(projectId: string): Promise<void> {
    if (this.node === null) {
      return;
    }
    try {
      if (this.isPreview) {
        planPreviewStore.setNodeProject(this.node.id, projectId);
      } else if (this.service !== null) {
        await this.service.setNodeProject(this.node.id, projectId);
      }
      this.selectedProjectId = projectId;
      if (this.node !== null) {
        this.node.projectId = projectId.length > 0 ? projectId : undefined;
      }
    } catch (error) {
      showFeedback(this.getUIContext(), '项目归属保存失败');
    }
  }

  private openLinkedRecord(link: PlanLink): void {
    if (this.navStack === null) {
      return;
    }
    if (link.module === PlanLinkModule.NOTE) {
      const params: NoteDetailParams = { noteId: link.targetId };
      this.navStack.pushPathByName(ROUTES.NOTE_DETAIL, params);
    } else if (link.module === PlanLinkModule.PREDICTION) {
      const params: PredictionDetailParams = { predictionId: link.targetId };
      this.navStack.pushPathByName(ROUTES.PREDICTION_DETAIL, params);
    } else if (link.module === PlanLinkModule.REVIEW) {
      const params: ReviewDetailParams = { reviewId: link.targetId };
      this.navStack.pushPathByName(ROUTES.REVIEW_DETAIL, params);
    } else if (link.module === PlanLinkModule.ANCHOR) {
      this.navStack.pushPathByName(ROUTES.ANCHOR, null);
    } else if (link.module === PlanLinkModule.RELATION) {
      const params: RelationDetailParams = { relationId: link.targetId };
      this.navStack.pushPathByName(ROUTES.RELATION_DETAIL, params);
    } else if (link.module === PlanLinkModule.STATUS) {
      const params: StatusEditParams = { date: link.label };
      this.navStack.pushPathByName(ROUTES.STATUS_EDIT, params);
    }
  }

  private openLinkPicker(): void {
    if (this.navStack === null || this.node === null) {
      return;
    }
    const params: PlanLinkPickerParams = {
      planId: this.node.planId,
      nodeId: this.node.id,
      weekStart: this.node.startDate,
      weekEnd: this.node.endDate
    };
    this.navStack.pushPathByName(ROUTES.PLAN_LINK_PICKER, params, () => {
      this.reloadLinks();
    });
  }

  private async reloadLinks(): Promise<void> {
    if (this.isPreview) {
      this.links = planPreviewStore.links(this.nodeId);
      return;
    }
    if (this.service === null) {
      return;
    }
    this.links = await this.service.listLinks(this.nodeId);
  }

  private async refreshNode(): Promise<void> {
    if (this.nodeId.length === 0) {
      return;
    }
    if (this.isPreview) {
      this.loadPreview();
      return;
    }
    if (this.service === null) {
      return;
    }
    const node = await this.service.findNode(this.nodeId);
    if (node === null) {
      return;
    }
    this.node = node;
    this.projects = await this.service.listProjects(node.planId);
    this.selectedProjectId = node.projectId ?? '';
    this.items = await this.service.listItems(this.nodeId);
    this.links = await this.service.listLinks(this.nodeId);
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext !== undefined) {
      await this.loadWeekAgenda(hostContext, node);
    }
  }

  private openClosePanel(): void {
    const rows: CloseDecisionRow[] = [];
    for (const item of this.items) {
      if (!item.done) {
        rows.push(new CloseDecisionRow(item.id, item.text));
      }
    }
    this.closeRows = rows;
    this.closePanelVisible = true;
  }

  private setAllActions(action: CloseAction): void {
    for (const row of this.closeRows) {
      row.action = action;
    }
  }

  private setRowAction(row: CloseDecisionRow, action: CloseAction): void {
    row.action = action;
  }

  private setRowReason(row: CloseDecisionRow, reason: string): void {
    row.reason = reason;
  }

  private async closeWeek(decisions: ItemDecision[]): Promise<void> {
    if (this.node === null || this.node.status === PlanNodeStatus.CLOSED || this.isSaving) {
      return;
    }
    this.isSaving = true;
    const closedNode = this.node;
    const closedItems = this.items;
    let draftFailed = false;
    try {
      let next: PlanNode | null = null;
      if (this.isPreview) {
        next = planPreviewStore.closeAndCarry(closedNode.id);
      } else if (this.service !== null) {
        next = await this.service.closeNodeWithDecisions(closedNode.id, decisions);
      }
      const facts = buildPlanReviewFacts(this.plan !== null ? this.plan.title : '', closedNode, closedItems, next);
      const hostContext = this.getUIContext().getHostContext();
      if (hostContext !== undefined && !this.isPreview) {
        try {
          await writePlanReviewDraft(hostContext, facts, closedNode.planId, closedNode.id);
        } catch (draftError) {
          draftFailed = true;
        }
      }
      this.closePanelVisible = false;
      showFeedback(this.getUIContext(), this.closeMessage(next, draftFailed));
      notifyHomeRefresh();
      if (this.navStack !== null) {
        this.navStack.pop(true);
      }
    } catch (error) {
      showFeedback(this.getUIContext(), '结束本周失败，请重试');
    } finally {
      this.isSaving = false;
    }
  }

  private confirmClose(): void {
    const decisions: ItemDecision[] = [];
    for (const row of this.closeRows) {
      const decision: ItemDecision = { itemId: row.itemId, action: row.action };
      const reason = row.reason.trim();
      if (row.action === 'discard' && reason.length > 0) {
        decision.reason = reason;
      }
      decisions.push(decision);
    }
    this.closeWeek(decisions);
  }

  private closeMessage(next: PlanNode | null, draftFailed: boolean): string {
    if (draftFailed) {
      return '本周已结束，草稿写入失败，可稍后重试';
    }
    return next === null ? '本周已结束' : '本周已结束，清单已写入周复盘草稿';
  }

  private progressRow(): NodeProgress | null {
    if (this.node === null) {
      return null;
    }
    const rows = buildNodeProgress([this.node], this.items);
    return rows.length > 0 ? rows[0] : null;
  }

  private remainingDays(): NodeDays {
    if (this.node === null) {
      return { left: 0, total: 7, percent: 0 };
    }
    return nodeDays(this.node.startDate, this.node.endDate, todayString());
  }

  /** DataPanel takes raw ARGB numbers; they come from the same official-token bridge as the charts. */
  private progressColors(): number[] {
    const context = this.getUIContext().getHostContext();
    return [
      canvasArgb(AppTheme.color.success, context, THEME_FALLBACK.success, THEME_FALLBACK.successDark),
      canvasArgb(AppTheme.color.warning, context, THEME_FALLBACK.warning, THEME_FALLBACK.warningDark),
      canvasArgb(AppTheme.color.border, context, THEME_FALLBACK.line, THEME_FALLBACK.lineDark)
    ];
  }

  private openWeekRow(row: WeekAgendaRow): void {
    if (this.navStack === null) {
      return;
    }
    if (row.group === WeekAgendaGroup.PREDICTION) {
      const params: PredictionSettleParams = { predictionId: row.targetId };
      this.navStack.pushPathByName(ROUTES.PREDICTION_SETTLE, params);
    } else if (row.group === WeekAgendaGroup.RELATION) {
      const params: RelationDetailParams = { relationId: row.targetId };
      this.navStack.pushPathByName(ROUTES.RELATION_DETAIL, params);
    } else {
      const params: ReviewDetailParams = { reviewId: row.targetId };
      this.navStack.pushPathByName(ROUTES.REVIEW_DETAIL, params);
    }
  }

  @Builder
  agendaRow(row: WeekAgendaRow) {
    Row({ space: OfficialTokens.metric.gapMVp }) {
      Column({ space: OfficialTokens.metric.tightGapVp }) {
        Text(row.title)
          .fontSize(OfficialTokens.font.bodyL)
          .fontWeight(FontWeight.Medium)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        Text(row.detail)
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      SymbolGlyph($r('sys.symbol.chevron_forward'))
        .fontSize(OfficialTokens.size.rowIcon)
        .fontColor([OfficialTokens.color.iconSecondary])
    }
    .width('100%')
    .constraintSize({ minHeight: OfficialTokens.size.touch })
    .alignItems(VerticalAlign.Center)
    .clickEffect({ level: ClickEffectLevel.LIGHT })
    .onClick(() => {
      this.openWeekRow(row);
    })
  }

  @Builder
  agendaGroup(title: string, rows: WeekAgendaRow[], emptyText: string) {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Text(title)
        .fontSize(OfficialTokens.font.captionL)
        .fontWeight(FontWeight.Medium)
        .lineHeight(OfficialTokens.metric.lineCaption)
        .fontColor(OfficialTokens.color.textSecondary)
        .width('100%')
      if (rows.length === 0) {
        Text(emptyText)
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
      } else {
        ForEach(rows, (row: WeekAgendaRow) => {
          this.agendaRow(row)
        }, (row: WeekAgendaRow) => row.key)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  itemRow(item: PlanItem) {
    Row({ space: OfficialTokens.metric.gapVp }) {
      Text(item.done ? '✓' : '○')
        .fontSize(OfficialTokens.font.bodyL)
        .fontColor(item.done ? OfficialTokens.color.confirm : OfficialTokens.color.textTertiary)
        .constraintSize({ minWidth: OfficialTokens.size.touch })
        .textAlign(TextAlign.Center)

      Column({ space: OfficialTokens.metric.tightGapVp }) {
        Text(item.text)
          .fontSize(OfficialTokens.font.bodyL)
          .fontColor(item.done ? OfficialTokens.color.textTertiary : OfficialTokens.color.textPrimary)
          .decoration({ type: item.done ? TextDecorationType.LineThrough : TextDecorationType.None })
          .width('100%')
        if (item.carriedFrom !== undefined) {
          Text('上周延续')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.warning)
            .width('100%')
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

    }
    .width('100%')
    .padding({ top: OfficialTokens.size.gapS, bottom: OfficialTokens.size.gapS })
  }

  @Builder
  closeActionChip(label: string, action: CloseAction, row: CloseDecisionRow) {
    Text(label)
      .fontSize(OfficialTokens.font.bodyS)
      .fontColor(row.action === action ? OfficialTokens.color.onBrand : OfficialTokens.color.textPrimary)
      .padding({
        left: OfficialTokens.size.gapM,
        right: OfficialTokens.size.gapM,
        top: OfficialTokens.size.gapS,
        bottom: OfficialTokens.size.gapS
      })
      .constraintSize({ minHeight: OfficialTokens.size.touch })
      .backgroundColor(row.action === action ? OfficialTokens.color.brand : OfficialTokens.color.secondary)
      .borderRadius(OfficialTokens.radius.button)
      .textAlign(TextAlign.Center)
      .onClick(() => {
        this.setRowAction(row, action);
      })
  }

  @Builder
  closePanel() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Text('结束本周')
        .fontSize(OfficialTokens.font.titleS)
        .fontWeight(FontWeight.Bold)
        .lineHeight(OfficialTokens.metric.lineTitle)
        .fontColor(OfficialTokens.color.textPrimary)
      Text('逐项选择延续、暂停或舍弃；没有列出的未完成项默认延续。')
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')

      Row({ space: OfficialTokens.metric.gapVp }) {
        TextButton({
          label: '全部延续',
          buttonId: 'node_close_all_carry',
          muted: true,
          onTap: () => {
            this.setAllActions('carry');
          }
        })
        TextButton({
          label: '全部暂停',
          buttonId: 'node_close_all_pause',
          muted: true,
          onTap: () => {
            this.setAllActions('pause');
          }
        })
        TextButton({
          label: '全部舍弃',
          buttonId: 'node_close_all_discard',
          muted: true,
          onTap: () => {
            this.setAllActions('discard');
          }
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Scroll() {
        Column({ space: OfficialTokens.metric.gapVp }) {
          if (this.closeRows.length === 0) {
            Text('本周没有未完成项，确认后直接结束。')
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textTertiary)
              .width('100%')
          } else {
            ForEach(this.closeRows, (row: CloseDecisionRow) => {
              Column({ space: OfficialTokens.metric.gapVp }) {
                Text(row.text)
                  .fontSize(OfficialTokens.font.bodyL)
                  .fontColor(OfficialTokens.color.textPrimary)
                  .width('100%')
                Row({ space: OfficialTokens.metric.gapVp }) {
                  this.closeActionChip('延续', 'carry', row)
                  this.closeActionChip('暂停', 'pause', row)
                  this.closeActionChip('舍弃', 'discard', row)
                }
                .width('100%')
                if (row.action === 'discard') {
                  TextInput({ text: row.reason, placeholder: '舍弃原因（可空）' })
                    .id(`node_close_reason_${row.itemId}`)
                    .fontSize(OfficialTokens.font.bodyM)
                    .backgroundColor(OfficialTokens.color.secondary)
                    .onChange((value: string) => {
                      this.setRowReason(row, value);
                    })
                }
              }
              .width('100%')
              .padding(OfficialTokens.size.gapM)
              .backgroundColor(OfficialTokens.color.secondary)
              .borderRadius(OfficialTokens.radius.small)
              .alignItems(HorizontalAlign.Start)
            }, (row: CloseDecisionRow) => row.itemId)
          }
        }
        .width('100%')
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)

      Row({ space: OfficialTokens.metric.gapVp }) {
        Blank()
        TextButton({
          label: '取消',
          buttonId: 'node_close_cancel',
          muted: true,
          onTap: () => {
            this.closePanelVisible = false;
          }
        })
        OfficialPrimaryButton({
          label: this.isSaving ? '正在处理，请稍候…' : '确认结束本周',
          buttonId: 'node_close_confirm',
          allowsTap: !this.isSaving,
          onTap: () => {
            this.confirmClose();
          }
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
    .id('node_close_panel')
    .width('100%')
    .height('100%')
    .padding({
      left: OfficialTokens.size.pageStart,
      right: OfficialTokens.size.pageEnd,
      top: OfficialTokens.size.gapL,
      bottom: OfficialTokens.size.gapL
    })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  projectChip(label: string, selected: boolean) {
    Text(label)
      .fontSize(OfficialTokens.font.bodyS)
      .fontColor(selected ? OfficialTokens.color.onBrand : OfficialTokens.color.textPrimary)
      .padding({
        left: OfficialTokens.size.gapM,
        right: OfficialTokens.size.gapM,
        top: OfficialTokens.size.gapS,
        bottom: OfficialTokens.size.gapS
      })
      .constraintSize({ minHeight: OfficialTokens.size.touch })
      .backgroundColor(selected ? OfficialTokens.color.brand : OfficialTokens.color.secondary)
      .borderRadius(OfficialTokens.radius.button)
      .textAlign(TextAlign.Center)
  }

  @Builder
  nodeBody() {
    if (this.isLoading) {
      Column() {
        OfficialSkeleton({ rowCount: 5, skeletonId: 'plan_node_skeleton' })
      }
      .width('100%')
      .height('100%')
      .padding({
        left: OfficialTokens.size.pageStart,
        right: OfficialTokens.size.pageEnd,
        top: OfficialTokens.size.gapL
      })
      .alignItems(HorizontalAlign.Start)
    } else if (this.node === null) {
      Column() {
        NoteEmptyState({
          title: '节点不存在',
          hint: '可能已经被移除',
          actionLabel: '返回',
          onAction: () => {
            if (this.navStack !== null) {
              this.navStack.pop();
            }
          }
        })
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
    } else {
      Scroll() {
        Column({ space: OfficialTokens.metric.gapMVp }) {
          OfficialListRow({
            roundTop: true,
            roundBottom: true
          }) {
            Column({ space: OfficialTokens.metric.gapVp }) {
              Row({ space: OfficialTokens.metric.gapVp }) {
                Text(`第 ${this.node.weekIndex} 周`)
                  .fontSize(OfficialTokens.font.titleS)
                  .fontWeight(FontWeight.Bold)
                  .lineHeight(OfficialTokens.metric.lineTitle)
                  .fontColor(OfficialTokens.color.textPrimary)
                  .layoutWeight(1)
                OfficialStatusPill({
                  label: this.node.status === PlanNodeStatus.OPEN ? '进行中' : '已结束',
                  tone: this.node.status === PlanNodeStatus.OPEN ?
                    OfficialStatusTone.ACTIVE : OfficialStatusTone.ENDED
                })
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)

              Text(`${this.node.startDate} 至 ${this.node.endDate}`)
                .fontSize(OfficialTokens.font.bodyS)
                .lineHeight(OfficialTokens.metric.lineNote)
                .fontColor(OfficialTokens.color.textTertiary)
                .width('100%')
              if (this.plan !== null) {
                Text(this.plan.title)
                  .fontSize(OfficialTokens.font.bodyM)
                  .lineHeight(OfficialTokens.metric.lineBody)
                  .fontColor(OfficialTokens.color.textSecondary)
                  .width('100%')
              }
              if (this.node.status === PlanNodeStatus.OPEN && this.projects.length > 0) {
                Text('所属项目')
                  .fontSize(OfficialTokens.font.captionL)
                  .fontWeight(FontWeight.Medium)
                  .lineHeight(OfficialTokens.metric.lineCaption)
                  .fontColor(OfficialTokens.color.textSecondary)
                  .width('100%')
                Scroll() {
                  Row({ space: OfficialTokens.metric.gapVp }) {
                    this.projectChip('不分组', this.selectedProjectId.length === 0)
                    ForEach(this.projects, (project: PlanProject) => {
                      this.projectChip(project.name, this.selectedProjectId === project.id)
                    }, (project: PlanProject) =>
                      `${project.id}_${project.name}_${this.selectedProjectId === project.id ? 1 : 0}`)
                  }
                }
                .scrollable(ScrollDirection.Horizontal)
                .scrollBar(BarState.Off)
                .width('100%')
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          Column() {
            OfficialSectionTitle({ title: '本周剩余' })
          }
          .width('100%')

          OfficialListRow({
            roundTop: true,
            roundBottom: true
          }) {
            Column({ space: OfficialTokens.metric.gapVp }) {
              Row() {
                Text(`${this.remainingDays().left} 天 / ${this.remainingDays().total} 天`)
                  .fontSize(OfficialTokens.font.bodyM)
                  .fontColor(this.remainingDays().left <= 1 ?
                    OfficialTokens.color.warning : OfficialTokens.color.textPrimary)
                Blank()
                Text(this.progressRow() !== null && this.progressRow()!.total > 0 ?
                  `完成 ${this.progressRow()!.done} · 延续 ${this.progressRow()!.openCarried} · 新加 ${this.progressRow()!.openNew}` :
                  '清单为空，还没有可统计的完成度。')
                  .fontSize(OfficialTokens.font.bodyS)
                  .lineHeight(OfficialTokens.metric.lineNote)
                  .fontColor(OfficialTokens.color.textTertiary)
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)

              Progress({ value: this.remainingDays().percent, total: 100, type: ProgressType.Linear })
                .height(6)
                .color(this.remainingDays().left <= 1 ? OfficialTokens.color.warning : OfficialTokens.color.brand)
                .backgroundColor(OfficialTokens.color.secondary)

              if (this.progressRow() !== null && this.progressRow()!.total > 0) {
                DataPanel({
                  values: [
                    this.progressRow()!.done,
                    this.progressRow()!.openCarried,
                    this.progressRow()!.openNew
                  ],
                  max: this.progressRow()!.total,
                  type: DataPanelType.Line
                })
                  .height(10)
                  .width('100%')
                  .valueColors(this.progressColors())
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          Column() {
            OfficialSectionTitle({ title: '本周串联' })
          }
          .width('100%')

          OfficialListRow({
            roundTop: true,
            roundBottom: true
          }) {
            Column({ space: OfficialTokens.metric.gapVp }) {
              Row() {
                Text('把这一周要结算的判断、要回应的人和要写下的复盘放在同一段时间里。')
                  .fontSize(OfficialTokens.font.bodyS)
                  .lineHeight(OfficialTokens.metric.lineNote)
                  .fontColor(OfficialTokens.color.textTertiary)
                  .layoutWeight(1)
                Text(`共 ${this.weekPredictions.length + this.weekRelations.length + this.weekReviews.length} 条`)
                  .fontSize(OfficialTokens.font.bodyS)
                  .fontColor(OfficialTokens.color.textTertiary)
              }
              .width('100%')

              this.agendaGroup('要结算的预测', this.weekPredictions, '本周没有待结算的预测')
              Divider()
                .strokeWidth(OfficialTokens.metric.hairlineVp)
                .color(OfficialTokens.color.divider)
              this.agendaGroup('要回应的人', this.weekRelations, '本周没有待回应的人')
              Divider()
                .strokeWidth(OfficialTokens.metric.hairlineVp)
                .color(OfficialTokens.color.divider)
              this.agendaGroup('要复盘的记录', this.weekReviews, '本周没有要复盘的记录')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          Column() {
            OfficialSectionTitle({ title: '本周清单' })
          }
          .width('100%')

          OfficialListRow({
            roundTop: true,
            roundBottom: true
          }) {
            Column({ space: OfficialTokens.metric.gapVp }) {
              if (this.items.length === 0) {
                Text('还没有清单项。')
                  .fontSize(OfficialTokens.font.bodyM)
                  .lineHeight(OfficialTokens.metric.lineBody)
                  .fontColor(OfficialTokens.color.textTertiary)
                  .width('100%')
                  .padding({ top: OfficialTokens.size.gapS, bottom: OfficialTokens.size.gapS })
              } else {
                ForEach(this.items, (item: PlanItem) => {
                  this.itemRow(item)
                }, (item: PlanItem) => `${item.id}_${item.done ? 1 : 0}`)
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          Column() {
            OfficialSectionTitle({ title: '关联记录' })
          }
          .width('100%')

          OfficialListCard() {
            if (this.links.length === 0) {
              OfficialListRow({
                inGroup: true
              }) {
                Text('还没有关联速记、预测、复盘、锚点、关系或状态')
                  .fontSize(OfficialTokens.font.bodyS)
                  .lineHeight(OfficialTokens.metric.lineNote)
                  .fontColor(OfficialTokens.color.textTertiary)
                  .width('100%')
              }
            } else {
              ForEach(this.links, (link: PlanLink, index: number) => {
                OfficialListRow({
                  rowId: `plan_node_link_${link.id}`,
                  inGroup: true,
                  dividerTop: index > 0,
                  showChevron: true,
                  primaryText: planLinkModuleLabel(link.module),
                  secondaryText: link.label,
                  onTap: () => {
                    this.openLinkedRecord(link);
                  }
                })
              }, (link: PlanLink) => `${link.id}_${link.label}`)
            }
          }

          Text('旧计划层只读保留：清单只可查看，新的写入在行动与方向里。')
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textTertiary)
            .width('100%')

          if (this.node.status === PlanNodeStatus.OPEN) {
            OfficialListRow({
              roundTop: true,
              roundBottom: true
            }) {
              Text('本周尚未结束（只读）')
                .fontSize(OfficialTokens.font.bodyL)
                .lineHeight(OfficialTokens.metric.lineBody)
                .fontColor(OfficialTokens.color.textSecondary)
                .width('100%')
                .textAlign(TextAlign.Center)
            }
          } else {
            OfficialListRow({
              roundTop: true,
              roundBottom: true
            }) {
              Column({ space: OfficialTokens.metric.gapVp }) {
                Text(this.isPreview ? '本周已结束' : '本周已结束，清单已写入周复盘草稿')
                  .fontSize(OfficialTokens.font.bodyM)
                  .lineHeight(OfficialTokens.metric.lineBody)
                  .fontColor(OfficialTokens.color.textSecondary)
                  .width('100%')
                  .textAlign(TextAlign.Center)
                Text('去复盘')
                  .id('plan_node_review')
                  .fontSize(OfficialTokens.font.bodyM)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(OfficialTokens.color.brand)
                  .width('100%')
                  .constraintSize({ minHeight: OfficialTokens.size.touch })
                  .textAlign(TextAlign.Center)
                  .onClick(() => {
                    if (this.navStack !== null && this.node !== null) {
                      const params: PlanReviewParams = { planId: this.node.planId, nodeId: this.node.id };
                      this.navStack.pushPathByName(ROUTES.REVIEW, params);
                    }
                  })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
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
      .bindSheet($$this.closePanelVisible, this.closePanel(), {
        detents: [OfficialTokens.metric.startSheetHeight],
        detentSelection: OfficialTokens.metric.startSheetHeight,
        dragBar: false,
        showClose: true,
        preferType: officialSheetType(this.getUIContext()),
        maskColor: OfficialTokens.color.mask,
        keyboardAvoidMode: SheetKeyboardAvoidMode.TRANSLATE_AND_RESIZE,
        backgroundColor: OfficialTokens.color.sheet,
        radius: {
          topLeft: OfficialTokens.radius.panel,
          topRight: OfficialTokens.radius.panel,
          bottomLeft: OfficialTokens.radius.none,
          bottomRight: OfficialTokens.radius.none
        }
      })
    }
  }

  build() {
    AppDestination({
      route: 'plan_node',
      title: '七日节点',
      content: () => {
        this.nodeBody()
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
        if (context.pathInfo.param === undefined) {
          this.isLoading = false;
          return;
        }
        const params = context.pathInfo.param as PlanNodeParams;
        this.load(params.nodeId);
      },
      onDestinationShown: () => {
        if (this.nodeId.length > 0 && !this.isLoading) {
          this.refreshNode();
        }
      }
    })
  }
}

function todayString(): string {
  const date = new Date();
  const month = date.getMonth() + 1;
  const day = date.getDate();
  const monthText = month < 10 ? `0${month}` : `${month}`;
  const dayText = day < 10 ? `0${day}` : `${day}`;
  return `${date.getFullYear()}-${monthText}-${dayText}`;
}
