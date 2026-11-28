import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Anchor } from '../model/Anchor';
import { showFeedback } from './Feedback';
import { CostDimension, CostDraft } from '../model/CostNote';
import { DECISION_RECORD_TYPES, DecisionDraft, DecisionRecordType } from '../model/DecisionRecord';
import { EvidenceDraft, EvidenceEffect, EvidenceItem, EvidenceSource } from '../model/EvidenceItem';
import { ExperienceMaterial } from '../model/ExperienceMaterial';
import { PlanItem } from '../model/PlanItem';
import { ReviewPeriod } from '../model/ReviewPeriod';
import { SecurityLevel, strictestSecurityLevel } from '../model/SecurityLevel';
import { AppTheme, FONT_WEIGHT, LINE_HEIGHT, sheetHex } from '../theme/AppTheme';
import { ROUTES } from '../navigation/Routes';
import { SettingsStore } from '../settings/SettingsStore';
import { MetaMetricsService } from '../settings/MetaMetricsService';
import { MetaStateStore } from '../settings/MetaStateStore';
import { term } from '../settings/Terms';
import { openZone, reducedDefaults } from '../analysis/meta/InternalizationTrend';
import { noReasonTransition } from '../analysis/meta/MonitorLevels';
import { formatHitRate } from '../model/HomeModel';
import { isPlanDate } from '../plan/PlanValidation';
import { PlanService } from '../plan/PlanService';
import { RelationListItem } from '../relation/RelationListItem';
import { RelationService } from '../relation/RelationService';
import { evidenceStyle } from '../theme/EvidenceLanguage';
import { SectionCard } from './SectionCard';
import { TextButton } from './TextButton';
import { MaterialPicker } from './MaterialPicker';
import { ReviewPromptPanel } from './ReviewPromptPanel';
import { ReviewAgentPanel } from './ReviewAgentPanel';
import { AnchorCitation, MotivationKind, MOTIVATION_KINDS, motivationText, ReviewPayload, ReviewStanding, REVIEW_STANDINGS, standingText } from '../model/ReviewPayload';
import { WorkDepth, WORK_DEPTHS, workDepthText } from '../model/WorkDepth';
import {
  ReviewDraft,
  ReviewService,
  ReviewStats,
  emptyReviewStats
} from '../review';
import { PREVIEW_ANCHORS, PREVIEW_RELATION_ITEMS, PREVIEW_REVIEW_STATS } from '../preview/PreviewData';
import { previewStore } from '../preview/PreviewStore';
import { ReviewDraftStore } from '../review/ReviewDraftStore';
import { RecentDecisionItem } from '../review/ReviewService';
import { notifyHomeRefresh } from '../app/HomeRefreshBus';
import { sealFeedback } from '../app/Haptics';
import { reduceMotionOn } from '../theme/MotionState';
import { ritualMotion } from '../theme/Motion';
import { RunHeader } from './RunHeader';
import { RunService } from '../run/RunService';
import { Run, RunExtension, RunPathStep, RunPrecision } from '../model/Run';
import { CLAIM_SCOPES, ClaimScope } from '../model/ClaimScope';
import { Claim, createClaim } from '../model/Claim';
import { ModelVersion } from '../model/ModelVersion';
import { ModelService } from '../claim/ModelService';
import { ClaimService } from '../claim/ClaimService';
import { precisionFields, reviewStrength, scopeLabel } from '../review/ClaimStrength';
import { ReviewEntryContext, ReviewEntryParams, ReviewStepEntry, entryParamsFor, REVIEW_STEP_ENTRIES } from '../review/StepEntry';
import { RunExit, RunStopCause, endKindFor, metaOutcome, runExtensionFor, runOutcomeFor } from '../analysis/run/RunOutcome';
import { saveGate } from '../review/ReviewSaveGate';
import { RunTemplate } from '../model/RunTemplate';
import { RunPathReplay } from './RunPathReplay';
import { ModelPicker } from './ModelPicker';
import { StrengthMeter } from './StrengthMeter';
import { claimInk, ClaimInkStyle, claimInkSpec, needsDowngradeReason } from '../theme/ClaimInk';
import { RenderDensity, heldFontKey, renderDensity } from '../analysis/meta/Density';
import { SurfaceFace } from '../theme/Surface';
import { roleLineHeight, surfaceStyle } from '../theme/SurfaceSpec';
import { StrengthVerdict } from '../analysis/evidence/StrengthMatrix';
import { EvidenceClass, evidenceClassText } from '../model/EvidenceClass';
import { AnalysisResult } from '../analysis/types';
import { longTermSpanDays } from '../analysis/evidence/Span';
import { EvidenceItemDao } from '../db/dao/EvidenceItemDao';
import { DbHelper } from '../db/DbHelper';
import {
  RunBreadth,
  RunPlan,
  Situation,
  allocateBudget,
  budgetExhausted,
  budgetRemaining,
  planFor,
  stepDwellSeconds
} from '../analysis/run/Scheduler';
import { RunPathEvent, closeRunPath, nextOpenStep, previousOpenStep, reduceRunPath } from '../analysis/run/RunPath';
import { RunSheetKind, nextSheet } from '../analysis/run/RunSheet';
import { Other } from '../model/Other';
import { OtherService } from '../other/OtherService';
import { MyInferenceSection } from './MyInferenceSection';

const ZONE_HINTS: string[] = [
  '现场发生了什么，我已经做了什么。',
  '牵涉哪些人，主要矛盾在哪条关系上。',
  '我现在的解释是什么，什么能证明它错。',
  '哪些材料支持它，哪些材料反对它。',
  '维持现状的代价是什么，为何要改。',
  '下一次遇到类似情况，准备怎么做。'
];
/** The longer guidance a step keeps behind 「提示」; it never sits on the first screen. */
const ZONE_GUIDANCE: string[] = [
  '先写现场：发生了什么，我已经做了什么。',
  '这件事牵涉哪些人，主要矛盾在哪一条关系上。',
  '我现在的解释、预测、适用范围，以及什么能证明它错。',
  '实践、他人、身体、时间、书里的说法，哪里和我的模型不一致。',
  '维持现状的代价是什么，我为什么要改。',
  '下一次遇到类似情况，准备怎么做。'
];
const ZONE_PLACEHOLDERS: string[] = [
  '例如：连续四天睡不到 7 小时，周三临时改期两次。',
  '例如：我答应同事的事一拖再拖，和我在意的可靠冲突。',
  '例如：我把它归因于「最近状态差」，但没有具体证据。',
  '例如：记录显示熬夜后的第二天效率更低。',
  '例如：拖延让我每天多耗两小时，代价是不被信任。',
  '例如：晚上十点后不再安排需要集中注意力的事。'
];
const LAST_ZONE: number = 5;
/** The three questions asked once after a run; the whole check can be skipped. */
const META_QUESTIONS: string[] = [
  '这次是自主选择，还是在执行一项不敢停止的内部命令？',
  '认知、情绪、身体、关系、时间、公共生活各付出了什么？',
  '现在继续、切换、暂停，还是退出？'
];
/** Dominant evidence source per zone; drives the chip colour shared with prediction and relation. */
const ZONE_SOURCES: EvidenceSource[] = ['practice', 'other_person', 'book', 'public', 'body', 'time'];
const ZONE_SHORT_LABELS: string[] = ['现场', '关系', '模型', '校正', '成本', '修订'];
const DOMAIN = 0x0000;
const TAG = 'CogitLucidReviewForm';

/** Six-zone review form for one period, written as one continuous page; each tab owns its own draft. */
@ComponentV2
export struct ReviewForm {
  @Param period: ReviewPeriod = ReviewPeriod.WEEK;
  @Param planId: string = '';
  @Param planNodeId: string = '';
  /** The author's own arrangement; when present it decides the steps, their order and the budget. */
  @Param template: RunTemplate | null = null;
  /** Monitor strength and the no-reason switch, passed by the host; they decide what still renders. */
  @Param monitorLevel: string = 'full';
  @Param noReasonMode: boolean = false;
  /** Synthetic scene carried by the first-run guide; written once into an empty scene. */
  @Param walkScene: string = '';
  @Param walkMaterialId: string = '';
  @Param walkSample: boolean = false;
  /** Step the form opens on; -1 keeps the arrangement's first open step. */
  @Param startZone: number = -1;
  @Event onBackToPlan: () => void = () => {};
  /** Opens one of the pages this step needs; the host owns the stack. */
  @Event onOpenRoute: (route: string) => void = () => {};
  @Event onOpenEntry: (route: string, params: ReviewEntryParams) => void = () => {};
  @Event onOpenChat: (runId: string) => void = () => {};
  private lastEntryPushAt: number = 0;
  @Local stats: ReviewStats = emptyReviewStats();
  @Local anchors: Anchor[] = [];
  @Local materials: ExperienceMaterial[] = [];
  @Local selectedMaterialIds: string[] = [];
  @Local evidenceDrafts: EvidenceDraft[] = [];
  @Local evidenceRevision: number = 0;
  @Local costDrafts: CostDraft[] = [];
  @Local costRevision: number = 0;
  @Local activeZone: number = 0;
  /** Zones open this session, in the order they are walked. */
  @Local openSteps: number[] = [0, 1, 2, 3, 4, LAST_ZONE];
  @Local showTimer: boolean = true;
  private scroller: Scroller = new Scroller();
  /** Which object editor is open as a half-modal sheet; at most one is true at a time. */
  @Local evidenceSheetVisible: boolean = false;
  @Local costSheetVisible: boolean = false;
  @Local anchorSheetVisible: boolean = false;
  @Local otherSheetVisible: boolean = false;
  @Local actSheetVisible: boolean = false;
  @Local materialSheetVisible: boolean = false;
  @Local moreSheetVisible: boolean = false;
  @Local sheetOther: Other | null = null;
  @Local promptVisible: boolean = true;
  @Local monitorPaused: boolean = false;
  @Local subtractionDemo: boolean = false;
  @Local facts: string = '';
  @Local interpretation: string = '';
  @Local contradiction: string = '';
  @Local action: string = '';
  @Local zoneScene: string = '';
  @Local zoneModel: string = '';
  @Local zoneRelation: string = '';
  @Local zoneEvidence: string = '';
  @Local zoneCost: string = '';
  @Local zoneRevision: string = '';
  @Local isLoading: boolean = true;
  @Local loadFailed: boolean = false;
  @Local isSaving: boolean = false;
  @Local saveFailed: boolean = false;
  @Local saved: boolean = false;
  /** The step's hints beyond the first three, and whether the author opened them. */
  @Local hintsOpen: boolean = false;

  @Local selectedAnchorIds: string[] = [];
  @Local anchorCitations: AnchorCitation[] = [];
  @Local decisionIds: string[] = [];
  @Local decisions: RecentDecisionItem[] = [];
  @Local relations: RelationListItem[] = [];
  @Local decisionType: DecisionRecordType | null = null;
  @Local standing: ReviewStanding = 'decided';
  @Local decisionReason: string = '';
  @Local decisionAction: string = '';
  @Local decisionCommitment: string = '';
  @Local decisionRelationId: string = '';
  @Local decisionOutcome: string = '';
  @Local decisionReviewAt: string = '';
  @Local decisionParticipation: string = '';
  @Local motivation: MotivationKind | '' = '';
  @Local depth: WorkDepth = 'normal';
  @Local timeBudgetText: string = '';
  @Local situation: Situation = 'task';
  @Local breadth: RunBreadth = 'full';
  /** Precision changes the shape of numeric inputs; a template seeds it once per run. */
  @Local precision: RunPrecision = 'estimate';
  /** The claim this review writes; absent until the author states it. */
  @Local claimDraft: Claim | null = null;
  /** Model the claim tests; its falsification lifts the cap once it names one. */
  @Local claimModel: ModelVersion | null = null;
  /** Version of the claim draft, so the strength panel re-renders on every change. */
  @Local claimRevision: number = 0;
  /** Evidence rows attached to the claim, read back from the claim's own links. */
  @Local claimEvidence: EvidenceItem[] = [];

  /** Recomputes the cap from the same rows the prediction detail page reads. */
  private claimVerdict(): AnalysisResult<StrengthVerdict> {
    return reviewStrength({
      scope: this.claimDraft?.scope,
      evidenceItems: this.claimEvidence,
      modelFalsification: this.claimModel?.falsification ?? '',
      criterion: this.claimDraft?.criterion ?? '',
      blockedScopes: [],
      observedSpanDays: longTermSpanDays(this.claimEvidence),
      converted: false
    }, Date.now());
  }

  private claimSupportingText(): string[] {
    const verdict = this.claimVerdict();
    return verdict.value.supporting.map((item: EvidenceClass) => evidenceClassText(item));
  }

  private claimChallengingText(): string[] {
    const verdict = this.claimVerdict();
    return verdict.value.challenging.map((item: EvidenceClass) => evidenceClassText(item));
  }

  private claimCannotSay(): string[] {
    return this.claimVerdict().cannotSay;
  }

  /** The claim's ink; the silent monitor steps a held claim down to the body size, its label stays. */
  private claimStyle(): ClaimInkStyle {
    const cap = this.claimVerdict().value.cap;
    const base = claimInk(cap);
    if (heldFontKey(this.monitorLevel) === 'body' && claimInkSpec(cap).fontToken === 'subtitle') {
      return {
        nodeId: base.nodeId,
        labelNodeId: base.labelNodeId,
        reasonNodeId: base.reasonNodeId,
        scaleNodeId: base.scaleNodeId,
        label: base.label,
        fontSize: AppTheme.font.body,
        fontWeight: FONT_WEIGHT.body,
        lineHeight: LINE_HEIGHT.body,
        color: base.color
      };
    }
    return base;
  }

  private claimDensity(): RenderDensity {
    return renderDensity(this.monitorLevel, this.noReasonMode);
  }

  /** The scale always shows for a concluded claim; a held one loses it only in the silent level. */
  private claimMeterVisible(): boolean {
    return !needsDowngradeReason(this.claimVerdict().value.cap) || this.claimDensity().heldScale;
  }
  @Local runElapsed: number = 0;
  @Local runStopped: boolean = false;
  @Local stopCause: RunStopCause = 'none';
  @Local terminateOpen: boolean = false;
  @Local endReason: string = '';
  @Local runPath: RunPathStep[] = [];
  @Local runExtensions: RunExtension[] = [];
  @Local lastRun: Run | null = null;
  /** The run waits here while the post-run check is on screen; it is written once. */
  @Local pendingRun: Run | null = null;
  @Local metaOpen: boolean = false;
  @Local metaAnswers: string[] = ['', '', ''];
  private metaStartedAt: number = 0;
  private afterMeta: string = 'none';
  private runTimer: number = -1;
  @Local planItems: PlanItem[] = [];
  @Local planItemId: string = '';
  @Local isPreview: boolean = false;
  /** Level of the review body text, seeded from settings and floored by every cited item. */
  @Local bodyLevel: SecurityLevel = SecurityLevel.LOCAL_ONLY;
  private service: ReviewService | null = null;
  private draftStore: ReviewDraftStore | null = null;
  private claimService: ClaimService | null = null;
  private modelService: ModelService | null = null;
  private evidenceItemDao: EvidenceItemDao | null = null;

  /** First cited person in this session; the other-person entry opens on them. */
  private citedOtherId(): string {
    for (const id of this.selectedMaterialIds) {
      if (id.startsWith('other:')) {
        return id.slice('other:'.length);
      }
    }
    return '';
  }

  /** The context one step entry carries into its target page. */
  private entryContext(): ReviewEntryContext {
    return {
      modelId: this.claimDraft?.modelId ?? '',
      relationId: this.relationHintId(),
      otherId: this.citedOtherId(),
      runId: this.lastRun?.id ?? ''
    };
  }

  /** Opens a step's own page with the object this session is talking about. */
  private openStepEntry(entry: ReviewStepEntry): void {
    this.persistDraft();
    this.onOpenEntry(entry.route, entryParamsFor(entry, this.entryContext()));
  }

  /** The claim this session is writing; the first text creates it. */
  private ensureClaim(): Claim {
    if (this.claimDraft === null) {
      this.claimDraft = createClaim('', Date.now());
    }
    return this.claimDraft as Claim;
  }

  private updateClaimText(value: string): void {
    const claim = this.ensureClaim();
    claim.text = value;
    this.claimDraft = claim;
    this.claimRevision += 1;
    this.persistDraft();
  }

  private updateClaimScope(scope: ClaimScope): void {
    const claim = this.ensureClaim();
    claim.scope = scope;
    this.claimDraft = claim;
    this.claimRevision += 1;
    this.persistDraft();
  }

  private updateClaimProbability(value: string): void {
    const claim = this.ensureClaim();
    const parsed = Number(value.trim());
    claim.probabilityValue = value.trim().length > 0 && Number.isFinite(parsed) ? parsed : null;
    this.claimDraft = claim;
    this.claimRevision += 1;
    this.persistDraft();
  }

  private updateClaimDowngrade(value: string): void {
    const claim = this.ensureClaim();
    claim.downgradeReason = value;
    this.claimDraft = claim;
    this.claimRevision += 1;
    this.persistDraft();
  }

  private async pickClaimModel(modelId: string): Promise<void> {
    const claim = this.ensureClaim();
    claim.modelId = modelId;
    this.claimDraft = claim;
    this.claimModel = null;
    this.claimRevision += 1;
    if (modelId.length > 0 && this.modelService !== null) {
      try {
        this.claimModel = await this.modelService.find(modelId);
      } catch (error) {
        this.claimModel = null;
      }
    }
    this.persistDraft();
  }

  /** True when this exact-precision session still owes a number; it never blocks saving. */
  private claimExactMissing(): boolean {
    return this.precision === 'exact' && this.claimDraft !== null &&
      this.claimDraft.probabilityValue === null;
  }

  private costExactMissing(index: number): boolean {
    return this.precision === 'exact' &&
      (this.costDrafts[index].magnitude === null || this.costDrafts[index].magnitude === undefined);
  }

  /** Reading the cost back as text keeps a blank field blank instead of turning it into zero. */
  private costMagnitudeText(index: number): string {
    const value = this.costDrafts[index].magnitude;
    return value === null || value === undefined ? '' : `${value}`;
  }

  private updateCostMagnitude(index: number, text: string): void {
    const current: CostDraft = this.costDrafts[index];
    const parsed = Number(text.trim());
    const updated: CostDraft = {
      dimension: current.dimension,
      text: current.text,
      bearable: current.bearable,
      magnitude: text.trim().length > 0 && Number.isFinite(parsed) ?
        Math.min(4, Math.max(0, Math.round(parsed))) : null
    };
    this.replaceCost(index, updated);
  }

  aboutToAppear(): void {
    this.applyTemplate();
    this.applyStartZone();
    this.applyPathEvent({ kind: 'start', step: this.activeZone, atSecond: this.runElapsed, openSteps: this.openSteps });
    this.load();
    this.startRunClock();
  }

  /** A page that names a step opens there; the step is made open first. */
  private applyStartZone(): void {
    if (this.startZone < 0 || this.startZone > LAST_ZONE) {
      return;
    }
    this.openSteps = openZone(this.openSteps, this.startZone);
    this.activeZone = this.startZone;
  }

  /** Switching arrangement reopens its steps; what was already written stays. */
  @Monitor('template')
  onTemplateChange(): void {
    if (this.template === null) {
      this.openSteps = [0, 1, 2, 3, 4, LAST_ZONE];
      this.showTimer = true;
      this.activeZone = 0;
      return;
    }
    this.applyTemplate();
  }

  /**
   * A saved arrangement replaces the defaults for this session. The app never picks one
   * for the author and never reorders them by how often they were used.
   */
  private applyTemplate(): void {
    const template = this.template;
    if (template === null) {
      return;
    }
    const steps = template.steps.filter((step: number): boolean => step >= 0 && step <= LAST_ZONE);
    this.openSteps = steps.length > 0 ? steps : [0];
    this.situation = template.situation;
    this.breadth = template.breadth;
    this.precision = template.precision;
    this.depth = template.depth === 'deep' ? 'deep' : 'quick';
    this.showTimer = template.showTimer;
    this.timeBudgetText = template.budgetSeconds > 0 ?
      `${Math.max(1, Math.round(template.budgetSeconds / 60))}` : '';
    this.activeZone = this.openSteps[0];
  }

  aboutToDisappear(): void {
    this.persistDraft();
    this.stopRunClock();
  }

  private startRunClock(): void {
    if (this.runTimer >= 0) {
      return;
    }
    this.runTimer = setInterval(() => {
      if (this.runStopped || this.saved) {
        return;
      }
      this.runElapsed += 1;
      // One granted extension ends the counted stretch: the run goes on untimed until it is stopped.
      if (this.runExtensions.length === 0 && budgetExhausted(this.runElapsed, this.runPlan().budgetSeconds)) {
        this.runStopped = true;
        this.stopCause = 'budget';
        this.terminateOpen = true;
      }
    }, 1000);
  }

  private stopRunClock(): void {
    if (this.runTimer >= 0) {
      clearInterval(this.runTimer);
      this.runTimer = -1;
    }
  }

  /** The plan for this session; an explicit budget overrides the default for the combination. */
  private runPlan(): RunPlan {
    const base = planFor(this.depth === 'quick' ? 'surface' : 'deep', this.breadth);
    const steps = this.template !== null ? this.openSteps : base.steps;
    const typed = this.budgetValue();
    if (typed !== undefined && typed > 0) {
      const seconds = typed * 60;
      return {
        steps: steps,
        budgetSeconds: seconds,
        perStepSeconds: allocateBudget(steps, seconds),
        depth: base.depth,
        breadth: base.breadth,
        loweredByBody: base.loweredByBody
      };
    }
    if (this.template !== null) {
      return {
        steps: steps,
        budgetSeconds: this.template.budgetSeconds,
        perStepSeconds: allocateBudget(steps, this.template.budgetSeconds),
        depth: base.depth,
        breadth: base.breadth,
        loweredByBody: base.loweredByBody
      };
    }
    return base;
  }

  /** This step's share of the plan actually in force, in seconds. */
  private stepShareSeconds(): number {
    const plan = this.runPlan();
    const index = plan.steps.indexOf(this.activeZone);
    if (index < 0 || index >= plan.perStepSeconds.length) {
      return 0;
    }
    return plan.perStepSeconds[index];
  }

  @Builder
  runHeader() {
    RunHeader({
      situation: this.situation,
      depth: this.depth === 'quick' ? 'surface' : 'deep',
      breadth: this.breadth,
      elapsedSeconds: this.runElapsed,
      budgetSeconds: this.runPlan().budgetSeconds,
      remaining: budgetRemaining(this.runElapsed, this.runPlan().budgetSeconds),
      stepShareSeconds: this.stepShareSeconds(),
      stepElapsedSeconds: stepDwellSeconds(this.runPath, this.activeZone, this.runElapsed),
      loweredByBody: this.runPlan().loweredByBody,
      idPrefix: 'review_run',
      showTimer: this.showTimer,
      paused: this.stopCause === 'pause',
      onSituation: (value: Situation) => {
        this.situation = value;
        this.persistDraft();
      },
      onTerminate: () => {
        this.terminateRun();
      },
      onRest: () => {
        this.restRun();
      },
      onResume: () => {
        this.resumeRun();
      }
    })
  }

  /** One line on the run screen; the mode is a door the author may open at any step. */
  @Builder
  noReasonEntry() {
    Text('今天不讲道理')
      .id('run.noreason.entry')
      .fontSize(AppTheme.font.body)
      .fontWeight(FONT_WEIGHT.body)
      .fontColor(AppTheme.color.inkQuiet)
      .textAlign(TextAlign.Center)
      .width('100%')
      .constraintSize({ minHeight: AppTheme.spacing.touch })
      .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16 })
      .accessibilityText('今天不讲道理')
      .onClick(() => {
        this.enterNoReason();
      })
  }

  /** Resting stops the clock and keeps everything written; the run has not ended. */
  private restRun(): void {
    this.runStopped = true;
    this.stopCause = 'pause';
  }

  /** Ending a run deliberately gives the same close feedback as saving it. */
  private async terminateRun(): Promise<void> {
    this.runStopped = true;
    this.stopCause = 'none';
    this.terminateOpen = true;
    await sealFeedback(ritualMotion(reduceMotionOn(), 'close').haptics);
  }

  private resumeRun(): void {
    this.runStopped = false;
    this.stopCause = 'none';
  }

  /** One check after the run. Three questions, any may stay empty, the whole thing skippable. */
  @Builder
  metaPanel() {
    if (this.metaOpen) {
      SectionCard({ contentPadding: AppTheme.spacing.s16 }) {
        Column({ space: AppTheme.spacing.s8 }) {
          Text('这次的元检查')
            .fontSize(AppTheme.font.bodyStrong)
            .fontColor(AppTheme.color.text)
            .width('100%')
          ForEach(META_QUESTIONS, (question: string, index: number) => {
            Column({ space: AppTheme.spacing.s4 }) {
              Text(question)
                .fontSize(AppTheme.font.body)
                .fontColor(AppTheme.color.textSecondary)
                .width('100%')
              TextInput({ text: this.metaAnswers[index] })
                .id(`review_meta_${index}`)
                .fontSize(AppTheme.font.caption)
                .padding(AppTheme.spacing.s8)
                .backgroundColor(AppTheme.color.surfaceAlt)
                .borderRadius(AppTheme.radius.sm)
                .onChange((value: string) => {
                  const next = this.metaAnswers.slice();
                  next[index] = value;
                  this.metaAnswers = next;
                })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }, (question: string) => question)
          Row({ space: AppTheme.spacing.s8 }) {
      TextButton({
        label: '记下',
        buttonId: 'review_meta_save',
        emphasized: true,
        onTap: () => {
                this.finishMeta(false);
              }
            })
            TextButton({
              label: '整体跳过',
              buttonId: 'review_meta_skip',
              muted: true,
              onTap: () => {
                this.finishMeta(true);
              }
            })
          }
          .width('100%')
          Text('完成一次运行不会自动再开一轮监控。')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
  }

  private appendReasonReady(): boolean {
    return this.endReason.trim().length > 0;
  }

  /** The budget-exhausted sheet: save what is written, drop the run, or add one more stretch. */
  @Builder
  terminatePanel() {
    Column({ space: AppTheme.spacing.s8 }) {
      Text('够了。')
        .id('review_run_sheet.title')
        .fontSize(AppTheme.font.title)
        .fontWeight(FONT_WEIGHT.title)
        .lineHeight(LINE_HEIGHT.title)
        .fontColor(AppTheme.color.ink)
        .width('100%')
      Text(`已投入 ${Math.floor(this.runElapsed / 60)} 分 ${this.runElapsed % 60} 秒。` +
        '保存现在写下的，放下这次，或者写一句理由再追加一次。')
        .fontSize(AppTheme.font.note)
        .fontWeight(FONT_WEIGHT.note)
        .lineHeight(roleLineHeight('note'))
        .fontColor(AppTheme.color.inkQuiet)
        .width('100%')
      TextInput({ text: this.endReason, placeholder: '追加一次的理由' })
        .id('review_run_reason')
        .fontSize(AppTheme.font.body)
        .padding(AppTheme.spacing.s10)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          this.endReason = value;
        })
      if (!this.appendReasonReady()) {
        Text('追加一次要写一句理由。')
          .id('review_run_extend_reason')
          .fontSize(AppTheme.font.note)
          .fontWeight(FONT_WEIGHT.note)
          .lineHeight(roleLineHeight('note'))
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
      }
      Grid() {
        GridItem() {
          Text('保存现有')
            .id('review_run_save')
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.onPrimary)
            .textAlign(TextAlign.Center)
            .height(AppTheme.spacing.touch)
            .width('100%')
            .backgroundColor(AppTheme.color.primary)
            .borderRadius(AppTheme.radius.control)
            .accessibilityText('保存现有')
            .onClick(() => {
              this.complete();
            })
        }
        GridItem() {
          Text('舍弃')
            .id('review_run_discard')
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.inkQuiet)
            .textAlign(TextAlign.Center)
            .height(AppTheme.spacing.touch)
            .width('100%')
            .accessibilityText('舍弃')
            .onClick(() => {
              this.discardRun();
            })
        }
        GridItem() {
          Text('追加一次')
            .id('review_run_extend')
            .fontSize(AppTheme.font.body)
            .fontColor(this.appendReasonReady() ? AppTheme.color.ink : AppTheme.color.inkFaint)
            .textAlign(TextAlign.Center)
            .height(AppTheme.spacing.touch)
            .width('100%')
            .border({ width: 1, color: this.appendReasonReady() ? AppTheme.color.ink : AppTheme.color.border })
            .borderRadius(AppTheme.radius.control)
            .enabled(this.appendReasonReady())
            .accessibilityText('追加一次')
            .onClick(() => {
              this.extendRun();
            })
        }
      }
      .columnsTemplate('1fr 1fr 1fr')
      .columnsGap(AppTheme.spacing.s8)
      .width('100%')
      .height(AppTheme.spacing.touch)
      Text('舍弃不是失败：投入时长与原因会留在记录里，不再出现在待办。')
        .fontSize(AppTheme.font.note)
        .fontWeight(FONT_WEIGHT.note)
        .lineHeight(roleLineHeight('note'))
        .fontColor(AppTheme.color.inkQuiet)
        .width('100%')
    }
    .width('100%')
    .padding(AppTheme.spacing.s24)
    .backgroundColor(sheetHex())
    .borderRadius({ topLeft: AppTheme.radius.sheet, topRight: AppTheme.radius.sheet })
    .alignItems(HorizontalAlign.Start)
  }

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.loadPreview();
      return;
    }
    const settingsStore = await SettingsStore.open(hostContext);
    const settings = await settingsStore.load();
    this.monitorPaused = settings.monitorPaused;
    this.subtractionDemo = settings.subtractionDemo;
    this.bodyLevel = settings.defaultLevel;
    try {
      this.service = await ReviewService.open(hostContext);
      this.draftStore = await ReviewDraftStore.open(hostContext);
      try {
        this.claimService = await ClaimService.open(hostContext);
        this.modelService = await ModelService.open(hostContext);
        this.evidenceItemDao = new EvidenceItemDao(await DbHelper.init(hostContext));
      } catch (error) {
        this.claimService = null;
        this.modelService = null;
        this.evidenceItemDao = null;
      }
      this.stats = await this.service.loadStats(this.period);
      this.anchors = await this.service.loadAnchors(3);
      this.selectedAnchorIds = [];
      this.syncAnchorCitations();
      this.materials = await this.service.recentMaterials(50);
      try {
        this.decisions = await this.service.recentDecisions(20);
      } catch (error) {
        this.decisions = [];
      }
      try {
        const relationService = await RelationService.open(hostContext);
        this.relations = await relationService.list(null);
      } catch (error) {
        this.relations = [];
      }
      try {
        const planService = await PlanService.open(hostContext);
        const primary = await planService.primaryPlan();
        if (primary !== null) {
          const node = await planService.currentNode(primary.id);
          if (node !== null) {
            const items = await planService.listItems(node.id);
            this.planItems = items.filter((item: PlanItem) => !item.done);
          }
        }
      } catch (error) {
        this.planItems = [];
      }
      const draft = await this.draftStore.loadFor(this.period, this.planNodeId);
      if (draft !== null) {
        this.facts = draft.facts;
        this.interpretation = draft.interpretation;
        this.contradiction = draft.contradiction;
        this.action = draft.action;
        if (draft.payload !== undefined) {
          this.zoneScene = draft.payload.scene;
          this.zoneModel = draft.payload.model;
          this.zoneRelation = draft.payload.relation;
          this.zoneEvidence = draft.payload.evidence;
          this.zoneCost = draft.payload.cost;
          this.zoneRevision = draft.payload.revision;
          this.evidenceDrafts = (draft.payload.evidenceDrafts ?? []).slice();
          this.costDrafts = (draft.payload.costDrafts ?? []).slice();
          this.decisionIds = (draft.payload.decisionIds ?? []).slice();
          this.standing = draft.payload.standing ?? 'decided';
          const decisionDraft = draft.payload.decisionDraft;
          if (decisionDraft !== undefined) {
            this.decisionType = decisionDraft.type;
            this.decisionReason = decisionDraft.reason;
            this.decisionAction = decisionDraft.action ?? '';
            this.decisionCommitment = decisionDraft.commitment ?? '';
            this.decisionRelationId = decisionDraft.relationId ?? '';
            this.decisionOutcome = decisionDraft.outcome ?? '';
            this.decisionReviewAt = decisionDraft.reviewAt ?? '';
            this.decisionParticipation = decisionDraft.participationMode ?? '';
            this.planItemId = decisionDraft.planItemId ?? '';
          }
          this.motivation = draft.payload.motivation ?? '';
          this.depth = draft.payload.depth ?? 'normal';
          this.timeBudgetText = draft.payload.timeBudget !== undefined ? String(draft.payload.timeBudget) : '';
          this.claimDraft = draft.payload.claimDraft ?? null;
          if (this.claimDraft !== null && this.evidenceItemDao !== null) {
            try {
              this.claimEvidence = await this.evidenceItemDao.queryByTarget('claim', this.claimDraft.id);
            } catch (error) {
              this.claimEvidence = [];
            }
          }
          if (draft.payload.precision !== undefined) {
            this.precision = draft.payload.precision;
          }
          if (this.claimDraft !== null && this.claimDraft.modelId.length > 0 && this.modelService !== null) {
            try {
              this.claimModel = await this.modelService.find(this.claimDraft.modelId);
            } catch (error) {
              this.claimModel = null;
            }
          }
        }
        if (draft.anchorIds.length > 0) {
          this.selectedAnchorIds = draft.anchorIds.slice();
          this.anchorCitations = draft.payload !== undefined ?
            (draft.payload.anchorCitations ?? []).slice() : [];
          this.syncAnchorCitations();
        }
        if (draft.materialIds !== undefined && draft.materialIds.length > 0) {
          this.selectedMaterialIds = draft.materialIds.slice();
        }
      }
      await this.applyInternalizationDefaults(hostContext);
      this.applyStartZone();
      this.loadFailed = false;
      this.isLoading = false;
      this.applyWalkSample();
    } catch (error) {
      this.loadFailed = true;
      this.isLoading = false;
      this.applyWalkSample();
    }
  }

  /** A failed draft read leaves the run and whatever was written in place; this reads again. */
  private retryLoad(): void {
    this.loadFailed = false;
    this.isLoading = true;
    this.load();
  }

  /** Fills the synthetic scene once, only when this run has not written a scene yet. */
  private applyWalkSample(): void {
    if (!this.walkSample || this.zoneScene.trim().length > 0 || this.walkScene.trim().length === 0) {
      return;
    }
    this.zoneScene = this.walkScene;
    const materialId = this.walkMaterialId;
    const known = this.materials.some((item: ExperienceMaterial) => item.id === materialId);
    if (materialId.length > 0 && known && !this.selectedMaterialIds.includes(materialId)) {
      this.selectedMaterialIds = this.selectedMaterialIds.concat([materialId]);
    }
    this.persistDraft();
  }

  private currentPayload(): ReviewPayload {
    return {
      scene: this.zoneScene,
      model: this.zoneModel,
      relation: this.zoneRelation,
      evidence: this.zoneEvidence,
      cost: this.zoneCost,
      revision: this.zoneRevision,
      decisionIds: this.uniqueDecisionIds(),
      evidenceDrafts: this.evidenceDrafts.slice(),
      costDrafts: this.costDrafts.slice(),
      decisionDraft: this.currentDecisionDraft(),
      motivation: this.motivation === '' ? undefined : this.motivation,
      depth: this.depth,
      timeBudget: this.budgetValue(),
      anchorCitations: this.anchorCitations.slice(),
      standing: this.standing,
      claimDraft: this.claimDraft ?? undefined,
      precision: this.precision
    };
  }

  private budgetValue(): number | undefined {
    const value = Number(this.timeBudgetText.trim());
    return Number.isFinite(value) && value > 0 ? Math.round(value) : undefined;
  }

  private currentDecisionDraft(): DecisionDraft | undefined {
    if (this.standing !== 'decided' || this.decisionType === null) {
      return undefined;
    }
    return {
      type: this.decisionType,
      reason: this.decisionReason,
      action: this.decisionAction,
      commitment: this.decisionCommitment,
      relationId: this.decisionRelationId,
      planItemId: this.planItemId,
      outcome: this.decisionOutcome,
      reviewAt: this.decisionReviewAt,
      participationMode: this.decisionParticipation
    };
  }

  private decisionError(): string {
    if (this.standing !== 'decided' || this.decisionType === null) {
      return '';
    }
    if (this.decisionReason.trim().length === 0) {
      return '填写决定原因后再保存';
    }
    if (this.decisionType === 'joint' && this.decisionRelationId.length === 0) {
      return '共同实践要选一条关系';
    }
    const reviewAt = this.decisionReviewAt.trim();
    if (reviewAt.length > 0 && !isPlanDate(reviewAt)) {
      return '回看日期格式应为 YYYY-MM-DD';
    }
    return '';
  }

  private selectDecisionType(type: DecisionRecordType): void {
    this.decisionType = type;
    if (type !== 'joint') {
      this.decisionRelationId = '';
      this.decisionOutcome = '';
      this.decisionParticipation = '';
    }
    if (type !== 'joint' && type !== 'switch') {
      this.decisionReviewAt = '';
    }
    this.persistDraft();
  }

  private updateDecisionReason(value: string): void {
    this.decisionReason = value;
    this.persistDraft();
  }

  private updateDecisionAction(value: string): void {
    this.decisionAction = value;
    this.persistDraft();
  }

  private updateDecisionCommitment(value: string): void {
    this.decisionCommitment = value;
    this.persistDraft();
  }

  private updateDecisionRelation(id: string): void {
    this.decisionRelationId = id;
    this.persistDraft();
  }

  private updateDecisionOutcome(value: string): void {
    this.decisionOutcome = value;
    this.persistDraft();
  }

  private updateDecisionReviewAt(value: string): void {
    this.decisionReviewAt = value;
    this.persistDraft();
  }

  /** Picks one plan item, or clears it when the same item is tapped again. */
  private togglePlanItem(id: string): void {
    this.planItemId = this.planItemId === id ? '' : id;
    this.persistDraft();
  }

  private actionHint(): string {
    return this.decisionType === 'pause' || this.decisionType === 'discard' ||
      this.decisionType === 'exit' ? '可留空' : '下一步具体做什么';
  }

  /** Drops repeated decision ids while keeping the order they were picked in. */
  private uniqueDecisionIds(): string[] {
    const result: string[] = [];
    for (const id of this.decisionIds) {
      if (!result.includes(id)) {
        result.push(id);
      }
    }
    return result;
  }

  private buildDraft(): ReviewDraft {
    return {
      facts: this.facts,
      interpretation: this.interpretation,
      contradiction: this.contradiction,
      action: this.action,
      payload: this.currentPayload(),
      materialIds: this.selectedMaterialIds.slice(),
      anchorIds: this.selectedAnchorIds.slice(),
      planId: this.planId,
      planNodeId: this.planNodeId
    };
  }

  /** Which question the app put in front of the author, so repeats can be counted later. */
  private recordPromptAsk(promptKey: string): void {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.isPreview) {
      return;
    }
    MetaMetricsService.open(hostContext).then((service: MetaMetricsService) => {
      return service.recordAsk(promptKey);
    }).catch((error: Error) => {
      // A failed ask record never blocks the run; the next panel render tries again.
      hilog.error(DOMAIN, TAG, 'record prompt ask failed: %{private}s', error.message);
    });
  }

  /**
   * When every comparable quantity fell and the author still revises notes, this run opens
   * smaller: no default prompt, the scene zone alone. A saved template always wins.
   */
  private async applyInternalizationDefaults(hostContext: common.Context): Promise<void> {
    if (this.template !== null) {
      return;
    }
    try {
      const metrics = await MetaMetricsService.open(hostContext);
      const readout = await metrics.readTrend();
      if (!readout.reduceDefaults) {
        return;
      }
      const reduced = reducedDefaults();
      this.promptVisible = reduced.promptVisible;
      this.openSteps = reduced.openSteps;
      this.activeZone = this.openSteps[0];
    } catch (error) {
      // Reduced defaults are an option, never a gate; a failed read keeps the full default.
    }
  }

  /** An explicit tap on a closed zone opens it; reduced defaults never block writing. */
  private openStep(index: number): void {
    this.openSteps = openZone(this.openSteps, index);
    this.selectStep(index);
  }

  private persistDraft(): void {
    if (this.draftStore === null) {
      return;
    }
    const draft: ReviewDraft = this.buildDraft();
    this.draftStore.saveFor(this.period, this.planNodeId, draft).catch(() => {
    });
    this.syncClaim();
  }

  /** Waits for the draft write before leaving; false when the store cannot take it. */
  private async persistDraftNow(): Promise<boolean> {
    if (this.draftStore === null) {
      return true;
    }
    try {
      await this.draftStore.saveFor(this.period, this.planNodeId, this.buildDraft());
      return true;
    } catch (error) {
      return false;
    }
  }

  /** Draft first, then no-reason mode plus silent monitoring, then the quiet room. */
  private async enterNoReason(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    this.syncClaim();
    const saved = await this.persistDraftNow();
    if (!saved) {
      showFeedback(this.getUIContext(), '草稿保存失败，未离开');
      return;
    }
    try {
      const store = await MetaStateStore.open(context);
      const next = noReasonTransition();
      await store.setNoReasonMode(next.noReasonMode);
      await store.setMonitorLevel(next.monitorLevel);
      this.onOpenRoute(ROUTES.QUIET_ROOM);
    } catch (error) {
      showFeedback(this.getUIContext(), '切换失败，留在当前步');
    }
  }

  /**
   * The claim is saved as its own row the moment it has text; the review draft only points
   * at it. Its evidence is then read back from the claim, so the strength panel and the
   * prediction detail page compute from the same rows. A failed write keeps the draft text.
   */
  private syncClaim(): void {
    const claim = this.claimDraft;
    if (claim === null || this.claimService === null) {
      return;
    }
    const service = this.claimService;
    const text = claim.text.trim();
    if (text.length === 0) {
      return;
    }
    if (claim.originId.length > 0) {
      service.save(claim).then(() => {
        return this.reloadClaimEvidence(claim.id);
      }).catch(() => {
      });
      return;
    }
    service.saveOrNull(claim).then(() => {
      return this.reloadClaimEvidence(claim.id);
    }).catch(() => {
    });
  }

  /** Re-reads the evidence rows hanging on this claim; they feed the strength computation. */
  private async reloadClaimEvidence(claimId: string): Promise<void> {
    if (this.claimService === null) {
      return;
    }
    try {
      this.claimEvidence = await this.claimService.evidenceFor(claimId);
      this.claimRevision += 1;
    } catch (error) {
      this.claimEvidence = [];
    }
  }

  private loadPreview(): void {
    this.isPreview = true;
    this.stats = PREVIEW_REVIEW_STATS;
    this.anchors = PREVIEW_ANCHORS.slice(0, 3);
    this.selectedAnchorIds = this.anchors.map((anchor: Anchor) => anchor.id);
    this.relations = PREVIEW_RELATION_ITEMS.slice();
    this.isLoading = false;
  }

  private zoneText(index: number): string {
    if (index === 0) {
      return this.zoneScene;
    }
    if (index === 1) {
      return this.zoneRelation;
    }
    if (index === 2) {
      return this.zoneModel;
    }
    if (index === 3) {
      return this.zoneEvidence;
    }
    if (index === 4) {
      return this.zoneCost;
    }
    return this.zoneRevision;
  }

  private updateZone(index: number, value: string): void {
    if (index === 0) {
      this.zoneScene = value;
    } else if (index === 1) {
      this.zoneRelation = value;
    } else if (index === 2) {
      this.zoneModel = value;
    } else if (index === 3) {
      this.zoneEvidence = value;
    } else if (index === 4) {
      this.zoneCost = value;
    } else {
      this.zoneRevision = value;
    }
    this.persistDraft();
  }

  /** Brings the freshly shown step back to the top of the scroll area. */
  private scrollToTop(): void {
    this.scroller.scrollTo({
      xOffset: 0,
      yOffset: 0,
      animation: { duration: 240, curve: Curve.EaseOut }
    });
  }

  /** Folds one navigation event into the path and moves the interface to the resulting step. */
  private applyPathEvent(event: RunPathEvent): void {
    const state = reduceRunPath(this.runPath, event);
    this.runPath = state.path;
    this.activeZone = state.activeStep;
  }

  /** An explicit user move: a rail click, next, previous or fold-back. */
  private selectStep(index: number): void {
    this.applyPathEvent({ kind: 'select', step: index, atSecond: this.runElapsed, openSteps: this.openSteps });
    this.hintsOpen = false;
    this.scrollToTop();
  }

  /** An app-driven correction such as the save gate restoring the scene; the path stays as walked. */
  private revealStep(index: number): void {
    this.applyPathEvent({ kind: 'reveal', step: index, atSecond: this.runElapsed, openSteps: this.openSteps });
    this.scrollToTop();
  }

  /** The next key disables on the last open step so it can never produce an out-of-range step. */
  private nextStepEnabled(): boolean {
    return nextOpenStep(this.openSteps, this.activeZone) !== null;
  }

  private goNextStep(): void {
    const next = nextOpenStep(this.openSteps, this.activeZone);
    if (next !== null) {
      this.selectStep(next);
    }
  }

  /** The one step the bottom entry can fold back to; absent on the first open step. */
  private previousStep(): number | null {
    return previousOpenStep(this.openSteps, this.activeZone);
  }

  private currentSheet(): RunSheetKind | null {
    if (this.evidenceSheetVisible) {
      return 'evidence';
    }
    if (this.costSheetVisible) {
      return 'cost';
    }
    if (this.anchorSheetVisible) {
      return 'anchor';
    }
    if (this.otherSheetVisible) {
      return 'other';
    }
    if (this.actSheetVisible) {
      return 'act';
    }
    if (this.materialSheetVisible) {
      return 'material';
    }
    if (this.moreSheetVisible) {
      return 'more';
    }
    return null;
  }

  /** Opens the requested sheet and closes any other; the drafts and the current step stay untouched. */
  private requestSheet(kind: RunSheetKind | null): void {
    const next = nextSheet(this.currentSheet(), kind);
    this.evidenceSheetVisible = next === 'evidence';
    this.costSheetVisible = next === 'cost';
    this.anchorSheetVisible = next === 'anchor';
    this.otherSheetVisible = next === 'other';
    this.actSheetVisible = next === 'act';
    this.materialSheetVisible = next === 'material';
    this.moreSheetVisible = next === 'more';
    if (next === 'other') {
      this.loadSheetOther();
    }
  }

  /** Loads the cited other, or the first recorded one, so the reply sheet has a target. */
  private async loadSheetOther(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.isPreview) {
      this.sheetOther = null;
      return;
    }
    try {
      const service = await OtherService.open(hostContext);
      const others = await service.list();
      const cited = this.citedOtherId();
      const match = others.find((item: Other): boolean => item.id === cited);
      this.sheetOther = match !== undefined ? match : (others.length > 0 ? others[0] : null);
    } catch (error) {
      this.sheetOther = null;
    }
  }

  private closedPath(): RunPathStep[] {
    return closeRunPath(this.runPath, this.runElapsed);
  }

  private async recordRun(exit: RunExit, reviewId: string, reason: string): Promise<void> {
    // The stop cause is read once here, so the post-run check cannot change how this run ended.
    const endKind = endKindFor(exit, this.stopCause);
    if (endKind === null) {
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.isPreview) {
      if (this.afterMeta === 'restart') {
        this.afterMeta = 'none';
        this.restart();
      }
      return;
    }
    const plan = this.runPlan();
    const now = Date.now();
    const run: Run = runOutcomeFor(endKind, reviewId, reason, this.runElapsed, this.closedPath(),
      this.runExtensions, this.standing, this.decisionType);
    run.id = `run_${now}`;
    run.period = this.period;
    run.createdAt = now;
    run.situation = this.situation;
    run.depth = plan.depth;
    run.breadth = plan.breadth;
    run.budgetSeconds = plan.budgetSeconds;
    this.lastRun = run;
    // The post-run check is part of the same run; the record is written once it is over.
    this.pendingRun = run;
    this.metaAnswers = ['', '', ''];
    this.metaStartedAt = Date.now();
    this.metaOpen = true;
  }

  /** One check after the run, skippable as a whole; it never opens another round. */
  private async finishMeta(skipped: boolean): Promise<void> {
    const run = this.pendingRun;
    this.metaOpen = false;
    this.pendingRun = null;
    if (run !== null) {
      const outcome = metaOutcome(skipped, this.metaStartedAt, Date.now(), this.metaAnswers);
      run.metaSkipped = outcome.metaSkipped;
      run.metaSeconds = outcome.metaSeconds;
      run.metaAnswers = outcome.metaAnswers;
      const hostContext = this.getUIContext().getHostContext();
      if (hostContext !== undefined) {
        try {
          const service = await RunService.open(hostContext);
          await service.record(run);
        } catch (error) {
          // A failed run record never blocks the review itself from being saved.
        }
      }
    }
    if (this.afterMeta === 'restart') {
      this.afterMeta = 'none';
      this.restart();
    }
  }

  private async discardRun(): Promise<void> {
    this.afterMeta = 'restart';
    await this.recordRun('discard', '', this.endReason.trim());
    this.terminateOpen = false;
    this.runStopped = true;
    this.endReason = '';
    await sealFeedback(ritualMotion(reduceMotionOn(), 'close').haptics);
    showFeedback(this.getUIContext(), '放下了。');
  }

  private extendRun(): void {
    const outcome = runExtensionFor(this.runExtensions, this.runElapsed, this.endReason);
    if (!outcome.accepted) {
      showFeedback(this.getUIContext(), outcome.notice);
      return;
    }
    this.runExtensions = outcome.extensions;
    this.endReason = '';
    this.runStopped = false;
    this.stopCause = 'none';
    this.terminateOpen = false;
  }

  private appendRelation(text: string): void {
    const current = this.zoneRelation.trim();
    this.zoneRelation = current.length > 0 ? `${current}\n${text}` : text;
    this.persistDraft();
  }

  private savedSummary(): string {
    if (this.zoneRevision.trim().length > 0) {
      return this.zoneRevision;
    }
    if (this.zoneScene.trim().length > 0) {
      return this.zoneScene;
    }
    return this.action;
  }

  private isAnchorSelected(id: string): boolean {
    return this.selectedAnchorIds.includes(id);
  }

  private toggleAnchor(id: string): void {
    if (this.isAnchorSelected(id)) {
      this.selectedAnchorIds = this.selectedAnchorIds.filter((item: string) => item !== id);
    } else {
      this.selectedAnchorIds = this.selectedAnchorIds.concat([id]);
    }
    this.syncAnchorCitations();
    this.persistDraft();
  }

  private syncAnchorCitations(): void {
    const next: AnchorCitation[] = [];
    for (const id of this.selectedAnchorIds) {
      const existing = this.anchorCitations.find((item: AnchorCitation) => item.anchorId === id);
      next.push({
        anchorId: id,
        reason: existing !== undefined ? existing.reason : '',
        supports: existing !== undefined ? (existing.supports ?? '') : '',
        limits: existing !== undefined ? (existing.limits ?? '') : '',
        notApplicable: existing !== undefined ? (existing.notApplicable ?? '') : ''
      });
    }
    this.anchorCitations = next;
  }

  private reasonOf(id: string): string {
    const existing = this.anchorCitations.find((item: AnchorCitation) => item.anchorId === id);
    return existing !== undefined ? existing.reason : '';
  }

  private supportsOf(id: string): string {
    const existing = this.anchorCitations.find((item: AnchorCitation) => item.anchorId === id);
    return existing !== undefined ? (existing.supports ?? '') : '';
  }

  private limitsOf(id: string): string {
    const existing = this.anchorCitations.find((item: AnchorCitation) => item.anchorId === id);
    return existing !== undefined ? (existing.limits ?? '') : '';
  }

  private notApplicableOf(id: string): string {
    const existing = this.anchorCitations.find((item: AnchorCitation) => item.anchorId === id);
    return existing !== undefined ? (existing.notApplicable ?? '') : '';
  }

  private updateAnchorField(id: string, field: 'reason' | 'supports' | 'limits' | 'notApplicable',
    value: string): void {
    const next: AnchorCitation[] = [];
    for (const citation of this.anchorCitations) {
      if (citation.anchorId !== id) {
        next.push(citation);
        continue;
      }
      next.push({
        anchorId: id,
        reason: field === 'reason' ? value : citation.reason,
        supports: field === 'supports' ? value : (citation.supports ?? ''),
        limits: field === 'limits' ? value : (citation.limits ?? ''),
        notApplicable: field === 'notApplicable' ? value : (citation.notApplicable ?? '')
      });
    }
    this.anchorCitations = next;
    this.persistDraft();
  }

  private updateAnchorReason(id: string, value: string): void {
    this.updateAnchorField(id, 'reason', value);
  }

  private toggleMaterial(id: string): void {
    if (this.selectedMaterialIds.includes(id)) {
      this.selectedMaterialIds = this.selectedMaterialIds.filter((item: string) => item !== id);
    } else {
      this.selectedMaterialIds = this.selectedMaterialIds.concat([id]);
    }
    this.persistDraft();
  }

  /** Relation rows cited by the selected `relation:` materials. */
  private selectedRelationMaterials(): RelationListItem[] {
    const ids: string[] = [];
    for (const id of this.selectedMaterialIds) {
      if (id.startsWith('relation:')) {
        ids.push(id.substring('relation:'.length));
      }
    }
    return this.relations.filter((item: RelationListItem) => ids.includes(item.id));
  }

  /** True when any selected material comes from a relation. */
  private hasRelationMaterial(): boolean {
    return this.selectedMaterialIds.some((id: string) => id.startsWith('relation:'));
  }

  /** True when any cited relation forbids motive, personality or outcome analysis. */
  private relationForbids(): boolean {
    const rows = this.selectedRelationMaterials();
    const ids = this.selectedMaterialIds.filter((id: string) => id.startsWith('relation:'));
    return rows.length < ids.length || rows.some((item: RelationListItem) => item.forbidAnalysis);
  }

  /** First cited relation id; the panel shows it as the binding. */
  private relationHintId(): string {
    const rows = this.selectedRelationMaterials();
    return rows.length > 0 ? rows[0].id : '';
  }

  /** Strictest level among every cited material and relation; a missing source reads as sealed. */
  private citedFloorLevel(): SecurityLevel {
    const levels: SecurityLevel[] = [];
    this.selectedMaterialIds.forEach((id: string) => {
      if (id.startsWith('relation:')) {
        const relationId = id.slice('relation:'.length);
        const row = this.relations.find((item: RelationListItem): boolean => item.id === relationId);
        levels.push(row === undefined ? SecurityLevel.SEALED : row.level);
        return;
      }
      const material = this.materials.find((item: ExperienceMaterial): boolean => item.id === id);
      levels.push(material === undefined ? SecurityLevel.SEALED : material.level);
    });
    return strictestSecurityLevel(levels, SecurityLevel.ANALYZABLE);
  }

  private isDecisionSelected(id: string): boolean {
    return this.decisionIds.includes(id);
  }

  private toggleDecision(id: string): void {
    if (this.isDecisionSelected(id)) {
      this.decisionIds = this.decisionIds.filter((item: string) => item !== id);
    } else {
      this.decisionIds = this.decisionIds.concat([id]);
    }
    this.persistDraft();
  }

  private replaceEvidence(index: number, draft: EvidenceDraft): void {
    const next: EvidenceDraft[] = this.evidenceDrafts.slice();
    next[index] = draft;
    this.evidenceDrafts = next;
    this.persistDraft();
    this.attachEvidenceRow();
  }

  /**
   * Materials hang on the claim, not only on the review. Writing a material row whose
   * target is the claim makes the strength panel read the same rows a prediction reads;
   * the claim itself is created lazily, and a missing store leaves the draft untouched.
   */
  private attachEvidenceRow(): void {
    const claim = this.claimDraft;
    if (claim === null || this.evidenceItemDao === null) {
      return;
    }
    this.writeClaimEvidence(claim.id);
  }

  /** Rewrites the claim's material rows from the drafts; one row per non-empty note. */
  private writeClaimEvidence(claimId: string): void {
    const dao = this.evidenceItemDao;
    if (dao === null) {
      return;
    }
    const claim = this.claimDraft;
    const now = Date.now();
    const rows: EvidenceItem[] = [];
    for (let index = 0; index < this.evidenceDrafts.length; index += 1) {
      const draft = this.evidenceDrafts[index];
      if (draft.note.trim().length === 0) {
        continue;
      }
      rows.push({
        id: `${claimId}_ev_${index}`,
        targetType: 'claim',
        targetId: claimId,
        sourceType: draft.sourceType,
        note: draft.note.trim(),
        effect: draft.effect,
        level: claim?.level ?? SecurityLevel.LOCAL_ONLY,
        zone: 0,
        createdAt: now + index
      });
    }
    dao.deleteByTarget('claim', claimId).then(() => {
      let pending: Promise<number> = Promise.resolve<number>(0);
      for (const row of rows) {
        pending = pending.then((): Promise<number> => dao.insert(row));
      }
      return pending;
    }).then(() => {
      return this.reloadClaimEvidence(claimId);
    }).catch(() => {
    });
  }

  private updateEvidenceSource(index: number, sourceType: EvidenceSource): void {
    const current: EvidenceDraft = this.evidenceDrafts[index];
    const updated: EvidenceDraft = {
      sourceType: sourceType,
      note: current.note,
      effect: current.effect
    };
    this.replaceEvidence(index, updated);
  }

  private updateEvidenceNote(index: number, note: string): void {
    const current: EvidenceDraft = this.evidenceDrafts[index];
    const updated: EvidenceDraft = {
      sourceType: current.sourceType,
      note: note,
      effect: current.effect
    };
    this.replaceEvidence(index, updated);
  }

  private updateEvidenceEffect(index: number, effect: EvidenceEffect): void {
    const current: EvidenceDraft = this.evidenceDrafts[index];
    const updated: EvidenceDraft = {
      sourceType: current.sourceType,
      note: current.note,
      effect: effect
    };
    this.replaceEvidence(index, updated);
  }

  private addEvidence(): void {
    const blank: EvidenceDraft = { sourceType: 'practice', note: '', effect: 'unclear' };
    this.evidenceDrafts = this.evidenceDrafts.concat([blank]);
    this.evidenceRevision += 1;
    this.persistDraft();
  }

  /** Cycles the material's source in the evidence order; the class drives the cap. */
  private cycleEvidenceSource(index: number): void {
    const order: EvidenceSource[] = ['practice', 'other_person', 'body', 'time', 'book', 'public', 'self_model'];
    const current = order.indexOf(this.evidenceDrafts[index].sourceType);
    this.updateEvidenceSource(index, order[(current + 1) % order.length]);
  }

  private cycleEvidenceEffect(index: number): void {
    const current = this.evidenceDrafts[index].effect;
    const next: EvidenceEffect = current === 'supports' ? 'challenges' :
      current === 'challenges' ? 'unclear' : 'supports';
    this.updateEvidenceEffect(index, next);
  }

  private removeEvidence(index: number): void {
    this.evidenceDrafts = this.evidenceDrafts.filter((draft: EvidenceDraft, itemIndex: number) => itemIndex !== index);
    this.evidenceRevision += 1;
    this.persistDraft();
    if (this.claimDraft !== null) {
      this.writeClaimEvidence(this.claimDraft.id);
    }
  }

  private replaceCost(index: number, draft: CostDraft): void {
    const next: CostDraft[] = this.costDrafts.slice();
    next[index] = draft;
    this.costDrafts = next;
    this.persistDraft();
  }

  private updateCostDimension(index: number, dimension: CostDimension): void {
    const current: CostDraft = this.costDrafts[index];
    const updated: CostDraft = {
      dimension: dimension,
      text: current.text,
      bearable: current.bearable
    };
    this.replaceCost(index, updated);
  }

  private updateCostText(index: number, text: string): void {
    const current: CostDraft = this.costDrafts[index];
    const updated: CostDraft = {
      dimension: current.dimension,
      text: text,
      bearable: current.bearable
    };
    this.replaceCost(index, updated);
  }

  private updateCostBearable(index: number, bearable: boolean): void {
    const current: CostDraft = this.costDrafts[index];
    const updated: CostDraft = {
      dimension: current.dimension,
      text: current.text,
      bearable: bearable
    };
    this.replaceCost(index, updated);
  }

  private addCost(): void {
    const blank: CostDraft = { dimension: 'time', text: '', bearable: true };
    this.costDrafts = this.costDrafts.concat([blank]);
    this.costRevision += 1;
    this.persistDraft();
  }

  private removeCost(index: number): void {
    this.costDrafts = this.costDrafts.filter((draft: CostDraft, itemIndex: number) => itemIndex !== index);
    this.costRevision += 1;
    this.persistDraft();
  }

  /** The saved face closes over the form; one touch marks the boundary where the device supports it. */
  private async settleSaved(): Promise<void> {
    this.saved = true;
    this.saveFailed = false;
    await sealFeedback(ritualMotion(reduceMotionOn(), 'close').haptics);
  }

  private savedTransition(): TransitionEffect {
    const motion = ritualMotion(reduceMotionOn(), 'close');
    if (motion.durationMs === 0) {
      return TransitionEffect.IDENTITY;
    }
    return TransitionEffect.OPACITY
      .combine(TransitionEffect.scale({ x: 0.98, y: 0.98 }))
      .animation({ duration: motion.durationMs, curve: Curve.EaseOut });
  }

  private async complete(): Promise<void> {
    if (this.isSaving) {
      return;
    }
    const decisionError = this.decisionError();
    if (decisionError.length > 0) {
      this.revealStep(LAST_ZONE);
      showFeedback(this.getUIContext(), decisionError);
      return;
    }
    const gate = saveGate(this.currentPayload(), this.selectedMaterialIds);
    if (!gate.allowed) {
      this.revealStep(0);
      showFeedback(this.getUIContext(), gate.reason);
      return;
    }
    if (this.isPreview) {
      previewStore.saveReview(this.period, this.buildDraft(), this.stats.rangeLabel);
      notifyHomeRefresh();
      await this.settleSaved();
      showFeedback(this.getUIContext(), '演示模式：复盘已保存在当前会话');
      return;
    }
    if (this.service === null) {
      this.saveFailed = true;
      return;
    }
    this.isSaving = true;
    this.saveFailed = false;
    try {
      const savedId = await this.service.save(this.period, this.buildDraft(), this.stats.rangeLabel, this.planId, this.planNodeId);
      await this.recordRun('save', savedId, '');
      this.terminateOpen = false;
      if (this.draftStore !== null) {
        await this.draftStore.clearFor(this.period, this.planNodeId);
      }
      notifyHomeRefresh();
      await this.settleSaved();
      showFeedback(this.getUIContext(), '复盘已保存');
    } catch (error) {
      this.saveFailed = true;
    } finally {
      this.isSaving = false;
    }
  }

  /** The save gate also decides whether the main key can be pressed. */
  private saveAllowed(): boolean {
    return saveGate(this.currentPayload(), this.selectedMaterialIds).allowed;
  }

  /** The reason stays above the three keys while the scene is still missing. */
  private saveGateReason(): string {
    return saveGate(this.currentPayload(), this.selectedMaterialIds).reason;
  }

  private restart(): void {
    this.activeZone = 0;
    this.facts = '';
    this.interpretation = '';
    this.contradiction = '';
    this.action = '';
    this.zoneScene = '';
    this.zoneModel = '';
    this.zoneRelation = '';
    this.zoneEvidence = '';
    this.zoneCost = '';
    this.zoneRevision = '';
    this.evidenceDrafts = [];
    this.evidenceRevision += 1;
    this.costDrafts = [];
    this.costRevision += 1;
    this.decisionIds = [];
    this.anchorCitations = [];
    this.decisionType = null;
    this.decisionReason = '';
    this.decisionAction = '';
    this.decisionCommitment = '';
    this.decisionRelationId = '';
    this.decisionOutcome = '';
    this.decisionReviewAt = '';
    this.planItemId = '';
    this.motivation = '';
    this.depth = 'normal';
    this.timeBudgetText = '';
    this.saveFailed = false;
    this.saved = false;
    if (this.draftStore !== null) {
      this.draftStore.clearFor(this.period, this.planNodeId).catch(() => {
      });
    }
    this.load();
  }

  /** One fixed column of the weekly counts; the column name sits above its number. */
  @Builder
  statColumn(label: string, value: string) {
    Column({ space: 2 }) {
      Text(label)
        .fontSize(AppTheme.font.caption)
        .lineHeight(roleLineHeight('label'))
        .fontColor(AppTheme.color.textSecondary)
        .maxLines(1)
      Text(value)
        .fontSize(AppTheme.font.subtitle)
        .fontWeight(FontWeight.Medium)
        .lineHeight(roleLineHeight('body'))
        .fontColor(AppTheme.color.text)
        .maxLines(1)
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center)
  }

  /** Step name and its evidence-source colour, left; 「更多」 opens the sheet holding depth and counts. */
  @Builder
  stepCaption(index: number) {
    Row({ space: AppTheme.spacing.s6 }) {
      Circle()
        .width(6)
        .height(6)
        .fill(evidenceStyle(ZONE_SOURCES[index]).color)
      Text(ZONE_SHORT_LABELS[index])
        .id('run.step.name')
        .fontSize(AppTheme.font.caption)
        .fontWeight(FONT_WEIGHT.caption)
        .lineHeight(roleLineHeight('label'))
        .fontColor(AppTheme.color.inkQuiet)
        .layoutWeight(1)
      Text('更多')
        .id('run.more.entry')
        .fontSize(AppTheme.font.caption)
        .fontWeight(FONT_WEIGHT.caption)
        .lineHeight(roleLineHeight('label'))
        .fontColor(AppTheme.color.inkQuiet)
        .padding({ left: AppTheme.spacing.s8, right: AppTheme.spacing.s8 })
        .constraintSize({ minHeight: AppTheme.spacing.touch })
        .accessibilityText('更多')
        .onClick(() => {
          this.requestSheet('more');
        })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }

  /** Six tiled step cells; closed steps stay visible as cells marked 未开, and a tap opens one. */
  @Builder
  stepRail() {
    Grid() {
      ForEach([0, 1, 2, 3, 4, LAST_ZONE], (index: number) => {
        GridItem() {
          Column() {
            Text(this.openSteps.includes(index) ? ZONE_SHORT_LABELS[index] : '未开')
              .id(index === this.activeZone ? 'run.rail.current' : `run_rail_mark_${index}`)
              .fontSize(AppTheme.font.caption)
              .fontWeight(FONT_WEIGHT.caption)
              .lineHeight(roleLineHeight('label'))
              .fontColor(index === this.activeZone ? AppTheme.color.onPrimary :
                (this.openSteps.includes(index) ? AppTheme.color.ink : AppTheme.color.inkFaint))
              .maxLines(1)
          }
          .width('100%')
          .height(AppTheme.spacing.touch)
          .justifyContent(FlexAlign.Center)
          .backgroundColor(index === this.activeZone ? AppTheme.color.primary :
            (this.openSteps.includes(index) ? AppTheme.color.surface : AppTheme.color.page))
          .borderRadius(AppTheme.radius.sm)
          .id(`run.rail.${index}`)
          .onClick(() => {
            if (!this.openSteps.includes(index)) {
              this.openStep(index);
              return;
            }
            this.selectStep(index);
          })
        }
      }, (index: number) => `rail_${index}`)
    }
    .columnsTemplate('1fr 1fr 1fr 1fr 1fr 1fr')
    .columnsGap(AppTheme.spacing.s8)
    .rowsGap(AppTheme.spacing.s8)
    .width('100%')
    .height(64)
    .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16, top: AppTheme.spacing.s8, bottom: AppTheme.spacing.s8 })
  }

  /** The empty state lives in the placeholder: one sentence for the scene, blank allowed elsewhere. */
  private zonePlaceholder(index: number): string {
    const lead = index === 0 ? '先写看见或听见的那一句。' : '这一步可以空着。';
    return `${lead}${ZONE_PLACEHOLDERS[index]}`;
  }

  /** Guidance the current step can state; all of it waits behind 「提示」. */
  private stepHintLines(index: number): string[] {
    const lines: string[] = [ZONE_GUIDANCE[index]];
    if (index !== 3) {
      return lines;
    }
    let supporting = 0;
    let challenging = 0;
    this.claimEvidence.forEach((item: EvidenceItem) => {
      if (item.effect === 'supports') {
        supporting += 1;
      } else if (item.effect === 'challenges') {
        challenging += 1;
      }
    });
    this.evidenceDrafts.forEach((draft: EvidenceDraft) => {
      if (draft.effect === 'supports') {
        supporting += 1;
      } else if (draft.effect === 'challenges') {
        challenging += 1;
      }
    });
    if (supporting > 0 && challenging === 0) {
      lines.push('现在只有支持这条判断的材料；再补一条与它相反的观察，才算检验过它。');
    }
    if (needsDowngradeReason(this.claimVerdict().value.cap) &&
      (this.claimDraft?.downgradeReason ?? '').trim().length === 0) {
      lines.push('现有证据只支持到这一档；写下降级理由，说明它为什么只能到这里。');
    }
    if (precisionFields(this.precision).showExactField) {
      lines.push('精算要求写出精确数值；空着的字段标未完成，仍可保存。');
    }
    lines.push('写下这条判断；证据决定它能说到多重，不足的地方要写降级理由。');
    if (this.claimDraft === null) {
      lines.push('未选择范围时按「我的模型」计算，证据上限最低；选择后重新计算。');
    }
    return lines;
  }

  /** One 「提示」 key by default; opening it lists this step's hints and changes no draft. */
  @Builder
  stepHints() {
    Column({ space: AppTheme.spacing.s4 }) {
      Text(this.hintsOpen ? '收起' : '提示')
        .id('run.hints.toggle')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.inkQuiet)
        .textAlign(TextAlign.Center)
        .height(AppTheme.spacing.touch)
        .width('100%')
        .accessibilityText(this.hintsOpen ? '收起提示' : '提示')
        .onClick(() => {
          this.hintsOpen = !this.hintsOpen;
        })
      if (this.hintsOpen) {
        ForEach(this.stepHintLines(this.activeZone), (line: string, position: number) => {
          Text(line)
            .id(`run.hints.line.${this.activeZone}.${position}`)
            .fontSize(AppTheme.font.note)
            .fontWeight(FONT_WEIGHT.note)
            .lineHeight(roleLineHeight('note'))
            .fontColor(AppTheme.color.inkQuiet)
            .width('100%')
        }, (line: string) => line)
      }
    }
    .id(`run.hints.${this.activeZone}`)
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** Hairline placeholders for the input and material areas while the draft is read. */
  @Builder
  loadSkeleton() {
    Column({ space: AppTheme.spacing.s8 }) {
      Column({ space: AppTheme.spacing.s12 }) {
        Row()
          .width('58%')
          .height(1)
          .backgroundColor(AppTheme.color.border)
        Row()
          .width('34%')
          .height(1)
          .backgroundColor(AppTheme.color.border)
      }
      .width('100%')
      .height(140)
      .padding(AppTheme.spacing.s12)
      .border({ width: 0.5, color: AppTheme.color.border })
      .borderRadius(AppTheme.radius.md)
      .alignItems(HorizontalAlign.Start)
      Row()
        .width('84%')
        .height(1)
        .backgroundColor(AppTheme.color.border)
      Row()
        .width('62%')
        .height(1)
        .backgroundColor(AppTheme.color.border)
    }
    .id('run.load.skeleton')
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** A failed draft read states its reason under the question and offers one retry. */
  @Builder
  loadErrorRow() {
    Row({ space: AppTheme.spacing.s8 }) {
      Text('草稿没有读出来。')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.ink)
        .layoutWeight(1)
      Text('重试')
        .id('run.load.retry')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.ink)
        .textAlign(TextAlign.Center)
        .height(AppTheme.spacing.touch)
        .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16 })
        .border({ width: 1, color: AppTheme.color.border })
        .borderRadius(AppTheme.radius.control)
        .accessibilityText('重试')
        .onClick(() => {
          this.retryLoad();
        })
    }
    .id('run.load.error')
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }

  /** One fold-back path: the previous open step, absent when the current step is first. */
  @Builder
  backEntry() {
    if (this.previousStep() !== null) {
      Text(this.backLabel())
        .id('run.step.back')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.inkQuiet)
        .textAlign(TextAlign.Center)
        .width('100%')
        .height(AppTheme.spacing.touch)
        .accessibilityText(this.backLabel())
        .onClick(() => {
          const previous = this.previousStep();
          if (previous !== null) {
            this.selectStep(previous);
          }
        })
    }
  }

  private backLabel(): string {
    const previous = this.previousStep();
    return previous === null ? '' : `返回「${ZONE_SHORT_LABELS[previous]}」`;
  }

  /** A blocked or failed save states its reason directly above the keys. */
  @Builder
  saveNotice() {
    if (this.saveFailed) {
      Row({ space: AppTheme.spacing.s8 }) {
        Text('没有存上，文字还在。')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.ink)
          .layoutWeight(1)
        Text('重试')
          .id('run.step.retry')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.ink)
          .textAlign(TextAlign.Center)
          .height(AppTheme.spacing.touch)
          .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16 })
          .border({ width: 1, color: AppTheme.color.border })
          .borderRadius(AppTheme.radius.control)
          .accessibilityText('重试')
          .onClick(() => {
            this.complete();
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    } else if (!this.saveAllowed()) {
      Text(this.saveGateReason())
        .id('run.save.gate')
        .fontSize(AppTheme.font.note)
        .fontWeight(FONT_WEIGHT.note)
        .lineHeight(roleLineHeight('note'))
        .fontColor(AppTheme.color.inkQuiet)
        .width('100%')
    }
  }

  /** Save and stop, next, discard; one Grid row with the standard touch side. */
  @Builder
  runActions() {
    Grid() {
      GridItem() {
        Text('保存并停')
          .id('run.step.save')
          .fontSize(AppTheme.font.subtitle)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.isSaving ? AppTheme.color.onPrimaryDisabled : AppTheme.color.onPrimary)
          .textAlign(TextAlign.Center)
          .height(AppTheme.spacing.touch)
          .width('100%')
          .backgroundColor(this.isSaving || !this.saveAllowed() ?
            AppTheme.color.primaryDisabled : AppTheme.color.primary)
          .borderRadius(AppTheme.radius.control)
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.97 })
          .enabled(this.isSaving ? false : this.saveAllowed())
          .accessibilityText('保存并停')
          .onClick(() => {
            if (this.isSaving) {
              return;
            }
            this.complete();
          })
      }
      GridItem() {
        Text('下一步')
          .id('run.step.next')
          .fontSize(AppTheme.font.body)
          .fontColor(this.nextStepEnabled() ? AppTheme.color.ink : AppTheme.color.inkFaint)
          .textAlign(TextAlign.Center)
          .height(AppTheme.spacing.touch)
          .width('100%')
          .border({ width: 1, color: AppTheme.color.border })
          .borderRadius(AppTheme.radius.control)
          .enabled(this.nextStepEnabled())
          .accessibilityText('下一步')
          .onClick(() => {
            this.goNextStep();
          })
      }
      GridItem() {
        Text('舍弃')
          .id('run.step.discard')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.inkQuiet)
          .textAlign(TextAlign.Center)
          .height(AppTheme.spacing.touch)
          .width('100%')
          .accessibilityText('舍弃')
          .onClick(() => {
            this.discardRun();
          })
      }
    }
    .columnsTemplate('1fr 1fr 1fr')
    .columnsGap(AppTheme.spacing.s8)
    .width('100%')
    .height(AppTheme.spacing.touch)
  }

  /** The plan this run came from; the page menu carries the same way back. */
  @Builder
  planReturn() {
    if (this.planNodeId.length > 0) {
      Row({ space: AppTheme.spacing.s8 }) {
        Text('来自计划节点')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.inkQuiet)
        Blank()
        Row({ space: AppTheme.spacing.s4 }) {
          Text('返回节点')
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.inkQuiet)
          SymbolGlyph($r('sys.symbol.chevron_forward'))
            .fontSize(AppTheme.font.bodyStrong)
            .fontColor([AppTheme.color.inkQuiet])
        }
        .height(AppTheme.spacing.touch)
        .onClick(() => {
          this.onBackToPlan();
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
  }

  /** Opens one object editor as a half-modal sheet; the trigger stays visible in its step. */
  @Builder
  sheetTrigger(triggerId: string, label: string, kind: RunSheetKind) {
    Row({ space: AppTheme.spacing.s6 }) {
      Text(label)
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.primary)
        .layoutWeight(1)
      SymbolGlyph($r('sys.symbol.chevron_forward'))
        .fontSize(AppTheme.font.body)
        .fontColor([AppTheme.color.primary])
    }
    .id(triggerId)
    .width('100%')
    .constraintSize({ minHeight: AppTheme.spacing.touch })
    .accessibilityText(label)
    .onClick(() => {
      this.requestSheet(kind);
    })
  }

  /** Read-only stand-in shown on the main screen while the evidence editor is in the sheet. */
  @Builder
  evidenceSummary() {
    Column({ space: AppTheme.spacing.s4 }) {
      Text(this.claimDraft !== null && this.claimDraft.text.length > 0 ? this.claimDraft.text : '还没有写下判断')
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
      Text(this.claimDraft !== null ?
        `${this.claimEvidence.length} 条材料 · ${scopeLabel(this.claimDraft.scope)}` :
        '点上方「编辑判断」展开半模态填写。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
    }
    .id('run.sheet.evidence.summary')
    .width('100%')
    .padding(AppTheme.spacing.s12)
    .backgroundColor(AppTheme.color.surfaceAlt)
    .borderRadius(AppTheme.radius.sm)
    .alignItems(HorizontalAlign.Start)
  }

  /** Read-only stand-in shown on the main screen while the cost editor is in the sheet. */
  @Builder
  costSummary() {
    Column({ space: AppTheme.spacing.s4 }) {
      Text(this.costDrafts.length === 0 ? '还没有写下代价' : `${this.costDrafts.length} 条代价`)
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
      Text('点上方「编辑代价」展开半模态填写。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
    }
    .id('run.sheet.cost.summary')
    .width('100%')
    .padding(AppTheme.spacing.s12)
    .backgroundColor(AppTheme.color.surfaceAlt)
    .borderRadius(AppTheme.radius.sm)
    .alignItems(HorizontalAlign.Start)
  }

  /** The evidence editor as a half-modal sheet; it reuses the main screen drafts and methods. */
  @Builder
  evidenceSheet() {
    Column({ space: AppTheme.spacing.s12 }) {
      Row() {
        Text('判断与证据')
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.text)
          .layoutWeight(1)
        Text('收起')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.primary)
          .padding(AppTheme.spacing.s8)
          .onClick(() => {
            this.requestSheet(null);
          })
      }
      .width('100%')
      Scroll() {
        Column() {
          this.claimEditor()
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .padding(AppTheme.spacing.s16)
    .id('run.sheet.evidence')
    .alignItems(HorizontalAlign.Start)
  }

  /** The cost editor as a half-modal sheet; it reuses the main screen drafts and methods. */
  @Builder
  costSheet() {
    Column({ space: AppTheme.spacing.s12 }) {
      Row() {
        Text('代价')
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.text)
          .layoutWeight(1)
        Text('收起')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.primary)
          .padding(AppTheme.spacing.s8)
          .onClick(() => {
            this.requestSheet(null);
          })
      }
      .width('100%')
      Scroll() {
        Column() {
          this.costEditor()
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .padding(AppTheme.spacing.s16)
    .id('run.sheet.cost')
    .alignItems(HorizontalAlign.Start)
  }

  /** The material list as a half-modal sheet; every pick updates the count line in the step. */
  @Builder
  materialSheet() {
    Column({ space: AppTheme.spacing.s12 }) {
      Row() {
        Text('材料')
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.text)
          .layoutWeight(1)
        Text('收起')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.primary)
          .padding(AppTheme.spacing.s8)
          .onClick(() => {
            this.requestSheet(null);
          })
      }
      .width('100%')
      Scroll() {
        Column() {
          MaterialPicker({
            materials: this.materials,
            selectedIds: this.selectedMaterialIds,
            onToggle: (id: string) => {
              this.toggleMaterial(id);
            }
          })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .padding(AppTheme.spacing.s16)
    .id('run.sheet.material')
    .alignItems(HorizontalAlign.Start)
  }

  /** Depth and this week's counts; both left the first screen and stay one tap away here. */
  @Builder
  moreSheet() {
    Column({ space: AppTheme.spacing.s12 }) {
      Row() {
        Text('更多')
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.text)
          .layoutWeight(1)
        Text('收起')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.primary)
          .padding(AppTheme.spacing.s8)
          .onClick(() => {
            this.requestSheet(null);
          })
      }
      .width('100%')
      Scroll() {
        Column({ space: AppTheme.spacing.s16 }) {
          this.depthEditor()
          Column({ space: AppTheme.spacing.s8 }) {
            Row() {
              Text(this.period === ReviewPeriod.WEEK ? '本周' : '本月')
                .fontSize(AppTheme.font.bodyStrong)
                .fontWeight(FontWeight.Medium)
                .fontColor(AppTheme.color.text)
              Blank()
              Text(this.stats.rangeLabel)
                .fontSize(AppTheme.font.body)
                .fontColor(AppTheme.color.textSecondary)
            }
            .width('100%')
            Row() {
              this.statColumn('速记', String(this.stats.noteCount))
              this.statColumn('决策', String(this.stats.decisionCount))
              this.statColumn('已结算', String(this.stats.settledPredictions))
              this.statColumn('命中率', formatHitRate(this.stats.hitRate, this.stats.settledPredictions))
            }
            .id('run.more.stats')
            .width('100%')
          }
          .width('100%')
          .padding(AppTheme.spacing.s16)
          .backgroundColor(AppTheme.color.surfaceAlt)
          .borderRadius(AppTheme.radius.md)
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .padding(AppTheme.spacing.s16)
    .id('run.more.sheet')
    .alignItems(HorizontalAlign.Start)
  }

  /** The anchor comparison editor; inline when its sheet is closed, in the sheet when open. */
  @Builder
  anchorEditor() {
    if (this.anchors.length > 0) {
      Column({ space: 8 }) {
        Text('对照锚点 · 点击选择本次真正用到的')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.textSecondary)
          .width('100%')
        ForEach(this.anchors, (anchor: Anchor) => {
          Column({ space: 4 }) {
            Row() {
              Text(anchor.text)
                .fontSize(AppTheme.font.bodyStrong)
                .lineHeight(roleLineHeight('body'))
                .fontColor(AppTheme.color.text)
                .layoutWeight(1)
              if (this.isAnchorSelected(anchor.id)) {
                Text('已对照')
                  .fontSize(AppTheme.font.caption)
                  .fontColor(AppTheme.color.primary)
                  .padding({ left: AppTheme.spacing.s6, right: AppTheme.spacing.s6, top: AppTheme.spacing.s2, bottom: AppTheme.spacing.s2 })
                  .backgroundColor(AppTheme.color.tint)
                  .borderRadius(AppTheme.radius.sm)
              }
            }
            .width('100%')
            Text(anchor.source)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
            if (this.isAnchorSelected(anchor.id)) {
              TextInput({ text: this.reasonOf(anchor.id), placeholder: '为什么选这条锚点（可空）' })
                .id(`review_anchor_reason_${anchor.id}`)
                .fontSize(AppTheme.font.caption)
                .padding(AppTheme.spacing.s8)
                .backgroundColor(AppTheme.color.surface)
                .borderRadius(AppTheme.radius.sm)
                .onChange((value: string) => {
                  this.updateAnchorReason(anchor.id, value);
                })
              TextInput({ text: this.supportsOf(anchor.id), placeholder: '支持什么（可空）' })
                .id(`review_anchor_supports_${anchor.id}`)
                .fontSize(AppTheme.font.caption)
                .padding(AppTheme.spacing.s8)
                .backgroundColor(AppTheme.color.surface)
                .borderRadius(AppTheme.radius.sm)
                .onChange((value: string) => {
                  this.updateAnchorField(anchor.id, 'supports', value);
                })
              TextInput({ text: this.limitsOf(anchor.id), placeholder: '限制什么（可空）' })
                .id(`review_anchor_limits_${anchor.id}`)
                .fontSize(AppTheme.font.caption)
                .padding(AppTheme.spacing.s8)
                .backgroundColor(AppTheme.color.surface)
                .borderRadius(AppTheme.radius.sm)
                .onChange((value: string) => {
                  this.updateAnchorField(anchor.id, 'limits', value);
                })
              TextInput({ text: this.notApplicableOf(anchor.id), placeholder: '何处不适用（可空）' })
                .id(`review_anchor_not_applicable_${anchor.id}`)
                .fontSize(AppTheme.font.caption)
                .padding(AppTheme.spacing.s8)
                .backgroundColor(AppTheme.color.surface)
                .borderRadius(AppTheme.radius.sm)
                .onChange((value: string) => {
                  this.updateAnchorField(anchor.id, 'notApplicable', value);
                })
            }
          }
          .width('100%')
          .padding(AppTheme.spacing.s10)
          .backgroundColor(this.isAnchorSelected(anchor.id) ? AppTheme.color.selectedSurface : AppTheme.color.surfaceWarm)
          .borderRadius(AppTheme.radius.sm)
          .border({
            width: this.isAnchorSelected(anchor.id) ? 1 : 0,
            color: AppTheme.color.borderSelected
          })
          .onClick(() => {
            this.toggleAnchor(anchor.id);
          })
        }, (anchor: Anchor) => `${anchor.id}_${this.isAnchorSelected(anchor.id) ? 1 : 0}`)
      }
      .width('100%')
      .padding(AppTheme.spacing.s16)
      .backgroundColor(AppTheme.color.surfaceWarm)
      .borderRadius(AppTheme.radius.md)
      .alignItems(HorizontalAlign.Start)
    }
  }

  /** Read-only stand-in shown on the main screen while the anchor editor is in the sheet. */
  @Builder
  anchorSummary() {
    Column({ space: AppTheme.spacing.s4 }) {
      Text(this.selectedAnchorIds.length === 0 ? '还没有对照锚点' : `已对照 ${this.selectedAnchorIds.length} 条锚点`)
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
      Text('点上方「对照锚点」展开半模态选择。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
    }
    .id('run.sheet.anchor.summary')
    .width('100%')
    .padding(AppTheme.spacing.s12)
    .backgroundColor(AppTheme.color.surfaceAlt)
    .borderRadius(AppTheme.radius.sm)
    .alignItems(HorizontalAlign.Start)
  }

  /** The anchor comparison as a half-modal sheet; it reuses the main screen selections and methods. */
  @Builder
  anchorSheet() {
    Column({ space: AppTheme.spacing.s12 }) {
      Row() {
        Text('对照锚点')
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.text)
          .layoutWeight(1)
        Text('收起')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.primary)
          .padding(AppTheme.spacing.s8)
          .onClick(() => {
            this.requestSheet(null);
          })
      }
      .width('100%')
      Scroll() {
        Column() {
          this.anchorEditor()
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .padding(AppTheme.spacing.s16)
    .id('run.sheet.anchor')
    .alignItems(HorizontalAlign.Start)
  }

  /** Read-only stand-in for the other-reply editor on the main screen. */
  @Builder
  otherSummary() {
    Column({ space: AppTheme.spacing.s4 }) {
      Text(this.sheetOther !== null ? this.sheetOther.alias : '还没有引用他者')
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
      Text('点上方「他者回应」展开半模态，记下对方回应与承认检查。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
    }
    .id('run.sheet.other.summary')
    .width('100%')
    .padding(AppTheme.spacing.s12)
    .backgroundColor(AppTheme.color.surfaceAlt)
    .borderRadius(AppTheme.radius.sm)
    .alignItems(HorizontalAlign.Start)
  }

  /** The other-reply editor as a half-modal sheet, reusing MyInferenceSection and its methods. */
  @Builder
  otherSheet() {
    Column({ space: AppTheme.spacing.s12 }) {
      Row() {
        Text('他者回应')
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.text)
          .layoutWeight(1)
        Text('收起')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.primary)
          .padding(AppTheme.spacing.s8)
          .onClick(() => {
            this.requestSheet(null);
          })
      }
      .width('100%')
      if (this.sheetOther === null) {
        Text('先引用一条他者材料，再在这里记下对方的回应。')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      } else {
        Scroll() {
          Column() {
            MyInferenceSection({ other: this.sheetOther })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
    }
    .width('100%')
    .height('100%')
    .padding(AppTheme.spacing.s16)
    .id('run.sheet.other')
    .alignItems(HorizontalAlign.Start)
  }

  /** Read-only stand-in shown on the main screen while the action editor is in the sheet. */
  @Builder
  actSummary() {
    Column({ space: AppTheme.spacing.s4 }) {
      Text(this.decisionType !== null ? decisionTypeLabel(this.decisionType) : '还没有选择类型')
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
      Text(this.decisionAction.length > 0 ? this.decisionAction : '点上方「编辑行动」展开半模态填写。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
    }
    .id('run.sheet.act.summary')
    .width('100%')
    .padding(AppTheme.spacing.s12)
    .backgroundColor(AppTheme.color.surfaceAlt)
    .borderRadius(AppTheme.radius.sm)
    .alignItems(HorizontalAlign.Start)
  }

  /** The action editor as a half-modal sheet; it reuses the main screen decision drafts and methods. */
  @Builder
  actSheet() {
    Column({ space: AppTheme.spacing.s12 }) {
      Row() {
        Text('行动与表达')
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.text)
          .layoutWeight(1)
        Text('收起')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.primary)
          .padding(AppTheme.spacing.s8)
          .onClick(() => {
            this.requestSheet(null);
          })
      }
      .width('100%')
      Scroll() {
        Column() {
          this.decisionEditor()
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .padding(AppTheme.spacing.s16)
    .id('run.sheet.act')
    .alignItems(HorizontalAlign.Start)
  }

  /** One page this step needs, visible in the step that uses it. */
  @Builder
  entryLink(label: string, entryId: string, route: string) {
    Row({ space: AppTheme.spacing.s6 }) {
      Text(label)
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.primary)
        .layoutWeight(1)
      SymbolGlyph($r('sys.symbol.chevron_forward'))
        .fontSize(AppTheme.font.body)
        .fontColor([AppTheme.color.primary])
    }
    .id(entryId)
    .width('100%')
    .constraintSize({ minHeight: AppTheme.spacing.touchMin })
    .accessibilityText(label)
    .onClick(() => {
      const now = Date.now();
      if (now - this.lastEntryPushAt < 600) {
        return;
      }
      this.lastEntryPushAt = now;
      const stepEntry = REVIEW_STEP_ENTRIES.find((item: ReviewStepEntry): boolean => item.id === entryId);
      if (stepEntry !== undefined) {
        this.openStepEntry(stepEntry);
        return;
      }
      this.onOpenRoute(route);
    })
  }

  /** The same run, carried into a conversation; the run id is empty until the run is saved. */
  @Builder
  chatEntryLink() {
    Row({ space: AppTheme.spacing.s6 }) {
      Text('带着这次运行问一句')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.primary)
        .layoutWeight(1)
      SymbolGlyph($r('sys.symbol.chevron_forward'))
        .fontSize(AppTheme.font.body)
        .fontColor([AppTheme.color.primary])
    }
    .id('run.entry.chat')
    .width('100%')
    .constraintSize({ minHeight: AppTheme.spacing.touchMin })
    .accessibilityText('带着这次运行问一句')
    .onClick(() => {
      const now = Date.now();
      if (now - this.lastEntryPushAt < 600) {
        return;
      }
      this.lastEntryPushAt = now;
      this.onOpenChat(this.lastRun?.id ?? '');
    })
  }

  /** Step four: the claim as an object, in the ink its evidence earned. */
  @Builder
  claimEditor() {
    Column({ space: AppTheme.spacing.s8 }) {
      Text(term('claim'))
        .fontSize(AppTheme.font.bodyStrong)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppTheme.color.text)
        .width('100%')
      TextInput({ text: this.claimDraft?.text ?? '', placeholder: '这条判断是什么' })
        .id('review.evidence.claim.input')
        .fontSize(AppTheme.font.bodyStrong)
        .padding(AppTheme.spacing.s10)
        .backgroundColor(AppTheme.color.surface)
        .borderRadius(AppTheme.radius.sm)
        .border({ width: 0.5, color: AppTheme.color.border })
        .onChange((value: string) => {
          this.updateClaimText(value);
        })
      if (this.claimDraft !== null) {
        this.claimBody()
      }
      this.claimMaterials()
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** Materials this claim rests on, written as evidence rows pointing at the claim. */
  @Builder
  claimMaterials() {
    Column({ space: AppTheme.spacing.s6 }) {
      Text('这条判断的材料')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.text)
        .width('100%')
      if (this.claimEvidence.length === 0) {
        Text('还没有材料；写下一条后，它支持或挑战这条判断，强度随之改变。')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
      ForEach(this.evidenceDrafts, (draft: EvidenceDraft, index: number) => {
        Column({ space: AppTheme.spacing.s4 }) {
          TextInput({ text: draft.note, placeholder: '这条材料具体是什么' })
            .id(`review.claim.material_${index}`)
            .fontSize(AppTheme.font.bodyStrong)
            .padding(AppTheme.spacing.s10)
            .backgroundColor(AppTheme.color.surface)
            .borderRadius(AppTheme.radius.sm)
            .border({ width: 0.5, color: AppTheme.color.border })
            .onChange((value: string) => {
              this.updateEvidenceNote(index, value);
            })
          Row({ space: AppTheme.spacing.s6 }) {
            Text(['实践', '他人', '身体', '时间', '书本', '公开资料', '自我模型']
              [['practice', 'other_person', 'body', 'time', 'book', 'public', 'self_model']
                .indexOf(draft.sourceType)])
              .id(`review.claim.material.source_${index}`)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.primaryDeep)
              .padding({ left: AppTheme.spacing.s8, right: AppTheme.spacing.s8,
                top: AppTheme.spacing.s4, bottom: AppTheme.spacing.s4 })
              .backgroundColor(AppTheme.color.tint)
              .borderRadius(AppTheme.radius.sm)
              .onClick(() => {
                this.cycleEvidenceSource(index);
              })
            Text(draft.effect === 'supports' ? '支持' : draft.effect === 'challenges' ? '挑战' : '不清楚')
              .id(`review.claim.material.effect_${index}`)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.primaryDeep)
              .padding({ left: AppTheme.spacing.s8, right: AppTheme.spacing.s8,
                top: AppTheme.spacing.s4, bottom: AppTheme.spacing.s4 })
              .backgroundColor(AppTheme.color.tint)
              .borderRadius(AppTheme.radius.sm)
              .onClick(() => {
                this.cycleEvidenceEffect(index);
              })
            Blank()
            Text('删除')
              .id(`review.claim.material.remove_${index}`)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.danger)
              .padding({ left: AppTheme.spacing.s8, right: AppTheme.spacing.s8,
                top: AppTheme.spacing.s2, bottom: AppTheme.spacing.s2 })
              .onClick(() => {
                this.removeEvidence(index);
              })
          }
          .width('100%')
        }
        .width('100%')
      }, (draft: EvidenceDraft, index: number) => `${index}_${draft.sourceType}_${draft.effect}_${this.evidenceRevision}`)
      Text('添加一条材料')
        .id('review.claim.material.add')
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.primary)
        .padding({ left: AppTheme.spacing.s12, right: AppTheme.spacing.s12,
          top: AppTheme.spacing.s8, bottom: AppTheme.spacing.s8 })
        .backgroundColor(AppTheme.color.tint)
        .borderRadius(AppTheme.radius.lg)
        .onClick(() => {
          this.addEvidence();
        })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** The claim's text and label, styled from one resolved ink value. */
  @Builder
  claimTextBlock() {
    Column({ space: AppTheme.spacing.s4 }) {
      // The face id sits on the node that carries the text, so the face colour lives here too.
      Text(this.claimDraft?.text ?? '')
        .id(this.claimStyle().nodeId)
        .fontSize(this.claimStyle().fontSize)
        .fontWeight(this.claimStyle().fontWeight)
        .lineHeight(this.claimStyle().lineHeight)
        .fontColor(this.claimStyle().color)
        .backgroundColor(AppTheme.color.surface)
        .width('100%')
      Text(this.claimStyle().label)
        .id(this.claimStyle().labelNodeId)
        .fontSize(AppTheme.font.caption)
        .fontColor(this.claimStyle().color)
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** One claim body, one label, one meter; the suffix moves with the cap. */
  @Builder
  claimBody() {
    Column({ space: AppTheme.spacing.s6 }) {
      this.claimTextBlock()
      if (this.claimEvidence.length === 0 && this.evidenceDrafts.length === 0) {
        Text('样本太少，现在说什么都不算数。')
          .id('run.evidence.sample.empty')
          .fontSize(AppTheme.font.note)
          .fontWeight(FONT_WEIGHT.note)
          .lineHeight(roleLineHeight('note'))
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
      } else if (this.claimMeterVisible()) {
        StrengthMeter({
          cap: this.claimVerdict().value.cap,
          scopeLabel: scopeLabel(this.claimDraft?.scope ?? 'my_model'),
          supporting: this.claimSupportingText(),
          challenging: this.claimChallengingText(),
          cannotSay: this.claimCannotSay(),
          reason: this.claimDraft?.downgradeReason ?? '',
          reasonId: this.claimStyle().reasonNodeId,
          meterId: this.claimStyle().scaleNodeId,
          showReason: needsDowngradeReason(this.claimVerdict().value.cap) && this.claimDensity().heldReason,
          onReasonChange: (value: string) => {
            this.updateClaimDowngrade(value);
          }
        })
      }
      if (precisionFields(this.precision).showExactField) {
        Row({ space: AppTheme.spacing.s8 }) {
          TextInput({
            text: this.claimDraft?.probabilityValue === null ||
              this.claimDraft?.probabilityValue === undefined ? '' : `${this.claimDraft?.probabilityValue}`,
            placeholder: '概率 0–100'
          })
            .id('run.precision.exact.field')
            .type(InputType.Number)
            .fontSize(AppTheme.font.bodyStrong)
            .padding(AppTheme.spacing.s10)
            .layoutWeight(1)
            .backgroundColor(AppTheme.color.surface)
            .borderRadius(AppTheme.radius.sm)
            .border({ width: 0.5, color: AppTheme.color.border })
            .onChange((value: string) => {
              this.updateClaimProbability(value);
            })
          if (this.claimExactMissing()) {
            Text('未完成')
              .id('review.claim.probability.missing')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.warning)
          }
        }
        .width('100%')
      }
    }
    // Open and held share one face; the cap changes the ink and the nodes inside, never the container.
    .width('100%')
    .padding(AppTheme.spacing.s12)
    .backgroundColor(AppTheme.color.surface)
    .borderRadius(surfaceStyle('open').radius)
    .alignItems(HorizontalAlign.Start)
  }

  /** The claim's reach, stated as one of six ranges; the strength computation reads it. */
  @Builder
  claimScopeEditor() {
    Column({ space: AppTheme.spacing.s6 }) {
      Text('这条判断的范围')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.text)
        .width('100%')
      Grid() {
        ForEach(CLAIM_SCOPES, (value: ClaimScope) => {
          GridItem() {
            Text(scopeLabel(value))
              .fontSize(AppTheme.font.body)
              .fontColor(this.claimDraft?.scope === value ?
                AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
              .textAlign(TextAlign.Center)
              .width('100%')
              .constraintSize({ minHeight: 48 })
              .backgroundColor(this.claimDraft?.scope === value ?
                AppTheme.color.tint : AppTheme.color.chip)
              .borderRadius(AppTheme.radius.sm)
              .id(`review.claim.scope.${value}`)
              .onClick(() => {
                this.updateClaimScope(value);
              })
          }
          .padding(AppTheme.spacing.s4)
        }, (value: ClaimScope) => `${value}_${this.claimDraft?.scope === value ? 1 : 0}_${this.claimRevision}`)
      }
      .id('review.claim.scope')
      .columnsTemplate('1fr 1fr 1fr')
      .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** Precision toggle for the numbers this run asks for. */
  @Builder
  precisionEditor() {
    Column({ space: AppTheme.spacing.s6 }) {
      Text('数值精度')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.text)
        .width('100%')
      Row({ space: AppTheme.spacing.s8 }) {
        Text('估算')
          .id('run.precision.estimate')
          .fontSize(AppTheme.font.body)
          .fontColor(this.precision === 'estimate' ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
          .padding({ left: AppTheme.spacing.s12, right: AppTheme.spacing.s12,
            top: AppTheme.spacing.s8, bottom: AppTheme.spacing.s8 })
          .backgroundColor(this.precision === 'estimate' ? AppTheme.color.tint : AppTheme.color.chip)
          .borderRadius(AppTheme.radius.sm)
          .onClick(() => {
            this.precision = 'estimate';
            this.persistDraft();
          })
        Text('精算')
          .id('run.precision.exact')
          .fontSize(AppTheme.font.body)
          .fontColor(this.precision === 'exact' ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
          .padding({ left: AppTheme.spacing.s12, right: AppTheme.spacing.s12,
            top: AppTheme.spacing.s8, bottom: AppTheme.spacing.s8 })
          .backgroundColor(this.precision === 'exact' ? AppTheme.color.tint : AppTheme.color.chip)
          .borderRadius(AppTheme.radius.sm)
          .onClick(() => {
            this.precision = 'exact';
            this.persistDraft();
          })
      }
      .id('run.precision.toggle')
      .width('100%')
      Text(this.precision === 'estimate' ? '记个大概即可，不要求精确数值。' : '精算要求写出精确数值；空着的字段标未完成，仍可保存。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  zoneSection(zoneIndex: number) {
    // The step body is recreated from the observed step, so a switch replaces the whole section.
    ForEach([this.activeZone], (index: number) => {
    Column({ space: AppTheme.spacing.s10 }) {
          if (index === 0 && this.walkSample) {
            Text('合成示例：这段现场来自演示材料，可以直接改成你自己的。')
              .id('run.walk.sample')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
          }

          if (index === 0) {
            Row({ space: AppTheme.spacing.s6 }) {
              Text(`已选材料 ${this.selectedMaterialIds.length} 条`)
                .id('run.material.count')
                .fontSize(AppTheme.font.caption)
                .lineHeight(roleLineHeight('label'))
                .fontColor(AppTheme.color.inkQuiet)
                .layoutWeight(1)
              SymbolGlyph($r('sys.symbol.chevron_forward'))
                .fontSize(AppTheme.font.note)
                .fontColor([AppTheme.color.inkQuiet])
            }
            .id('run.material.open')
            .width('100%')
            .constraintSize({ minHeight: AppTheme.spacing.touch })
            .alignItems(VerticalAlign.Center)
            .accessibilityText(`已选材料 ${this.selectedMaterialIds.length} 条`)
            .onClick(() => {
              this.requestSheet('material');
            })
          }

          TextArea({ text: this.zoneText(index), placeholder: this.zonePlaceholder(index) })
            .fontSize(AppTheme.font.bodyStrong)
            .height(140)
            .padding(AppTheme.spacing.s12)
            .backgroundColor(AppTheme.color.surface)
            .borderRadius(AppTheme.radius.md)
            .border({ width: 0.5, color: AppTheme.color.border })
            .onChange((value: string) => {
              this.updateZone(index, value);
            })

          if (index === 1) {
            this.entryLink('矛盾与转化', 'run.entry.tension', ROUTES.TENSION)
            this.entryLink('他者：自述与我的推断', 'run.entry.other', ROUTES.OTHER)
          }

          if (index === 2) {
            this.claimScopeEditor()
            ModelPicker({
              selectedId: this.claimDraft?.modelId ?? '',
              idPrefix: 'review.claim.model',
              onPick: (modelId: string) => {
                this.pickClaimModel(modelId);
              }
            })
            this.entryLink('模型版本树', 'run.entry.model', ROUTES.MODEL)
          }

          if (index === 4) {
            this.precisionEditor()
            this.entryLink('六维代价账本', 'run.entry.cost', ROUTES.COST)
            this.entryLink('价值锚点', 'run.entry.anchor', ROUTES.ANCHOR)
          }

          if (index === LAST_ZONE) {
            this.chatEntryLink()
            this.entryLink('行动与表达', 'run.entry.act', ROUTES.ACT)
            this.entryLink('计划（旧表只读）', 'run.entry.plan', ROUTES.PLAN)
          }

          if (index === 1) {
            this.sheetTrigger('run.sheet.anchor.open', '对照锚点', 'anchor')
            if (!this.anchorSheetVisible) {
              this.anchorEditor()
            } else {
              this.anchorSummary()
            }
            this.sheetTrigger('run.sheet.other.open', '他者回应', 'other')
            this.otherSummary()

            ReviewAgentPanel({
              facts: this.zoneScene,
              interpretation: this.zoneModel,
              anchors: this.anchors,
              factsLevel: this.bodyLevel,
              interpretationLevel: this.bodyLevel,
              relationForbidsAnalysis: this.relationForbids(),
              relationInvolvedByMaterial: this.hasRelationMaterial(),
              relationIdHint: this.relationHintId(),
              maxLevel: this.citedFloorLevel(),
              onInsert: (text: string) => {
                this.appendRelation(text);
              }
            })
          }

          if (index === 3) {
            this.sheetTrigger('run.sheet.evidence.open', '编辑判断', 'evidence')
            if (!this.evidenceSheetVisible) {
              this.claimEditor()
            } else {
              this.evidenceSummary()
            }
          }

          if (index === 4) {
            this.sheetTrigger('run.sheet.cost.open', '编辑代价', 'cost')
            if (!this.costSheetVisible) {
              this.costEditor()
            } else {
              this.costSummary()
            }
            this.motivationEditor()
          }

          if (index === LAST_ZONE) {
            this.standingEditor()
            if (this.standing === 'decided') {
              this.sheetTrigger('run.sheet.act.open', '编辑行动', 'act')
              if (!this.actSheetVisible) {
                this.decisionEditor()
              } else {
                this.actSummary()
              }
            } else {
              Text('本次不形成决定，决定区不会写入；仍可补充现场、模型或修订。')
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.textMuted)
                .width('100%')
            }
            this.decisionPicker()
          }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(AppTheme.spacing.s16)
      .backgroundColor(AppTheme.color.surface)
      .borderRadius(AppTheme.radius.card)
      .border({ width: 0.5, color: AppTheme.color.border })
      .id(`zone_${index}`)
    }, (index: number) => `${index}`)
  }

  @Builder
  costDimensionChip(index: number, value: CostDimension, label: string) {
    Text(label)
      .fontSize(AppTheme.font.caption)
      .fontColor(this.costDrafts[index].dimension === value ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
      .padding({ left: AppTheme.spacing.s10, right: AppTheme.spacing.s10, top: AppTheme.spacing.s4, bottom: AppTheme.spacing.s4 })
      .margin({ right: AppTheme.spacing.s6, bottom: AppTheme.spacing.s4 })
      .backgroundColor(this.costDrafts[index].dimension === value ? AppTheme.color.tint : AppTheme.color.chip)
      .borderRadius(AppTheme.radius.sm)
      .id(`cost_dimension_${index}_${value}`)
      .onClick(() => {
        this.updateCostDimension(index, value);
      })
  }

  /** Cost amount: approximate steps while estimating, an exact field under exact precision. */
  @Builder
  costMagnitudeEditor(index: number) {
    if (precisionFields(this.precision).allowApprox) {
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach([1, 2, 3, 4], (value: number) => {
          Text(['', '一点', '一些', '不小', '难以承受'][value])
            .id(`cost_magnitude_${index}_${value}`)
            .fontSize(AppTheme.font.caption)
            .fontColor(this.costDrafts[index].magnitude === value ?
              AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
            .padding({ left: AppTheme.spacing.s10, right: AppTheme.spacing.s10,
              top: AppTheme.spacing.s4, bottom: AppTheme.spacing.s4 })
            .margin({ right: AppTheme.spacing.s6 })
            .backgroundColor(this.costDrafts[index].magnitude === value ?
              AppTheme.color.tint : AppTheme.color.chip)
            .borderRadius(AppTheme.radius.sm)
            .onClick(() => {
              this.updateCostMagnitude(index, `${value}`);
            })
        }, (value: number) => `${value}_${this.costDrafts[index].magnitude === value ? 1 : 0}`)
      }
      .width('100%')
    }
    if (precisionFields(this.precision).showExactField) {
      Row({ space: AppTheme.spacing.s8 }) {
        TextInput({ text: this.costMagnitudeText(index), placeholder: '代价量级 0–4' })
          .id('run.precision.exact.field')
          .type(InputType.Number)
          .fontSize(AppTheme.font.bodyStrong)
          .padding(AppTheme.spacing.s10)
          .layoutWeight(1)
          .backgroundColor(AppTheme.color.surface)
          .borderRadius(AppTheme.radius.sm)
          .border({ width: 0.5, color: AppTheme.color.border })
          .onChange((value: string) => {
            this.updateCostMagnitude(index, value);
          })
        if (this.costExactMissing(index)) {
          Text('未完成')
            .id(`cost_magnitude_missing_${index}`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.warning)
        }
      }
      .width('100%')
    }
  }

  @Builder
  costEditor() {
    Column({ space: 8 }) {
      Column({ space: 2 }) {
        Text('成本')
          .fontSize(AppTheme.font.bodyStrong)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppTheme.color.text)
          .width('100%')
        Text('把这一区的代价分成一条条，并标出是否承受得住。')
          .fontSize(AppTheme.font.caption)
          .lineHeight(roleLineHeight('note'))
          .fontColor(AppTheme.color.textSecondary)
          .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      if (this.costDrafts.length === 0) {
        Text('还没有成本，点下方「添加一条成本」。')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }

      // The six-dimension cost input is a reading face: no container, the drafts sit on the page.
      SurfaceFace({ form: 'reading', nodeId: 'run.cost.reading' }) {
        Column({ space: 8 }) {
          ForEach(this.costDrafts, (draft: CostDraft, index: number) => {
            Column({ space: 6 }) {
              Flex({ wrap: FlexWrap.Wrap }) {
                this.costDimensionChip(index, 'meaning', '意义')
                this.costDimensionChip(index, 'body', '身体')
                this.costDimensionChip(index, 'relationship', '关系')
                this.costDimensionChip(index, 'time', '时间')
                this.costDimensionChip(index, 'public', '公共生活')
                this.costDimensionChip(index, 'other', '其他')
              }
              .width('100%')

              Row({ space: 8 }) {
                TextInput({ text: draft.text, placeholder: '这条成本具体是什么' })
                  .fontSize(AppTheme.font.bodyStrong)
                  .padding(AppTheme.spacing.s10)
                  .layoutWeight(1)
                  .backgroundColor(AppTheme.color.surface)
                  .borderRadius(AppTheme.radius.sm)
                  .border({ width: 0.5, color: AppTheme.color.border })
                  .onChange((value: string) => {
                    this.updateCostText(index, value);
                  })
                Text('可承受')
                  .fontSize(AppTheme.font.caption)
                  .fontColor(AppTheme.color.textSecondary)
                Toggle({ type: ToggleType.Switch, isOn: draft.bearable })
                  .id(`cost_bearable_${index}`)
                  .onChange((isOn: boolean) => {
                    this.updateCostBearable(index, isOn);
                  })
              }
              .width('100%')

              this.costMagnitudeEditor(index)

              Row() {
                Text(draft.bearable ? '可承受' : '不可承受')
                  .fontSize(AppTheme.font.caption)
                  .fontColor(draft.bearable ? AppTheme.color.textSecondary : AppTheme.color.warning)
                Blank()
                Text('删除')
                  .fontSize(AppTheme.font.caption)
                  .fontColor(AppTheme.color.danger)
                  .padding({ left: AppTheme.spacing.s8, right: AppTheme.spacing.s8, top: AppTheme.spacing.s2, bottom: AppTheme.spacing.s2 })
                  .id(`cost_remove_${index}`)
                  .onClick(() => {
                    this.removeCost(index);
                  })
              }
              .width('100%')
            }
            .width('100%')
            .padding(AppTheme.spacing.s10)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.md)
          }, (draft: CostDraft, index: number) => `${this.costRevision}_${index}_${draft.dimension}_${draft.bearable ? 1 : 0}`)
        }
        .width('100%')
      }

      Text('添加一条成本')
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.primary)
        .padding({ left: AppTheme.spacing.s12, right: AppTheme.spacing.s12, top: AppTheme.spacing.s8, bottom: AppTheme.spacing.s8 })
        .backgroundColor(AppTheme.color.tint)
        .borderRadius(AppTheme.radius.lg)
        .id('cost_add')
        .onClick(() => {
          this.addCost();
        })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  motivationChip(value: MotivationKind, label: string) {
    Text(label)
      .id(`review_motivation_${value}`)
      .fontSize(AppTheme.font.caption)
      .fontColor(this.motivation === value ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
      .padding({ left: AppTheme.spacing.s10, right: AppTheme.spacing.s10, top: AppTheme.spacing.s4, bottom: AppTheme.spacing.s4 })
      .margin({ right: AppTheme.spacing.s6, bottom: AppTheme.spacing.s4 })
      .backgroundColor(this.motivation === value ? AppTheme.color.tint : AppTheme.color.chip)
      .borderRadius(AppTheme.radius.sm)
      .onClick(() => {
        this.motivation = this.motivation === value ? '' : value;
        this.persistDraft();
      })
  }

  @Builder
  motivationEditor() {
    Column({ space: 6 }) {
      Text('动机')
        .fontSize(AppTheme.font.bodyStrong)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppTheme.color.text)
        .width('100%')
      Text('这次行动的动力来自哪里；可跳过，再点一次取消。')
        .fontSize(AppTheme.font.caption)
        .lineHeight(roleLineHeight('note'))
        .fontColor(AppTheme.color.textSecondary)
        .width('100%')
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(MOTIVATION_KINDS, (kind: MotivationKind) => {
          this.motivationChip(kind, motivationText(kind))
        }, (kind: MotivationKind) => kind)
      }
      .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  depthChip(value: WorkDepth, label: string) {
    Text(label)
      .id(`review_depth_${value}`)
      .fontSize(AppTheme.font.caption)
      .fontColor(this.depth === value ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
      .padding({ left: AppTheme.spacing.s10, right: AppTheme.spacing.s10, top: AppTheme.spacing.s4, bottom: AppTheme.spacing.s4 })
      .margin({ right: AppTheme.spacing.s6 })
      .backgroundColor(this.depth === value ? AppTheme.color.tint : AppTheme.color.chip)
      .borderRadius(AppTheme.radius.sm)
      .onClick(() => {
        this.depth = value;
        this.persistDraft();
      })
  }

  @Builder
  depthEditor() {
    Column({ space: 6 }) {
      Text('走法深度')
        .fontSize(AppTheme.font.bodyStrong)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppTheme.color.text)
        .width('100%')
      Text('快速只写现场；普通走完六区；深入再回看模型与证据。')
        .fontSize(AppTheme.font.caption)
        .lineHeight(roleLineHeight('note'))
        .fontColor(AppTheme.color.textSecondary)
        .width('100%')
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(WORK_DEPTHS, (value: WorkDepth) => {
          this.depthChip(value, workDepthText(value))
        }, (value: WorkDepth) => value)
      }
      .width('100%')
      TextInput({ text: this.timeBudgetText, placeholder: '本次时间预算（分钟，可空）' })
        .id('review_depth_budget')
        .type(InputType.Number)
        .fontSize(AppTheme.font.bodyStrong)
        .padding(AppTheme.spacing.s10)
        .backgroundColor(AppTheme.color.surface)
        .borderRadius(AppTheme.radius.sm)
        .border({ width: 0.5, color: AppTheme.color.border })
        .onChange((value: string) => {
          this.timeBudgetText = value;
          this.persistDraft();
        })
    }
    .width('100%')
    .padding(AppTheme.spacing.s16)
    .backgroundColor(AppTheme.color.surfaceAlt)
    .borderRadius(AppTheme.radius.md)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  decisionTypeChip(value: DecisionRecordType, label: string) {
    Text(label)
      .id(`review_decision_type_${value}`)
      .fontSize(AppTheme.font.caption)
      .fontColor(this.decisionType === value ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
      .padding({ left: AppTheme.spacing.s10, right: AppTheme.spacing.s10, top: AppTheme.spacing.s4, bottom: AppTheme.spacing.s4 })
      .margin({ right: AppTheme.spacing.s6, bottom: AppTheme.spacing.s4 })
      .backgroundColor(this.decisionType === value ? AppTheme.color.tint : AppTheme.color.chip)
      .borderRadius(AppTheme.radius.sm)
      .onClick(() => {
        this.selectDecisionType(value);
      })
  }

  @Builder
  relationChip(relation: RelationListItem) {
    Text(relation.name)
      .id(`review_decision_relation_${relation.id}`)
      .fontSize(AppTheme.font.caption)
      .fontColor(this.decisionRelationId === relation.id ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
      .padding({ left: AppTheme.spacing.s10, right: AppTheme.spacing.s10, top: AppTheme.spacing.s4, bottom: AppTheme.spacing.s4 })
      .margin({ right: AppTheme.spacing.s6 })
      .backgroundColor(this.decisionRelationId === relation.id ? AppTheme.color.tint : AppTheme.color.chip)
      .borderRadius(AppTheme.radius.sm)
      .onClick(() => {
        this.updateDecisionRelation(relation.id);
      })
  }

  @Builder
  standingChip(value: ReviewStanding) {
    Text(standingText(value))
      .id(`review_standing_${value}`)
      .fontSize(AppTheme.font.caption)
      .fontColor(this.standing === value ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
      .padding({ left: AppTheme.spacing.s10, right: AppTheme.spacing.s10, top: AppTheme.spacing.s4, bottom: AppTheme.spacing.s4 })
      .margin({ right: AppTheme.spacing.s6, bottom: AppTheme.spacing.s4 })
      .backgroundColor(this.standing === value ? AppTheme.color.tint : AppTheme.color.chip)
      .borderRadius(AppTheme.radius.sm)
      .onClick(() => {
        this.standing = value;
        this.persistDraft();
      })
  }

  @Builder
  standingEditor() {
    Column({ space: 6 }) {
      Text('本次结果')
        .fontSize(AppTheme.font.bodyStrong)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppTheme.color.text)
        .width('100%')
      Text('不形成决定也可以保存；选择后不会要求填写决定原因。')
        .fontSize(AppTheme.font.caption)
        .lineHeight(roleLineHeight('note'))
        .fontColor(AppTheme.color.textSecondary)
        .width('100%')
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(REVIEW_STANDINGS, (value: ReviewStanding) => {
          this.standingChip(value)
        }, (value: ReviewStanding) => value)
      }
      .width('100%')
    }
    .width('100%')
    .padding(AppTheme.spacing.s16)
    .backgroundColor(AppTheme.color.surfaceAlt)
    .borderRadius(AppTheme.radius.md)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  decisionEditor() {
    Column({ space: 10 }) {
      Column({ space: 2 }) {
        Text('本次决定')
          .fontSize(AppTheme.font.bodyStrong)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppTheme.color.text)
          .width('100%')
        Text('选一种类型并写清原因；不选类型时只保存复盘。')
          .fontSize(AppTheme.font.caption)
          .lineHeight(roleLineHeight('note'))
          .fontColor(AppTheme.color.textSecondary)
          .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(DECISION_RECORD_TYPES, (type: DecisionRecordType) => {
          this.decisionTypeChip(type, decisionTypeLabel(type))
        }, (type: DecisionRecordType) => type)
      }
      .width('100%')

      if (this.decisionType !== null) {
        Text('原因')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textSecondary)
          .width('100%')
        TextInput({ text: this.decisionReason, placeholder: '为什么这样选（必填）' })
          .id('review_decision_reason')
          .fontSize(AppTheme.font.bodyStrong)
          .padding(AppTheme.spacing.s10)
          .backgroundColor(AppTheme.color.surface)
          .borderRadius(AppTheme.radius.sm)
          .border({ width: 0.5, color: AppTheme.color.border })
          .onChange((value: string) => {
            this.updateDecisionReason(value);
          })

        Text(`行动 · ${this.actionHint()}`)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textSecondary)
          .width('100%')
        TextArea({ text: this.decisionAction, placeholder: this.actionHint() })
          .id('review_decision_action')
          .fontSize(AppTheme.font.bodyStrong)
          .height(90)
          .padding(AppTheme.spacing.s10)
          .backgroundColor(AppTheme.color.surface)
          .borderRadius(AppTheme.radius.sm)
          .border({ width: 0.5, color: AppTheme.color.border })
          .onChange((value: string) => {
            this.updateDecisionAction(value);
          })

        Text('承诺')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textSecondary)
          .width('100%')
        TextInput({ text: this.decisionCommitment, placeholder: '叙事真空处的主动承诺（可空）' })
          .id('review_decision_commitment')
          .fontSize(AppTheme.font.bodyStrong)
          .padding(AppTheme.spacing.s10)
          .backgroundColor(AppTheme.color.surface)
          .borderRadius(AppTheme.radius.sm)
          .border({ width: 0.5, color: AppTheme.color.border })
          .onChange((value: string) => {
            this.updateDecisionCommitment(value);
          })

        if (this.planItems.length > 0) {
          Text('关联计划项 · 再点一次取消')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
            .width('100%')
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.planItems, (item: PlanItem) => {
              Text(item.text)
                .id(`review_decision_plan_item_${item.id}`)
                .fontSize(AppTheme.font.caption)
                .fontColor(this.planItemId === item.id ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
                .padding({ left: AppTheme.spacing.s10, right: AppTheme.spacing.s10, top: AppTheme.spacing.s4, bottom: AppTheme.spacing.s4 })
                .margin({ right: AppTheme.spacing.s6, bottom: AppTheme.spacing.s4 })
                .backgroundColor(this.planItemId === item.id ? AppTheme.color.tint : AppTheme.color.chip)
                .borderRadius(AppTheme.radius.sm)
                .onClick(() => {
                  this.togglePlanItem(item.id);
                })
            }, (item: PlanItem) => `${item.id}_${this.planItemId === item.id ? 1 : 0}`)
          }
          .width('100%')
        }

        if (this.decisionType === 'joint') {
          Text('关系')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
            .width('100%')
          if (this.relations.length === 0) {
            Text('还没有关系记录')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
          } else {
            Scroll() {
              Row({ space: 6 }) {
                ForEach(this.relations, (relation: RelationListItem) => {
                  this.relationChip(relation)
                }, (relation: RelationListItem) => `${relation.id}_${this.decisionRelationId === relation.id ? 1 : 0}`)
              }
            }
            .width('100%')
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
          }

          Text('结果')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
            .width('100%')
          TextInput({ text: this.decisionOutcome, placeholder: '共同实践的实际结果（可空）' })
            .id('review_decision_outcome')
            .fontSize(AppTheme.font.bodyStrong)
            .padding(AppTheme.spacing.s10)
            .backgroundColor(AppTheme.color.surface)
            .borderRadius(AppTheme.radius.sm)
            .border({ width: 0.5, color: AppTheme.color.border })
            .onChange((value: string) => {
              this.updateDecisionOutcome(value);
            })
          Text('对方可接受参与方式')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
            .width('100%')
          TextInput({ text: this.decisionParticipation, placeholder: '对方愿意以什么方式参与（可空）' })
            .id('review_decision_participation')
            .fontSize(AppTheme.font.bodyStrong)
            .padding(AppTheme.spacing.s10)
            .backgroundColor(AppTheme.color.surface)
            .borderRadius(AppTheme.radius.sm)
            .border({ width: 0.5, color: AppTheme.color.border })
            .onChange((value: string) => {
              this.decisionParticipation = value;
              this.persistDraft();
            })
        }

        if (this.decisionType === 'joint' || this.decisionType === 'switch') {
          Text('回看日期')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
            .width('100%')
          TextInput({ text: this.decisionReviewAt, placeholder: 'YYYY-MM-DD（可空）' })
            .id('review_decision_review_at')
            .fontSize(AppTheme.font.bodyStrong)
            .padding(AppTheme.spacing.s10)
            .backgroundColor(AppTheme.color.surface)
            .borderRadius(AppTheme.radius.sm)
            .border({ width: 0.5, color: AppTheme.color.border })
            .onChange((value: string) => {
              this.updateDecisionReviewAt(value);
            })
        }
      }
    }
    .width('100%')
    .padding(AppTheme.spacing.s16)
    .backgroundColor(AppTheme.color.surface)
    .borderRadius(AppTheme.radius.md)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  decisionPicker() {
    Column({ space: 8 }) {
      Text('涉及的决定')
        .fontSize(AppTheme.font.bodyStrong)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppTheme.color.text)
        .width('100%')
      if (this.decisions.length === 0) {
        Text('还没有决策记录')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
          .id('review_decision_empty')
      }
      ForEach(this.decisions, (decision: RecentDecisionItem) => {
        Column({ space: 2 }) {
          Text(decision.title)
            .fontSize(AppTheme.font.bodyStrong)
            .fontColor(this.isDecisionSelected(decision.id) ? AppTheme.color.primaryDeep : AppTheme.color.text)
            .width('100%')
          Text(decision.choice)
            .fontSize(AppTheme.font.caption)
            .fontColor(this.isDecisionSelected(decision.id) ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
            .width('100%')
        }
        .width('100%')
        .padding(AppTheme.spacing.s10)
        .backgroundColor(this.isDecisionSelected(decision.id) ? AppTheme.color.tint : AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .border({
          width: this.isDecisionSelected(decision.id) ? 1 : 0,
          color: AppTheme.color.borderSelected
        })
        .id(`review_decision_${decision.id}`)
        .onClick(() => {
          this.toggleDecision(decision.id);
        })
      }, (decision: RecentDecisionItem) => `${decision.id}_${this.isDecisionSelected(decision.id) ? 1 : 0}`)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
    Column() {
      if (this.saved) {
        Column({ space: 12 }) {
          Text('本期复盘已完成')
            .fontSize(AppTheme.font.title)
            .fontWeight(FontWeight.Medium)
            .fontColor(AppTheme.color.text)
          Text(this.stats.rangeLabel)
            .fontSize(AppTheme.font.bodyStrong)
            .fontColor(AppTheme.color.textSecondary)
          Text(this.savedSummary())
            .fontSize(AppTheme.font.subtitle)
            .lineHeight(roleLineHeight('body'))
            .fontColor(AppTheme.color.text)
            .textAlign(TextAlign.Center)
          if (this.lastRun !== null) {
            RunPathReplay({
              path: this.lastRun.path,
              extensions: this.lastRun.extensions,
              elapsedSeconds: this.lastRun.elapsedSeconds,
              budgetSeconds: this.lastRun.budgetSeconds,
              endKind: this.lastRun.endKind,
              idPrefix: 'review_replay'
            })
          }
          Text('再写一条')
            .fontSize(AppTheme.font.bodyStrong)
            .fontColor(AppTheme.color.primary)
            .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16, top: AppTheme.spacing.s8, bottom: AppTheme.spacing.s8 })
            .backgroundColor(AppTheme.color.tint)
            .borderRadius(AppTheme.radius.lg)
            .margin({ top: AppTheme.spacing.s8 })
            .onClick(() => {
              this.restart();
            })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding(AppTheme.spacing.s24)
        .transition(this.savedTransition())
      } else {
        Column() {
          this.runHeader()
          this.stepRail()

          Scroll(this.scroller) {
            Column({ space: AppTheme.spacing.s16 }) {
              Column({ space: AppTheme.spacing.s8 }) {
                this.stepCaption(this.activeZone)
                Text(ZONE_HINTS[this.activeZone])
                  .id('run.step.question')
                  .fontSize(AppTheme.font.title)
                  .fontWeight(FONT_WEIGHT.title)
                  .lineHeight(LINE_HEIGHT.title)
                  .fontColor(AppTheme.color.ink)
                  .width('100%')
                if (this.loadFailed && !this.isLoading) {
                  this.loadErrorRow()
                }
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)

              if (this.isLoading) {
                this.loadSkeleton()
              } else {
                Column({ space: AppTheme.spacing.s8 }) {
                  ForEach([this.activeZone], (zone: number) => {
                    this.stepHints()
                  }, (zone: number) => `hints_${zone}`)
                  this.zoneSection(this.activeZone)
                  if (this.activeZone === 0 && this.promptVisible && !this.monitorPaused && !this.subtractionDemo) {
                    ReviewPromptPanel({
                      period: this.period,
                      onAsk: (promptKey: string) => {
                        this.recordPromptAsk(promptKey);
                      },
                      onDismiss: () => {
                        this.promptVisible = false;
                      }
                    })
                  }
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }
            }
            .width('100%')
            .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16, top: AppTheme.spacing.s8, bottom: AppTheme.spacing.s16 })
            .alignItems(HorizontalAlign.Start)
          }
          .layoutWeight(1)
          .width('100%')
          .scrollBar(BarState.Off)
          .align(Alignment.Top)

          Column({ space: AppTheme.spacing.s8 }) {
            if (!this.isLoading) {
              if (this.metaOpen) {
                this.metaPanel()
              } else {
                this.planReturn()
                this.noReasonEntry()
                this.backEntry()
                this.saveNotice()
                this.runActions()
              }
            }
          }
          .width('100%')
          .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16, top: AppTheme.spacing.s8, bottom: AppTheme.spacing.s24 })
          .backgroundColor(AppTheme.color.page)
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .layoutWeight(1)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Transparent)

      this.sheetLayers()
    }
    .width('100%')
    .height('100%')
  }

  /** One half-modal layer at a time; its scrim keeps every first-screen key from responding. */
  @Builder
  sheetLayers() {
    if (this.anySheetOpen()) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(Color.Black)
        .opacity(0.3)
        .onClick(() => {
        })
      if (this.terminateOpen) {
        this.terminatePanel()
      } else {
        Column() {
          this.openSheetBody()
        }
        .width('100%')
        .height('72%')
        .backgroundColor(sheetHex())
        .borderRadius({ topLeft: AppTheme.radius.sheet, topRight: AppTheme.radius.sheet })
        .clip(true)
        .alignItems(HorizontalAlign.Start)
      }
    }
  }

  @Builder
  openSheetBody() {
    if (this.evidenceSheetVisible) {
      this.evidenceSheet()
    } else if (this.costSheetVisible) {
      this.costSheet()
    } else if (this.anchorSheetVisible) {
      this.anchorSheet()
    } else if (this.otherSheetVisible) {
      this.otherSheet()
    } else if (this.actSheetVisible) {
      this.actSheet()
    } else if (this.materialSheetVisible) {
      this.materialSheet()
    } else if (this.moreSheetVisible) {
      this.moreSheet()
    }
  }

  private anySheetOpen(): boolean {
    return this.terminateOpen || this.currentSheet() !== null;
  }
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
