import { AppTheme, FONT_WEIGHT } from '../theme/AppTheme';
import { roleLineHeight } from '../theme/SurfaceSpec';
import { SurfaceFace } from '../theme/Surface';
import { AppDestination } from '../components/AppDestination';
import { ROUTES } from '../navigation/Routes';
import { PredictionDetailParams } from '../navigation/RouteParams';
import {
  PredictionDetail,
  PredictionService,
  predictionStatusText
} from '../prediction';
import { showFeedback } from '../components/Feedback';
import { PredictionStatus } from '../model/PredictionStatus';
import { outcomeFromLegacy, PredictionOutcome } from '../model/PredictionOutcome';
import { previewStore } from '../preview/PreviewStore';
import { EvidenceEditor } from '../components/EvidenceEditor';
import { EvidenceDraft, EvidenceItem } from '../model/EvidenceItem';
import { SecurityLevel } from '../model/SecurityLevel';
import { CLAIM_SCOPES, ClaimScope, claimScopeText } from '../model/ClaimScope';
import { AnalysisResult } from '../analysis/types';
import { STRENGTH_FULL, STRENGTH_LIMITED, StrengthVerdict } from '../analysis/evidence/StrengthMatrix';
import { evidenceClassOf, evidenceClassText, EvidenceClass } from '../model/EvidenceClass';
import { evidenceStyle, effectLabel } from '../theme/EvidenceLanguage';
import { ConversionSection } from '../components/ConversionSection';

/** Everything a judgment rests on, held one level below the judgment itself. */
@ComponentV2
export struct PredictionInfoPage {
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
  @Local claimScope: ClaimScope = 'my_model';
  @Local downgradeReason: string = '';
  @Local strength: AnalysisResult<StrengthVerdict> | null = null;
  @Local evidenceDrafts: EvidenceDraft[] = [];
  @Local evidenceSaving: boolean = false;
  private navStack: NavPathStack | null = null;
  private lastId: string = '';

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
          this.evidenceDrafts = this.toDrafts(rows);
        } catch (error) {
          this.evidenceDrafts = [];
        }
      }
    } catch (error) {
      this.missing = true;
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
      this.claimScope = detail.claimScope ?? 'my_model';
      this.downgradeReason = detail.downgradeReason ?? '';
    }
    this.isLoading = false;
  }

  private async chooseScope(scope: ClaimScope): Promise<void> {
    this.claimScope = scope;
    if (this.isPreview) {
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await PredictionService.open(hostContext);
      await service.saveClaimReach(this.detail.id, scope, this.downgradeReason);
      this.strength = await service.strength(this.detail.id, scope);
    } catch (error) {
      this.strength = null;
    }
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
      const rows = await service.listEvidence(this.detail.id);
      this.evidenceDrafts = this.toDrafts(rows);
      this.strength = await service.strength(this.detail.id, this.claimScope);
      showFeedback(this.getUIContext(), '证据已保存，强度已重算');
    } catch (error) {
      showFeedback(this.getUIContext(), '证据保存失败，请重试');
    } finally {
      this.evidenceSaving = false;
    }
  }

  private settledOutcome(item: PredictionDetail): PredictionOutcome {
    const stored = item.outcome ?? '';
    return stored.length > 0 ? stored : outcomeFromLegacy(item.hit);
  }

  private toDrafts(rows: EvidenceItem[]): EvidenceDraft[] {
    return rows.map((row: EvidenceItem): EvidenceDraft => {
      const draft: EvidenceDraft = { sourceType: row.sourceType, note: row.note, effect: row.effect };
      return draft;
    });
  }

  private resultText(item: PredictionDetail): string {
    return predictionStatusText(item.status, this.settledOutcome(item));
  }

  private confidenceText(): string {
    return this.detail.confidence === null ? '无法量化' : `${this.detail.confidence}%`;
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

  private classTexts(classes: EvidenceClass[]): string {
    if (classes.length === 0) {
      return '还没有';
    }
    const labels: string[] = [];
    classes.forEach((item: EvidenceClass) => {
      labels.push(evidenceClassText(item));
    });
    return labels.join('、');
  }

  private sideText(effect: string): string {
    const classes: EvidenceClass[] = [];
    this.evidenceDrafts.forEach((draft: EvidenceDraft) => {
      if (draft.effect !== effect) {
        return;
      }
      const item = evidenceClassOf(draft.sourceType);
      if (!classes.includes(item)) {
        classes.push(item);
      }
    });
    return this.classTexts(classes);
  }

  private supportingText(): string {
    return this.strength === null ? this.sideText('supports') : this.classTexts(this.strength.value.supporting);
  }

  private challengingText(): string {
    return this.strength === null ? this.sideText('challenges') : this.classTexts(this.strength.value.challenging);
  }

  private reasonLine(): string {
    if (this.strengthCap() >= STRENGTH_FULL) {
      return '证据足够支持结论，不需要降级理由。';
    }
    if (this.downgradeReason.length > 0) {
      return `强度停在${this.strengthTierLabel()}的原因：${this.downgradeReason}`;
    }
    return `还没有写下强度停在${this.strengthTierLabel()}的原因。`;
  }

  private sampleText(): string {
    const samples = this.strength === null ? this.evidenceDrafts.length : this.strength.samples;
    return `${samples} 条`;
  }

  private excludedText(): string {
    const excluded = this.strength === null ? 0 : this.strength.excluded;
    return `${excluded} 条`;
  }

  private scopeText(): string {
    const scope = this.detail.scope ?? '';
    return scope.length > 0 ? scope : '还没有写明适用范围。';
  }

  private falsificationText(): string {
    const value = this.detail.falsification ?? '';
    return value.length > 0 ? `失效条件：${value}` : '还没有写下失效条件。';
  }

  private goBack(): void {
    if (this.navStack !== null) {
      this.navStack.pop();
    }
  }

  @Builder
  skeletonLine(width: string) {
    Row()
      .width(width)
      .height(2)
      .backgroundColor(AppTheme.color.border)
      .borderRadius(AppTheme.radius.xs)
  }

  @Builder
  sectionLabel(text: string) {
    Text(text)
      .fontSize(AppTheme.font.caption)
      .fontWeight(FONT_WEIGHT.caption)
      .lineHeight(roleLineHeight('label'))
      .fontColor(AppTheme.color.inkQuiet)
      .width('100%')
  }

  @Builder
  evidenceSection() {
    Column() {
      SurfaceFace({ form: 'open', nodeId: 'prediction.info.evidence', contentPadding: AppTheme.spacing.s12 }) {
        Column({ space: AppTheme.spacing.s10 }) {
          this.sectionLabel('证据清单')
          if (this.evidenceDrafts.length === 0) {
            Text('还没有证据。可以先保留为线索。')
              .fontSize(AppTheme.font.body)
              .fontWeight(FONT_WEIGHT.body)
              .lineHeight(roleLineHeight('body'))
              .fontColor(AppTheme.color.inkQuiet)
              .width('100%')
          } else {
            ForEach(this.evidenceDrafts, (draft: EvidenceDraft, index: number) => {
              Column({ space: AppTheme.spacing.s2 }) {
                Row({ space: AppTheme.spacing.s8 }) {
                  Text(evidenceStyle(draft.sourceType).label)
                    .fontSize(AppTheme.font.caption)
                    .fontWeight(FONT_WEIGHT.caption)
                    .lineHeight(roleLineHeight('label'))
                    .fontColor(AppTheme.color.inkQuiet)
                  Text(effectLabel(draft.effect))
                    .fontSize(AppTheme.font.caption)
                    .fontWeight(FONT_WEIGHT.caption)
                    .lineHeight(roleLineHeight('label'))
                    .fontColor(AppTheme.color.inkQuiet)
                }
                .width('100%')

                Text(draft.note.length > 0 ? draft.note : '没有写说明。')
                  .fontSize(AppTheme.font.body)
                  .fontWeight(FONT_WEIGHT.body)
                  .lineHeight(roleLineHeight('body'))
                  .fontColor(AppTheme.color.ink)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
              }
              .id(`prediction.info.evidence.${index}`)
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }, (draft: EvidenceDraft, index: number) => `evidence_${index}`)
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
    .width('100%')
  }

  @Builder
  sideColumn(title: string, side: string) {
    Column({ space: AppTheme.spacing.s4 }) {
      this.sectionLabel(title)
      Text(side === 'supports' ? this.supportingText() : this.challengingText())
        .fontSize(AppTheme.font.body)
        .fontWeight(FONT_WEIGHT.body)
        .lineHeight(roleLineHeight('body'))
        .fontColor(AppTheme.color.ink)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  sidesSection() {
    Column({ space: AppTheme.spacing.s8 }) {
      this.sectionLabel('支持与挑战')
      Row({ space: AppTheme.spacing.s12 }) {
        this.sideColumn('支持', 'supports')
        Row()
          .width(0.5)
          .height(48)
          .backgroundColor(AppTheme.color.border)
        this.sideColumn('挑战', 'challenges')
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      Text(this.reasonLine())
        .id(`claim_reason_${this.detail.id}`)
        .fontSize(AppTheme.font.note)
        .fontWeight(FONT_WEIGHT.note)
        .lineHeight(roleLineHeight('note'))
        .fontColor(AppTheme.color.inkQuiet)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  scopeSection() {
    Column({ space: AppTheme.spacing.s8 }) {
      this.sectionLabel('范围 · 主张到哪里')
      GridRow({ columns: 12, gutter: { x: AppTheme.spacing.s6, y: AppTheme.spacing.s6 } }) {
        ForEach(CLAIM_SCOPES, (scope: ClaimScope) => {
          GridCol({ span: 4 }) {
            Text(claimScopeText(scope))
              .id(`claim_scope_${scope}`)
              .fontSize(AppTheme.font.caption)
              .fontWeight(FONT_WEIGHT.caption)
              .textAlign(TextAlign.Center)
              .fontColor(scope === this.claimScope ? AppTheme.color.ink : AppTheme.color.inkQuiet)
              .width('100%')
              .height(AppTheme.spacing.touchMin)
              .borderRadius(AppTheme.radius.sm)
              .border({
                width: 0.5,
                color: scope === this.claimScope ? AppTheme.color.inkQuiet : AppTheme.color.border
              })
              .onClick(() => {
                this.chooseScope(scope);
              })
          }
        }, (scope: ClaimScope) => scope)
      }
      .width('100%')

      Text(this.scopeText())
        .fontSize(AppTheme.font.body)
        .fontWeight(FONT_WEIGHT.body)
        .lineHeight(roleLineHeight('body'))
        .fontColor(AppTheme.color.ink)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
      Text(this.falsificationText())
        .fontSize(AppTheme.font.note)
        .fontWeight(FONT_WEIGHT.note)
        .lineHeight(roleLineHeight('note'))
        .fontColor(AppTheme.color.inkQuiet)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  private readingValue(kind: string): string {
    if (kind === 'confidence') {
      return this.confidenceText();
    }
    if (kind === 'result') {
      return this.resultText(this.detail);
    }
    if (kind === 'samples') {
      return this.sampleText();
    }
    return this.excludedText();
  }

  @Builder
  readingPair(label: string, kind: string) {
    Row({ space: AppTheme.spacing.s8 }) {
      Text(label)
        .fontSize(AppTheme.font.caption)
        .fontWeight(FONT_WEIGHT.caption)
        .lineHeight(roleLineHeight('label'))
        .fontColor(AppTheme.color.inkQuiet)
      Text(this.readingValue(kind))
        .id(`prediction.info.calibration.${kind}`)
        .fontSize(AppTheme.font.reading)
        .fontWeight(FONT_WEIGHT.reading)
        .lineHeight(roleLineHeight('reading'))
        .fontColor(AppTheme.color.ink)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
        .textAlign(TextAlign.End)
    }
    .layoutWeight(1)
  }

  @Builder
  calibrationSection() {
    Column() {
      SurfaceFace({ form: 'reading', nodeId: 'prediction.info.calibration' }) {
        Column({ space: AppTheme.spacing.s8 }) {
          this.sectionLabel('校准')
          Row({ space: AppTheme.spacing.s16 }) {
            this.readingPair('置信度', 'confidence')
            this.readingPair('结果', 'result')
          }
          .width('100%')
          Row({ space: AppTheme.spacing.s16 }) {
            this.readingPair('样本', 'samples')
            this.readingPair('排除', 'excluded')
          }
          .width('100%')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
    .width('100%')
  }

  @Builder
  evidenceCard() {
    Column({ space: AppTheme.spacing.s10 }) {
      this.sectionLabel('证据录入')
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
        .fontWeight(FONT_WEIGHT.bodyStrong)
        .fontColor(AppTheme.color.primary)
        .height(AppTheme.spacing.touchMin)
        .padding({ left: AppTheme.spacing.s8, right: AppTheme.spacing.s8 })
        .onClick(() => {
          this.saveEvidence();
        })
      Text('两个弱来源不构成一个强来源。')
        .fontSize(AppTheme.font.note)
        .fontWeight(FONT_WEIGHT.note)
        .lineHeight(roleLineHeight('note'))
        .fontColor(AppTheme.color.inkQuiet)
        .width('100%')
    }
    .width('100%')
    .padding(AppTheme.spacing.s12)
    .backgroundColor(AppTheme.color.surfaceAlt)
    .borderRadius(AppTheme.radius.md)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  body() {
    if (this.isLoading) {
      Column({ space: AppTheme.spacing.s16 }) {
        this.skeletonLine('60%')
        this.skeletonLine('40%')
        this.skeletonLine('72%')
      }
      .width('100%')
      .padding(AppTheme.spacing.s16)
      .alignItems(HorizontalAlign.Start)
    } else if (this.missing) {
      Column({ space: AppTheme.spacing.s16 }) {
        Text('这条判断不存在。')
          .fontSize(AppTheme.font.body)
          .fontWeight(FONT_WEIGHT.body)
          .lineHeight(roleLineHeight('body'))
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
          .textAlign(TextAlign.Center)
        Text('返回')
          .id('prediction.info.missing.back')
          .fontSize(AppTheme.font.body)
          .fontWeight(FONT_WEIGHT.bodyStrong)
          .fontColor(AppTheme.color.ink)
          .height(AppTheme.spacing.touch)
          .onClick(() => {
            this.goBack();
          })
      }
      .width('100%')
      .height('100%')
      .padding(AppTheme.spacing.s16)
      .justifyContent(FlexAlign.Center)
    } else {
      Scroll() {
        Column({ space: AppTheme.spacing.s24 }) {
          this.evidenceSection()
          this.sidesSection()
          this.scopeSection()
          this.calibrationSection()
          if (!this.isPreview) {
            this.evidenceCard()
          }
          ConversionSection({ claimId: this.detail.id, scope: this.claimScope })
        }
        .id('prediction.info.body')
        .width('100%')
        .padding({
          left: AppTheme.spacing.s16,
          right: AppTheme.spacing.s16,
          top: AppTheme.spacing.s12,
          bottom: AppTheme.spacing.s24
        })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
  }

  build() {
    AppDestination({
      route: ROUTES.PREDICTION_INFO,
      title: '证据',
      backId: 'prediction.info.back',
      content: () => {
        this.body();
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
      }
    })
  }
}
