import {
  PredictionDetail,
  PredictionService,
  predictionStatusText,
  todayDateString
} from '../prediction';
import { showFeedback } from '../components/Feedback';
import { PredictionStatus } from '../model/PredictionStatus';
import { outcomeFromLegacy, PredictionOutcome } from '../model/PredictionOutcome';
import { PredictionDetailParams, PredictionSettleParams, PredictionCreateParams, PlanAttachParams } from '../navigation/RouteParams';
import { PlanLinkModule } from '../model/PlanLinkModule';
import { ROUTES } from '../navigation/Routes';
import { AppTheme, FONT_WEIGHT, sheetHex } from '../theme/AppTheme';
import { roleLineHeight, SurfaceForm } from '../theme/SurfaceSpec';
import { HdsNavigationMenuItemOptions, TextStyleMode } from '@kit.UIDesignKit';
import { AppDestination } from '../components/AppDestination';
import { previewStore } from '../preview/PreviewStore';
import { StrengthMeter } from '../components/StrengthMeter';
import { ConversionSection } from '../components/ConversionSection';
import { CLAIM_SCOPES, ClaimScope, claimScopeText } from '../model/ClaimScope';
import { AnalysisResult } from '../analysis/types';
import { STRENGTH_FULL, STRENGTH_LIMITED, StrengthVerdict } from '../analysis/evidence/StrengthMatrix';
import { EvidenceEditor } from '../components/EvidenceEditor';
import { EvidenceDraft, EvidenceItem } from '../model/EvidenceItem';
import { SecurityLevel } from '../model/SecurityLevel';
import { claimInk, ClaimInkStyle } from '../theme/ClaimInk';
import { SurfaceFace } from '../theme/Surface';
import { GRID_BREAKPOINTS } from '../theme/Breakpoints';
import { evidenceStyle } from '../theme/EvidenceLanguage';

/** Read-only view of one prediction, including its settlement result. */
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
  @Local editorOpen: boolean = false;
  @Local versions: PredictionDetail[] = [];
  @Local claimScope: ClaimScope = 'my_model';
  @Local downgradeReason: string = '';
  @Local strength: AnalysisResult<StrengthVerdict> | null = null;
  @Local evidenceDrafts: EvidenceDraft[] = [];
  @Local evidenceSaving: boolean = false;
  private navStack: NavPathStack | null = null;
  private lastId: string = '';
  private hasShownOnce: boolean = false;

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

  private reviseMenuItems(): Array<HdsNavigationMenuItemOptions> {
    return [
      { content: { label: '计划', type: TextStyleMode.NORMAL, componentId: 'prediction_detail_menu_plan', action: () => { this.openAttach(); } } },
      { content: { label: '修改', type: TextStyleMode.NORMAL, componentId: 'prediction_detail_menu_revise', action: () => { this.openRevise(); } } }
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
        this.loadError = '';
        this.detail = detail;
        this.claimScope = detail.claimScope ?? 'my_model';
        this.downgradeReason = detail.downgradeReason ?? '';
        try {
          this.strength = await service.strength(detail.id, this.claimScope);
        } catch (error) {
          this.strength = null;
        }
        try {
          const rows = await service.listEvidence(detail.id);
          this.evidenceDrafts = rows.map((row: EvidenceItem): EvidenceDraft => {
            const draft: EvidenceDraft = { sourceType: row.sourceType, note: row.note, effect: row.effect };
            return draft;
          });
        } catch (error) {
          this.evidenceDrafts = [];
        }
        try {
          this.versions = await service.versions(detail.id);
        } catch (error) {
          this.versions = [];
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

  private confidenceText(item: PredictionDetail): string {
    return item.confidence === null ? '无法量化' : `${item.confidence}%`;
  }

  private isFilled(value: string | undefined): boolean {
    return value !== undefined && value.length > 0;
  }

  private claimStyle(): ClaimInkStyle {
    return claimInk(this.strengthCap());
  }

  private claimForm(): SurfaceForm {
    return this.strengthCap() >= STRENGTH_FULL ? 'open' : 'held';
  }

  private supportingDrafts(): EvidenceDraft[] {
    return this.evidenceDrafts.filter((item: EvidenceDraft): boolean => item.effect === 'supports');
  }

  private challengingDrafts(): EvidenceDraft[] {
    return this.evidenceDrafts.filter((item: EvidenceDraft): boolean => item.effect === 'challenges');
  }

  build() {
    AppDestination({
      route: 'prediction_detail',
      title: '预测详情',
      content: () => {
        this.predictionDetailBody();
      },
      menuItems: this.reviseMenuItems(),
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

  aboutToDisappear(): void {
    this.persistReach();
  }

  private async persistReach(): Promise<void> {
    if (this.isPreview || this.detail.id.length === 0) {
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await PredictionService.open(hostContext);
      await service.saveClaimReach(this.detail.id, this.claimScope, this.downgradeReason);
    } catch (error) {
      // A failed write leaves the stored reach untouched; the next load reads it back.
    }
  }

  private async chooseScope(scope: ClaimScope): Promise<void> {
    this.claimScope = scope;
    await this.persistReach();
    if (this.isPreview) {
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await PredictionService.open(hostContext);
      this.strength = await service.strength(this.detail.id, scope);
    } catch (error) {
      this.strength = null;
    }
  }

  private strengthCap(): number {
    return this.strength === null ? 0 : this.strength.value.cap;
  }

  private strengthCannotSay(): string[] {
    return this.strength === null ? ['还没有读取到证据记录'] : this.strength.cannotSay;
  }

  private async saveEvidence(): Promise<void> {
    if (this.isPreview || this.evidenceSaving || this.detail.id.length === 0) {
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    this.evidenceSaving = true;
    try {
      const service = await PredictionService.open(hostContext);
      const level: SecurityLevel = this.detail.level ?? SecurityLevel.LOCAL_ONLY;
      await service.replaceEvidence(this.detail.id, this.evidenceDrafts, level);
      await service.saveClaimReach(this.detail.id, this.claimScope, this.downgradeReason);
      this.strength = await service.strength(this.detail.id, this.claimScope);
      showFeedback(this.getUIContext(), '证据已保存，强度已重算');
    } catch (error) {
      showFeedback(this.getUIContext(), '证据保存失败，请重试');
    } finally {
      this.evidenceSaving = false;
    }
  }

  @Builder
  evidenceCard() {
    if (!this.isPreview && this.detail.id.length > 0) {
      Column({ space: AppTheme.spacing.s10 }) {
        Text('这条判断背后有什么证据')
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.textSecondary)
          .width('100%')
        EvidenceEditor({
          drafts: this.evidenceDrafts,
          idPrefix: `claim_ev_${this.detail.id}`,
          onChange: (drafts: EvidenceDraft[]) => {
            this.evidenceDrafts = drafts;
          }
        })
        Text('保存证据')
          .id(`claim_ev_save_${this.detail.id}`)
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.primary)
          .padding(AppTheme.spacing.s10)
          .onClick(() => {
            this.saveEvidence();
          })
        Text('两个弱来源不构成一个强来源；组合上限取最大值，不取和。')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
      .width('100%')
      .padding(AppTheme.spacing.s16)
      .backgroundColor(AppTheme.color.surface)
      .borderRadius(AppTheme.radius.lg)
      .border({ width: 0.5, color: AppTheme.color.border })
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  metaRow(label: string, value: string) {
    Row({ space: AppTheme.spacing.s8 }) {
      Text(label)
        .fontSize(AppTheme.font.caption)
        .fontWeight(FONT_WEIGHT.caption)
        .lineHeight(roleLineHeight('label'))
        .fontColor(AppTheme.color.inkQuiet)
      Text(value)
        .fontSize(AppTheme.font.reading)
        .fontWeight(FONT_WEIGHT.reading)
        .lineHeight(roleLineHeight('reading'))
        .fontColor(AppTheme.color.ink)
        .layoutWeight(1)
        .textAlign(TextAlign.End)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('100%')
  }

  @Builder
  metaBlock() {
    Column({ space: AppTheme.spacing.s8 }) {
      this.metaRow('对象', this.detail.target)
      this.metaRow('状态', this.resultText(this.detail))
      this.metaRow('置信度', this.confidenceText(this.detail))
      if (this.isFilled(this.detail.evidenceLevel)) {
        this.metaRow('证据来源', this.detail.evidenceLevel ?? '')
      }
      this.metaRow('结算日', this.detail.settlementDate)
      if (this.detail.status !== PredictionStatus.PENDING && this.detail.actualResult.length > 0) {
        this.metaRow('实际结果', this.detail.actualResult)
      }
      this.metaRow('版本', `v${this.detail.version}`)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** The judgment is the visual centre: size, weight and ink all follow the evidence cap. */
  @Builder
  claimBlock() {
    Column() {
      SurfaceFace({ form: this.claimForm(), nodeId: 'claim_face' }) {
        Column({ space: AppTheme.spacing.s2 }) {
          if (this.strengthCap() < STRENGTH_LIMITED) {
            Text('线索')
              .fontSize(AppTheme.font.caption)
              .fontWeight(FONT_WEIGHT.caption)
              .lineHeight(roleLineHeight('label'))
              .fontColor(AppTheme.color.inkQuiet)
              .width('100%')
          }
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
    .margin({ top: AppTheme.spacing.s8 })
  }

  @Builder
  reachRow() {
    Column({ space: AppTheme.spacing.s6 }) {
      Text('这条判断主张到哪里')
        .fontSize(AppTheme.font.caption)
        .fontWeight(FONT_WEIGHT.caption)
        .lineHeight(roleLineHeight('label'))
        .fontColor(AppTheme.color.inkQuiet)
        .width('100%')
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(CLAIM_SCOPES, (scope: ClaimScope) => {
          Text(claimScopeText(scope))
            .id(`claim_scope_${scope}`)
            .fontSize(AppTheme.font.caption)
            .fontWeight(FONT_WEIGHT.caption)
            .fontColor(scope === this.claimScope ? AppTheme.color.ink : AppTheme.color.inkQuiet)
            .padding({
              left: AppTheme.spacing.s10,
              right: AppTheme.spacing.s10,
              top: AppTheme.spacing.s8,
              bottom: AppTheme.spacing.s8
            })
            .margin({ right: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
            .borderRadius(AppTheme.radius.sm)
            .border({
              width: scope === this.claimScope ? 0.5 : 0,
              color: AppTheme.color.inkQuiet
            })
            .onClick(() => {
              this.chooseScope(scope);
            })
        }, (scope: ClaimScope) => scope)
      }
      .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  strengthCard() {
    Column({ space: AppTheme.spacing.s12 }) {
      StrengthMeter({
        cap: this.strengthCap(),
        scopeLabel: claimScopeText(this.claimScope),
        cannotSay: this.strengthCannotSay(),
        reason: this.downgradeReason,
        reasonId: `claim_reason_${this.detail.id}`,
        meterId: `claim_scale_${this.detail.id}`,
        showReason: false,
        showEvidence: false,
        reasonReadOnly: true
      })
      this.reachRow()
    }
    .width('100%')
    .margin({ top: AppTheme.spacing.s16 })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  evidenceItem(draft: EvidenceDraft) {
    Column({ space: AppTheme.spacing.s2 }) {
      Text(evidenceStyle(draft.sourceType).label)
        .fontSize(AppTheme.font.caption)
        .fontWeight(FONT_WEIGHT.caption)
        .lineHeight(roleLineHeight('label'))
        .fontColor(AppTheme.color.inkQuiet)
        .width('100%')
      if (draft.note.length > 0) {
        Text(draft.note)
          .fontSize(AppTheme.font.body)
          .fontWeight(FONT_WEIGHT.body)
          .lineHeight(roleLineHeight('body'))
          .fontColor(AppTheme.color.ink)
          .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** Supporting and challenging evidence carry equal weight; no net difference is shown. */
  @Builder
  evidenceGroup(title: string, items: EvidenceDraft[]) {
    Column({ space: AppTheme.spacing.s2 }) {
      Text(title)
        .fontSize(AppTheme.font.reading)
        .fontWeight(FONT_WEIGHT.reading)
        .lineHeight(roleLineHeight('reading'))
        .fontColor(AppTheme.color.ink)
        .width('100%')
      if (items.length === 0) {
        Text('这一侧还没有证据。')
          .fontSize(AppTheme.font.note)
          .fontWeight(FONT_WEIGHT.note)
          .lineHeight(roleLineHeight('note'))
          .fontColor(AppTheme.color.inkFaint)
          .width('100%')
      } else {
        ForEach(items, (item: EvidenceDraft, index: number) => {
          this.evidenceItem(item)
        }, (item: EvidenceDraft, index: number) => `${item.sourceType}_${index}`)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  supplementButton() {
    Text('补充证据')
      .id('claim_evidence_supplement')
      .fontSize(AppTheme.font.body)
      .fontWeight(FONT_WEIGHT.bodyStrong)
      .fontColor(AppTheme.color.ink)
      .width('100%')
      .height(AppTheme.spacing.touch)
      .textAlign(TextAlign.Center)
      .border({ width: 0.5, color: AppTheme.color.inkQuiet })
      .borderRadius(AppTheme.radius.lg)
      .onClick(() => {
        this.editorOpen = !this.editorOpen;
      })
  }

  @Builder
  evidenceBlock() {
    Column({ space: AppTheme.spacing.s12 }) {
      if (this.evidenceDrafts.length === 0) {
        Text('没有证据。可以先保留为线索。')
          .fontSize(AppTheme.font.body)
          .fontWeight(FONT_WEIGHT.body)
          .lineHeight(roleLineHeight('body'))
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
        this.supplementButton()
      } else {
        GridRow({
          columns: 12,
          gutter: { x: AppTheme.spacing.s12, y: AppTheme.spacing.s12 },
          breakpoints: { value: GRID_BREAKPOINTS }
        }) {
          GridCol({ span: { xs: 12, sm: 12, md: 6, lg: 6 } }) {
            this.evidenceGroup('支持', this.supportingDrafts())
          }
          GridCol({ span: { xs: 12, sm: 12, md: 6, lg: 6 } }) {
            this.evidenceGroup('挑战', this.challengingDrafts())
          }
        }
        .width('100%')
      }
    }
    .width('100%')
    .margin({ top: AppTheme.spacing.s16 })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  plainGroup(title: string, value: string, emptyText: string) {
    Column({ space: AppTheme.spacing.s2 }) {
      Text(title)
        .fontSize(AppTheme.font.reading)
        .fontWeight(FONT_WEIGHT.reading)
        .lineHeight(roleLineHeight('reading'))
        .fontColor(AppTheme.color.ink)
        .width('100%')
      if (value.length > 0) {
        Text(value)
          .fontSize(AppTheme.font.body)
          .fontWeight(FONT_WEIGHT.body)
          .lineHeight(roleLineHeight('body'))
          .fontColor(AppTheme.color.ink)
          .width('100%')
      } else {
        Text(emptyText)
          .fontSize(AppTheme.font.note)
          .fontWeight(FONT_WEIGHT.note)
          .lineHeight(roleLineHeight('note'))
          .fontColor(AppTheme.color.inkFaint)
          .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  scopeBlock() {
    Column({ space: AppTheme.spacing.s16 }) {
      this.plainGroup('范围', this.detail.scope ?? '', '还没有写明适用范围。')
      this.plainGroup('关键假设', this.detail.reason, '还没有写下关键假设。')
      this.plainGroup('失效条件', this.detail.falsification ?? '', '还没有写下失效条件。')
      this.plainGroup('未知项', this.detail.unknowns ?? '', '还没有写下未知项。')
      ConversionSection({ claimId: this.detail.id, scope: this.claimScope })
    }
    .width('100%')
    .margin({ top: AppTheme.spacing.s16 })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  versionBlock() {
    Column({ space: AppTheme.spacing.s12 }) {
      Text('版本')
        .fontSize(AppTheme.font.reading)
        .fontWeight(FONT_WEIGHT.reading)
        .lineHeight(roleLineHeight('reading'))
        .fontColor(AppTheme.color.ink)
        .width('100%')
      if (this.versions.length > 1) {
        ForEach(this.versions, (item: PredictionDetail, index: number) => {
          Column({ space: AppTheme.spacing.s2 }) {
            Row({ space: AppTheme.spacing.s8 }) {
              Text(`v${item.version}`)
                .fontSize(AppTheme.font.caption)
                .fontWeight(FONT_WEIGHT.caption)
                .lineHeight(roleLineHeight('label'))
                .fontColor(AppTheme.color.inkQuiet)
              Text(item.createdAtLabel)
                .fontSize(AppTheme.font.note)
                .fontWeight(FONT_WEIGHT.note)
                .lineHeight(roleLineHeight('note'))
                .fontColor(AppTheme.color.inkFaint)
              Blank()
              Text(this.resultText(item))
                .fontSize(AppTheme.font.note)
                .fontWeight(FONT_WEIGHT.note)
                .lineHeight(roleLineHeight('note'))
                .fontColor(AppTheme.color.inkFaint)
            }
            .width('100%')
            Text(item.judgment)
              .fontSize(AppTheme.font.body)
              .fontWeight(FONT_WEIGHT.body)
              .lineHeight(roleLineHeight('body'))
              .fontColor(AppTheme.color.ink)
              .width('100%')
            if (this.isFilled(item.revisionReason)) {
              Text(`修订原因：${item.revisionReason}`)
                .fontSize(AppTheme.font.note)
                .fontWeight(FONT_WEIGHT.note)
                .lineHeight(roleLineHeight('note'))
                .fontColor(AppTheme.color.inkFaint)
                .width('100%')
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          if (index < this.versions.length - 1) {
            Divider()
              .color(AppTheme.color.border)
              .width('100%')
          }
        }, (item: PredictionDetail) => item.id)
      } else {
        Text('这一条没有修订记录。')
          .fontSize(AppTheme.font.note)
          .fontWeight(FONT_WEIGHT.note)
          .lineHeight(roleLineHeight('note'))
          .fontColor(AppTheme.color.inkFaint)
          .width('100%')
      }
    }
    .width('100%')
    .margin({ top: AppTheme.spacing.s16 })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  actionsBlock() {
    Column({ space: AppTheme.spacing.s8 }) {
      if (this.detail.status === PredictionStatus.PENDING) {
        if (todayDateString() >= this.detail.settlementDate) {
          Text('结算这条预测')
            .id('claim_settle')
            .fontSize(AppTheme.font.body)
            .fontWeight(FONT_WEIGHT.bodyStrong)
            .fontColor(sheetHex())
            .width('100%')
            .height(AppTheme.spacing.touch)
            .textAlign(TextAlign.Center)
            .backgroundColor(AppTheme.color.ink)
            .borderRadius(AppTheme.radius.lg)
            .onClick(() => {
              this.openSettle();
            })
        } else {
          Text(`到期后可结算 · ${this.detail.settlementDate}`)
            .fontSize(AppTheme.font.note)
            .fontWeight(FONT_WEIGHT.note)
            .lineHeight(roleLineHeight('note'))
            .fontColor(AppTheme.color.inkFaint)
            .width('100%')
            .textAlign(TextAlign.Center)
        }
      } else {
        Text('已结算，结果不可修改。')
          .fontSize(AppTheme.font.note)
          .fontWeight(FONT_WEIGHT.note)
          .lineHeight(roleLineHeight('note'))
          .fontColor(AppTheme.color.inkFaint)
          .width('100%')
          .textAlign(TextAlign.Center)
      }
      if (this.evidenceDrafts.length > 0) {
        this.supplementButton()
      }
      if (this.editorOpen) {
        this.evidenceCard()
      }
    }
    .width('100%')
    .margin({ top: AppTheme.spacing.s16 })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  predictionDetailBody() {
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
        Column({ space: AppTheme.spacing.s8 }) {
          Text('这条判断不存在。可能已经被删除。')
            .fontSize(AppTheme.font.body)
            .fontWeight(FONT_WEIGHT.body)
            .lineHeight(roleLineHeight('body'))
            .fontColor(AppTheme.color.inkQuiet)
            .width('100%')
            .textAlign(TextAlign.Center)
          Text('返回')
            .id('prediction_missing_back')
            .fontSize(AppTheme.font.body)
            .fontWeight(FONT_WEIGHT.bodyStrong)
            .fontColor(AppTheme.color.ink)
            .height(AppTheme.spacing.touch)
            .textAlign(TextAlign.Center)
            .onClick(() => {
              if (this.navStack !== null) {
                this.navStack.pop();
              }
            })
        }
        .width('100%')
        .height('100%')
        .padding(AppTheme.spacing.s16)
        .justifyContent(FlexAlign.Center)
        .backgroundColor(Color.Transparent)
      } else {
        Scroll() {
          Column() {
            if (this.loadError.length > 0) {
              Row({ space: AppTheme.spacing.s8 }) {
                Text(this.loadError)
                  .fontSize(AppTheme.font.note)
                  .fontWeight(FONT_WEIGHT.note)
                  .lineHeight(roleLineHeight('note'))
                  .fontColor(AppTheme.color.inkFaint)
                  .layoutWeight(1)
                Text('重试')
                  .id('prediction_retry')
                  .fontSize(AppTheme.font.body)
                  .fontWeight(FONT_WEIGHT.bodyStrong)
                  .fontColor(AppTheme.color.ink)
                  .padding(AppTheme.spacing.s8)
                  .onClick(() => {
                    this.retryLoad();
                  })
              }
              .width('100%')
              .margin({ bottom: AppTheme.spacing.s12 })
            }

            this.metaBlock()
            this.claimBlock()
            this.strengthCard()
            this.evidenceBlock()
            this.scopeBlock()
            // 校准区块位于此处，随校准批一并实现。
            this.versionBlock()
            this.actionsBlock()
          }
          .width('100%')
          .padding(AppTheme.spacing.s16)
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