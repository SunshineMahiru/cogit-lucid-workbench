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
import { HdsNavigationMenuItemOptions, TextStyleMode } from '@kit.UIDesignKit';
import { AppDestination } from '../components/AppDestination';
import { OfficialPrimaryButton } from '../components/OfficialButtons';
import { previewStore } from '../preview/PreviewStore';
import { StrengthMeter } from '../components/StrengthMeter';
import { ClaimScope } from '../model/ClaimScope';
import { AnalysisResult } from '../analysis/types';
import { STRENGTH_FULL, STRENGTH_LIMITED, StrengthVerdict } from '../analysis/evidence/StrengthMatrix';
import { claimInk, ClaimInkStyle } from '../theme/ClaimInk';
import { SurfaceForm } from '../theme/SurfaceSpec';
import { WhySheet, WHY_WEAK_SOURCES } from '../components/WhySheet';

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
  @Local whyVisible: boolean = false;
  @Local strength: AnalysisResult<StrengthVerdict> | null = null;
  private claimScope: ClaimScope = 'my_model';
  private navStack: NavPathStack | null = null;
  private lastId: string = '';
  private hasShownOnce: boolean = false;

  private openInfo(): void {
    if (this.whyVisible || this.navStack === null || this.detail.id.length === 0) {
      return;
    }
    const params: PredictionDetailParams = { predictionId: this.detail.id };
    this.navStack.pushPathByName(ROUTES.PREDICTION_INFO, params);
  }

  private openSettle(): void {
    if (this.whyVisible || this.navStack === null) {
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

  private pageMenuItems(): Array<HdsNavigationMenuItemOptions> {
    return [
      { content: { label: '计划', type: TextStyleMode.NORMAL, componentId: 'prediction_detail_menu_plan', action: () => { this.openAttach(); } } },
      { content: { label: '修改', type: TextStyleMode.NORMAL, componentId: 'prediction_detail_menu_revise', action: () => { this.openRevise(); } } },
      { content: { label: '为什么', type: TextStyleMode.NORMAL, componentId: 'claim.why', action: () => { this.whyVisible = true; } } }
    ];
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

  private settlementText(): string {
    return this.detail.settlementDate.length > 0 ? `结算 ${this.detail.settlementDate}` : '结算日未定';
  }

  private settlementDue(): boolean {
    return this.detail.settlementDate.length === 0 || todayDateString() >= this.detail.settlementDate;
  }

  build() {
    AppDestination({
      route: 'prediction_detail',
      title: '预测详情',
      content: () => {
        this.predictionDetailBody();
      },
      menuItems: this.pageMenuItems(),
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

  /** One three-step scale and one tier word; everything longer waits on the evidence page. */
  @Builder
  strengthCard() {
    Row({ space: OfficialTokens.metric.gapMVp }) {
      Column({ space: OfficialTokens.metric.gapVp }) {
        StrengthMeter({
          cap: this.strengthCap(),
          meterId: `claim_scale_${this.detail.id}`,
          showReason: false,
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
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      Text('证据')
        .id('prediction.info.entry')
        .fontSize(OfficialTokens.font.bodyM)
        .fontWeight(FontWeight.Medium)
        .fontColor(OfficialTokens.color.brand)
        .constraintSize({ minHeight: OfficialTokens.size.touch })
        .padding({ left: OfficialTokens.size.gapS, right: OfficialTokens.size.gapS })
        .textAlign(TextAlign.Center)
        .onClick(() => {
          this.openInfo();
        })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .margin({ top: OfficialTokens.size.gapL })
  }

  @Builder
  versionSettlementBlock() {
    Column({ space: OfficialTokens.metric.gapMVp }) {
      Divider()
        .strokeWidth(OfficialTokens.metric.hairlineVp)
        .color(OfficialTokens.color.divider)
        .width('100%')
      Row({ space: OfficialTokens.metric.gapVp }) {
        Text(`v${this.detail.version}`)
          .id('claim_version')
          .fontSize(OfficialTokens.font.captionL)
          .fontWeight(FontWeight.Medium)
          .lineHeight(OfficialTokens.metric.lineCaption)
          .fontColor(OfficialTokens.color.textSecondary)
        Text(this.settlementText())
          .id('claim_settlement_date')
          .fontSize(OfficialTokens.font.captionL)
          .fontWeight(FontWeight.Medium)
          .lineHeight(OfficialTokens.metric.lineCaption)
          .fontColor(OfficialTokens.color.textSecondary)
        Blank()
        Row() {
          OfficialStatusPill({
            label: this.resultText(this.detail),
            tone: this.statusTone(this.detail)
          })
        }
        .id('claim_status')
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      this.actionsBlock()
    }
    .width('100%')
    .margin({ top: OfficialTokens.size.gapL })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  actionsBlock() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      if (this.detail.status === PredictionStatus.PENDING) {
        if (this.settlementDue()) {
          Row() {
            Blank()
            OfficialPrimaryButton({
              label: '结算这条预测',
              onTap: () => {
                this.openSettle();
              }
            })
            Blank()
          }
          .id('claim_settle')
          .width('100%')
        } else {
          Text(`到期后可结算 · ${this.detail.settlementDate}`)
            .id('claim_not_due')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
            .textAlign(TextAlign.Center)
        }
      } else {
        Text('已结算，结果不可修改。')
          .id('claim_settled')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
          .textAlign(TextAlign.Center)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  whySheet() {
    WhySheet({ body: WHY_WEAK_SOURCES })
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
            this.claimBlock()
            this.strengthCard()
            this.versionSettlementBlock()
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
    .bindSheet($$this.whyVisible, this.whySheet(), {
      detents: [OfficialTokens.metric.shortSheetHeight],
      detentSelection: OfficialTokens.metric.shortSheetHeight,
      dragBar: true,
      showClose: true,
      preferType: officialSheetType(this.getUIContext()),
      maskColor: OfficialTokens.color.mask,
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
