import {
  PredictionDetail,
  PredictionService,
  predictionStatusText,
  todayDateString
} from '../prediction';
import { PredictionStatus } from '../model/PredictionStatus';
import { outcomeFromLegacy, PredictionOutcome } from '../model/PredictionOutcome';
import { PredictionDetailParams, PredictionSettleParams, PredictionCreateParams, PlanAttachParams } from '../navigation/RouteParams';
import { PlanLinkModule } from '../model/PlanLinkModule';
import { ROUTES } from '../navigation/Routes';
import { OfficialTokens } from '../theme/OfficialTokens';
import { officialSheetType } from '../components/OfficialSheets';
import { SurfaceFace } from '../theme/Surface';
import { OfficialStatusPill, OfficialStatusTone } from '../components/OfficialStatusPill';
import { common } from '@kit.AbilityKit';
import { AppDestination } from '../components/AppDestination';
import { OfficialPrimaryButton } from '../components/OfficialButtons';
import { previewStore } from '../preview/PreviewStore';
import { StrengthMeter } from '../components/StrengthMeter';
import { ClaimScope } from '../model/ClaimScope';
import { AnalysisResult } from '../analysis/types';
import { STRENGTH_FULL, STRENGTH_LIMITED, StrengthVerdict } from '../analysis/evidence/StrengthMatrix';
import { claimInk, ClaimInkStyle } from '../theme/ClaimInk';
import { SurfaceForm } from '../theme/SurfaceSpec';
import { ClaimService } from '../claim/ClaimService';
import { Claim } from '../model/Claim';
import { EvidenceItem } from '../model/EvidenceItem';
import { bandLabel } from '../model/ProbabilityBand';

/** One prediction's first screen: the judgment, how strong it is, and where it stands. */
@ComponentV2
export struct PredictionDetailPage {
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
  @Local isLoading: boolean = true;
  @Local missing: boolean = false;
  @Local isPreview: boolean = false;
  @Local loadError: string = '';
  @Local strength: AnalysisResult<StrengthVerdict> | null = null;
  /** The claim projected from this prediction, when one exists; carries the probability band. */
  @Local claim: Claim | null = null;
  @Local evidence: EvidenceItem[] = [];
  @Local actionsVisible: boolean = false;
  private claimScope: ClaimScope = 'my_model';
  private navStack: NavPathStack | null = null;
  private lastId: string = '';
  private hasShownOnce: boolean = false;

  private openInfo(): void {
    if (this.navStack === null || this.detail.id.length === 0) {
      return;
    }
    const params: PredictionDetailParams = { predictionId: this.detail.id };
    this.navStack.pushPathByName(ROUTES.PREDICTION_INFO, params);
  }

  private openSettle(): void {
    if (this.navStack === null) {
      return;
    }
    const params: PredictionSettleParams = { predictionId: this.detail.id };
    this.navStack.pushPathByName(ROUTES.PREDICTION_SETTLE, params);
  }

  private openRevise(): void {
    if (this.navStack === null || this.detail.id.length === 0) {
      return;
    }
    const params: PredictionCreateParams = { sourcePredictionId: this.detail.id };
    this.navStack.pushPathByName(ROUTES.PREDICTION_CREATE, params, () => {
      this.load(this.detail.id);
    });
  }

  private openAttach(): void {
    if (this.navStack === null || this.detail.id.length === 0) {
      return;
    }
    const params: PlanAttachParams = {
      module: PlanLinkModule.PREDICTION,
      targetId: this.detail.id,
      label: this.detail.target
    };
    this.navStack.pushPathByName(ROUTES.PLAN_ATTACH, params);
  }

  private async load(id: string): Promise<void> {
    this.lastId = id;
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
        this.missing = false;
        this.loadError = '';
        this.detail = detail;
        this.claimScope = detail.claimScope ?? 'my_model';
        try {
          this.strength = await service.strength(detail.id, this.claimScope);
        } catch (error) {
          this.strength = null;
        }
        await this.loadClaim(hostContext, detail.id);
      }
    } catch (error) {
      this.loadError = '没有读到这条判断，原因可能是存储暂时不可用。';
    } finally {
      this.isLoading = false;
    }
  }

  private retryLoad(): void {
    this.loadError = '';
    if (this.lastId.length > 0) {
      this.load(this.lastId);
    }
  }

  /** The projected claim and its evidence are additions; a failed read leaves the page usable. */
  private async loadClaim(context: common.Context, predictionId: string): Promise<void> {
    try {
      const claims = await ClaimService.open(context);
      this.claim = await claims.findProjected(predictionId);
      this.evidence = this.claim === null ? [] : await claims.evidenceFor(this.claim.id);
    } catch (error) {
      this.claim = null;
      this.evidence = [];
    }
  }

  private loadPreview(id: string): void {
    this.isPreview = true;
    const detail = previewStore.findPrediction(id);
    if (detail === null) {
      this.missing = true;
    } else {
      this.detail = detail;
      this.claimScope = detail.claimScope ?? 'my_model';
    }
    this.isLoading = false;
  }

  /** Stored outcome, or the hit flag for records settled before outcomes existed. */
  private settledOutcome(item: PredictionDetail): PredictionOutcome {
    const stored = item.outcome ?? '';
    return stored.length > 0 ? stored : outcomeFromLegacy(item.hit);
  }

  /** Settlement label for the status tag, covering pending rows and all five outcomes. */
  private resultText(item: PredictionDetail): string {
    return predictionStatusText(item.status, this.settledOutcome(item));
  }

  /** Pending is active; a held claim passed; every other settlement has ended. */
  private statusTone(item: PredictionDetail): OfficialStatusTone {
    if (item.status === PredictionStatus.PENDING) {
      return OfficialStatusTone.ACTIVE;
    }
    return this.settledOutcome(item) === 'hold' ? OfficialStatusTone.PASSED : OfficialStatusTone.ENDED;
  }

  private claimStyle(): ClaimInkStyle {
    return claimInk(this.strengthCap());
  }

  private claimForm(): SurfaceForm {
    return this.strengthCap() >= STRENGTH_FULL ? 'open' : 'held';
  }

  private strengthCap(): number {
    return this.strength === null ? 0 : this.strength.value.cap;
  }

  private strengthTierLabel(): string {
    const cap = this.strengthCap();
    if (cap >= STRENGTH_FULL) {
      return '已结论';
    }
    if (cap >= STRENGTH_LIMITED) {
      return '未定';
    }
    return '线索';
  }

  private settlementDue(): boolean {
    return this.detail.settlementDate.length === 0 || todayDateString() >= this.detail.settlementDate;
  }

  /** Verbal band when the claim states one; the numeric value otherwise. */
  private probabilityText(): string {
    if (this.claim === null) {
      return '未量化';
    }
    if (this.claim.probabilityBand !== '') {
      return bandLabel(this.claim.probabilityBand);
    }
    return this.claim.probabilityValue === null ? '未量化' : `${this.claim.probabilityValue}%`;
  }

  private confidenceText(): string {
    return this.detail.confidence === null ? '无法量化' : `${this.detail.confidence}%`;
  }

  private supportingCount(): number {
    return this.evidence.filter((item: EvidenceItem): boolean => item.effect === 'supports').length;
  }

  private challengingCount(): number {
    return this.evidence.filter((item: EvidenceItem): boolean => item.effect === 'challenges').length;
  }

  private evidenceEmpty(): boolean {
    return this.evidence.length === 0;
  }

  build() {
    AppDestination({
      route: 'prediction_detail',
      title: '判断',
      content: () => {
        this.predictionDetailBody();
      },
      actionLabel: '更多',
      actionId: 'claim.more.entry',
      actionSymbol: $r('sys.symbol.more'),
      onAction: () => {
        this.actionsVisible = true;
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
        if (context.pathInfo.param === undefined) {
          this.isLoading = false;
          this.missing = true;
          return;
        }
        const params = context.pathInfo.param as PredictionDetailParams;
        this.load(params.predictionId);
      },
      onDestinationShown: () => {
        if (this.hasShownOnce && this.detail.id.length > 0) {
          this.load(this.detail.id);
        } else {
          this.hasShownOnce = true;
        }
      }
    })
  }

  @Builder
  skeletonLine(width: string) {
    Row()
      .width(width)
      .height(OfficialTokens.size.gapL)
      .backgroundColor(OfficialTokens.color.skeleton)
      .borderRadius(OfficialTokens.radius.small)
  }

  /** The judgment is the visual centre: size, weight and ink all follow the evidence cap. */
  @Builder
  claimBlock() {
    Column() {
      SurfaceFace({ form: this.claimForm(), nodeId: 'claim_face', contentPadding: OfficialTokens.size.gapL }) {
        Column({ space: OfficialTokens.metric.gapVp }) {
          Row({ space: OfficialTokens.metric.gapVp }) {
            Text(this.detail.target)
              .id('claim_target')
              .fontSize(OfficialTokens.font.captionL)
              .fontWeight(FontWeight.Medium)
              .lineHeight(OfficialTokens.metric.lineCaption)
              .fontColor(OfficialTokens.color.textSecondary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
            if (this.strengthCap() < STRENGTH_LIMITED) {
              Text('线索')
                .fontSize(OfficialTokens.font.captionL)
                .fontWeight(FontWeight.Medium)
                .lineHeight(OfficialTokens.metric.lineCaption)
                .fontColor(OfficialTokens.color.textSecondary)
            }
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          Text(this.detail.judgment)
            .id('claim_body')
            .fontSize(this.claimStyle().fontSize)
            .fontWeight(this.claimStyle().fontWeight)
            .lineHeight(this.claimStyle().lineHeight)
            .fontColor(this.claimStyle().color)
            .width('100%')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
    .width('100%')
  }

  /** One three-step scale, the tier word and the downgrade reason; the evidence card follows. */
  @Builder
  strengthCard() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      StrengthMeter({
        cap: this.strengthCap(),
        meterId: `claim_scale_${this.detail.id}`,
        reason: this.claim !== null && this.claim.downgradeReason.length > 0 ?
          this.claim.downgradeReason : this.detail.reason,
        reasonId: 'claim_strength_reason',
        reasonReadOnly: true,
        showReason: true,
        showEvidence: false,
        showScopeLabel: false,
        showLabel: false,
        showNotes: false
      })
      Text(this.strengthTierLabel())
        .id('claim_strength_label')
        .fontSize(OfficialTokens.font.captionL)
        .fontWeight(FontWeight.Medium)
        .lineHeight(OfficialTokens.metric.lineCaption)
        .fontColor(OfficialTokens.color.textSecondary)
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .margin({ top: OfficialTokens.size.gapL })
  }

  /** Status tag, probability, confidence and the revision date; one card under the scale. */
  @Builder
  metaCard() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Row({ space: OfficialTokens.metric.gapVp }) {
        Text('概率')
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textSecondary)
          .width(96)
        Text(this.probabilityText())
          .id('claim_probability')
          .fontSize(OfficialTokens.font.bodyL)
          .fontWeight(FontWeight.Medium)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Row({ space: OfficialTokens.metric.gapVp }) {
        Text('置信度')
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textSecondary)
          .width(96)
        Text(this.confidenceText())
          .id('claim_confidence')
          .fontSize(OfficialTokens.font.bodyL)
          .fontWeight(FontWeight.Medium)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Text(`${`v${this.detail.version}`} · ${this.detail.createdAtLabel}`)
        .id('claim_version')
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')
    }
    .width('100%')
    .padding(OfficialTokens.size.gapL)
    .backgroundColor(OfficialTokens.color.listCard)
    .borderRadius(OfficialTokens.radius.card)
    .margin({ top: OfficialTokens.metric.gapMVp })
    .alignItems(HorizontalAlign.Start)
  }

  /** Evidence in two equal counts; the full list opens the evidence page. */
  @Builder
  evidenceCard() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Row({ space: OfficialTokens.metric.gapVp }) {
        Text('证据')
          .fontSize(OfficialTokens.font.bodyL)
          .fontWeight(FontWeight.Medium)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .layoutWeight(1)
        Text('查看全部')
          .id('prediction.info.entry')
          .fontSize(OfficialTokens.font.bodyM)
          .fontWeight(FontWeight.Medium)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.brand)
          .constraintSize({ minHeight: OfficialTokens.size.touch })
          .textAlign(TextAlign.End)
          .onClick(() => {
            this.openInfo();
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (this.evidenceEmpty()) {
        Text('还没有证据。可以先保留为线索。')
          .id('claim_evidence_empty')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
      } else {
        Text(`支持 · ${this.supportingCount()} 条`)
          .id('claim_evidence_support')
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .width('100%')
        Text(`挑战 · ${this.challengingCount()} 条`)
          .id('claim_evidence_challenge')
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .width('100%')
      }
    }
    .width('100%')
    .padding(OfficialTokens.size.gapL)
    .backgroundColor(OfficialTokens.color.listCard)
    .borderRadius(OfficialTokens.radius.card)
    .margin({ top: OfficialTokens.metric.gapMVp })
    .alignItems(HorizontalAlign.Start)
  }

  /** The status tag sits above the judgment, where the design puts it. */
  @Builder
  statusRow() {
    Row() {
      Row() {
        OfficialStatusPill({
          label: this.resultText(this.detail),
          tone: this.statusTone(this.detail)
        })
      }
      .id('claim_status')
    }
    .width('100%')
    .margin({ bottom: OfficialTokens.metric.gapVp })
  }

  @Builder
  /** Bottom actions: add evidence on the left, settle on the right while it is due. */
  @Builder
  actionsBlock() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Row({ space: OfficialTokens.metric.gapMVp }) {
        Text('补充证据')
          .id('claim.add_evidence')
          .fontSize(OfficialTokens.font.bodyL)
          .fontWeight(FontWeight.Medium)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.brand)
          .constraintSize({ minHeight: OfficialTokens.size.touch })
          .padding({ left: OfficialTokens.size.gapS, right: OfficialTokens.size.gapS })
          .onClick(() => {
            this.openInfo();
          })
        Blank()
        if (this.detail.status === PredictionStatus.PENDING && this.settlementDue()) {
          Row() {
            OfficialPrimaryButton({
              label: '结算',
              buttonId: 'claim_settle',
              onTap: () => {
                this.openSettle();
              }
            })
          }
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (this.detail.status === PredictionStatus.PENDING && !this.settlementDue()) {
        Text(`到期后可结算 · ${this.detail.settlementDate}`)
          .id('claim_not_due')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
      } else if (this.detail.status !== PredictionStatus.PENDING) {
        Text('已结算，结果不可修改。')
          .id('claim_settled')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .margin({ top: OfficialTokens.size.gapL })
  }

  /** The title bar's one icon opens the two management actions that used to sit beside it. */
  @Builder
  actionsSheet() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Text('更多')
        .fontSize(OfficialTokens.font.titleS)
        .fontWeight(FontWeight.Bold)
        .lineHeight(OfficialTokens.metric.lineTitle)
        .fontColor(OfficialTokens.color.textPrimary)
        .width('100%')
        .padding({ left: OfficialTokens.size.gapL, right: OfficialTokens.size.gapL })
      this.actionRow('claim.menu.plan', '加入计划', () => {
        this.actionsVisible = false;
        this.openAttach();
      })
      this.actionRow('claim.menu.revise', '修改这条判断', () => {
        this.actionsVisible = false;
        this.openRevise();
      })
    }
    .width('100%')
    .padding({ top: OfficialTokens.size.gapM, bottom: OfficialTokens.size.gapL })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  actionRow(rowId: string, label: string, action: () => void) {
    Row() {
      Text(label)
        .fontSize(OfficialTokens.font.bodyL)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textPrimary)
        .layoutWeight(1)
    }
    .id(rowId)
    .width('100%')
    .height(OfficialTokens.metric.listRowVp)
    .padding({ left: OfficialTokens.size.gapL, right: OfficialTokens.size.gapL })
    .alignItems(VerticalAlign.Center)
    .accessibilityText(label)
    .clickEffect({ level: ClickEffectLevel.LIGHT })
    .onClick(() => {
      action();
    })
  }

  @Builder
  predictionDetailBody() {
    Stack({ alignContent: Alignment.Bottom }) {
      if (this.isLoading) {
        Column({ space: OfficialTokens.metric.gapLVp }) {
          this.skeletonLine('60%')
          this.skeletonLine('40%')
          this.skeletonLine('72%')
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
      } else if (this.missing || this.loadError.length > 0) {
        Column({ space: OfficialTokens.metric.gapLVp }) {
          if (this.missing) {
            Text('这条判断不存在。')
              .fontSize(OfficialTokens.font.bodyM)
              .lineHeight(OfficialTokens.metric.lineBody)
              .fontColor(OfficialTokens.color.textSecondary)
              .width('100%')
              .textAlign(TextAlign.Center)
          } else {
            Text(this.loadError)
              .fontSize(OfficialTokens.font.bodyM)
              .lineHeight(OfficialTokens.metric.lineBody)
              .fontColor(OfficialTokens.color.textSecondary)
              .width('100%')
              .textAlign(TextAlign.Center)
          }
          Row({ space: OfficialTokens.metric.gapMVp }) {
            if (this.loadError.length > 0) {
              Text('重试')
                .id('prediction_retry')
                .fontSize(OfficialTokens.font.bodyM)
                .fontWeight(FontWeight.Medium)
                .fontColor(OfficialTokens.color.brand)
                .constraintSize({ minHeight: OfficialTokens.size.touch })
                .padding({ left: OfficialTokens.size.gapM, right: OfficialTokens.size.gapM })
                .textAlign(TextAlign.Center)
                .onClick(() => {
                  this.retryLoad();
                })
            }
            Text('返回')
              .id('prediction_missing_back')
              .fontSize(OfficialTokens.font.bodyM)
              .fontWeight(FontWeight.Medium)
              .fontColor(OfficialTokens.color.brand)
              .constraintSize({ minHeight: OfficialTokens.size.touch })
              .padding({ left: OfficialTokens.size.gapM, right: OfficialTokens.size.gapM })
              .textAlign(TextAlign.Center)
              .onClick(() => {
                if (this.navStack !== null) {
                  this.navStack.pop();
                }
              })
          }
          .width('100%')
          .justifyContent(FlexAlign.Center)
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
          Column() {
            this.statusRow()
            this.claimBlock()
            this.strengthCard()
            this.metaCard()
            this.evidenceCard()
            this.actionsBlock()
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
    .width('100%')
    .height('100%')
    .bindSheet($$this.actionsVisible, this.actionsSheet(), {
      detents: [220],
      detentSelection: 220,
      dragBar: true,
      showClose: true,
      preferType: officialSheetType(this.getUIContext()),
      maskColor: OfficialTokens.color.mask,
      backgroundColor: OfficialTokens.color.sheet
    })
  }
}
