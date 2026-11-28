import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard, OfficialListRow, OfficialSkeleton } from '../components/OfficialBlocks';
import { OfficialPrimaryButton } from '../components/OfficialButtons';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { PredictionDetail, PredictionService } from '../prediction';
import { PredictionStatus } from '../model/PredictionStatus';
import { outcomeLabel, PredictionOutcome } from '../model/PredictionOutcome';
import { PredictionSettleParams } from '../navigation/RouteParams';
import { previewStore } from '../preview/PreviewStore';
import { notifyHomeRefresh } from '../app/HomeRefreshBus';

/** Settles one pending prediction; the result and hit flag are written once. */
@ComponentV2
export struct PredictionSettlePage {
  @Local detail: PredictionDetail = {
    id: '',
    target: '',
    judgment: '',
    confidence: 0,
    reason: '',
    settlementDate: '',
    status: PredictionStatus.PENDING,
    actualResult: '',
    hit: null,
    version: 1,
    createdAtLabel: ''
  };
  @Local actualResult: string = '';
  @Local occurredAt: string = '';
  @Local outcomeChoice: string = '';
  /** Evidence source recorded beside the result; optional. */
  @Local evidenceChoice: string = '';
  @Local isLoading: boolean = true;
  @Local missing: boolean = false;
  @Local alreadySettled: boolean = false;
  @Local isSaving: boolean = false;
  @Local errorText: string = '';
  @Local isPreview: boolean = false;
  private predictionId: string = '';
  private navStack: NavPathStack | null = null;

  private async load(id: string): Promise<void> {
    this.predictionId = id;
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.loadPreview(id);
      return;
    }
    try {
      const service = await PredictionService.open(hostContext);
      const detail = await service.find(id);
      if (detail === null) {
        this.missing = true;
      } else {
        this.detail = detail;
        this.alreadySettled = detail.status !== PredictionStatus.PENDING;
        this.occurredAt = detail.settlementDate;
      }
    } catch (error) {
      this.loadPreview(id);
    } finally {
      this.isLoading = false;
    }
  }

  private loadPreview(id: string): void {
    this.isPreview = true;
    const detail = previewStore.findPrediction(id);
    if (detail === null) {
      this.missing = true;
    } else {
      this.detail = detail;
      this.alreadySettled = detail.status !== PredictionStatus.PENDING;
      this.occurredAt = detail.settlementDate;
    }
    this.isLoading = false;
  }

  private async save(): Promise<void> {
    if (this.isSaving) {
      return;
    }
    if (this.actualResult.trim().length === 0) {
      this.errorText = '请填写实际结果';
      return;
    }
    if (this.outcomeChoice.length === 0) {
      this.errorText = '请选择一种判定';
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      const binary = this.outcomeChoice === 'hold' || this.outcomeChoice === 'fail';
      if (!binary) {
        this.errorText = '演示模式只支持成立与未成立';
        return;
      }
      const updated = previewStore.settlePrediction(this.predictionId, this.actualResult, this.outcomeChoice === 'hold');
      if (updated === null) {
        this.errorText = '结算失败：这条预测可能已经结算';
        return;
      }
      notifyHomeRefresh();
      showFeedback(this.getUIContext(), updated.hit === true ? '演示模式：已结算成立' : '演示模式：已结算未成立');
      if (this.navStack !== null) {
        this.navStack.pop(true);
      }
      return;
    }
    this.errorText = '';
    this.isSaving = true;
    try {
      const service = await PredictionService.open(hostContext);
      const updated = await service.settle(this.predictionId, this.actualResult,
        this.outcomeChoice as PredictionOutcome, this.evidenceChoice, Date.now(), this.occurredAt);
      if (updated === null) {
        this.missing = true;
        return;
      }
      notifyHomeRefresh();
      showFeedback(this.getUIContext(), `已结算：${outcomeLabel(this.outcomeChoice)}`);
      if (this.navStack !== null) {
        this.navStack.pop(true);
      }
    } catch (error) {
      this.errorText = '结算失败：这条预测可能已经结算';
    } finally {
      this.isSaving = false;
    }
  }

  @Builder
  evidenceChip(label: string, value: string) {
    Text(label)
      .fontSize(OfficialTokens.font.bodyS)
      .fontColor(this.evidenceChoice === value ? OfficialTokens.color.onBrand : OfficialTokens.color.textPrimary)
      .padding({
        left: OfficialTokens.size.gapM,
        right: OfficialTokens.size.gapM,
        top: OfficialTokens.size.gapS,
        bottom: OfficialTokens.size.gapS
      })
      .constraintSize({ minHeight: OfficialTokens.size.touch })
      .backgroundColor(this.evidenceChoice === value ? OfficialTokens.color.brand : OfficialTokens.color.secondary)
      .borderRadius(OfficialTokens.radius.button)
      .textAlign(TextAlign.Center)
      .onClick(() => {
        this.evidenceChoice = this.evidenceChoice === value ? '' : value;
      })
  }

  @Builder
  outcomeChip(label: string, value: string) {
    Text(label)
      .fontSize(OfficialTokens.font.bodyM)
      .fontWeight(FontWeight.Medium)
      .fontColor(this.outcomeChoice === value ? OfficialTokens.color.onBrand : OfficialTokens.color.textPrimary)
      .padding({
        left: OfficialTokens.size.gapL,
        right: OfficialTokens.size.gapL,
        top: OfficialTokens.size.gapS,
        bottom: OfficialTokens.size.gapS
      })
      .constraintSize({ minHeight: OfficialTokens.size.touch })
      .backgroundColor(this.outcomeChoice === value ? OfficialTokens.color.brand : OfficialTokens.color.secondary)
      .borderRadius(OfficialTokens.radius.button)
      .textAlign(TextAlign.Center)
      .onClick(() => {
        this.outcomeChoice = value;
        this.errorText = '';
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

  build() {
    AppDestination({
      route: 'prediction_settle',
      title: '结算预测',
      content: () => {
        this.predictionSettleBody();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
        if (context.pathInfo.param === undefined) {
          this.isLoading = false;
          this.missing = true;
          return;
        }
        const params = context.pathInfo.param as PredictionSettleParams;
        this.load(params.predictionId);
      }
    })
  }

  @Builder
  predictionSettleBody() {
    if (this.isLoading) {
      Column() {
        OfficialSkeleton({ rowCount: 4, skeletonId: 'prediction_settle_skeleton' })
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
          title: '预测不存在',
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
    } else if (this.alreadySettled) {
      Column() {
        NoteEmptyState({
          title: '这条预测已结算',
          hint: '结算结果不可修改',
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
      Column() {
        Scroll() {
          Column({ space: OfficialTokens.metric.gapMVp }) {
            OfficialListRow({
              roundTop: true,
              roundBottom: true
            }) {
              Column({ space: OfficialTokens.metric.gapVp }) {
                Text(this.detail.target)
                  .fontSize(OfficialTokens.font.titleS)
                  .fontWeight(FontWeight.Bold)
                  .lineHeight(OfficialTokens.metric.lineTitle)
                  .fontColor(OfficialTokens.color.textPrimary)
                  .width('100%')
                Text(this.detail.judgment)
                  .fontSize(OfficialTokens.font.bodyL)
                  .lineHeight(OfficialTokens.metric.lineBody)
                  .fontColor(OfficialTokens.color.textSecondary)
                  .width('100%')
                Text(`置信度 ${this.detail.confidence}% · 结算日 ${this.detail.settlementDate}`)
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
                this.fieldLabel('事件何时落定')
                TextInput({ placeholder: 'YYYY-MM-DD', text: this.occurredAt })
                  .id('settle_occurred_at')
                  .fontSize(OfficialTokens.font.bodyM)
                  .backgroundColor(OfficialTokens.color.secondary)
                  .borderRadius(OfficialTokens.radius.small)
                  .onChange((value: string) => {
                    this.occurredAt = value;
                  })
                this.fieldHint('按事件发生时间判定，不按你何时得知。事件提前落定就写那一天，可以早于到期日结算；留空按判断自己写的到期日计。')
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            OfficialListRow({
              roundTop: true,
              roundBottom: true
            }) {
              Column({ space: OfficialTokens.metric.gapVp }) {
                this.fieldLabel('实际结果')
                TextArea({ placeholder: '实际发生了什么？只写可核对的事实', text: this.actualResult })
                  .height(96)
                  .maxLength(200)
                  .fontSize(OfficialTokens.font.bodyM)
                  .backgroundColor(OfficialTokens.color.secondary)
                  .onChange((value: string) => {
                    this.actualResult = value;
                  })
                this.fieldHint('这条结果会与原始判断一起保留，用于命中率统计')
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            OfficialListCard() {
              OfficialListRow({
                inGroup: true
              }) {
                Column({ space: OfficialTokens.metric.gapVp }) {
                  this.fieldLabel('判定')
                  Row({ space: OfficialTokens.metric.gapVp }) {
                    this.outcomeChip('成立', 'hold')
                    this.outcomeChip('未成立', 'fail')
                    this.outcomeChip('部分成立', 'partial')
                  }
                  .width('100%')
                  Row({ space: OfficialTokens.metric.gapVp }) {
                    this.outcomeChip('证据不足', 'insufficient')
                    this.outcomeChip('无法判断', 'undecidable')
                  }
                  .width('100%')
                  this.fieldHint('成立与未成立进入命中率；其余三种单列，不参与分母。')
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }

              OfficialListRow({
                inGroup: true,
                dividerTop: true
              }) {
                Column({ space: OfficialTokens.metric.gapVp }) {
                  this.fieldLabel('证据来源（可选）')
                  Row({ space: OfficialTokens.metric.gapVp }) {
                    this.evidenceChip('现场记录', 'practice')
                    this.evidenceChip('对方陈述', 'other')
                    this.evidenceChip('共同实践', 'joint')
                  }
                  .width('100%')
                  Row({ space: OfficialTokens.metric.gapVp }) {
                    this.evidenceChip('身体反馈', 'body')
                    this.evidenceChip('时间经历', 'time')
                    this.evidenceChip('公共资料', 'public')
                  }
                  .width('100%')
                  if (this.errorText.length > 0) {
                    Text(this.errorText)
                      .fontSize(OfficialTokens.font.bodyS)
                      .lineHeight(OfficialTokens.metric.lineNote)
                      .fontColor(OfficialTokens.color.warning)
                      .width('100%')
                  }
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
            bottom: OfficialTokens.size.gapL
          })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .align(Alignment.Top)

        Row() {
          Blank()
          OfficialPrimaryButton({
            label: this.isSaving ? '正在结算，请稍候…' : '确认结算',
            allowsTap: !this.isSaving,
            onTap: () => {
              this.save();
            }
          })
          Blank()
        }
        .width('100%')
        .padding({
          left: OfficialTokens.size.pageStart,
          right: OfficialTokens.size.pageEnd,
          top: OfficialTokens.size.gapS,
          bottom: OfficialTokens.size.gapL
        })
      }
      .width('100%')
      .height('100%')
      .backgroundColor(Color.Transparent)
    }
  }
}
