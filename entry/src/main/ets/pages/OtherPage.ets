import { curves } from '@kit.ArkUI';
import { AppTheme, FONT_WEIGHT, LINE_HEIGHT, sheetHex } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { ROLE_LINE_HEIGHT, SurfaceFace } from '../theme/Surface';
import { roleLineHeight } from '../theme/SurfaceSpec';
import { ClaimInkSpec, claimInkSpec } from '../theme/ClaimInkSpec';
import { STRENGTH_LIMITED } from '../analysis/evidence/StrengthMatrix';
import { sharedElementMotion } from '../theme/Motion';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { OfficialListRow } from '../components/OfficialBlocks';
import { SectionCard } from '../components/SectionCard';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { OtherVoiceSection } from '../components/OtherVoiceSection';
import { MyInferenceSection } from '../components/MyInferenceSection';
import { JointPracticeSection } from '../components/JointPracticeSection';
import { TextButton } from '../components/TextButton';
import { WhySheet, WHY_OTHER_SEPARATE } from '../components/WhySheet';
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
  /** The why half-modal masks the first screen while it is open. */
  @Local whyVisible: boolean = false;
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

  /** Switching subjects starts from the list, so this returns to it and drops the selection. */
  private backToList(): void {
    const motion = sharedElementMotion(this.reduceMotion);
    this.resetTimeline();
    this.getUIContext().animateTo({
      duration: motion.durationMs,
      curve: curves.cubicBezierCurve(motion.curve[0], motion.curve[1], motion.curve[2], motion.curve[3])
    }, () => {
      this.selected = null;
      this.notice = '';
      this.evidenceLink = '';
      this.hasRecords = false;
      this.recordsKnown = false;
    });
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
      return AppTheme.font.title;
    }
    return spec.fontToken === 'subtitle' ? AppTheme.font.subtitle : AppTheme.font.body;
  }

  private claimWeight(spec: ClaimInkSpec): FontWeight {
    if (spec.fontWeight === 'Bold') {
      return FontWeight.Bold;
    }
    return spec.fontWeight === 'Medium' ? FontWeight.Medium : FontWeight.Regular;
  }

  private claimLine(spec: ClaimInkSpec): number {
    if (spec.fontToken === 'title') {
      return roleLineHeight('claimSettled');
    }
    return roleLineHeight(spec.fontToken === 'subtitle' ? 'claimHeld' : 'claimLead');
  }

  private claimInk(spec: ClaimInkSpec): ResourceColor {
    return spec.inkToken === 'ink' ? AppTheme.color.ink : AppTheme.color.inkQuiet;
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
    return this.replySheetVisible || this.whyVisible;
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
    return this.banned(zone) ? AppTheme.color.ink : AppTheme.color.inkQuiet;
  }

  private zoneBorder(zone: InferenceZone): ResourceColor {
    return this.banned(zone) ? AppTheme.color.inkQuiet : AppTheme.color.border;
  }

  private otherSummary(item: Other): string {
    const banned = item.noInferenceZones.length;
    const zones = banned === 0 ? '未设禁推断分区' : `${banned} 个分区禁推断`;
    return `${tierLabel(item.disclosure)} · ${zones}`;
  }

  /** One disclosure step as a text tag; selection shows in the text and the outline. */
  @Builder
  tierChoice(tier: TrustLevel) {
    Text(tierLabel(tier))
      .id(`other_tier_${tier}`)
      .fontSize(AppTheme.font.caption)
      .fontWeight(FONT_WEIGHT.caption)
      .lineHeight(ROLE_LINE_HEIGHT.label)
      .fontColor(this.selected !== null && this.selected.disclosure === tier ?
        AppTheme.color.ink : AppTheme.color.inkQuiet)
      .padding({
        left: AppTheme.spacing.s12,
        right: AppTheme.spacing.s12,
        top: AppTheme.spacing.s8,
        bottom: AppTheme.spacing.s8
      })
      .constraintSize({ minHeight: AppTheme.spacing.touchMin })
      .textAlign(TextAlign.Center)
      .borderRadius(AppTheme.radius.badge)
      .border({
        width: 1,
        color: this.selected !== null && this.selected.disclosure === tier ?
          AppTheme.color.inkQuiet : AppTheme.color.border
      })
      .onClick(() => {
        this.changeTier(tier);
      })
  }

  /** The subject's name and the reach of disclosure, then the boundary on their own words. */
  @Builder
  detailHeader() {
    if (this.selected !== null) {
      Column({ space: AppTheme.spacing.s8 }) {
        Row({ space: AppTheme.spacing.s8 }) {
          TextButton({
            label: '返回列表',
            buttonId: 'other.back_to_list',
            onTap: () => {
              this.backToList();
            }
          })
          Blank()
          Text('为什么')
            .id('other.why')
            .fontSize(AppTheme.font.body)
            .fontWeight(FONT_WEIGHT.bodyStrong)
            .lineHeight(roleLineHeight('body'))
            .fontColor(AppTheme.color.inkQuiet)
            .padding({ left: AppTheme.spacing.s12, right: AppTheme.spacing.s12 })
            .constraintSize({ minHeight: AppTheme.spacing.touchMin })
            .onClick(() => {
              this.whyVisible = true;
            })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        Column({ space: AppTheme.spacing.s8 }) {
          Column({ space: AppTheme.spacing.s2 }) {
            Text(this.selected.alias)
              .id('other.detail.alias')
              .fontSize(AppTheme.font.title)
              .fontWeight(FontWeight.Bold)
              .lineHeight(LINE_HEIGHT.title)
              .fontColor(AppTheme.color.ink)
              .width('100%')
              .geometryTransition(`other_shared_${this.selected.id}`)
            Text('披露层级只描述范围，不产生任何推断许可。')
              .fontSize(AppTheme.font.caption)
              .fontWeight(FONT_WEIGHT.caption)
              .lineHeight(ROLE_LINE_HEIGHT.label)
              .fontColor(AppTheme.color.inkQuiet)
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          Row({ space: AppTheme.spacing.s8 }) {
            SymbolGlyph($r('sys.symbol.lock'))
              .id('other.privacy.lock')
              .fontSize(AppTheme.font.bodyStrong)
              .fontColor([AppTheme.color.inkQuiet])
            Text('对方自述正文隐藏，不出本机')
              .id('other.privacy.note')
              .fontSize(AppTheme.font.note)
              .fontWeight(FONT_WEIGHT.note)
              .lineHeight(LINE_HEIGHT.note)
              .fontColor(AppTheme.color.inkQuiet)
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

  /** Block two: how far disclosure reaches, one row of three tags. */
  @Builder
  disclosureBlock() {
    Row({ space: AppTheme.spacing.s8 }) {
      ForEach(TIERS, (tier: TrustLevel) => {
        this.tierChoice(tier)
      }, (tier: TrustLevel) => `${tier}_${this.selected?.disclosure ?? ''}`)
    }
    .id('other.disclosure.row')
    .width('100%')
  }

  /** Block three: how many zones are closed to inference; tap opens the one-line rule. */
  @Builder
  zoneBlock() {
    Column({ space: AppTheme.spacing.s8 }) {
      Row({ space: AppTheme.spacing.s8 }) {
        Text(this.zoneSummaryText())
          .id('other.zone.summary')
          .fontSize(AppTheme.font.body)
          .fontWeight(FONT_WEIGHT.body)
          .lineHeight(roleLineHeight('body'))
          .fontColor(AppTheme.color.inkQuiet)
          .maxLines(1)
          .layoutWeight(1)
      }
      .id('other.zone.toggle')
      .width('100%')
      .constraintSize({ minHeight: AppTheme.spacing.touchMin })
      .onClick(() => {
        this.zoneOpen = !this.zoneOpen;
      })
      if (this.zoneOpen) {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(INFERENCE_ZONES, (zone: InferenceZone) => {
            Text(inferenceZoneLabel(zone))
              .id(`other_zone_${zone}`)
              .fontSize(AppTheme.font.caption)
              .fontWeight(FONT_WEIGHT.caption)
              .lineHeight(ROLE_LINE_HEIGHT.label)
              .fontColor(this.zoneColor(zone))
              .padding({
                left: AppTheme.spacing.s12,
                right: AppTheme.spacing.s12,
                top: AppTheme.spacing.s4,
                bottom: AppTheme.spacing.s4
              })
              .constraintSize({ minHeight: AppTheme.spacing.touchMin })
              .textAlign(TextAlign.Center)
              .margin({ right: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
              .borderRadius(AppTheme.radius.badge)
              .border({ width: 1, color: this.zoneBorder(zone) })
              .onClick(() => {
                this.toggleZone(zone);
              })
          }, (zone: InferenceZone) =>
            `${zone}_${this.selected?.noInferenceZones.includes(zone) ? 1 : 0}`)
        }
        .width('100%')
        Text('选中的分区禁止推断，任何路径不得放宽。')
          .fontSize(AppTheme.font.note)
          .fontWeight(FONT_WEIGHT.note)
          .lineHeight(LINE_HEIGHT.note)
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** Evidence link and look-back: off the first screen until the author opens them. */
  @Builder
  settingsFold() {
    Column({ space: AppTheme.spacing.s8 }) {
      Text('更多设置')
        .id('other.settings.toggle')
        .fontSize(AppTheme.font.caption)
        .fontWeight(FONT_WEIGHT.caption)
        .lineHeight(ROLE_LINE_HEIGHT.label)
        .fontColor(AppTheme.color.inkQuiet)
        .width('100%')
        .constraintSize({ minHeight: AppTheme.spacing.touchMin })
        .onClick(() => {
          this.settingsOpen = !this.settingsOpen;
        })
      if (this.settingsOpen) {
        TextInput({ text: this.evidenceLink, placeholder: '升级需要链接一次检验事件的 id' })
          .id('other_evidence_link')
          .fontSize(AppTheme.font.caption)
          .padding(AppTheme.spacing.s8)
          .backgroundColor(AppTheme.color.surfaceAlt)
          .borderRadius(AppTheme.radius.sm)
          .onChange((value: string) => {
            this.evidenceLink = value;
          })
        Row({ space: AppTheme.spacing.s8 }) {
          TextInput({ text: this.lookBackDaysText, placeholder: '多少天之后回看（可空）' })
            .id('other_look_back_days')
            .fontSize(AppTheme.font.caption)
            .layoutWeight(1)
            .padding(AppTheme.spacing.s8)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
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
        Text('回看日由本人设定，到期只在痕迹里列一行，不发通知。')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
        if (this.notice.length > 0) {
          Text(this.notice)
            .id('other_notice')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.warning)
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
    Column({ space: AppTheme.spacing.s8 }) {
      Text('这里没有关于这个人的记录。')
        .id('other.empty.note')
        .fontSize(AppTheme.font.body)
        .fontWeight(FONT_WEIGHT.body)
        .lineHeight(LINE_HEIGHT.body)
        .fontColor(AppTheme.color.inkQuiet)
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
    .padding({ top: AppTheme.spacing.s16, bottom: AppTheme.spacing.s16 })
    .alignItems(HorizontalAlign.Center)
  }

  /** The model summary folds to one line; opening it lists the claim, its label and its reason. */
  @Builder
  summaryFold(summary: PersonModelSummary) {
    SurfaceFace({ form: 'held', contentPadding: AppTheme.spacing.s16, nodeId: 'other.model.summary' }) {
      Column({ space: AppTheme.spacing.s8 }) {
        Text('模型摘要')
          .id('other.model.summary.title')
          .fontSize(AppTheme.font.caption)
          .fontWeight(FONT_WEIGHT.caption)
          .lineHeight(ROLE_LINE_HEIGHT.label)
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
          .constraintSize({ minHeight: AppTheme.spacing.touchMin })
          .onClick(() => {
            this.summaryOpen = !this.summaryOpen;
          })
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
            .fontSize(AppTheme.font.caption)
            .fontWeight(FONT_WEIGHT.caption)
            .lineHeight(ROLE_LINE_HEIGHT.label)
            .fontColor(AppTheme.color.inkQuiet)
            .maxLines(1)
            .width('100%')
          Text(summary.downgradeReason)
            .id('other.model.summary.reason')
            .fontSize(AppTheme.font.note)
            .fontWeight(FONT_WEIGHT.note)
            .lineHeight(roleLineHeight('note'))
            .fontColor(AppTheme.color.inkQuiet)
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
      .fontSize(AppTheme.font.reading)
      .fontWeight(FONT_WEIGHT.reading)
      .lineHeight(roleLineHeight('reading'))
      .fontColor(AppTheme.color.ink)
      .width('100%')
      .padding({ top: AppTheme.spacing.s4 })
  }

  @Builder
  voiceRow(item: OtherVoice) {
    SurfaceFace({ form: 'open', contentPadding: AppTheme.spacing.s16, nodeId: `voice_face_${item.id}` }) {
      Column({ space: AppTheme.spacing.s8 }) {
        Text('对方自述')
          .fontSize(AppTheme.font.caption)
          .fontWeight(FONT_WEIGHT.caption)
          .lineHeight(ROLE_LINE_HEIGHT.label)
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
        Row({ space: AppTheme.spacing.s8 }) {
          Text(formatDate(item.saidAt))
            .fontSize(AppTheme.font.note)
            .lineHeight(LINE_HEIGHT.note)
            .fontColor(AppTheme.color.inkQuiet)
          Text(securityLevelText(item.level))
            .fontSize(AppTheme.font.note)
            .lineHeight(LINE_HEIGHT.note)
            .fontColor(AppTheme.color.inkQuiet)
        }
        .width('100%')
        Text('正文已隐藏')
          .fontSize(AppTheme.font.note)
          .lineHeight(LINE_HEIGHT.note)
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
      }
      .id(`voice_row_${item.id}`)
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  factRow(item: JointPractice) {
    SurfaceFace({ form: 'open', contentPadding: AppTheme.spacing.s16, nodeId: `joint_face_${item.id}` }) {
      Column({ space: AppTheme.spacing.s8 }) {
        Text('共同实践')
          .fontSize(AppTheme.font.caption)
          .fontWeight(FONT_WEIGHT.caption)
          .lineHeight(ROLE_LINE_HEIGHT.label)
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
        Text(item.task)
          .fontSize(AppTheme.font.body)
          .lineHeight(roleLineHeight('body'))
          .fontColor(AppTheme.color.ink)
          .width('100%')
        Text(`${modeSourceLabel(item.modeSource)} · ${item.outcome.length === 0 ?
          '还没有实际结果' : '已有实际结果'}`)
          .fontSize(AppTheme.font.note)
          .lineHeight(roleLineHeight('note'))
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
        if (item.outcome.length > 0) {
          Text(item.outcome)
            .fontSize(AppTheme.font.body)
            .lineHeight(roleLineHeight('body'))
            .fontColor(AppTheme.color.ink)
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
    SurfaceFace({ form: 'held', contentPadding: AppTheme.spacing.s16, nodeId: `inference_face_${item.id}` }) {
      Column({ space: AppTheme.spacing.s8 }) {
        Text('我的推断')
          .fontSize(AppTheme.font.caption)
          .fontWeight(FONT_WEIGHT.caption)
          .lineHeight(ROLE_LINE_HEIGHT.label)
          .fontColor(AppTheme.color.inkQuiet)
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
          .fontSize(AppTheme.font.caption)
          .lineHeight(ROLE_LINE_HEIGHT.label)
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
        if (this.replyOf(item.id) !== null) {
          Column({ space: AppTheme.spacing.s2 }) {
            Text('对方回应')
              .fontSize(AppTheme.font.caption)
              .fontWeight(FONT_WEIGHT.caption)
              .lineHeight(ROLE_LINE_HEIGHT.label)
              .fontColor(AppTheme.color.inkQuiet)
              .width('100%')
            Text(this.replyMeta(item))
              .fontSize(AppTheme.font.note)
              .lineHeight(roleLineHeight('note'))
              .fontColor(AppTheme.color.inkQuiet)
              .width('100%')
            Text(this.replyTextOf(item.id))
              .fontSize(AppTheme.font.body)
              .lineHeight(roleLineHeight('body'))
              .fontColor(AppTheme.color.ink)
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
    Column({ space: AppTheme.spacing.s8 }) {
      Row()
        .width('30%')
        .height(10)
        .backgroundColor(AppTheme.color.track)
        .borderRadius(AppTheme.radius.xs)
      Row()
        .width('100%')
        .height(height)
        .backgroundColor(AppTheme.color.track)
        .borderRadius(AppTheme.radius.lg)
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
    Row({ space: AppTheme.spacing.s8 }) {
      Text('没有读出来。')
        .id('other.timeline.error')
        .fontSize(AppTheme.font.note)
        .lineHeight(roleLineHeight('note'))
        .fontColor(AppTheme.color.inkQuiet)
        .layoutWeight(1)
      Text('重试')
        .id('other.timeline.retry')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.inkQuiet)
        .padding(AppTheme.spacing.s8)
        .constraintSize({ minHeight: AppTheme.spacing.touchMin })
        .onClick(() => {
          this.retryTimeline();
        })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  timelineRecovery() {
    Column({ space: AppTheme.spacing.s8 }) {
      Text('没有读出来。')
        .id('other.timeline.recovery')
        .fontSize(AppTheme.font.body)
        .lineHeight(roleLineHeight('body'))
        .fontColor(AppTheme.color.inkQuiet)
        .textAlign(TextAlign.Center)
        .width('100%')
      TextButton({
        label: '重试',
        buttonId: 'other.timeline.recovery.retry',
        onTap: () => {
          this.retryTimeline();
        }
      })
    }
    .width('100%')
    .padding({ top: AppTheme.spacing.s16, bottom: AppTheme.spacing.s16 })
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  replySheet() {
    Column({ space: AppTheme.spacing.s8 }) {
      Text('记下回应')
        .fontSize(AppTheme.font.subtitle)
        .fontWeight(FontWeight.Medium)
        .lineHeight(LINE_HEIGHT.subtitle)
        .fontColor(AppTheme.color.ink)
        .width('100%')
      Text('回应接在一条我这一侧的记录下，不引用被隐藏的自述正文。')
        .fontSize(AppTheme.font.note)
        .lineHeight(roleLineHeight('note'))
        .fontColor(AppTheme.color.inkQuiet)
        .width('100%')
      Column({ space: AppTheme.spacing.s6 }) {
        ForEach(this.inferences, (item: MyInference) => {
          Row({ space: AppTheme.spacing.s8 }) {
            Column({ space: AppTheme.spacing.s2 }) {
              Text(inferenceStateText(item))
                .fontSize(AppTheme.font.caption)
                .lineHeight(ROLE_LINE_HEIGHT.label)
                .fontColor(AppTheme.color.inkQuiet)
                .width('100%')
              Text(item.text)
                .fontSize(AppTheme.font.caption)
                .lineHeight(ROLE_LINE_HEIGHT.label)
                .fontColor(this.replyTargetId === item.id ? AppTheme.color.ink : AppTheme.color.inkQuiet)
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
          }
          .id(`other_reply_target_${item.id}`)
          .width('100%')
          .padding(AppTheme.spacing.s8)
          .borderRadius(AppTheme.radius.sm)
          .border({
            width: 1,
            color: this.replyTargetId === item.id ? AppTheme.color.inkQuiet : AppTheme.color.border
          })
          .onClick(() => {
            this.replyTargetId = item.id;
            this.replyError = '';
          })
        }, (item: MyInference) => `${item.id}_${this.replyTargetId}`)
      }
      .width('100%')
      TextArea({ text: this.replyText, placeholder: '对方回应了什么' })
        .id('other_reply_text')
        .fontSize(AppTheme.font.body)
        .height(120)
        .padding(AppTheme.spacing.s16)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sheet)
        .onChange((value: string) => {
          this.replyText = value;
        })
      if (this.replyError.length > 0) {
        Text(this.replyError)
          .id('other_reply_error')
          .fontSize(AppTheme.font.caption)
          .lineHeight(ROLE_LINE_HEIGHT.label)
          .fontColor(AppTheme.color.ink)
          .width('100%')
      }
      Row({ space: AppTheme.spacing.s8 }) {
        TextButton({
          label: '取消',
          buttonId: 'other_reply_cancel',
          muted: true,
          onTap: () => {
            this.replySheetVisible = false;
          }
        })
        Blank().layoutWeight(1)
        Text(this.replySaving ? '保存中…' : '保存回应')
          .id('other_reply_save')
          .fontSize(AppTheme.font.body)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppTheme.color.onPrimary)
          .height(AppTheme.spacing.touch)
          .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16 })
          .backgroundColor(AppTheme.color.primary)
          .borderRadius(AppTheme.radius.control)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.saveReply();
          })
      }
      .width('100%')
    }
    .id('other.reply.sheet')
    .width('100%')
    .height('100%')
    .padding(AppTheme.spacing.s16)
    .backgroundColor(sheetHex())
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  actionsRow() {
    Row({ space: AppTheme.spacing.s8 }) {
      TextButton({
        label: '修订模型',
        buttonId: 'other_revise_model',
        muted: true,
        onTap: () => {
          this.reviseModel();
        }
      })
      Blank().layoutWeight(1)
      Text('记下回应')
        .id('other_reply_open')
        .fontSize(AppTheme.font.body)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppTheme.color.onPrimary)
        .height(AppTheme.spacing.touch)
        .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16 })
        .backgroundColor(AppTheme.color.primary)
        .borderRadius(AppTheme.radius.control)
        .textAlign(TextAlign.Center)
        .onClick(() => {
          this.openReplySheet();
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
          this.disclosureBlock()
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
          SectionCard() {
            Column({ space: AppTheme.spacing.s8 }) {
              Text('记一个人')
                .fontSize(AppTheme.font.bodyStrong)
                .fontColor(AppTheme.color.text)
                .width('100%')
              TextInput({ text: this.newAlias, placeholder: '代称，不写真实姓名' })
                .id('other_alias')
                .fontSize(AppTheme.font.caption)
                .padding(AppTheme.spacing.s8)
                .backgroundColor(AppTheme.color.surfaceAlt)
                .borderRadius(AppTheme.radius.sm)
                .onChange((value: string) => {
                  this.newAlias = value;
                })
              TextButton({
                label: '建立',
                buttonId: 'other_create',
                emphasized: true,
                onTap: () => {
                  this.create();
                }
              })
              Text('对方是能回应、修正、共同参与的主体，不是我立法的对象。')
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.textMuted)
                .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
        }

        ListItem() {
          if (this.isLoading) {
            LoadingProgress().width(OfficialTokens.size.tabIcon).height(OfficialTokens.size.tabIcon).color(AppTheme.color.primary)
          } else if (this.others.length === 0) {
            NoteEmptyState({
              title: '还没有记录任何人',
              hint: '先写一个代称。',
              dashed: true
            })
          } else {
            Column({ space: OfficialTokens.metric.gapMVp }) {
              ForEach(this.others, (item: Other) => {
                OfficialListRow({
                  rowId: `other_row_${item.id}`,
                  roundTop: true,
                  roundBottom: true,
                  a11yText: item.alias,
                  onTap: () => {
                    this.selectOther(item);
                  }
                }) {
                  Column({ space: AppTheme.spacing.s2 }) {
                    Text(item.alias)
                      .fontSize(AppTheme.font.bodyStrong)
                      .fontColor(AppTheme.color.text)
                      .width('100%')
                      .geometryTransition(`other_shared_${item.id}`)
                    Text(this.otherSummary(item))
                      .fontSize(AppTheme.font.caption)
                      .fontColor(AppTheme.color.textMuted)
                      .width('100%')
                  }
                  .width('100%')
                  .alignItems(HorizontalAlign.Start)
                }
              }, (item: Other) =>
                `${item.id}_${item.disclosure}_${item.noInferenceZones.length}_${item.lookBackAt}`)
            }
            .width('100%')
          }
        }
      }
    }
    .id('other_page_list')
    .width('100%')
    .height('100%')
    .padding(AppTheme.spacing.page)
    .scrollBar(BarState.Off)
    .backgroundColor(Color.Transparent)
    .bindSheet($$this.replySheetVisible, this.replySheet(), {
      height: 560,
      dragBar: false,
      backgroundColor: sheetHex(),
      radius: {
        topLeft: AppTheme.radius.sheet,
        topRight: AppTheme.radius.sheet,
        bottomLeft: 0,
        bottomRight: 0
      }
    })
  }

  @Builder
  whySheet() {
    WhySheet({ body: WHY_OTHER_SEPARATE })
  }

  @Builder
  pageBody() {
    Stack() {
      this.body()
    }
    .width('100%')
    .height('100%')
    .bindSheet($$this.whyVisible, this.whySheet(), {
      height: 220,
      detents: [220],
      detentSelection: 220,
      dragBar: true,
      backgroundColor: sheetHex()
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
