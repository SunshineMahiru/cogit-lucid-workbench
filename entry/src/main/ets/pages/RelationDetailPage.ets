import { OfficialTokens } from '../theme/OfficialTokens';
import { HdsNavigationMenuItemOptions, TextStyleMode } from '@kit.UIDesignKit';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard, OfficialListRow, OfficialSectionTitle, OfficialSkeleton } from '../components/OfficialBlocks';
import { RelationTrustBadge } from '../components/RelationTrustBadge';
import { NoteEmptyState } from '../components/NoteEmptyState';
import {
  RelationDetail,
  RelationService,
  LinkedRecord,
  formatInteractionTime,
  trustLevelText,
  disclosureBoundaryOf,
  sourceText,
  citationText,
  toInteractionSource,
  toCitationScope,
  isOtherStatement
} from '../relation';
import { InteractionLog } from '../model/Relation';
import { SecurityLevel } from '../model/SecurityLevel';
import { TrustLevel } from '../model/TrustLevel';
import { securityLevelText } from '../note';
import {
  RelationDetailParams,
  PlanAttachParams,
  NoteDetailParams,
  PredictionDetailParams,
  ReviewDetailParams
} from '../navigation/RouteParams';
import { PlanLinkModule } from '../model/PlanLinkModule';
import { ROUTES } from '../navigation/Routes';
import { findPreviewRelation } from '../preview/PreviewData';

/** History view of a relation recorded before the other-person tables; nothing here writes. */
@ComponentV2
export struct RelationDetailPage {
  @Local detail: RelationDetail = {
    id: '',
    name: '',
    trustLevel: TrustLevel.FRIENDLY,
    interactionCount: 0,
    lastInteractionLabel: '',
    lastInteractionAt: 0,
    rawMaterialTest: false,
    forbidAnalysis: false,
    level: SecurityLevel.LOCAL_ONLY,
    notes: '',
    interactionLog: [],
    correction: '',
    correctionAt: 0,
    latestCorrectionExcerpt: '',
    linkedEvents: [],
    linkedDecisions: [],
    linkedRecords: []
  };
  @Local isLoading: boolean = true;
  @Local missing: boolean = false;
  @Local boundaryShare: string = '';
  @Local boundaryRule: string = '';
  private navStack: NavPathStack | null = null;
  private hasShownOnce: boolean = false;

  private async load(relationId: string): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.loadPreview(relationId);
      return;
    }
    try {
      const service = await RelationService.open(hostContext);
      const detail = await service.find(relationId);
      if (detail === null) {
        this.missing = true;
      } else {
        this.detail = detail;
        const boundary = disclosureBoundaryOf(detail.trustLevel, detail.forbidAnalysis);
        this.boundaryShare = boundary.shareable;
        this.boundaryRule = boundary.rule;
      }
    } catch (error) {
      this.loadPreview(relationId);
    } finally {
      this.isLoading = false;
    }
  }

  private loadPreview(relationId: string): void {
    const detail = findPreviewRelation(relationId);
    if (detail === null) {
      this.missing = true;
    } else {
      this.detail = detail;
      const boundary = disclosureBoundaryOf(detail.trustLevel, detail.forbidAnalysis);
      this.boundaryShare = boundary.shareable;
      this.boundaryRule = boundary.rule;
    }
    this.isLoading = false;
  }

  private openAttach(): void {
    if (this.navStack === null || this.detail.id.length === 0) {
      return;
    }
    const params: PlanAttachParams = {
      module: PlanLinkModule.RELATION,
      targetId: this.detail.id,
      label: this.detail.name
    };
    this.navStack.pushPathByName(ROUTES.PLAN_ATTACH, params);
  }

  private openOther(): void {
    if (this.navStack === null) {
      return;
    }
    this.navStack.pushPathByName(ROUTES.OTHER, null);
  }

  private openLinkedRecord(record: LinkedRecord): void {
    if (this.navStack === null || record.id.length === 0) {
      return;
    }
    if (record.kind === 'note') {
      const params: NoteDetailParams = { noteId: record.id };
      this.navStack.pushPathByName(ROUTES.NOTE_DETAIL, params);
    } else if (record.kind === 'prediction') {
      const params: PredictionDetailParams = { predictionId: record.id };
      this.navStack.pushPathByName(ROUTES.PREDICTION_DETAIL, params);
    } else {
      const params: ReviewDetailParams = { reviewId: record.id };
      this.navStack.pushPathByName(ROUTES.REVIEW_DETAIL, params);
    }
  }

  private historyMenuItems(): Array<HdsNavigationMenuItemOptions> {
    return [
      { content: { label: '计划', type: TextStyleMode.NORMAL, componentId: 'relation_detail_menu_plan', action: () => { this.openAttach(); } } },
      { content: { label: '他者页', type: TextStyleMode.NORMAL, componentId: 'relation_detail_menu_other', action: () => { this.openOther(); } } }
    ];
  }

  @Builder
  infoRow(label: string, value: string, dividerTop: boolean) {
    OfficialListRow({
      inGroup: true,
      dividerTop: dividerTop
    }) {
      Row({ space: OfficialTokens.metric.gapMVp }) {
        Text(label)
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textSecondary)
        Text(value)
          .fontSize(OfficialTokens.font.bodyM)
          .fontWeight(FontWeight.Medium)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .textAlign(TextAlign.End)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
  }

  build() {
    AppDestination({
      route: 'relation_detail',
      title: '关系详情',
      content: () => {
        this.relationDetailBody();
      },
      menuItems: this.historyMenuItems(),
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
        if (context.pathInfo.param === undefined) {
          this.isLoading = false;
          this.missing = true;
          return;
        }
        const params = context.pathInfo.param as RelationDetailParams;
        this.load(params.relationId);
      },
      onDestinationShown: () => {
        if (!this.hasShownOnce) {
          this.hasShownOnce = true;
          return;
        }
        if (this.detail.id.length > 0) {
          this.load(this.detail.id);
        }
      }
    })
  }

  @Builder
  relationDetailBody() {
    if (this.isLoading) {
      Column() {
        OfficialSkeleton({ rowCount: 5, skeletonId: 'relation.detail.skeleton' })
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
          title: '关系记录不存在',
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
            Column({ space: OfficialTokens.metric.tightGapVp }) {
              Text('旧关系记录，只读')
                .fontSize(OfficialTokens.font.bodyL)
                .fontWeight(FontWeight.Medium)
                .lineHeight(OfficialTokens.metric.lineBody)
                .fontColor(OfficialTokens.color.textPrimary)
                .width('100%')
              Text('对方自述、我的记录与对方回应现在分三张表存放，新的内容记在他者页。')
                .fontSize(OfficialTokens.font.bodyS)
                .lineHeight(OfficialTokens.metric.lineNote)
                .fontColor(OfficialTokens.color.textTertiary)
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
              Row({ space: OfficialTokens.metric.gapVp }) {
                Text(this.detail.name)
                  .fontSize(OfficialTokens.font.titleS)
                  .fontWeight(FontWeight.Bold)
                  .lineHeight(OfficialTokens.metric.lineTitle)
                  .fontColor(OfficialTokens.color.textPrimary)
                  .layoutWeight(1)
                RelationTrustBadge({ level: this.detail.trustLevel })
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)

              Row({ space: OfficialTokens.metric.gapVp }) {
                if (this.detail.forbidAnalysis) {
                  Text('禁分析')
                    .fontSize(OfficialTokens.font.captionL)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(OfficialTokens.color.warning)
                    .padding({
                      left: OfficialTokens.size.gapS,
                      right: OfficialTokens.size.gapS,
                      top: OfficialTokens.metric.gapSVp,
                      bottom: OfficialTokens.metric.gapSVp
                    })
                    .backgroundColor(OfficialTokens.color.secondary)
                    .borderRadius(OfficialTokens.radius.small)
                }
                Blank()
                Text(this.detail.lastInteractionLabel)
                  .fontSize(OfficialTokens.font.bodyS)
                  .fontColor(OfficialTokens.color.textTertiary)
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          OfficialListCard() {
            this.infoRow('披露层级', trustLevelText(this.detail.trustLevel), false)
            this.infoRow('密级', securityLevelText(this.detail.level), true)
            this.infoRow('互动次数', `${this.detail.interactionCount} 次`, true)
            this.infoRow('最近互动', this.detail.lastInteractionLabel, true)
          }

          OfficialListRow({
            roundTop: true,
            roundBottom: true
          }) {
            Column({ space: OfficialTokens.metric.gapVp }) {
              Text('披露与引用边界')
                .fontSize(OfficialTokens.font.bodyS)
                .lineHeight(OfficialTokens.metric.lineNote)
                .fontColor(OfficialTokens.color.textSecondary)
                .width('100%')
              Text(this.boundaryShare)
                .fontSize(OfficialTokens.font.bodyL)
                .fontWeight(FontWeight.Medium)
                .lineHeight(OfficialTokens.metric.lineBody)
                .fontColor(OfficialTokens.color.textPrimary)
                .width('100%')
              Text(this.boundaryRule)
                .fontSize(OfficialTokens.font.bodyM)
                .lineHeight(OfficialTokens.metric.lineBody)
                .fontColor(OfficialTokens.color.textTertiary)
                .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          if (this.detail.correction.length > 0) {
            OfficialListRow({
              roundTop: true,
              roundBottom: true
            }) {
              Column({ space: OfficialTokens.metric.tightGapVp }) {
                Text('对方怎样纠正了我的理解')
                  .fontSize(OfficialTokens.font.bodyS)
                  .lineHeight(OfficialTokens.metric.lineNote)
                  .fontColor(OfficialTokens.color.textSecondary)
                  .width('100%')
                Text(this.detail.correction)
                  .fontSize(OfficialTokens.font.bodyL)
                  .lineHeight(OfficialTokens.metric.lineBody)
                  .fontColor(OfficialTokens.color.textPrimary)
                  .width('100%')
                Text('这条纠正已作为对方自述投影到他者页，回应写在那里。')
                  .fontSize(OfficialTokens.font.bodyS)
                  .lineHeight(OfficialTokens.metric.lineNote)
                  .fontColor(OfficialTokens.color.textTertiary)
                  .width('100%')
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
          }

          Column() {
            OfficialSectionTitle({ title: '关联记录' })
          }
          .width('100%')

          OfficialListCard() {
            if (this.detail.linkedRecords.length === 0) {
              OfficialListRow({
                inGroup: true
              }) {
                Text('暂无速记、决策或复盘引用这条关系')
                  .fontSize(OfficialTokens.font.bodyM)
                  .lineHeight(OfficialTokens.metric.lineBody)
                  .fontColor(OfficialTokens.color.textTertiary)
                  .width('100%')
              }
            } else {
              ForEach(this.detail.linkedRecords, (record: LinkedRecord, index: number) => {
                OfficialListRow({
                  rowId: `relation_linked_${index}_${record.kind}_${record.id}`,
                  inGroup: true,
                  dividerTop: index > 0,
                  primaryText: `${record.label} · ${record.title}`,
                  showChevron: record.id.length > 0,
                  a11yText: record.title,
                  onTap: () => {
                    this.openLinkedRecord(record);
                  }
                })
              }, (record: LinkedRecord, index: number) => `lr_${index}_${record.kind}_${record.id}`)
            }
          }

          if (this.detail.notes.length > 0) {
            OfficialListRow({
              roundTop: true,
              roundBottom: true
            }) {
              Column({ space: OfficialTokens.metric.tightGapVp }) {
                Text('备注')
                  .fontSize(OfficialTokens.font.bodyS)
                  .lineHeight(OfficialTokens.metric.lineNote)
                  .fontColor(OfficialTokens.color.textSecondary)
                  .width('100%')
                Text(this.detail.notes)
                  .fontSize(OfficialTokens.font.bodyL)
                  .lineHeight(OfficialTokens.metric.lineBody)
                  .fontColor(OfficialTokens.color.textPrimary)
                  .width('100%')
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
          }

          Column({ space: OfficialTokens.metric.gapVp }) {
            OfficialSectionTitle({ title: '互动记录' })
            Text('每条都标着它属于谁：自己的观察、对方明确说过的话、共同做的事，还是自己的推测。')
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textTertiary)
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)

          OfficialListCard() {
            if (this.detail.interactionLog.length === 0) {
              OfficialListRow({
                inGroup: true
              }) {
                Text('暂无互动记录')
                  .fontSize(OfficialTokens.font.bodyM)
                  .lineHeight(OfficialTokens.metric.lineBody)
                  .fontColor(OfficialTokens.color.textTertiary)
                  .width('100%')
              }
            } else {
              ForEach(this.detail.interactionLog, (log: InteractionLog, index: number) => {
                OfficialListRow({
                  rowId: `relation_log_${index}_${log.timestamp}`,
                  inGroup: true,
                  dividerTop: index > 0,
                  a11yText: log.content
                }) {
                  Column({ space: OfficialTokens.metric.gapVp }) {
                    Row({ space: OfficialTokens.metric.gapVp }) {
                      Text(sourceText(toInteractionSource(log.source ?? '')))
                        .fontSize(OfficialTokens.font.captionL)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(OfficialTokens.color.textSecondary)
                        .padding({
                          left: OfficialTokens.size.gapS,
                          right: OfficialTokens.size.gapS,
                          top: OfficialTokens.metric.gapSVp,
                          bottom: OfficialTokens.metric.gapSVp
                        })
                        .backgroundColor(OfficialTokens.color.secondary)
                        .borderRadius(OfficialTokens.radius.small)
                      Blank()
                      Text(formatInteractionTime(log.timestamp))
                        .fontSize(OfficialTokens.font.bodyS)
                        .fontColor(OfficialTokens.color.textTertiary)
                    }
                    .width('100%')
                    .alignItems(VerticalAlign.Center)
                    Text(log.content)
                      .fontSize(OfficialTokens.font.bodyL)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textPrimary)
                      .width('100%')
                    if (isOtherStatement(log)) {
                      Row({ space: OfficialTokens.metric.gapVp }) {
                        Text(citationText(toCitationScope(log.citation ?? '')))
                          .fontSize(OfficialTokens.font.captionL)
                          .fontColor(OfficialTokens.color.textSecondary)
                          .padding({
                            left: OfficialTokens.size.gapS,
                            right: OfficialTokens.size.gapS,
                            top: OfficialTokens.metric.gapSVp,
                            bottom: OfficialTokens.metric.gapSVp
                          })
                          .backgroundColor(OfficialTokens.color.secondary)
                          .borderRadius(OfficialTokens.radius.small)
                        Text(log.allowContext === true ? '可进上下文' : '不进上下文')
                          .fontSize(OfficialTokens.font.captionL)
                          .fontColor(log.allowContext === true ?
                            OfficialTokens.color.textPrimary : OfficialTokens.color.textTertiary)
                          .padding({
                            left: OfficialTokens.size.gapS,
                            right: OfficialTokens.size.gapS,
                            top: OfficialTokens.metric.gapSVp,
                            bottom: OfficialTokens.metric.gapSVp
                          })
                          .backgroundColor(OfficialTokens.color.secondary)
                          .borderRadius(OfficialTokens.radius.small)
                      }
                      .width('100%')
                    }
                  }
                  .width('100%')
                  .alignItems(HorizontalAlign.Start)
                }
              }, (log: InteractionLog, index: number) =>
                `${log.timestamp}_${index}_${log.citation ?? ''}_${log.allowContext === true ? 1 : 0}`)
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