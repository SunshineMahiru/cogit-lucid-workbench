import { AppTheme } from '../theme/AppTheme';
import { roleLineHeight } from '../theme/SurfaceSpec';
import { HdsNavigationMenuItemOptions, TextStyleMode } from '@kit.UIDesignKit';
import { AppDestination } from '../components/AppDestination';
import { SectionCard } from '../components/SectionCard';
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
  infoRow(label: string, value: string) {
    Row({ space: 12 }) {
      Text(label)
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.textSecondary)
      Text(value)
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .layoutWeight(1)
        .textAlign(TextAlign.End)
    }
    .width('100%')
    .padding({ top: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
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
          LoadingProgress()
            .width(32)
            .height(32)
            .color(AppTheme.color.primary)
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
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
          Column({ space: 12 }) {
            SectionCard() {
              Column({ space: AppTheme.spacing.s6 }) {
                Text('旧关系记录，只读')
                  .fontSize(AppTheme.font.bodyStrong)
                  .fontColor(AppTheme.color.text)
                  .width('100%')
                Text('对方自述、我的记录与对方回应现在分三张表存放，新的内容记在他者页。')
                  .fontSize(AppTheme.font.caption)
                  .lineHeight(roleLineHeight('note'))
                  .fontColor(AppTheme.color.textMuted)
                  .width('100%')
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            SectionCard() {
              Column({ space: 8 }) {
                Row({ space: 8 }) {
                  Text(this.detail.name)
                    .fontSize(AppTheme.font.headline)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(AppTheme.color.text)
                    .layoutWeight(1)
                  RelationTrustBadge({ level: this.detail.trustLevel })
                }
                .width('100%')

                Row({ space: 6 }) {
                  if (this.detail.forbidAnalysis) {
                    Text('禁分析')
                      .fontSize(AppTheme.font.caption)
                      .fontColor(AppTheme.color.danger)
                      .padding({ left: AppTheme.spacing.s6, right: AppTheme.spacing.s6, top: AppTheme.spacing.s2, bottom: AppTheme.spacing.s2 })
                      .backgroundColor(AppTheme.color.dangerSurface)
                      .borderRadius(AppTheme.radius.sm)
                  }
                  Blank()
                  Text(this.detail.lastInteractionLabel)
                    .fontSize(AppTheme.font.body)
                    .fontColor(AppTheme.color.textMuted)
                }
                .width('100%')
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            SectionCard() {
              Column() {
                this.infoRow('披露层级', trustLevelText(this.detail.trustLevel))
                this.infoRow('密级', securityLevelText(this.detail.level))
                this.infoRow('互动次数', `${this.detail.interactionCount} 次`)
                this.infoRow('最近互动', this.detail.lastInteractionLabel)
              }
              .width('100%')
            }

            SectionCard() {
              Column({ space: 5 }) {
                Text('披露与引用边界')
                  .fontSize(AppTheme.font.body)
                  .fontColor(AppTheme.color.textSecondary)
                  .width('100%')
                Text(this.boundaryShare)
                  .fontSize(AppTheme.font.bodyStrong)
                  .fontWeight(FontWeight.Medium)
                  .lineHeight(roleLineHeight('body'))
                  .fontColor(AppTheme.color.text)
                  .width('100%')
                Text(this.boundaryRule)
                  .fontSize(AppTheme.font.body)
                  .lineHeight(roleLineHeight('body'))
                  .fontColor(AppTheme.color.textMuted)
                  .width('100%')
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            if (this.detail.correction.length > 0) {
              SectionCard() {
                Column({ space: AppTheme.spacing.s6 }) {
                  Text('对方怎样纠正了我的理解')
                    .fontSize(AppTheme.font.body)
                    .fontColor(AppTheme.color.textSecondary)
                    .width('100%')
                  Text(this.detail.correction)
                    .fontSize(AppTheme.font.bodyStrong)
                    .lineHeight(roleLineHeight('body'))
                    .fontColor(AppTheme.color.text)
                    .width('100%')
                  Text('这条纠正已作为对方自述投影到他者页，回应写在那里。')
                    .fontSize(AppTheme.font.caption)
                    .lineHeight(roleLineHeight('note'))
                    .fontColor(AppTheme.color.textMuted)
                    .width('100%')
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }
            }

            SectionCard() {
              Column({ space: AppTheme.spacing.s6 }) {
                Text('关联记录')
                  .fontSize(AppTheme.font.body)
                  .fontColor(AppTheme.color.textSecondary)
                  .width('100%')
                if (this.detail.linkedRecords.length === 0) {
                  Text('暂无速记、决策或复盘引用这条关系')
                    .fontSize(AppTheme.font.body)
                    .fontColor(AppTheme.color.textMuted)
                    .width('100%')
                } else {
                  ForEach(this.detail.linkedRecords, (record: LinkedRecord, index: number) => {
                    Row({ space: AppTheme.spacing.s8 }) {
                      Text(`${record.label} · ${record.title}`)
                        .fontSize(AppTheme.font.bodyStrong)
                        .lineHeight(roleLineHeight('body'))
                        .fontColor(record.id.length > 0 ? AppTheme.color.text : AppTheme.color.textMuted)
                        .layoutWeight(1)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                      if (record.id.length > 0) {
                        SymbolGlyph($r('sys.symbol.chevron_forward'))
                          .fontSize(14)
                          .fontColor([AppTheme.color.textMuted])
                      }
                    }
                    .width('100%')
                    .onClick(() => {
                      this.openLinkedRecord(record);
                    })
                  }, (record: LinkedRecord, index: number) => `lr_${index}_${record.kind}_${record.id}`)
                }
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            if (this.detail.notes.length > 0) {
              SectionCard() {
                Column({ space: 6 }) {
                  Text('备注')
                    .fontSize(AppTheme.font.body)
                    .fontColor(AppTheme.color.textSecondary)
                    .width('100%')
                  Text(this.detail.notes)
                    .fontSize(AppTheme.font.bodyStrong)
                    .lineHeight(roleLineHeight('body'))
                    .fontColor(AppTheme.color.text)
                    .width('100%')
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }
            }

            SectionCard() {
              Column({ space: 10 }) {
                Text('互动记录')
                  .fontSize(AppTheme.font.body)
                  .fontColor(AppTheme.color.textSecondary)
                  .width('100%')
                Text('每条都标着它属于谁：自己的观察、对方明确说过的话、共同做的事，还是自己的推测。')
                  .fontSize(AppTheme.font.caption)
                  .lineHeight(roleLineHeight('note'))
                  .fontColor(AppTheme.color.textMuted)
                  .width('100%')
                if (this.detail.interactionLog.length === 0) {
                  Text('暂无互动记录')
                    .fontSize(AppTheme.font.bodyStrong)
                    .fontColor(AppTheme.color.textMuted)
                    .width('100%')
                } else {
                  ForEach(this.detail.interactionLog, (log: InteractionLog, index: number) => {
                    Column({ space: 3 }) {
                      Row({ space: 6 }) {
                        Text(sourceText(toInteractionSource(log.source ?? '')))
                          .fontSize(AppTheme.font.caption)
                          .fontColor(isOtherStatement(log) ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
                          .padding({ left: AppTheme.spacing.s6, right: AppTheme.spacing.s6, top: AppTheme.spacing.s2, bottom: AppTheme.spacing.s2 })
                          .backgroundColor(isOtherStatement(log) ? AppTheme.color.tint : AppTheme.color.chip)
                          .borderRadius(AppTheme.radius.sm)
                        Blank()
                        Text(formatInteractionTime(log.timestamp))
                          .fontSize(AppTheme.font.caption)
                          .fontColor(AppTheme.color.textMuted)
                      }
                      .width('100%')
                      Text(log.content)
                        .fontSize(AppTheme.font.bodyStrong)
                        .lineHeight(roleLineHeight('body'))
                        .fontColor(AppTheme.color.text)
                        .width('100%')
                      if (isOtherStatement(log)) {
                        Row({ space: 6 }) {
                          Text(citationText(toCitationScope(log.citation ?? '')))
                            .fontSize(AppTheme.font.caption)
                            .fontColor(AppTheme.color.primary)
                            .padding({ left: AppTheme.spacing.s6, right: AppTheme.spacing.s6, top: AppTheme.spacing.s2, bottom: AppTheme.spacing.s2 })
                            .backgroundColor(AppTheme.color.surfaceAlt)
                            .borderRadius(AppTheme.radius.sm)
                          Text(log.allowContext === true ? '可进上下文' : '不进上下文')
                            .fontSize(AppTheme.font.caption)
                            .fontColor(log.allowContext === true ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
                            .padding({ left: AppTheme.spacing.s6, right: AppTheme.spacing.s6, top: AppTheme.spacing.s2, bottom: AppTheme.spacing.s2 })
                            .backgroundColor(log.allowContext === true ? AppTheme.color.tint : AppTheme.color.chip)
                            .borderRadius(AppTheme.radius.sm)
                        }
                        .width('100%')
                      }
                    }
                    .width('100%')
                    .padding({ bottom: AppTheme.spacing.s6 })
                  }, (log: InteractionLog, index: number) =>
                    `${log.timestamp}_${index}_${log.citation ?? ''}_${log.allowContext === true ? 1 : 0}`)
                }
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
          }
          .width('100%')
          .padding(AppTheme.spacing.page)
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