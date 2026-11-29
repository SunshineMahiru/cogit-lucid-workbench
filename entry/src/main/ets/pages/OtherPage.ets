import { curves } from '@kit.ArkUI';
import { OfficialTokens } from '../theme/OfficialTokens';
import { officialSheetType } from '../components/OfficialSheets';
import { AppTheme } from '../theme/AppTheme';
import { SurfaceFace } from '../theme/Surface';
import { ClaimInkSpec, claimInkSpec } from '../theme/ClaimInkSpec';
import { STRENGTH_LIMITED } from '../analysis/evidence/StrengthMatrix';
import { sharedElementMotion } from '../theme/Motion';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard, OfficialListRow, OfficialSectionTitle, OfficialSkeleton } from '../components/OfficialBlocks';
import { OfficialPrimaryButton } from '../components/OfficialButtons';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { OtherVoiceSection } from '../components/OtherVoiceSection';
import { MyInferenceSection } from '../components/MyInferenceSection';
import { JointPracticeSection } from '../components/JointPracticeSection';
import { TextButton } from '../components/TextButton';
import { OtherService } from '../other/OtherService';
import {
  listenOtherRecords,
  notifyOtherRecords,
  stopListeningOtherRecords
} from '../other/OtherRecordSignal';
import {
  OtherFeedListener,
  OtherSectionSnapshot,
  listenOtherFeed,
  requestOtherSectionFocus,
  requestOtherSectionLoad,
  stopListeningOtherFeed
} from '../other/OtherSectionFeed';
import {
  INFERENCE_ZONES,
  InferenceZone,
  MyInference,
  Other,
  OtherReply,
  OtherVoice,
  inferenceStateText,
  inferenceZoneLabel
} from '../model/Other';
import { JointPractice, modeSourceLabel } from '../model/JointPractice';
import { TrustLevel } from '../model/TrustLevel';
import { SettingsStore } from '../settings/SettingsStore';
import { ReviewEntryParams } from '../review/StepEntry';
import { term } from '../settings/Terms';
import { otherTimeline, OtherTimelineDay, OtherTimelineEntry } from '../analysis/other/Timeline';
import { PersonModelSummary, personModelSummary } from '../analysis/other/PersonModel';
import { formatDate } from '../analysis/time/DateTime';
import { securityLevelText } from '../note';
import { ROUTES } from '../navigation/Routes';
import { ReviewRouteParams } from '../navigation/RouteParams';
import { STEP_MODEL } from '../analysis/run/Scheduler';

const TIERS: TrustLevel[] = [TrustLevel.FRIENDLY, TrustLevel.SINCERE, TrustLevel.TRANSPARENT];
const TIER_LABELS: string[] = ['友好', '真诚', '透明'];
const ROW_GAP: number = OfficialTokens.metric.gapMVp;
/** The timeline shows at most this many entries; the rest live in the editors below. */
const MAX_TIMELINE: number = 5;
const ZONE_NUMERALS: string[] = ['一', '两', '三', '四', '五'];

function tierLabel(value: TrustLevel): string {
  const index = TIERS.indexOf(value);
  return index < 0 ? TIER_LABELS[0] : TIER_LABELS[index];
}

/** Another person as a subject: their own words, my account, and their answer stay apart. */
@ComponentV2
export struct OtherPage {
  @Local others: Other[] = [];
  @Local selected: Other | null = null;
  @Local isLoading: boolean = true;
  @Local newAlias: string = '';
  @Local evidenceLink: string = '';
  @Local lookBackDaysText: string = '';
  @Local notice: string = '';
  @Local reduceMotion: boolean = false;
  /** Whether the selected person has any record at all; unknown until the count returns. */
  @Local hasRecords: boolean = false;
  @Local recordsKnown: boolean = false;
  /** One date-ordered timeline fed by the three sections' own reads. */
  @Local voices: OtherVoice[] = [];
  @Local inferences: MyInference[] = [];
  @Local joints: JointPractice[] = [];
  @Local replies: OtherReply[] = [];
  @Local voiceLoaded: boolean = false;
  @Local inferenceLoaded: boolean = false;
  @Local jointLoaded: boolean = false;
  @Local voiceFailed: boolean = false;
  @Local inferenceFailed: boolean = false;
  @Local jointFailed: boolean = false;
  @Local summary: PersonModelSummary | null = null;
  @Local replySheetVisible: boolean = false;
  @Local replyText: string = '';
  @Local replyTargetId: string = '';
  @Local replyError: string = '';
  @Local replySaving: boolean = false;
  /** The model summary is a fold: one line until the author opens it. */
  @Local summaryOpen: boolean = false;
  /** The no-inference rule is one line until the author opens it. */
  @Local zoneOpen: boolean = false;
  /** Evidence link and look-back stay off the first screen until the author opens them. */
  @Local settingsOpen: boolean = false;
  /** The disclosure step opens as one short sheet from its summary row. */
  @Local disclosureVisible: boolean = false;
  /** Person a step entry asked for; they are selected once the list is loaded. */
  private requestedOtherId: string = '';
  private listScroller: Scroller = new Scroller();
  private navStack: NavPathStack | null = null;
  private recordListener: (otherId: string) => void = (otherId: string): void => {
    if (this.selected !== null && this.selected.id === otherId) {
      this.refreshRecords(otherId);
    }
  };

  aboutToAppear(): void {
    listenOtherRecords(this.recordListener);
    listenOtherFeed(this.feedListener);
    this.load();
  }

  aboutToDisappear(): void {
    stopListeningOtherRecords(this.recordListener);
    stopListeningOtherFeed(this.feedListener);
  }

  /** The person's three record kinds decide the empty state; sections announce their saves. */
  private async refreshRecords(otherId: string): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || otherId.length === 0) {
      this.hasRecords = false;
      this.recordsKnown = false;
      return;
    }
    try {
      const service = await OtherService.open(hostContext);
      const voices = await service.voices(otherId);
      const inferences = await service.inferences(otherId);
      const joints = await service.joints(otherId);
      this.hasRecords = voices.length + inferences.length + joints.length > 0;
      this.recordsKnown = true;
    } catch (error) {
      this.hasRecords = false;
      this.recordsKnown = false;
    }
  }

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.isLoading = false;
      return;
    }
    try {
      const service = await OtherService.open(hostContext);
      this.others = await service.list();
      const settings = await SettingsStore.open(hostContext);
      this.reduceMotion = (await settings.load()).reduceMotion;
      if (this.requestedOtherId.length > 0) {
        const wanted = this.others.find((item: Other): boolean => item.id === this.requestedOtherId);
        this.requestedOtherId = '';
        this.resetTimeline();
        this.selected = wanted ?? null;
      } else if (this.selected !== null) {
        const current = this.others.find((item: Other): boolean => item.id === this.selected?.id);
        this.selected = current ?? null;
      }
      if (this.selected !== null) {
        await this.refreshRecords(this.selected.id);
      } else {
        this.hasRecords = false;
        this.recordsKnown = false;
      }
    } catch (error) {
      this.others = [];
    } finally {
      this.isLoading = false;
    }
  }

  private selectOther(item: Other): void {
    const motion = sharedElementMotion(this.reduceMotion);
    this.resetTimeline();
    this.getUIContext().animateTo({
      duration: motion.durationMs,
      curve: curves.cubicBezierCurve(motion.curve[0], motion.curve[1], motion.curve[2], motion.curve[3])
    }, () => {
      this.selected = item;
      this.notice = '';
    });
    this.refreshRecords(item.id);
  }

  private resetTimeline(): void {
    this.voices = [];
    this.inferences = [];
    this.joints = [];
    this.replies = [];
    this.summary = null;
    this.voiceLoaded = false;
    this.inferenceLoaded = false;
    this.jointLoaded = false;
    this.voiceFailed = false;
    this.inferenceFailed = false;
    this.jointFailed = false;
  }

  private refreshSummary(): void {
    this.summary = personModelSummary(this.inferences, this.replies, this.joints);
  }

  /** A one-row keyed list, so the face redraws when its strength or text changes. */
  private summaryRows(): PersonModelSummary[] {
    return this.summary === null ? [] : [this.summary];
  }

  /** One section read lands here; a failed read keeps what the timeline already shows. */
  private feedListener: OtherFeedListener = (snapshot: OtherSectionSnapshot): void => {
    if (this.selected === null || snapshot.otherId !== this.selected.id) {
      return;
    }
    if (snapshot.kind === 'voice') {
      this.voiceLoaded = true;
      this.voiceFailed = snapshot.failed;
      if (!snapshot.failed) {
        this.voices = snapshot.voices;
      }
    } else if (snapshot.kind === 'inference') {
      this.inferenceLoaded = true;
      this.inferenceFailed = snapshot.failed;
      if (!snapshot.failed) {
        this.inferences = snapshot.inferences;
        this.loadReplies(snapshot.inferences);
      }
    } else {
      this.jointLoaded = true;
      this.jointFailed = snapshot.failed;
      if (!snapshot.failed) {
        this.joints = snapshot.joints;
        this.refreshSummary();
      }
    }
  };

  private async loadReplies(inferences: MyInference[]): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.replies = [];
      this.refreshSummary();
      return;
    }
    try {
      const service = await OtherService.open(hostContext);
      const rows: OtherReply[] = [];
      for (const inference of inferences) {
        const reply = await service.reply(inference.id);
        if (reply !== null) {
          rows.push(reply);
        }
      }
      this.replies = rows;
    } catch (error) {
      this.replies = [];
    }
    this.refreshSummary();
  }

  private timelineLoading(): boolean {
    return !(this.voiceLoaded && this.inferenceLoaded && this.jointLoaded);
  }

  private timelineFailed(): boolean {
    return this.voiceFailed || this.inferenceFailed || this.jointFailed;
  }

  private retryTimeline(): void {
    this.voiceLoaded = false;
    this.inferenceLoaded = false;
    this.jointLoaded = false;
    this.voiceFailed = false;
    this.inferenceFailed = false;
    this.jointFailed = false;
    if (this.selected !== null) {
      requestOtherSectionLoad(this.selected.id);
    }
  }

  /** At most five entries fit the first screen; the editors below carry the rest. */
  private cappedDays(): OtherTimelineDay[] {
    const grouped = otherTimeline(this.voices, this.inferences, this.joints);
    const shown: OtherTimelineDay[] = [];
    let count = 0;
    for (const day of grouped) {
      if (count >= MAX_TIMELINE) {
        break;
      }
      const entries: OtherTimelineEntry[] = [];
      for (const entry of day.entries) {
        if (count >= MAX_TIMELINE) {
          break;
        }
        entries.push(entry);
        count += 1;
      }
      shown.push({ date: day.date, entries: entries });
    }
    return shown;
  }

  /** Block three reads as one line: how many zones are closed to inference. */
  private zoneSummaryText(): string {
    const count = this.selected === null ? 0 : this.selected.noInferenceZones.length;
    if (count === 0) {
      return '没有设置不推断的地方';
    }
    const numeral = count <= ZONE_NUMERALS.length ? ZONE_NUMERALS[count - 1] : `${count}`;
    return `${numeral}处不推断`;
  }

  private emptyPersonVisible(): boolean {
    return this.selected !== null && this.recordsKnown && !this.hasRecords;
  }

  private voiceOf(id: string): OtherVoice | null {
    const found = this.voices.find((item: OtherVoice): boolean => item.id === id);
    return found ?? null;
  }

  private inferenceOf(id: string): MyInference | null {
    const found = this.inferences.find((item: MyInference): boolean => item.id === id);
    return found ?? null;
  }

  private jointOf(id: string): JointPractice | null {
    const found = this.joints.find((item: JointPractice): boolean => item.id === id);
    return found ?? null;
  }

  private replyOf(inferenceId: string): OtherReply | null {
    const found = this.replies.find((item: OtherReply): boolean => item.inferenceId === inferenceId);
    return found ?? null;
  }

  private entryKey(entry: OtherTimelineEntry): string {
    const reply = entry.kind === 'held' ? this.replyOf(entry.id) : null;
    return `${entry.kind}_${entry.id}_${reply === null ? '' : reply.id}`;
  }

  private claimFont(spec: ClaimInkSpec): Resource {
    if (spec.fontToken === 'title') {
      return OfficialTokens.font.subtitleM;
    }
    return spec.fontToken === 'subtitle' ? OfficialTokens.font.bodyL : OfficialTokens.font.bodyM;
  }

  private claimWeight(spec: ClaimInkSpec): FontWeight {
    if (spec.fontWeight === 'Bold') {
      return FontWeight.Bold;
    }
    return spec.fontWeight === 'Medium' ? FontWeight.Medium : FontWeight.Regular;
  }

  private claimLine(spec: ClaimInkSpec): number {
    if (spec.fontToken === 'title') {
      return OfficialTokens.metric.lineSubtitle;
    }
    return spec.fontToken === 'subtitle' ? OfficialTokens.metric.lineTitle : OfficialTokens.metric.lineBody;
  }

  private claimInk(spec: ClaimInkSpec): ResourceColor {
    return spec.inkToken === 'ink' ? OfficialTokens.color.textPrimary : OfficialTokens.color.textSecondary;
  }

  /** The empty state leads to the record editor: move there and give it the keyboard. */
  private writeOne(): void {
    this.listScroller.scrollEdge(Edge.Bottom);
    this.getUIContext().getFocusController().requestFocus('inference_text');
  }

  private openReplySheet(): void {
    if (this.sheetOpen()) {
      return;
    }
    if (this.inferences.length === 0) {
      showFeedback(this.getUIContext(), '先写下一条我这一侧的记录，回应才有对象');
      return;
    }
    this.replyTargetId = this.inferences[0].id;
    this.replyText = '';
    this.replyError = '';
    this.replySaving = false;
    this.replySheetVisible = true;
  }

  private async saveReply(): Promise<void> {
    if (this.replySaving) {
      return;
    }
    const target = this.inferences.find((item: MyInference): boolean => item.id === this.replyTargetId);
    if (target === undefined) {
      this.replyError = '先选一条我这一侧的记录。';
      return;
    }
    if (this.replyText.trim().length === 0) {
      this.replyError = '先写下对方回应了什么。';
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    this.replySaving = true;
    try {
      const service = await OtherService.open(hostContext);
      const verdict = await service.answer(target, this.replyText);
      if (!verdict.accepted) {
        this.replyError = verdict.reason;
        this.replySaving = false;
        return;
      }
      this.replySaving = false;
      this.replySheetVisible = false;
      this.replyText = '';
      this.replyError = '';
      if (this.selected !== null) {
        requestOtherSectionLoad(this.selected.id);
        notifyOtherRecords(this.selected.id);
      }
    } catch (error) {
      this.replySaving = false;
      this.replyError = '没有存上，文字还在。';
    }
  }

  /** Child index of one inference row is no longer tracked; the reply sheet reloads in place. */
  private sheetOpen(): boolean {
    return this.replySheetVisible || this.disclosureVisible;
  }

  /** The revision step is the model-and-judgment zone of a review run. */
  private reviseModel(): void {
    if (this.navStack === null || this.selected === null || this.sheetOpen()) {
      return;
    }
    const params: ReviewRouteParams = { startZone: STEP_MODEL };
    this.navStack.pushPathByName(ROUTES.REVIEW, params);
  }

  private async create(): Promise<void> {
    if (this.newAlias.trim().length === 0) {
      showFeedback(this.getUIContext(), '先写一个代称，不写真实姓名');
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await OtherService.open(hostContext);
      const other = await service.create(this.newAlias);
      this.newAlias = '';
      await this.load();
      this.resetTimeline();
      this.selected = other;
      this.notice = '';
      notifyOtherRecords(other.id);
    } catch (error) {
      showFeedback(this.getUIContext(), '建立失败，请重试');
    }
  }

  private async changeTier(tier: TrustLevel): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selected === null) {
      return;
    }
    try {
      const service = await OtherService.open(hostContext);
      const verdict = await service.changeDisclosure(this.selected, tier, this.evidenceLink);
      this.notice = verdict.reason;
      if (verdict.accepted) {
        await this.load();
      }
    } catch (error) {
      showFeedback(this.getUIContext(), '披露层级保存失败');
    }
  }

  private async toggleZone(zone: InferenceZone): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selected === null) {
      return;
    }
    const next = this.selected;
    if (next.noInferenceZones.includes(zone)) {
      next.noInferenceZones = next.noInferenceZones.filter((item: InferenceZone): boolean => item !== zone);
    } else {
      next.noInferenceZones = next.noInferenceZones.concat([zone]);
    }
    try {
      const service = await OtherService.open(hostContext);
      await service.save(next);
      await this.load();
    } catch (error) {
      showFeedback(this.getUIContext(), '分区设置保存失败');
    }
  }

  private async setLookBack(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selected === null) {
      return;
    }
    const parsed = Number(this.lookBackDaysText.trim());
    const next = this.selected;
    next.lookBackAt = this.lookBackDaysText.trim().length === 0 || Number.isNaN(parsed) ?
      0 : Date.now() + Math.max(0, Math.round(parsed)) * 86400000;
    try {
      const service = await OtherService.open(hostContext);
      await service.save(next);
      this.lookBackDaysText = '';
      await this.load();
    } catch (error) {
      showFeedback(this.getUIContext(), '回看日保存失败');
    }
  }

  private banned(zone: InferenceZone): boolean {
    return this.selected !== null && this.selected.noInferenceZones.includes(zone);
  }

  private zoneColor(zone: InferenceZone): ResourceColor {
    return this.banned(zone) ? OfficialTokens.color.onBrand : OfficialTokens.color.textPrimary;
  }

  private zoneSurface(zone: InferenceZone): ResourceColor {
    return this.banned(zone) ? OfficialTokens.color.brand : OfficialTokens.color.secondary;
  }

  private otherSummary(item: Other): string {
    const banned = item.noInferenceZones.length;
    const zones = banned === 0 ? '未设禁推断分区' : `${banned} 个分区禁推断`;
    return `${tierLabel(item.disclosure)} · ${zones}`;
  }

  /** One disclosure step as a chip; selection shows in the fill and the label colour. */
  @Builder
  tierChoice(tier: TrustLevel) {
    Text(tierLabel(tier))
      .id(`other_tier_${tier}`)
      .fontSize(OfficialTokens.font.bodyM)
      .fontColor(this.selected !== null && this.selected.disclosure === tier ?
        OfficialTokens.color.onBrand : OfficialTokens.color.textPrimary)
      .padding({
        left: OfficialTokens.size.gapM,
        right: OfficialTokens.size.gapM,
        top: OfficialTokens.size.gapS,
        bottom: OfficialTokens.size.gapS
      })
      .constraintSize({ minHeight: OfficialTokens.size.touch })
      .textAlign(TextAlign.Center)
      .backgroundColor(this.selected !== null && this.selected.disclosure === tier ?
        OfficialTokens.color.brand : OfficialTokens.color.secondary)
      .borderRadius(OfficialTokens.radius.button)
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .onClick(() => {
        this.changeTier(tier);
        this.disclosureVisible = false;
      })
  }

  /** The subject's name and the reach of disclosure, then the boundary on their own words. */
  @Builder
  detailHeader() {
    if (this.selected !== null) {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        Column({ space: OfficialTokens.metric.gapVp }) {
          Column({ space: OfficialTokens.metric.tightGapVp }) {
            Text(this.selected.alias)
              .id('other.detail.alias')
              .fontSize(OfficialTokens.font.titleM)
              .fontWeight(FontWeight.Bold)
              .lineHeight(OfficialTokens.metric.lineSubtitle)
              .fontColor(OfficialTokens.color.textPrimary)
              .width('100%')
              .geometryTransition(`other_shared_${this.selected.id}`)
            Text('披露层级只描述范围，不产生任何推断许可。')
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textTertiary)
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)

          Row({ space: OfficialTokens.metric.gapVp }) {
            SymbolGlyph($r('sys.symbol.lock'))
              .id('other.privacy.lock')
              .fontSize(OfficialTokens.size.rowIcon)
              .fontColor([OfficialTokens.color.textTertiary])
            Text('对方自述正文隐藏，不出本机')
              .id('other.privacy.note')
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .layoutWeight(1)
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  /** The disclosure step as one summary row; the three choices live in a short sheet. */
  @Builder
  disclosureBlock() {
    if (this.selected !== null) {
      Row({ space: OfficialTokens.metric.gapVp }) {
        Text('披露范围')
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textSecondary)
          .layoutWeight(1)
        Text(tierLabel(this.selected.disclosure))
          .id('other.disclosure.value')
          .fontSize(OfficialTokens.font.bodyM)
          .fontWeight(FontWeight.Medium)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.brand)
        SymbolGlyph($r('sys.symbol.chevron_forward'))
          .fontSize(OfficialTokens.size.rowIcon)
          .fontColor([OfficialTokens.color.iconSecondary])
      }
      .id('other.disclosure.row')
      .width('100%')
      .height(OfficialTokens.metric.listRowVp)
      .alignItems(VerticalAlign.Center)
      .accessibilityText(`披露范围 ${tierLabel(this.selected.disclosure)}`)
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .onClick(() => {
        if (this.sheetOpen()) {
          return;
        }
        this.disclosureVisible = true;
      })
    }
  }

  /** The three disclosure steps as one sheet; closing keeps the current step. */
  @Builder
  disclosureSheet() {
    Column({ space: OfficialTokens.metric.gapMVp }) {
      Text('披露范围')
        .fontSize(OfficialTokens.font.titleS)
        .fontWeight(FontWeight.Bold)
        .lineHeight(OfficialTokens.metric.lineTitle)
        .fontColor(OfficialTokens.color.textPrimary)
        .width('100%')
      Text('只描述范围，不产生任何推断许可。')
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textSecondary)
        .width('100%')
      Row({ space: OfficialTokens.metric.gapVp }) {
        ForEach(TIERS, (tier: TrustLevel) => {
          this.tierChoice(tier)
        }, (tier: TrustLevel) => `${tier}_${this.selected?.disclosure ?? ''}`)
      }
      .width('100%')
    }
    .width('100%')
    .padding(OfficialTokens.size.gapL)
    .alignItems(HorizontalAlign.Start)
  }

  /** Block three: how many zones are closed to inference; tap opens the one-line rule. */
  @Builder
  zoneBlock() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Row({ space: OfficialTokens.metric.gapVp }) {
        Text(this.zoneSummaryText())
          .id('other.zone.summary')
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .maxLines(1)
          .layoutWeight(1)
        SymbolGlyph($r('sys.symbol.chevron_down'))
          .fontSize(OfficialTokens.size.rowIcon)
          .fontColor([OfficialTokens.color.iconSecondary])
          .rotate({ angle: this.zoneOpen ? 180 : 0 })
      }
      .id('other.zone.toggle')
      .width('100%')
      .constraintSize({ minHeight: OfficialTokens.size.touch })
      .alignItems(VerticalAlign.Center)
      .onClick(() => {
        this.zoneOpen = !this.zoneOpen;
      })
      if (this.zoneOpen) {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(INFERENCE_ZONES, (zone: InferenceZone) => {
            Text(inferenceZoneLabel(zone))
              .id(`other_zone_${zone}`)
              .fontSize(OfficialTokens.font.bodyM)
              .fontColor(this.zoneColor(zone))
              .padding({
                left: OfficialTokens.size.gapM,
                right: OfficialTokens.size.gapM,
                top: OfficialTokens.size.gapS,
                bottom: OfficialTokens.size.gapS
              })
              .constraintSize({ minHeight: OfficialTokens.size.touch })
              .textAlign(TextAlign.Center)
              .margin({ right: OfficialTokens.metric.gapVp, bottom: OfficialTokens.metric.gapVp })
              .backgroundColor(this.zoneSurface(zone))
              .borderRadius(OfficialTokens.radius.button)
              .clickEffect({ level: ClickEffectLevel.LIGHT })
              .onClick(() => {
                this.toggleZone(zone);
              })
          }, (zone: InferenceZone) =>
            `${zone}_${this.selected?.noInferenceZones.includes(zone) ? 1 : 0}`)
        }
        .width('100%')
        Text('选中的分区禁止推断，任何路径不得放宽。')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** Evidence link and look-back: off the first screen until the author opens them. */
  @Builder
  settingsFold() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Text(this.settingsOpen ? '收起更多设置' : '更多设置')
        .id('other.settings.toggle')
        .fontSize(OfficialTokens.font.bodyM)
        .fontColor(OfficialTokens.color.brand)
        .width('100%')
        .constraintSize({ minHeight: OfficialTokens.size.touch })
        .onClick(() => {
          this.settingsOpen = !this.settingsOpen;
        })
      if (this.settingsOpen) {
        TextInput({ text: this.evidenceLink, placeholder: '升级需要链接一次检验事件的 id' })
          .id('other_evidence_link')
          .fontSize(OfficialTokens.font.bodyM)
          .backgroundColor(OfficialTokens.color.secondary)
          .onChange((value: string) => {
            this.evidenceLink = value;
          })
        Row({ space: OfficialTokens.metric.gapVp }) {
          TextInput({ text: this.lookBackDaysText, placeholder: '多少天之后回看（可空）' })
            .id('other_look_back_days')
            .fontSize(OfficialTokens.font.bodyM)
            .layoutWeight(1)
            .backgroundColor(OfficialTokens.color.secondary)
            .onChange((value: string) => {
              this.lookBackDaysText = value;
            })
          TextButton({
            label: '设定',
            buttonId: 'other_look_back_set',
            muted: true,
            onTap: () => {
              this.setLookBack();
            }
          })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        Text('回看日由本人设定，到期只在痕迹里列一行，不发通知。')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
        if (this.notice.length > 0) {
          Text(this.notice)
            .id('other_notice')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.warning)
            .width('100%')
        }
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** A subject with no records yet: one sentence and the way to write the first one. */
  @Builder
  emptyPersonState() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Text('这里没有关于这个人的记录。')
        .id('other.empty.note')
        .fontSize(OfficialTokens.font.bodyM)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textSecondary)
        .textAlign(TextAlign.Center)
        .width('100%')
      TextButton({
        label: '写一条',
        buttonId: 'other.empty.write',
        muted: true,
        onTap: () => {
          this.writeOne();
        }
      })
    }
    .width('100%')
    .padding({ top: OfficialTokens.size.gapL, bottom: OfficialTokens.size.gapL })
    .alignItems(HorizontalAlign.Center)
  }

  /** The model summary folds to one line; opening it lists the claim, its label and its reason. */
  @Builder
  summaryFold(summary: PersonModelSummary) {
    SurfaceFace({ form: 'held', nodeId: 'other.model.summary' }) {
      Column({ space: OfficialTokens.metric.gapVp }) {
        Row({ space: OfficialTokens.metric.gapVp }) {
          Text('模型摘要')
            .id('other.model.summary.title')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .layoutWeight(1)
            .constraintSize({ minHeight: OfficialTokens.size.touch })
            .onClick(() => {
              this.summaryOpen = !this.summaryOpen;
            })
          SymbolGlyph($r('sys.symbol.chevron_down'))
            .fontSize(OfficialTokens.size.rowIcon)
            .fontColor([OfficialTokens.color.iconSecondary])
            .rotate({ angle: this.summaryOpen ? 180 : 0 })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        if (this.summaryOpen) {
          Text(summary.text)
            .id('other.model.summary.text')
            .fontSize(this.claimFont(claimInkSpec(summary.strength)))
            .fontWeight(this.claimWeight(claimInkSpec(summary.strength)))
            .lineHeight(this.claimLine(claimInkSpec(summary.strength)))
            .fontColor(this.claimInk(claimInkSpec(summary.strength)))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
          Text(claimInkSpec(summary.strength).label)
            .id('other.model.summary.label')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textTertiary)
            .maxLines(1)
            .width('100%')
          Text(summary.downgradeReason)
            .id('other.model.summary.reason')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textTertiary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  dayHeader(date: string) {
    Text(date)
      .id(`other.day_${date}`)
      .fontSize(OfficialTokens.font.bodyS)
      .lineHeight(OfficialTokens.metric.lineNote)
      .fontColor(OfficialTokens.color.textTertiary)
      .width('100%')
      .padding({ top: OfficialTokens.size.gapS })
  }

  @Builder
  voiceRow(item: OtherVoice) {
    SurfaceFace({ form: 'open', nodeId: `voice_face_${item.id}` }) {
      Column({ space: OfficialTokens.metric.gapVp }) {
        Text('对方自述')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
        Row({ space: OfficialTokens.metric.gapVp }) {
          Text(formatDate(item.saidAt))
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textTertiary)
          Text(securityLevelText(item.level))
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textTertiary)
        }
        .width('100%')
        Text('正文已隐藏')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
      }
      .id(`voice_row_${item.id}`)
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  factRow(item: JointPractice) {
    SurfaceFace({ form: 'open', nodeId: `joint_face_${item.id}` }) {
      Column({ space: OfficialTokens.metric.gapVp }) {
        Text('共同实践')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
        Text(item.task)
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .width('100%')
        Text(`${modeSourceLabel(item.modeSource)} · ${item.outcome.length === 0 ?
          '还没有实际结果' : '已有实际结果'}`)
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
        if (item.outcome.length > 0) {
          Text(item.outcome)
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textPrimary)
            .width('100%')
        }
      }
      .id(`joint_row_${item.id}`)
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .onClick(() => {
        if (this.selected !== null) {
          requestOtherSectionFocus('joint', this.selected.id, item.id);
        }
      })
    }
  }

  @Builder
  heldRow(item: MyInference) {
    SurfaceFace({ form: 'held', nodeId: `inference_face_${item.id}` }) {
      Column({ space: OfficialTokens.metric.gapVp }) {
        Text('我的推断')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
        Text(item.text)
          .fontSize(this.claimFont(claimInkSpec(this.replyOf(item.id) === null ?
            1 : STRENGTH_LIMITED)))
          .fontWeight(this.claimWeight(claimInkSpec(this.replyOf(item.id) === null ?
            1 : STRENGTH_LIMITED)))
          .lineHeight(this.claimLine(claimInkSpec(this.replyOf(item.id) === null ?
            1 : STRENGTH_LIMITED)))
          .fontColor(this.claimInk(claimInkSpec(this.replyOf(item.id) === null ?
            1 : STRENGTH_LIMITED)))
          .width('100%')
        Text(inferenceStateText(item))
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
        if (this.replyOf(item.id) !== null) {
          Column({ space: OfficialTokens.metric.tightGapVp }) {
            Text('对方回应')
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .width('100%')
            Text(this.replyMeta(item))
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textTertiary)
              .width('100%')
            Text(this.replyTextOf(item.id))
              .fontSize(OfficialTokens.font.bodyM)
              .lineHeight(OfficialTokens.metric.lineBody)
              .fontColor(OfficialTokens.color.textPrimary)
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
      }
      .id(`inference_row_${item.id}`)
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .onClick(() => {
        if (this.selected !== null) {
          requestOtherSectionFocus('inference', this.selected.id, item.id);
        }
      })
    }
  }

  private replyTextOf(inferenceId: string): string {
    const reply = this.replyOf(inferenceId);
    return reply === null ? '' : reply.text;
  }

  private replyMeta(item: MyInference): string {
    const reply = this.replyOf(item.id);
    return reply === null ? '' : `${formatDate(reply.repliedAt)} · ${securityLevelText(reply.level)}`;
  }

  @Builder
  timelineSkeletonRecord(height: number) {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Row()
        .width('30%')
        .height(OfficialTokens.size.gapM)
        .backgroundColor(OfficialTokens.color.skeleton)
        .borderRadius(OfficialTokens.radius.small)
      Row()
        .width('100%')
        .height(height)
        .backgroundColor(OfficialTokens.color.skeleton)
        .borderRadius(OfficialTokens.radius.card)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  timelineSkeleton() {
    Column({ space: ROW_GAP }) {
      this.timelineSkeletonRecord(56)
      this.timelineSkeletonRecord(72)
      this.timelineSkeletonRecord(56)
      this.timelineSkeletonRecord(72)
      this.timelineSkeletonRecord(56)
    }
    .id('other.timeline.skeleton')
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  timelineErrorRow() {
    Row({ space: OfficialTokens.metric.gapVp }) {
      Text('没有读出来。')
        .id('other.timeline.error')
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textSecondary)
        .layoutWeight(1)
      Text('重试')
        .id('other.timeline.retry')
        .fontSize(OfficialTokens.font.bodyM)
        .fontColor(OfficialTokens.color.brand)
        .constraintSize({ minHeight: OfficialTokens.size.touch })
        .onClick(() => {
          this.retryTimeline();
        })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  timelineRecovery() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Text('没有读出来。')
        .id('other.timeline.recovery')
        .fontSize(OfficialTokens.font.bodyM)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textSecondary)
        .textAlign(TextAlign.Center)
        .width('100%')
      TextButton({
        label: '重试',
        buttonId: 'other.timeline.recovery.retry',
        muted: true,
        onTap: () => {
          this.retryTimeline();
        }
      })
    }
    .width('100%')
    .padding({ top: OfficialTokens.size.gapL, bottom: OfficialTokens.size.gapL })
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  replySheet() {
    Column({ space: OfficialTokens.metric.gapMVp }) {
      Column({ space: OfficialTokens.metric.gapVp }) {
        Text('记下回应')
          .fontSize(OfficialTokens.font.subtitleM)
          .fontWeight(FontWeight.Medium)
          .lineHeight(OfficialTokens.metric.lineSubtitle)
          .fontColor(OfficialTokens.color.textPrimary)
          .width('100%')
        Text('回应接在一条我这一侧的记录下，不引用被隐藏的自述正文。')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      OfficialListCard() {
        ForEach(this.inferences, (item: MyInference) => {
          OfficialListRow({
            rowId: `other_reply_target_${item.id}`,
            inGroup: true,
            primaryText: item.text,
            secondaryText: inferenceStateText(item),
            a11yText: item.text,
            onTap: () => {
              this.replyTargetId = item.id;
              this.replyError = '';
            }
          })
        }, (item: MyInference) => `${item.id}_${this.replyTargetId}`)
      }

      TextArea({ text: this.replyText, placeholder: '对方回应了什么' })
        .id('other_reply_text')
        .fontSize(OfficialTokens.font.bodyM)
        .height(120)
        .backgroundColor(OfficialTokens.color.secondary)
        .onChange((value: string) => {
          this.replyText = value;
        })

      if (this.replyError.length > 0) {
        Text(this.replyError)
          .id('other_reply_error')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.warning)
          .width('100%')
      }

      Row({ space: OfficialTokens.metric.gapMVp }) {
        TextButton({
          label: '取消',
          buttonId: 'other_reply_cancel',
          muted: true,
          onTap: () => {
            this.replySheetVisible = false;
          }
        })
        Blank().layoutWeight(1)
        OfficialPrimaryButton({
          label: this.replySaving ? '正在保存，请稍候…' : '保存回应',
          buttonId: 'other_reply_save',
          allowsTap: !this.replySaving,
          onTap: () => {
            this.saveReply();
          }
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
    .id('other.reply.sheet')
    .width('100%')
    .height('100%')
    .padding({
      left: OfficialTokens.size.pageStart,
      right: OfficialTokens.size.pageEnd,
      top: OfficialTokens.size.gapL,
      bottom: OfficialTokens.size.pageEnd
    })
    .backgroundColor(AppTheme.color.surface)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  actionsRow() {
    Row({ space: OfficialTokens.metric.gapMVp }) {
      TextButton({
        label: '修订模型',
        buttonId: 'other_revise_model',
        muted: true,
        onTap: () => {
          this.reviseModel();
        }
      })
      Blank().layoutWeight(1)
      OfficialPrimaryButton({
        label: '记下回应',
        buttonId: 'other_reply_open',
        onTap: () => {
          this.openReplySheet();
        }
      })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  timelineRow(entry: OtherTimelineEntry) {
    if (entry.kind === 'voice' && this.voiceOf(entry.id) !== null) {
      this.voiceRow(this.voiceOf(entry.id) as OtherVoice)
    } else if (entry.kind === 'fact' && this.jointOf(entry.id) !== null) {
      this.factRow(this.jointOf(entry.id) as JointPractice)
    } else if (entry.kind === 'held' && this.inferenceOf(entry.id) !== null) {
      this.heldRow(this.inferenceOf(entry.id) as MyInference)
    }
  }

  @Builder
  body() {
    List({ space: ROW_GAP, scroller: this.listScroller }) {
      if (this.selected !== null) {
        ListItem() {
          this.detailHeader()
        }
        ForEach(this.summaryRows(), (item: PersonModelSummary) => {
          ListItem() {
            this.summaryFold(item)
          }
        }, (item: PersonModelSummary) => `${item.strength}_${item.text}`)
        if (this.emptyPersonVisible()) {
          ListItem() {
            this.emptyPersonState()
          }
        }
        ListItem() {
          this.disclosureBlock()
        }
        if (this.cappedDays().length === 0 && this.timelineLoading()) {
          ListItem() {
            this.timelineSkeleton()
          }
        } else if (this.cappedDays().length === 0 && this.timelineFailed()) {
          ListItem() {
            this.timelineRecovery()
          }
        } else {
          if (this.timelineFailed()) {
            ListItem() {
              this.timelineErrorRow()
            }
          }
          ForEach(this.cappedDays(), (day: OtherTimelineDay) => {
            ListItem() {
              this.dayHeader(day.date)
            }
            ForEach(day.entries, (entry: OtherTimelineEntry) => {
              ListItem() {
                this.timelineRow(entry)
              }
            }, (entry: OtherTimelineEntry) => this.entryKey(entry))
          }, (day: OtherTimelineDay) => day.date)
        }
        ListItem() {
          this.zoneBlock()
        }
        ListItem() {
          this.actionsRow()
        }
        ListItem() {
          OtherVoiceSection({ otherId: this.selected.id })
        }
        ListItem() {
          MyInferenceSection({ other: this.selected })
        }
        ListItem() {
          JointPracticeSection({ otherId: this.selected.id })
        }
        ListItem() {
          this.settingsFold()
        }
      } else {
        ListItem() {
          Column({ space: OfficialTokens.metric.gapMVp }) {
            Column() {
              OfficialSectionTitle({ title: '记一个人' })
            }
            .width('100%')

            OfficialListRow({
              roundTop: true,
              roundBottom: true
            }) {
              Column({ space: OfficialTokens.metric.gapVp }) {
                TextInput({ text: this.newAlias, placeholder: '代称，不写真实姓名' })
                  .id('other_alias')
                  .fontSize(OfficialTokens.font.bodyM)
                  .backgroundColor(OfficialTokens.color.secondary)
                  .onChange((value: string) => {
                    this.newAlias = value;
                  })
                Row() {
                  TextButton({
                    label: '建立',
                    buttonId: 'other_create',
                    emphasized: true,
                    onTap: () => {
                      this.create();
                    }
                  })
                  Blank()
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)
                Text('对方是能回应、修正、共同参与的主体，不是我立法的对象。')
                  .fontSize(OfficialTokens.font.bodyS)
                  .lineHeight(OfficialTokens.metric.lineNote)
                  .fontColor(OfficialTokens.color.textTertiary)
                  .width('100%')
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        ListItem() {
          if (this.isLoading) {
            OfficialSkeleton({ rowCount: 4, skeletonId: 'other_loading' })
          } else if (this.others.length === 0) {
            NoteEmptyState({
              title: '还没有记录任何人',
              hint: '先写一个代称。',
              dashed: true
            })
          } else {
            Column({ space: OfficialTokens.metric.gapMVp }) {
              OfficialSectionTitle({ title: `全部代称 ${this.others.length} 个` })
              OfficialListCard() {
                ForEach(this.others, (item: Other, index: number) => {
                  OfficialListRow({
                    rowId: `other_row_${item.id}`,
                    inGroup: true,
                    dividerTop: index > 0,
                    primaryText: item.alias,
                    secondaryText: this.otherSummary(item),
                    showChevron: true,
                    a11yText: item.alias,
                    onTap: () => {
                      this.selectOther(item);
                    }
                  })
                }, (item: Other) =>
                  `${item.id}_${item.disclosure}_${item.noInferenceZones.length}_${item.lookBackAt}`)
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
        }
      }
    }
    .id('other_page_list')
    .width('100%')
    .height('100%')
    .padding({
      left: OfficialTokens.size.pageStart,
      right: OfficialTokens.size.pageEnd,
      top: OfficialTokens.size.gapM,
      bottom: OfficialTokens.size.pageEnd
    })
    .scrollBar(BarState.Off)
    .backgroundColor(Color.Transparent)
    .bindSheet($$this.replySheetVisible, this.replySheet(), {
      height: 560,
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

  @Builder
  pageBody() {
    Stack() {
      this.body()
    }
    .width('100%')
    .height('100%')
    .bindSheet($$this.disclosureVisible, this.disclosureSheet(), {
      detents: [260],
      detentSelection: 260,
      dragBar: true,
      showClose: true,
      preferType: officialSheetType(this.getUIContext()),
      maskColor: OfficialTokens.color.mask,
      backgroundColor: OfficialTokens.color.sheet
    })
  }

  build() {
    AppDestination({
      route: 'other',
      title: term('other'),
      content: () => {
        this.pageBody();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
        const params = context.pathInfo.param as ReviewEntryParams | undefined;
        this.requestedOtherId = params?.otherId ?? '';
      }
    })
  }
}
