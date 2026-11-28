import { OfficialTokens } from '../theme/OfficialTokens';
import { HdsNavigationMenuItemOptions, TextStyleMode } from '@kit.UIDesignKit';
import { common } from '@kit.AbilityKit';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard, OfficialListRow, OfficialSectionTitle, OfficialSkeleton } from '../components/OfficialBlocks';
import { OfficialStatusPill, OfficialStatusTone } from '../components/OfficialStatusPill';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { ReviewDetailView, ReviewService } from '../review';
import { ReviewDecisionItem } from '../review/ReviewService';
import { Anchor } from '../model/Anchor';
import { CostDimension, CostNote } from '../model/CostNote';
import { DecisionRecord, DecisionRecordType } from '../model/DecisionRecord';
import { EvidenceEffect, EvidenceItem, EvidenceSource } from '../model/EvidenceItem';
import { ReviewMaterial } from '../model/ReviewMaterial';
import { motivationText, ReviewPayload, standingText } from '../model/ReviewPayload';
import { ReviewPeriod } from '../model/ReviewPeriod';
import { SecurityLevel } from '../model/SecurityLevel';
import { ReviewDetailParams, PlanNodeParams, PlanAttachParams } from '../navigation/RouteParams';
import { PlanLinkModule } from '../model/PlanLinkModule';
import { ROUTES } from '../navigation/Routes';
import { previewStore } from '../preview/PreviewStore';
import { PREVIEW_RELATION_ITEMS } from '../preview/PreviewData';
import { RelationService } from '../relation/RelationService';
import { DbHelper } from '../db/DbHelper';
import { EvidenceItemDao } from '../db/dao/EvidenceItemDao';
import { ReviewResultDao } from '../db/dao/ReviewResultDao';

/** Read-only review: six zones when the record carries them, otherwise the four legacy steps. */
@ComponentV2
export struct ReviewDetailPage {
  @Local detail: ReviewDetailView = {
    id: '',
    period: ReviewPeriod.WEEK,
    periodLabel: '',
    rangeLabel: '',
    action: '',
    createdAtLabel: '',
    anchorCount: 0,
    facts: '',
    interpretation: '',
    contradiction: '',
    anchors: []
  };
  @Local payload: ReviewPayload | null = null;
  @Local cited: ReviewMaterial[] = [];
  @Local citedDecisions: ReviewDecisionItem[] = [];
  @Local decision: DecisionRecord | null = null;
  @Local decisionRelationName: string = '';
  @Local decisionRelationCorrection: string = '';
  @Local evidence: EvidenceItem[] = [];
  @Local costs: CostNote[] = [];
  @Local isLoading: boolean = true;
  @Local missing: boolean = false;
  private navStack: NavPathStack | null = null;

  private async load(reviewId: string): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.loadPreview(reviewId);
      return;
    }
    try {
      const service = await ReviewService.open(hostContext);
      const detail = await service.find(reviewId);
      if (detail === null) {
        this.missing = true;
      } else {
        this.detail = detail;
        this.payload = await this.loadPayload(reviewId, hostContext);
        this.cited = await this.loadCited(reviewId, service);
        this.citedDecisions = await this.loadCitedDecisions(reviewId, service);
        this.decision = await this.loadDecision(reviewId, service);
        this.decisionRelationName = await this.loadRelationName(this.decision, hostContext);
        this.evidence = await this.loadEvidence(reviewId, hostContext);
        this.costs = await this.loadCosts(reviewId, service);
      }
    } catch (error) {
      this.loadPreview(reviewId);
    } finally {
      this.isLoading = false;
    }
  }

  /** Reads the cited material snapshots; a failed read leaves the section hidden. */
  private async loadCited(reviewId: string, service: ReviewService): Promise<ReviewMaterial[]> {
    try {
      return await service.materials(reviewId);
    } catch (error) {
      return [];
    }
  }

  /** Reads the decisions this review cited; a failed read leaves the section hidden. */
  private async loadCitedDecisions(reviewId: string, service: ReviewService): Promise<ReviewDecisionItem[]> {
    try {
      return await service.reviewDecisions(reviewId);
    } catch (error) {
      return [];
    }
  }

  /** Reads the main decision of this review; a failed read leaves the section pending. */
  private async loadDecision(reviewId: string, service: ReviewService): Promise<DecisionRecord | null> {
    try {
      return await service.reviewDecision(reviewId);
    } catch (error) {
      return null;
    }
  }

  /** Resolves the relation a joint decision is practised with. */
  private async loadRelationName(record: DecisionRecord | null, hostContext: common.Context): Promise<string> {
    if (record === null || record.relationId === undefined || record.relationId.length === 0) {
      return '';
    }
    const relationId: string = record.relationId;
    try {
      const relationService = await RelationService.open(hostContext);
      const detail = await relationService.find(relationId);
      if (detail !== null) {
        this.decisionRelationCorrection = detail.correction ?? '';
        return detail.name;
      }
    } catch (error) {
      return '';
    }
    return '';
  }

  /** Reads the six-zone payload; older records and failed reads leave it absent. */
  private async loadPayload(reviewId: string, hostContext: common.Context): Promise<ReviewPayload | null> {
    try {
      const store = await DbHelper.init(hostContext);
      const result = await new ReviewResultDao(store).queryById(reviewId);
      if (result === null || result.payload === undefined) {
        return null;
      }
      return result.payload;
    } catch (error) {
      return null;
    }
  }

  /** Reads the evidence rows of one review; a failed read leaves the section hidden. */
  private async loadEvidence(reviewId: string, hostContext: common.Context): Promise<EvidenceItem[]> {
    try {
      const store = await DbHelper.init(hostContext);
      return await new EvidenceItemDao(store).queryByTarget('review', reviewId);
    } catch (error) {
      return [];
    }
  }

  /** Reads the cost rows of one review; a failed read leaves the section hidden. */
  private async loadCosts(reviewId: string, service: ReviewService): Promise<CostNote[]> {
    try {
      return await service.costs(reviewId);
    } catch (error) {
      return [];
    }
  }

  private kindLabelOf(row: ReviewMaterial): string {
    return kindLabel(row.kindSnapshot);
  }

  /** One secondary line: kind, source and level, separated by the official middle dot. */
  private materialTags(row: ReviewMaterial): string {
    const tags: string[] = [this.kindLabelOf(row)];
    const source = sourceLabel(row.sourceSnapshot);
    if (source.length > 0) {
      tags.push(source);
    }
    const level = levelLabel(row.levelSnapshot);
    if (level.length > 0) {
      tags.push(level);
    }
    return tags.join(' · ');
  }

  private loadPreview(reviewId: string): void {
    const detail = previewStore.findReview(reviewId);
    if (detail === null) {
      this.missing = true;
    } else {
      this.detail = detail;
      this.payload = previewStore.findReviewPayload(reviewId);
    }
    this.decision = previewStore.findDecision(reviewId);
    this.decisionRelationName = previewRelationName(this.decision);
    this.isLoading = false;
  }

  @Builder
  stepSection(title: string, body: string) {
    OfficialListRow({
      roundTop: true,
      roundBottom: true
    }) {
      Column({ space: OfficialTokens.metric.tightGapVp }) {
        Text(title)
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
        Text(body.length > 0 ? body : '（未填写）')
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  zoneSection(title: string, body: string) {
    OfficialListRow({
      roundTop: true,
      roundBottom: true
    }) {
      Column({ space: OfficialTokens.metric.tightGapVp }) {
        Text(title)
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
        Text(body.trim().length > 0 ? body : '未填写')
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(body.trim().length > 0 ? OfficialTokens.color.textPrimary : OfficialTokens.color.textTertiary)
          .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  miniTag(label: string) {
    Text(label)
      .fontSize(OfficialTokens.font.bodyS)
      .fontColor(OfficialTokens.color.textSecondary)
      .padding({
        left: OfficialTokens.size.gapS,
        right: OfficialTokens.size.gapS,
        top: OfficialTokens.metric.gapSVp,
        bottom: OfficialTokens.metric.gapSVp
      })
      .backgroundColor(OfficialTokens.color.secondary)
      .borderRadius(OfficialTokens.radius.small)
  }

  @Builder
  citedSection() {
    Column({ space: OfficialTokens.metric.gapMVp }) {
      OfficialSectionTitle({ title: `引用的材料 · ${this.cited.length} 条` })
      OfficialListCard() {
        ForEach(this.cited, (row: ReviewMaterial, index: number) => {
          OfficialListRow({
            rowId: `review_material_row_${row.materialId}`,
            inGroup: true,
            dividerTop: index > 0,
            primaryText: row.snapshotMissing ? '来源已删除' : summaryOf(row.textSnapshot),
            secondaryText: this.materialTags(row),
            a11yText: this.materialTags(row)
          })
        }, (row: ReviewMaterial) => row.materialId)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  evidenceSection() {
    Column({ space: OfficialTokens.metric.gapMVp }) {
      OfficialSectionTitle({ title: `证据 · ${this.evidence.length} 条` })
      OfficialListCard() {
        ForEach(this.evidence, (item: EvidenceItem, index: number) => {
          OfficialListRow({
            rowId: `review_evidence_row_${item.id}`,
            inGroup: true,
            dividerTop: index > 0,
            primaryText: item.note.length > 0 ? item.note : '（未填写说明）',
            secondaryText: `${evidenceSourceLabel(item.sourceType)} · ${evidenceEffectLabel(item.effect)}`,
            a11yText: evidenceSourceLabel(item.sourceType)
          })
        }, (item: EvidenceItem) => item.id)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  costSection() {
    Column({ space: OfficialTokens.metric.gapMVp }) {
      OfficialSectionTitle({ title: `成本 · ${this.costs.length} 条` })
      OfficialListCard() {
        ForEach(this.costs, (note: CostNote, index: number) => {
          OfficialListRow({
            rowId: `review_cost_row_${note.id}`,
            inGroup: true,
            dividerTop: index > 0,
            primaryText: note.text.length > 0 ? note.text : '（未填写说明）',
            secondaryText: `${costDimensionLabel(note.dimension)} · ${note.bearable ? '可承受' : '不可承受'}`,
            a11yText: costDimensionLabel(note.dimension)
          })
        }, (note: CostNote) => note.id)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  private anchorReason(id: string): string {
    if (this.payload === null) {
      return '';
    }
    const citations = this.payload.anchorCitations ?? [];
    for (const citation of citations) {
      if (citation.anchorId === id) {
        return citation.reason;
      }
    }
    return '';
  }

  @Builder
  decisionField(label: string, value: string) {
    Column({ space: OfficialTokens.metric.tightGapVp }) {
      Text(label)
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textSecondary)
        .width('100%')
      Text(value.trim().length > 0 ? value : '未填写')
        .fontSize(OfficialTokens.font.bodyM)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(value.trim().length > 0 ? OfficialTokens.color.textPrimary : OfficialTokens.color.textTertiary)
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  mainDecisionBody(record: DecisionRecord, relationName: string) {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Row({ space: OfficialTokens.metric.gapSVp }) {
        this.miniTag(decisionTypeLabel(record.type))
      }
      .width('100%')
      this.decisionField('原因', record.reason)
      this.decisionField('行动', record.action ?? '')
      this.decisionField('承诺', record.commitment ?? '')
      if (record.type === 'joint') {
        this.decisionField('关系', relationName)
        this.decisionField('结果', record.outcome ?? '')
        if (this.decisionRelationCorrection.length > 0) {
          this.decisionField('对方纠正', this.decisionRelationCorrection)
        }
      }
      this.decisionField('回看日期', record.reviewAt ?? '')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  mainDecisionSection() {
    Column({ space: OfficialTokens.metric.gapMVp }) {
      OfficialSectionTitle({ title: '本次决定' })
      OfficialListCard() {
        OfficialListRow({
          inGroup: true
        }) {
          Column({ space: OfficialTokens.metric.gapVp }) {
            if (this.decision === null) {
              Text('未记录决定')
                .fontSize(OfficialTokens.font.bodyM)
                .lineHeight(OfficialTokens.metric.lineBody)
                .fontColor(OfficialTokens.color.textTertiary)
                .width('100%')
            } else {
              this.mainDecisionBody(this.decision, this.decisionRelationName)
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  citedDecisionSection() {
    Column({ space: OfficialTokens.metric.gapMVp }) {
      OfficialSectionTitle({ title: `涉及的决定 · ${this.citedDecisions.length} 条` })
      OfficialListCard() {
        ForEach(this.citedDecisions, (item: ReviewDecisionItem, index: number) => {
          OfficialListRow({
            rowId: `review_decision_row_${item.id}`,
            inGroup: true,
            dividerTop: index > 0,
            primaryText: item.missing ? '来源已删除' : (item.title.length > 0 ? item.title : '（未填写标题）'),
            secondaryText: item.missing ? '' : (item.choice.length > 0 ? item.choice : '（未记录选择）'),
            a11yText: item.title
          })
        }, (item: ReviewDecisionItem) => `${item.id}_${item.missing ? 1 : 0}`)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  private openAttach(): void {
    if (this.navStack === null || this.detail.id.length === 0) {
      return;
    }
    const params: PlanAttachParams = {
      module: PlanLinkModule.REVIEW,
      targetId: this.detail.id,
      label: `${this.detail.periodLabel} ${this.detail.rangeLabel}`
    };
    this.navStack.pushPathByName(ROUTES.PLAN_ATTACH, params);
  }

  private planMenuItems(): Array<HdsNavigationMenuItemOptions> {
    return [{
      content: {
        label: '计划',
        type: TextStyleMode.NORMAL,
        componentId: 'review_detail_menu_plan',
        action: () => {
          this.openAttach();
        }
      }
    }];
  }

  build() {
    AppDestination({
      route: 'review_detail',
      title: '复盘详情',
      content: () => {
        this.reviewDetailBody();
      },
      menuItems: this.planMenuItems(),
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
        if (context.pathInfo.param === undefined) {
          this.isLoading = false;
          this.missing = true;
          return;
        }
        const params = context.pathInfo.param as ReviewDetailParams;
        this.load(params.reviewId);
      }
    })
  }

  @Builder
  reviewDetailBody() {
    if (this.isLoading) {
      Column() {
        OfficialSkeleton({ rowCount: 4, skeletonId: 'review_detail_loading' })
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
    } else if (this.missing) {
      Column() {
        NoteEmptyState({
          title: '复盘记录不存在',
          hint: '可能已经被删除',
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
      .backgroundColor(Color.Transparent)
    } else {
      Scroll() {
        Column({ space: OfficialTokens.metric.gapMVp }) {
          OfficialListRow({
            roundTop: true,
            roundBottom: true
          }) {
            Column({ space: OfficialTokens.metric.gapVp }) {
              Row({ space: OfficialTokens.metric.gapVp }) {
                Text(this.detail.periodLabel)
                  .fontSize(OfficialTokens.font.bodyS)
                  .fontColor(OfficialTokens.color.brand)
                  .padding({
                    left: OfficialTokens.size.gapS,
                    right: OfficialTokens.size.gapS,
                    top: OfficialTokens.metric.gapSVp,
                    bottom: OfficialTokens.metric.gapSVp
                  })
                  .backgroundColor(OfficialTokens.color.secondary)
                  .borderRadius(OfficialTokens.radius.small)
                Text(this.detail.rangeLabel)
                  .fontSize(OfficialTokens.font.bodyM)
                  .lineHeight(OfficialTokens.metric.lineBody)
                  .fontColor(OfficialTokens.color.textSecondary)
                  .layoutWeight(1)
                OfficialStatusPill({ label: '已结束', tone: OfficialStatusTone.ENDED })
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)
              Text(this.detail.createdAtLabel)
                .fontSize(OfficialTokens.font.bodyS)
                .lineHeight(OfficialTokens.metric.lineNote)
                .fontColor(OfficialTokens.color.textTertiary)
                .width('100%')
              Text('已完成记录不可修改')
                .fontSize(OfficialTokens.font.bodyS)
                .lineHeight(OfficialTokens.metric.lineNote)
                .fontColor(OfficialTokens.color.warning)
                .width('100%')
              if (this.detail.planNodeId !== undefined) {
                Row({ space: OfficialTokens.metric.gapSVp }) {
                  Text('返回计划节点')
                    .fontSize(OfficialTokens.font.bodyM)
                    .fontColor(OfficialTokens.color.brand)
                  SymbolGlyph($r('sys.symbol.chevron_forward'))
                    .fontSize(OfficialTokens.size.rowIcon)
                    .fontColor([OfficialTokens.color.brand])
                }
                .width('100%')
                .constraintSize({ minHeight: OfficialTokens.size.touch })
                .alignItems(VerticalAlign.Center)
                .onClick(() => {
                  if (this.navStack !== null && this.detail.planNodeId !== undefined) {
                    const params: PlanNodeParams = { nodeId: this.detail.planNodeId };
                    this.navStack.pushPathByName(ROUTES.PLAN_NODE, params);
                  }
                })
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          if (this.payload !== null) {
            if (this.payload.standing !== undefined && this.payload.standing !== 'decided') {
              OfficialListRow({
                roundTop: true,
                roundBottom: true
              }) {
                Text(`本次结果：${standingText(this.payload.standing)}`)
                  .fontSize(OfficialTokens.font.bodyM)
                  .lineHeight(OfficialTokens.metric.lineBody)
                  .fontColor(OfficialTokens.color.brand)
                  .width('100%')
              }
            }
            this.zoneSection('1. 现场与既有行动', this.payload.scene)
            if (this.cited.length > 0) {
              this.citedSection()
            }
            this.zoneSection('2. 关系与主要矛盾', this.payload.relation)
            this.zoneSection('3. 当前模型', this.payload.model)
            this.zoneSection('4. 多源校正', this.payload.evidence)
            if (this.evidence.length > 0) {
              this.evidenceSection()
            }
            this.zoneSection('5. 成本与动机', this.payload.cost)
            if (this.payload.motivation !== undefined) {
              Text(`动机：${motivationText(this.payload.motivation)}`)
                .fontSize(OfficialTokens.font.bodyM)
                .lineHeight(OfficialTokens.metric.lineBody)
                .fontColor(OfficialTokens.color.textSecondary)
                .width('100%')
                .padding({
                  left: OfficialTokens.size.pageStart,
                  right: OfficialTokens.size.pageEnd
                })
            }
            if (this.costs.length > 0) {
              this.costSection()
            }
            this.zoneSection('6. 调节与修订', this.payload.revision)
            this.mainDecisionSection()
            if (this.citedDecisions.length > 0) {
              this.citedDecisionSection()
            }
          } else {
            this.stepSection('1. 事实', this.detail.facts)
            if (this.cited.length > 0) {
              this.citedSection()
            }
            this.stepSection('2. 解释', this.detail.interpretation)
            this.stepSection('3. 矛盾', this.detail.contradiction)

            OfficialListRow({
              roundTop: true,
              roundBottom: true
            }) {
              Column({ space: OfficialTokens.metric.tightGapVp }) {
                Text('4. 行动')
                  .fontSize(OfficialTokens.font.bodyS)
                  .lineHeight(OfficialTokens.metric.lineNote)
                  .fontColor(OfficialTokens.color.textSecondary)
                  .width('100%')
                Text(this.detail.action.length > 0 ? this.detail.action : '（未填写）')
                  .fontSize(OfficialTokens.font.bodyM)
                  .lineHeight(OfficialTokens.metric.lineBody)
                  .fontColor(OfficialTokens.color.textPrimary)
                  .width('100%')
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
          }

          Column({ space: OfficialTokens.metric.gapMVp }) {
            OfficialSectionTitle({ title: `锚点对照 · ${this.detail.anchors.length} 条` })
            OfficialListCard() {
              if (this.detail.anchors.length === 0) {
                OfficialListRow({
                  inGroup: true
                }) {
                  Text('本次未选择锚点')
                    .fontSize(OfficialTokens.font.bodyM)
                    .lineHeight(OfficialTokens.metric.lineBody)
                    .fontColor(OfficialTokens.color.textTertiary)
                    .width('100%')
                }
              } else {
                ForEach(this.detail.anchors, (anchor: Anchor, index: number) => {
                  OfficialListRow({
                    rowId: `review_anchor_row_${anchor.id}`,
                    inGroup: true,
                    dividerTop: index > 0,
                    primaryText: anchor.text,
                    secondaryText: anchor.source,
                    description: this.anchorReason(anchor.id).length > 0 ?
                      `选择理由：${this.anchorReason(anchor.id)}` : '',
                    a11yText: anchor.text
                  })
                }, (anchor: Anchor) => anchor.id)
              }
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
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
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
      .backgroundColor(Color.Transparent)
    }
  }
}

const CITED_SUMMARY_LIMIT: number = 50;

/** Collapses line breaks and cuts a snapshot down to one summary line. */
function summaryOf(text: string): string {
  const flat = text.split('\n').join(' ').trim();
  return flat.length > CITED_SUMMARY_LIMIT ? `${flat.substring(0, CITED_SUMMARY_LIMIT)}…` : flat;
}

function kindLabel(snapshot: string): string {
  if (snapshot === 'scene') {
    return '现场';
  }
  if (snapshot === 'feeling') {
    return '感受';
  }
  if (snapshot === 'body') {
    return '身体';
  }
  if (snapshot === 'existing_action') {
    return '已做';
  }
  if (snapshot === 'interpretation') {
    return '解释';
  }
  return '未分类';
}

function sourceLabel(raw: string): string {
  if (raw === 'direct') {
    return '直接经历';
  }
  if (raw === 'reading') {
    return '阅读';
  }
  if (raw === 'exercise') {
    return '练习';
  }
  if (raw === 'interaction') {
    return '互动';
  }
  if (raw === 'reflection') {
    return '反思';
  }
  if (raw === 'external') {
    return '外部资料';
  }
  return '';
}

function levelLabel(level: SecurityLevel | undefined): string {
  if (level === SecurityLevel.ANALYZABLE) {
    return '可分析';
  }
  if (level === SecurityLevel.LOCAL_ONLY) {
    return '仅本地';
  }
  if (level === SecurityLevel.SEALED) {
    return '已封存';
  }
  return '';
}

function evidenceSourceLabel(source: EvidenceSource): string {
  if (source === 'practice') {
    return '实践';
  }
  if (source === 'other_person') {
    return '他人';
  }
  if (source === 'body') {
    return '身体';
  }
  if (source === 'time') {
    return '时间';
  }
  if (source === 'book') {
    return '书本';
  }
  return '公开资料';
}

function evidenceEffectLabel(effect: EvidenceEffect): string {
  if (effect === 'supports') {
    return '支持';
  }
  if (effect === 'challenges') {
    return '挑战';
  }
  return '不清楚';
}

function costDimensionLabel(dimension: CostDimension): string {
  if (dimension === 'meaning') {
    return '意义';
  }
  if (dimension === 'body') {
    return '身体';
  }
  if (dimension === 'relationship') {
    return '关系';
  }
  if (dimension === 'time') {
    return '时间';
  }
  if (dimension === 'public') {
    return '公共生活';
  }
  return '其他';
}

function decisionTypeLabel(type: DecisionRecordType): string {
  if (type === 'continue') {
    return '继续';
  }
  if (type === 'switch') {
    return '切换';
  }
  if (type === 'pause') {
    return '暂停';
  }
  if (type === 'discard') {
    return '舍弃';
  }
  if (type === 'exit') {
    return '退出';
  }
  return '共同实践';
}

function previewRelationName(record: DecisionRecord | null): string {
  if (record === null || record.relationId === undefined || record.relationId.length === 0) {
    return '';
  }
  for (const relation of PREVIEW_RELATION_ITEMS) {
    if (relation.id === record.relationId) {
      return relation.name;
    }
  }
  return '';
}
