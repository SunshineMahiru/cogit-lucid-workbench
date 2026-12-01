import { curves } from '@kit.ArkUI';
import { AppTheme, sheetHex } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { officialSheetType } from '../components/OfficialSheets';
import { SurfaceForm } from '../theme/SurfaceSpec';
import { sharedElementMotion } from '../theme/Motion';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard, OfficialListRow, OfficialSectionTitle } from '../components/OfficialBlocks';
import { OfficialStatusPill, OfficialStatusTone } from '../components/OfficialStatusPill';
import { OfficialPrimaryButton } from '../components/OfficialButtons';
import { TextButton } from '../components/TextButton';
import { ModelPicker } from '../components/ModelPicker';
import { GateService } from '../gate/GateService';
import { Gate, Inscription } from '../model/Gate';
import { SEAL_SHAPES, sealShapeLabel } from '../model/Gate';
import { ChoiceChip } from '../components/ChoiceChip';
import { sealFeedback } from '../app/Haptics';
import { SettingsStore } from '../settings/SettingsStore';
import { GateState, InscriptionState, checkConclusion, inscriptionState, replyLinkLabel } from '../analysis/time/TimeGate';
import { daysRemaining, distanceText } from '../analysis/time/Distance';
import { formatDate } from '../analysis/time/DateTime';
import { DriftPanel } from '../components/DriftPanel';
import { GateEntryParams } from '../navigation/RouteParams';
import { term } from '../settings/Terms';

const DAY_MS = 86400000;

/** A question that can be seen but not concluded until its own day arrives. */
@ComponentV2
export struct GatePage {
  @Local gates: Gate[] = [];
  @Local selected: Gate | null = null;
  @Local gateView: GateState | null = null;
  @Local letters: Inscription[] = [];
  @Local isLoading: boolean = true;
  @Local newQuestion: string = '';
  @Local waitDaysText: string = '';
  @Local letterTitle: string = '';
  @Local letterText: string = '';
  @Local unlockDaysText: string = '';
  @Local conclusionText: string = '';
  @Local refusal: string = '';
  @Local replyTarget: Inscription | null = null;
  @Local sealShape: string = 'round';
  @Local reduceMotion: boolean = false;
  /** Gate id carried by the route; empty when the page opens on the list. */
  @Local requestedGateId: string = '';
  /** Letter id carried by the route; empty when the link points at the gate itself. */
  @Local requestedInscriptionId: string = '';
  /** Letter the deep link located; its row keeps the selected border while the page stays open. */
  @Local highlightedLetterId: string = '';
  /** Reply row whose original body is unfolded; empty when none is open. */
  @Local originOpenId: string = '';
  /** One half-modal is open at a time; its kind picks both the body and the height. */
  @Local sheetVisible: boolean = false;
  @Local sheetKind: string = '';
  /** The create form inside the all-gates sheet stays folded until its entry is tapped. */
  @Local createOpen: boolean = false;
  /** The gate list itself failed to load; an empty list keeps its own empty state. */
  @Local loadFailed: boolean = false;
  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    this.load();
  }

  private daysFrom(text: string, fallback: number): number {
    const parsed = Number(text.trim());
    if (text.trim().length === 0 || Number.isNaN(parsed)) {
      return fallback;
    }
    return Math.max(1, Math.round(parsed));
  }

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.isLoading = false;
      this.loadFailed = true;
      return;
    }
    try {
      const service = await GateService.open(hostContext);
      this.gates = await service.list();
      const settings = await SettingsStore.open(hostContext);
      this.reduceMotion = (await settings.load()).reduceMotion;
      this.loadFailed = false;
      const requested = this.requestedGateId;
      const wantsLetter = this.requestedInscriptionId.length > 0;
      if (requested.length > 0) {
        this.requestedGateId = '';
      }
      let target: Gate | undefined = undefined;
      if (requested.length > 0) {
        target = this.gates.find((item: Gate): boolean => item.id === requested);
      } else if (this.selected !== null) {
        target = this.gates.find((item: Gate): boolean => item.id === this.selected?.id);
      }
      if (target === undefined) {
        const fallback = this.preferredGate();
        if (fallback !== null) {
          target = fallback;
        }
      }
      if (target === undefined) {
        this.selected = null;
        this.gateView = null;
        this.letters = [];
        this.requestedInscriptionId = '';
        return;
      }
      await this.openGate(target, requested.length > 0);
      if (requested.length > 0 && !wantsLetter) {
        setTimeout(() => {
          this.scrollDetailIntoView();
        }, 50);
      }
    } catch (error) {
      this.gates = [];
      this.selected = null;
      this.gateView = null;
      this.letters = [];
      this.loadFailed = true;
    } finally {
      this.isLoading = false;
    }
  }

  /** The gate the screen rests on: a due door first, then the nearest waiting one. */
  private preferredGate(): Gate | null {
    const now = Date.now();
    let due: Gate | null = null;
    let waiting: Gate | null = null;
    let answered: Gate | null = null;
    for (const gate of this.gates) {
      if (gate.status === 'answered') {
        if (answered === null || gate.concludedAt > answered.concludedAt) {
          answered = gate;
        }
        continue;
      }
      if (gate.earliestConclusionAt <= now) {
        if (due === null || gate.earliestConclusionAt < due.earliestConclusionAt) {
          due = gate;
        }
        continue;
      }
      if (waiting === null || gate.earliestConclusionAt < waiting.earliestConclusionAt) {
        waiting = gate;
      }
    }
    if (due !== null) {
      return due;
    }
    return waiting === null ? answered : waiting;
  }

  /** The all-gates sheet lists by the day each door may be answered, one line per door. */
  private sortedGates(): Gate[] {
    const rows = this.gates.slice();
    rows.sort((left: Gate, right: Gate): number => left.earliestConclusionAt - right.earliestConclusionAt);
    return rows;
  }

  /** One sheet at a time: the kind picks the body and the height. */
  private sheetOpen(): boolean {
    return this.sheetVisible;
  }

  private openSheet(kind: string): void {
    if (this.sheetOpen()) {
      return;
    }
    this.sheetKind = kind;
    this.sheetVisible = true;
  }

  private closeSheet(): void {
    this.sheetVisible = false;
    this.sheetKind = '';
  }

  private sheetHeight(): number {
    return this.sheetKind === 'menu' ? 200 : 640;
  }

  /** The one line of state under the question. */
  private gateStatusLine(): string {
    if (this.selected === null) {
      return '';
    }
    return this.rowStatus(this.selected);
  }

  /** The detail line uses the same tier as the list row, so both faces agree. */
  private gateDetailTone(): OfficialStatusTone {
    if (this.selected === null) {
      return OfficialStatusTone.ENDED;
    }
    return this.gateStatusTone(this.selected);
  }

  private rowStatus(item: Gate): string {
    if (item.status === 'answered') {
      return '已结论';
    }
    const remaining = daysRemaining(Date.now(), item.earliestConclusionAt);
    return remaining > 0 ? '尚未到期' : '已到可结论时间';
  }

  private letterCountLine(): string {
    return this.letters.length === 0 ?
      `还没有${term('inscription')}` : `${term('inscription')} ${this.letters.length} 封`;
  }

  /** The exact day the door opens, stated as a date rather than a countdown. */
  private conclusionDateLine(): string {
    if (this.selected === null) {
      return '';
    }
    const date = new Date(this.selected.earliestConclusionAt);
    return `${date.getFullYear()}年${date.getMonth() + 1}月${date.getDate()}日可结论`;
  }

  private conclusionDue(): boolean {
    return this.selected !== null && this.selected.earliestConclusionAt <= Date.now();
  }

  /** The newest letter the day has released, so the reply entry has a target. */
  private latestReplyableLetter(): Inscription | null {
    if (this.detailSealed()) {
      return null;
    }
    let latest: Inscription | null = null;
    for (const item of this.letters) {
      if (!this.letterState(item).unlocked) {
        continue;
      }
      if (latest === null || item.writtenAt > latest.writtenAt) {
        latest = item;
      }
    }
    return latest;
  }

  private openReply(): void {
    const target = this.latestReplyableLetter();
    if (target === null || this.sheetOpen()) {
      return;
    }
    this.replyTarget = target;
    this.letterTitle = `回应：${target.title}`;
    this.openSheet('conclusion');
  }

  private openConclusion(): void {
    if (this.sheetOpen()) {
      return;
    }
    this.replyTarget = null;
    this.letterTitle = '';
    this.openSheet('conclusion');
  }

  private chooseGate(item: Gate): void {
    this.openGate(item, true);
    this.closeSheet();
  }

  private retryLoad(): void {
    this.isLoading = true;
    this.loadFailed = false;
    this.load();
  }

  /** A waiting door stays sealed; its own day turns the same face open. */
  private faceForm(): SurfaceForm {
    if (this.selected !== null && this.selected.status === 'answered') {
      return 'open';
    }
    return this.gateView !== null && this.gateView.open ? 'open' : 'sealed';
  }

  private faceSealed(): boolean {
    return this.faceForm() === 'sealed';
  }

  /** The seal mark shows the shape of the newest sealed letter, or the picked shape. */
  private sealMarkShape(): string {
    let latest: Inscription | null = null;
    for (const item of this.letters) {
      if (item.sealedAt === 0) {
        continue;
      }
      if (latest === null || item.sealedAt > latest.sealedAt) {
        latest = item;
      }
    }
    return latest === null ? this.sealShape : latest.sealShape;
  }

  private async ask(): Promise<void> {
    if (this.newQuestion.trim().length === 0) {
      showFeedback(this.getUIContext(), '先写下这个能看见、还不能结论的问题');
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await GateService.open(hostContext);
      const gate = await service.ask(this.newQuestion, this.daysFrom(this.waitDaysText, 90));
      this.newQuestion = '';
      this.createOpen = false;
      await this.load();
      await this.openGate(gate);
      this.closeSheet();
    } catch (error) {
      showFeedback(this.getUIContext(), '立门失败，请重试');
    }
  }

  /**
   * Moves the question title between the list row and the detail title. Both nodes share one id
   * and never render together: the selected row leaves the list in the same frame.
   */
  private applyGateSelection(gate: Gate, animate: boolean): void {
    const apply = (): void => {
      if (this.selected === null || this.selected.id !== gate.id) {
        this.gateView = null;
        this.letters = [];
        this.highlightedLetterId = '';
        this.originOpenId = '';
      }
      this.selected = gate;
      this.refusal = '';
      this.replyTarget = null;
    };
    if (!animate) {
      apply();
      return;
    }
    const motion = sharedElementMotion(this.reduceMotion);
    this.getUIContext().animateTo({
      duration: motion.durationMs,
      curve: curves.cubicBezierCurve(motion.curve[0], motion.curve[1], motion.curve[2], motion.curve[3])
    }, apply);
  }

  private async openGate(gate: Gate, animate: boolean = false): Promise<void> {
    this.applyGateSelection(gate, animate);
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.gateView = null;
      this.letters = [];
      return;
    }
    try {
      const service = await GateService.open(hostContext);
      this.gateView = await service.state(gate);
      this.letters = await service.inscriptions(gate.id);
      this.locateRequestedInscription();
    } catch (error) {
      this.gateView = null;
      this.letters = [];
    }
  }

  /** A due-letter link lands on that row; a missing id falls back to the gate list without a crash. */
  private locateRequestedInscription(): void {
    const wanted = this.requestedInscriptionId;
    if (wanted.length === 0) {
      return;
    }
    this.requestedInscriptionId = '';
    const found = this.letters.find((item: Inscription): boolean => item.id === wanted);
    if (found === undefined) {
      return;
    }
    this.highlightedLetterId = wanted;
    setTimeout(() => {
      this.scrollLetterIntoView(wanted);
    }, 50);
  }

  private scrollLetterIntoView(id: string): void {
    this.scrollNodeIntoView(`gate_letter_${id}`);
  }

  private scrollDetailIntoView(): void {
    this.scrollNodeIntoView('gate.detail.question');
  }

  private scrollNodeIntoView(id: string): void {
    try {
      const utils = this.getUIContext().getComponentUtils();
      const viewport = utils.getRectangleById('gate.scroll');
      const target = utils.getRectangleById(id);
      const offset = this.scroller.currentOffset();
      const delta = target.windowOffset.y - viewport.windowOffset.y;
      const yOffset = Math.max(0, offset.yOffset + delta - OfficialTokens.metric.gapLVp);
      this.scroller.scrollTo({ xOffset: 0, yOffset: yOffset });
    } catch (error) {
    }
  }

  private replyOrigin(item: Inscription): Inscription | null {
    if (item.replyTo.length === 0) {
      return null;
    }
    const found = this.letters.find((candidate: Inscription): boolean => candidate.id === item.replyTo);
    return found === undefined ? null : found;
  }

  private async addLetter(): Promise<void> {
    if (this.selected === null || this.letterText.trim().length === 0) {
      showFeedback(this.getUIContext(), '先写下要给未来自己的话');
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    const now = Date.now();
    const unlockAt = now + this.daysFrom(this.unlockDaysText, 365) * DAY_MS;
    try {
      const service = await GateService.open(hostContext);
      const title = this.letterTitle.trim().length === 0 ? '给未来的自己' : this.letterTitle;
      if (this.replyTarget === null) {
        await service.inscribe(this.selected.id, title, this.letterText, unlockAt, now);
      } else {
        await service.reply(this.replyTarget, title, this.letterText, unlockAt, now);
      }
      this.letterTitle = '';
      this.letterText = '';
      this.replyTarget = null;
      this.letters = await service.inscriptions(this.selected.id);
    } catch (error) {
      showFeedback(this.getUIContext(), '刻字保存失败');
    }
  }

  private async sealLetter(item: Inscription): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selected === null) {
      return;
    }
    try {
      const service = await GateService.open(hostContext);
      const sealed = await service.seal(item.id, Date.now(), this.sealShape);
      if (!sealed) {
        return;
      }
      await sealFeedback(!this.reduceMotion);
      this.letters = await service.inscriptions(this.selected.id);
      showFeedback(this.getUIContext(), '已封口：正文不再改动，到期才可读');
    } catch (error) {
      showFeedback(this.getUIContext(), '封口失败');
    }
  }

  /**
   * Before the waiting moment there is no conclusion to submit: the tap only shows why the
   * gate refuses, and the answer stays with the letters written in the meantime.
   */
  private async tryConclude(): Promise<void> {
    if (this.selected === null) {
      return;
    }
    const now = Date.now();
    const verdict = checkConclusion(this.selected, this.conclusionText, now);
    if (!verdict.accepted) {
      this.refusal = verdict.reason;
      showFeedback(this.getUIContext(), verdict.reason);
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await GateService.open(hostContext);
      const saved = await service.conclude(this.selected, this.conclusionText, now);
      this.refusal = saved.reason;
      if (saved.accepted) {
        this.conclusionText = '';
        await this.load();
      }
    } catch (error) {
      showFeedback(this.getUIContext(), '结论保存失败');
    }
  }

  private async linkModel(modelId: string): Promise<void> {
    if (this.selected === null) {
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await GateService.open(hostContext);
      await service.linkModel(this.selected.id, modelId);
      await this.load();
    } catch (error) {
      showFeedback(this.getUIContext(), '模型链接失败');
    }
  }

  private async extendWait(): Promise<void> {
    if (this.selected === null) {
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await GateService.open(hostContext);
      const verdict = await service.extendWait(this.selected, this.daysFrom(this.waitDaysText, 90));
      if (!verdict.accepted) {
        this.refusal = verdict.reason;
        return;
      }
      this.refusal = '';
      await this.load();
    } catch (error) {
      showFeedback(this.getUIContext(), '延长等待失败');
    }
  }

  private letterState(item: Inscription): InscriptionState {
    return inscriptionState(item, Date.now());
  }

  private letterSummary(item: Inscription): string {
    const view = this.letterState(item);
    const seal = item.sealedAt > 0 ? '已封口' : '草稿';
    return `${seal} · ${view.waitText} · ${view.spanText}`;
  }

  @Builder
  askCard() {
    OfficialListCard() {
      OfficialListRow({
        inGroup: true
      }) {
        Column({ space: OfficialTokens.metric.gapVp }) {
          TextInput({ text: this.newQuestion, placeholder: '一个能看见、还不能结论的问题' })
            .id('gate_question')
            .fontSize(OfficialTokens.font.bodyM)
            .backgroundColor(OfficialTokens.color.secondary)
            .onChange((value: string) => {
              this.newQuestion = value;
            })
          TextInput({ text: this.waitDaysText, placeholder: '最早可结论：默认 90 天（可留空）' })
            .id('gate_wait_days')
            .fontSize(OfficialTokens.font.bodyM)
            .backgroundColor(OfficialTokens.color.secondary)
            .onChange((value: string) => {
              this.waitDaysText = value;
            })
          Row() {
            TextButton({
              label: '立门',
              buttonId: 'gate_ask',
              emphasized: true,
              onTap: () => {
                this.ask();
              }
            })
            Blank()
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
  }

  /** One door in the all-gates sheet: the question, its one-line state and the status tier. */
  @Builder
  allGateRow(item: Gate, index: number) {
    OfficialListRow({
      rowId: `gate_all_row_${item.id}`,
      inGroup: true,
      dividerTop: index > 0,
      a11yText: `${item.question}，${this.rowStatus(item)}`,
      onTap: () => {
        this.chooseGate(item);
      }
    }) {
      Row({ space: OfficialTokens.metric.gapVp }) {
        Column({ space: OfficialTokens.metric.tightGapVp }) {
          Text(item.question)
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textPrimary)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
          Text(this.rowStatus(item))
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        OfficialStatusPill({
          label: this.gateStatusLabel(item),
          tone: this.gateStatusTone(item),
          pillId: `gate_status_${item.id}`
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
  }

  /** A concluded gate has passed; a waiting gate is still upcoming on its own clock. */
  private gateStatusLabel(item: Gate): string {
    if (item.status === 'answered') {
      return '已结论';
    }
    return daysRemaining(Date.now(), item.earliestConclusionAt) > 0 ? '待到期' : '进行中';
  }

  private gateStatusTone(item: Gate): OfficialStatusTone {
    if (item.status === 'answered') {
      return OfficialStatusTone.PASSED;
    }
    return daysRemaining(Date.now(), item.earliestConclusionAt) > 0 ?
      OfficialStatusTone.UPCOMING : OfficialStatusTone.ACTIVE;
  }

  @Builder
  letterRow(item: Inscription) {
    Column({ space: OfficialTokens.metric.tightGapVp }) {
      Row({ space: OfficialTokens.metric.gapSVp }) {
        Text(item.title)
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .layoutWeight(1)
        if (item.sealedAt > 0) {
          Stack()
            .id(`gate_seal_mark_${item.id}`)
            .width(OfficialTokens.size.tabIcon)
            .height(OfficialTokens.size.tabIcon)
            .backgroundColor(OfficialTokens.color.secondary)
            .border({ width: OfficialTokens.metric.hairlineVp, color: OfficialTokens.color.brand })
            .borderRadius(this.markRadius(item.sealShape))
            .transition(TransitionEffect.scale({ x: 0.2, y: 0.2 })
              .animation({ duration: this.reduceMotion ? 0 : 250, curve: Curve.EaseOut }))
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      Text(this.letterSummary(item))
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')
      if (!this.detailSealed() && this.letterState(item).readable) {
        Text(item.text)
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .width('100%')
      } else {
        Text('正文封着，到期才可读。')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
      }
      Row({ space: OfficialTokens.metric.gapVp }) {
        if (item.sealedAt === 0) {
          TextButton({
            label: '封口',
            buttonId: `gate_seal_${item.id}`,
            emphasized: true,
            onTap: () => {
              this.sealLetter(item);
            }
          })
        }
        if (!this.detailSealed() && this.letterState(item).unlocked) {
          TextButton({
            label: '回应',
            buttonId: `gate_reply_${item.id}`,
            emphasized: true,
            onTap: () => {
              this.replyTarget = item;
              this.letterTitle = `回应：${item.title}`;
            }
          })
        }
        Blank()
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (item.replyTo.length > 0) {
        Text(replyLinkLabel(this.replyOrigin(item)))
          .id(`gate_reply_link_${item.id}`)
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(this.replyOrigin(item) === null ? OfficialTokens.color.textTertiary : OfficialTokens.color.brand)
          .width('100%')
          .constraintSize({ minHeight: OfficialTokens.size.touch })
          .accessibilityText(replyLinkLabel(this.replyOrigin(item)))
          .onClick(() => {
            if (this.replyOrigin(item) !== null) {
              this.originOpenId = this.originOpenId === item.id ? '' : item.id;
            }
          })
        if (this.originOpenId === item.id && this.replyOrigin(item) !== null) {
          Text((this.replyOrigin(item) as Inscription).text)
            .id(`gate_reply_origin_${item.id}`)
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
        }
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(OfficialTokens.size.gapM)
    .backgroundColor(OfficialTokens.color.secondary)
    .borderRadius(OfficialTokens.radius.small)
    .id(`gate_letter_${item.id}`)
    .border({
      width: this.highlightedLetterId === item.id ? OfficialTokens.metric.hairlineVp : 0,
      color: AppTheme.color.borderSelected
    })
    .gesture(LongPressGesture({ duration: 500 })
      .onAction(() => {
        if (item.sealedAt === 0) {
          this.sealLetter(item);
        }
      }))
  }

  /** Three decorative marks; the shape carries no meaning. */
  private markRadius(shape: string): BorderRadiuses | Length {
    if (shape === 'square') {
      return 2;
    }
    if (shape === 'notched') {
      return { topLeft: 10, topRight: 10, bottomLeft: 10, bottomRight: 0 };
    }
    return 10;
  }

  /** A gate kept by time shows its lock and due day; the letters below stay sealed. */
  private detailSealed(): boolean {
    return this.selected !== null && this.selected.status !== 'answered'
      && this.gateView !== null && !this.gateView.open && this.letters.length > 0;
  }

  @Builder
  sealedMeta() {
    if (this.selected !== null) {
      Row({ space: OfficialTokens.metric.gapVp }) {
        SymbolGlyph($r('sys.symbol.lock'))
          .id('gate.detail.lock')
          .fontSize(OfficialTokens.size.rowIcon)
          .fontColor([OfficialTokens.color.textTertiary])
        Text(`最早可结论 ${formatDate(this.selected.earliestConclusionAt)}`)
          .id('gate.detail.date')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
  }

  @Builder
  conclusionCard() {
    if (this.selected !== null && this.gateView !== null) {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        Column({ space: OfficialTokens.metric.gapVp }) {
          Text(this.gateView.waitText)
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(this.gateView.open ? OfficialTokens.color.textPrimary : OfficialTokens.color.textSecondary)
            .width('100%')
          if (this.gateView.refusal.length > 0) {
            Text(this.gateView.refusal)
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .width('100%')
          }
          ForEach(this.gateView.accumulation, (line: string) => {
            Text(line)
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textTertiary)
              .width('100%')
          }, (line: string) => line)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        OfficialListCard() {
          OfficialListRow({
            inGroup: true
          }) {
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.gateView.allowed, (line: string) => {
                Text(line)
                  .fontSize(OfficialTokens.font.bodyS)
                  .fontColor(OfficialTokens.color.textSecondary)
                  .padding({
                    left: OfficialTokens.size.gapS,
                    right: OfficialTokens.size.gapS,
                    top: OfficialTokens.metric.gapSVp,
                    bottom: OfficialTokens.metric.gapSVp
                  })
                  .backgroundColor(OfficialTokens.color.secondary)
                  .borderRadius(OfficialTokens.radius.small)
                  .margin({ right: OfficialTokens.metric.gapVp, bottom: OfficialTokens.metric.gapVp })
              }, (line: string) => line)
            }
            .width('100%')
          }
        }

        OfficialListCard() {
          if (this.selected.status === 'answered') {
            OfficialListRow({
              inGroup: true
            }) {
              Column({ space: OfficialTokens.metric.gapVp }) {
                Text(this.selected.conclusion)
                  .fontSize(OfficialTokens.font.bodyM)
                  .lineHeight(OfficialTokens.metric.lineBody)
                  .fontColor(OfficialTokens.color.textPrimary)
                  .width('100%')
                Text('这扇门已经写下过结论；新的理解另立一门。')
                  .fontSize(OfficialTokens.font.bodyS)
                  .lineHeight(OfficialTokens.metric.lineNote)
                  .fontColor(OfficialTokens.color.textTertiary)
                  .width('100%')
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
          } else if (this.gateView.open) {
            OfficialListRow({
              inGroup: true
            }) {
              Column({ space: OfficialTokens.metric.gapVp }) {
                TextInput({ text: this.conclusionText, placeholder: '写下结论' })
                  .id('gate_conclusion')
                  .fontSize(OfficialTokens.font.bodyM)
                  .backgroundColor(OfficialTokens.color.secondary)
                  .onChange((value: string) => {
                    this.conclusionText = value;
                  })
                Row() {
                  TextButton({
                    label: '开始结论',
                    buttonId: 'gate.conclusion.submit',
                    emphasized: true,
                    onTap: () => {
                      this.tryConclude();
                    }
                  })
                  Blank()
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
          } else {
            OfficialListRow({
              inGroup: true
            }) {
              Text('等待只能延长，不能缩短。')
                .id('gate_conclude_waiting')
                .fontSize(OfficialTokens.font.bodyS)
                .lineHeight(OfficialTokens.metric.lineNote)
                .fontColor(OfficialTokens.color.textTertiary)
                .width('100%')
            }
          }

          if (this.refusal.length > 0) {
            OfficialListRow({
              inGroup: true,
              dividerTop: true
            }) {
              Text(this.refusal)
                .id('gate_refusal')
                .fontSize(OfficialTokens.font.bodyS)
                .lineHeight(OfficialTokens.metric.lineNote)
                .fontColor(OfficialTokens.color.warning)
                .width('100%')
            }
          }

          OfficialListRow({
            inGroup: true,
            dividerTop: true
          }) {
            Row({ space: OfficialTokens.metric.gapVp }) {
              TextButton({
                label: '再等一段',
                buttonId: 'gate_extend',
                muted: true,
                onTap: () => {
                  this.extendWait();
                }
              })
              Blank()
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
          }

          OfficialListRow({
            inGroup: true,
            dividerTop: true
          }) {
            ModelPicker({
              selectedId: this.selected.modelId,
              idPrefix: 'gate_model',
              onPick: (modelId: string) => {
                this.linkModel(modelId);
              }
            })
          }

          ForEach(this.gateView.cannotSay, (line: string) => {
            OfficialListRow({
              inGroup: true,
              dividerTop: true
            }) {
              Text(`· ${line}`)
                .fontSize(OfficialTokens.font.bodyS)
                .lineHeight(OfficialTokens.metric.lineNote)
                .fontColor(OfficialTokens.color.textTertiary)
                .width('100%')
            }
          }, (line: string) => line)
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  letterCard() {
    if (this.selected !== null) {
      Column() {
        Column() {
          OfficialSectionTitle({ title: this.replyTarget === null ? '刻字' : `回应：${this.replyTarget.title}` })
        }
        .width('100%')

        OfficialListCard() {
          if (this.letters.length === 0) {
            OfficialListRow({
              inGroup: true
            }) {
              Text('没有刻字。可以写下第一句。')
                .id('gate_letters_empty')
                .fontSize(OfficialTokens.font.bodyM)
                .lineHeight(OfficialTokens.metric.lineBody)
                .fontColor(OfficialTokens.color.textSecondary)
                .width('100%')
            }
          }

          ForEach(this.letters, (item: Inscription) => {
            OfficialListRow({
              inGroup: true
            }) {
              this.letterRow(item)
            }
          }, (item: Inscription) => `${item.id}_${item.sealedAt}`)

          OfficialListRow({
            inGroup: true,
            dividerTop: true
          }) {
            Column({ space: OfficialTokens.metric.gapVp }) {
              TextInput({ text: this.letterTitle, placeholder: '标题（到期前只显示标题与日期）' })
                .id('gate_letter_title')
                .fontSize(OfficialTokens.font.bodyM)
                .backgroundColor(OfficialTokens.color.secondary)
                .onChange((value: string) => {
                  this.letterTitle = value;
                })
              if (this.replyTarget !== null) {
                Text(distanceText(this.replyTarget.writtenAt, Date.now()))
                  .id('gate_echo_distance')
                  .fontSize(OfficialTokens.font.bodyS)
                  .lineHeight(OfficialTokens.metric.lineNote)
                  .fontColor(OfficialTokens.color.textSecondary)
                  .width('100%')
                Row({ space: OfficialTokens.metric.gapMVp }) {
                  Column({ space: OfficialTokens.metric.tightGapVp }) {
                    Text('当时')
                      .fontSize(OfficialTokens.font.bodyS)
                      .lineHeight(OfficialTokens.metric.lineNote)
                      .fontColor(OfficialTokens.color.textTertiary)
                    Text(this.replyTarget.text)
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textSecondary)
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)

                  Column({ space: OfficialTokens.metric.tightGapVp }) {
                    Text('现在')
                      .fontSize(OfficialTokens.font.bodyS)
                      .lineHeight(OfficialTokens.metric.lineNote)
                      .fontColor(OfficialTokens.color.textTertiary)
                    TextArea({ text: this.letterText, placeholder: '现在想说的话' })
                      .id('gate_letter_text')
                      .fontSize(OfficialTokens.font.bodyM)
                      .height(96)
                      .backgroundColor(OfficialTokens.color.secondary)
                      .onChange((value: string) => {
                        this.letterText = value;
                      })
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)
                }
                .width('100%')
                .alignItems(VerticalAlign.Top)
                Text('两栏都保留，回应成为新的一封。')
                  .fontSize(OfficialTokens.font.bodyS)
                  .lineHeight(OfficialTokens.metric.lineNote)
                  .fontColor(OfficialTokens.color.textTertiary)
                  .width('100%')
              } else {
                TextArea({ text: this.letterText, placeholder: '写给未来自己的话' })
                  .id('gate_letter_text')
                  .fontSize(OfficialTokens.font.bodyM)
                  .height(96)
                  .backgroundColor(OfficialTokens.color.secondary)
                  .onChange((value: string) => {
                    this.letterText = value;
                  })
              }
              TextInput({ text: this.unlockDaysText, placeholder: '默认 365 天后解锁（可留空）' })
                .id('gate_unlock_days')
                .fontSize(OfficialTokens.font.bodyM)
                .backgroundColor(OfficialTokens.color.secondary)
                .onChange((value: string) => {
                  this.unlockDaysText = value;
                })
              Row() {
                TextButton({
                  label: this.replyTarget === null ? '写下刻字' : '写下回应',
                  buttonId: 'gate_inscribe',
                  emphasized: true,
                  onTap: () => {
                    this.addLetter();
                  }
                })
                Blank()
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)
              Text('封口后正文不可改，想补充就另写一封。到期不发通知，只在痕迹里出现一行。')
                .fontSize(OfficialTokens.font.bodyS)
                .lineHeight(OfficialTokens.metric.lineNote)
                .fontColor(OfficialTokens.color.textTertiary)
                .width('100%')
              Text('长按刻字 500 毫秒封口，或点上面的封口按钮。印记形状纯装饰，无含义。')
                .fontSize(OfficialTokens.font.bodyS)
                .lineHeight(OfficialTokens.metric.lineNote)
                .fontColor(OfficialTokens.color.textTertiary)
                .width('100%')
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(SEAL_SHAPES, (shape: string) => {
                  ChoiceChip({
                    label: sealShapeLabel(shape),
                    chipId: `gate_seal_shape_${shape}`,
                    selected: this.sealShape === shape,
                    onTap: () => {
                      this.sealShape = shape;
                    }
                  })
                }, (shape: string) => `${shape}_${this.sealShape === shape ? 1 : 0}`)
              }
              .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  loadSkeleton() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Row()
        .width('58%')
        .height(OfficialTokens.size.gapL)
        .backgroundColor(OfficialTokens.color.skeleton)
        .borderRadius(OfficialTokens.radius.small)
      Row()
        .width('34%')
        .height(OfficialTokens.size.gapM)
        .backgroundColor(OfficialTokens.color.skeleton)
        .borderRadius(OfficialTokens.radius.small)
    }
    .id('gate.skeleton')
    .width('100%')
    .padding({ top: OfficialTokens.size.gapM })
  }

  @Builder
  loadError() {
    Row({ space: OfficialTokens.metric.gapVp }) {
      Text('没有读出来。')
        .fontSize(OfficialTokens.font.bodyM)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textSecondary)
        .layoutWeight(1)
      Text('重试')
        .id('gate.retry')
        .fontSize(OfficialTokens.font.bodyM)
        .fontColor(OfficialTokens.color.brand)
        .constraintSize({ minHeight: OfficialTokens.size.touch })
        .onClick(() => {
          this.retryLoad();
        })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  emptyState() {
    Column({ space: OfficialTokens.metric.gapMVp }) {
      Column({ space: OfficialTokens.metric.tightGapVp }) {
        Text('还没有门。')
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .width('100%')
        Text('有些理解只能由未来的生命完成。')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      Row() {
        TextButton({
          label: '立一扇门',
          buttonId: 'gate.create.entry',
          emphasized: true,
          onTap: () => {
            if (this.sheetOpen()) {
              return;
            }
            this.createOpen = true;
            this.openSheet('all');
          }
        })
        Blank()
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
    .id('gate.empty')
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  /** The question, its state, the sealed face, and the way into a conclusion or another letter. */
  @Builder
  gateBrief() {
    if (this.selected !== null) {
      Column() {
        Text(this.selected.question)
          .id('gate.detail.question')
          .fontSize(OfficialTokens.font.titleM)
          .fontWeight(FontWeight.Bold)
          .lineHeight(OfficialTokens.metric.lineTitle)
          .fontColor(OfficialTokens.color.textPrimary)
          .width('100%')
          .geometryTransition(`gate_shared_${this.selected.id}`)
        Row() {
          OfficialStatusPill({
            label: this.gateStatusLine(),
            tone: this.gateDetailTone()
          })
        }
        .id('gate.status.line')
        .width('100%')
        .margin({ top: 10 })
        Column() {
          Row() {
            Column() {
              SymbolGlyph($r('sys.symbol.lock'))
                .id('gate.seal.lock')
                .fontSize(24)
                .fontColor([OfficialTokens.color.iconSecondary])
              Text(this.conclusionDateLine())
                .id('gate.seal.date')
                .fontSize(OfficialTokens.font.subtitleL)
                .lineHeight(OfficialTokens.metric.lineSubtitle)
                .fontColor(OfficialTokens.color.textPrimary)
                .width('100%')
                .margin({ top: 29 })
              Row({ space: OfficialTokens.metric.gapVp }) {
                Text(this.letterCountLine())
                  .id('gate.letters.count')
                  .fontSize(OfficialTokens.font.bodyL)
                  .lineHeight(OfficialTokens.metric.lineBody)
                  .fontColor(this.letters.length === 0 ?
                    OfficialTokens.color.textTertiary : OfficialTokens.color.textPrimary)
                  .onClick(() => {
                    if (this.sheetOpen()) {
                      return;
                    }
                    this.openConclusion();
                  })
                Blank()
                if (this.latestReplyableLetter() !== null) {
                  TextButton({
                    label: '回应',
                    buttonId: 'gate.reply.entry',
                    muted: true,
                    onTap: () => {
                      this.openReply();
                    }
                  })
                }
              }
              .width('100%')
              .margin({ top: 14 })
              .alignItems(VerticalAlign.Center)

              Text('时间到之前，不显示刻字正文。')
                .id('gate.seal.note')
                .fontSize(OfficialTokens.font.bodyM)
                .lineHeight(OfficialTokens.metric.lineNote)
                .fontColor(OfficialTokens.color.textSecondary)
                .width('100%')
                .margin({ top: 27 })
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Column() {
              Text(sealShapeLabel(this.sealMarkShape()))
                .fontSize(24)
                .fontColor(OfficialTokens.color.textSecondary)
            }
            .id('gate.seal.mark')
            .width(56)
            .height(56)
            .margin({ left: OfficialTokens.metric.gapVp, right: 12, top: 12 })
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center)
            .backgroundColor(OfficialTokens.color.divider)
            .borderRadius(24)
          }
          .width('100%')
          .alignItems(VerticalAlign.Top)
        }
        .id('gate.detail')
        .width('100%')
        .height(224)
        .padding(OfficialTokens.size.gapL)
        .margin({ top: 16 })
        .alignItems(HorizontalAlign.Start)
        .backgroundColor(this.faceSealed() ?
          OfficialTokens.color.page : OfficialTokens.color.card)
        .borderRadius(this.faceSealed() ? 0 : OfficialTokens.metric.radiusCardVp)
        .border(this.faceSealed() ?
          { width: 1, color: OfficialTokens.color.divider } : { width: 0, color: Color.Transparent })

        Text('等待只表示时间经过，不表示完成。')
          .id('gate.wait.note')
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
          .margin({ top: 16 })

        OfficialPrimaryButton({
          label: '补充一封刻字',
          buttonId: 'gate.letter.add',
          labelId: 'gate.letter.add.label',
          fill: true,
          onTap: () => {
            this.openConclusion();
          }
        })
          .margin({ top: 37 })

        Column({ space: OfficialTokens.metric.gapMVp }) {
          OfficialPrimaryButton({
            label: '开始结论',
            buttonId: 'gate.conclusion.entry',
            fill: true,
            allowsTap: this.conclusionDue(),
            onTap: () => {
              this.openConclusion();
            }
          })

          if (!this.conclusionDue()) {
            Text(`${this.conclusionDateLine()}之后开放`)
              .id('gate.conclusion.wait')
              .fontSize(OfficialTokens.font.bodyM)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textTertiary)
              .width('100%')
              .textAlign(TextAlign.Center)
          }
        }
        .width('100%')
        .margin({ top: 16 })
        .alignItems(HorizontalAlign.Start)

        Text('为什么等待')
          .id('gate.why.wait')
          .fontSize(OfficialTokens.font.bodyL)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.brand)
          .width('100%')
          .textAlign(TextAlign.Center)
          .margin({ top: 48 })
          .onClick(() => {
            this.openSheet('more');
          })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  body() {
    Scroll(this.scroller) {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        if (this.isLoading) {
          this.loadSkeleton()
        } else if (this.loadFailed) {
          this.loadError()
        } else if (this.selected === null) {
          this.emptyState()
        } else {
          this.gateBrief()
        }
      }
      .width('100%')
      .padding({
        left: OfficialTokens.size.pageStart,
        right: OfficialTokens.size.pageEnd,
        top: 18,
        bottom: OfficialTokens.size.pageEnd
      })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
    .backgroundColor(Color.Transparent)
    .id('gate.scroll')
  }

  /** Every door in one sheet: the create entry first, then one row per door. */
  @Builder
  allGatesSheet() {
    Scroll() {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        Column() {
          OfficialSectionTitle({ title: '全部门' })
        }
        .width('100%')

        Row() {
          TextButton({
            label: '立一扇门',
            buttonId: 'gate.create',
            emphasized: true,
            onTap: () => {
              this.createOpen = !this.createOpen;
            }
          })
          Blank()
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        if (this.createOpen) {
          this.askCard()
        }
        if (this.sortedGates().length === 0) {
          OfficialListRow({
            roundTop: true,
            roundBottom: true
          }) {
            Text('还没有门。')
              .fontSize(OfficialTokens.font.bodyM)
              .lineHeight(OfficialTokens.metric.lineBody)
              .fontColor(OfficialTokens.color.textTertiary)
              .width('100%')
          }
        } else {
          OfficialListCard() {
            ForEach(this.sortedGates(), (item: Gate, index: number) => {
              this.allGateRow(item, index)
            }, (item: Gate) => `${item.id}_${item.status}_${item.earliestConclusionAt}`)
          }
        }
      }
      .width('100%')
      .padding({
        left: OfficialTokens.size.pageStart,
        right: OfficialTokens.size.pageEnd,
        top: OfficialTokens.size.gapL,
        bottom: OfficialTokens.size.pageEnd
      })
      .alignItems(HorizontalAlign.Start)
    }
    .id('gate.all.sheet')
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
    .backgroundColor(OfficialTokens.color.sheet)
  }

  @Builder
  conclusionSheet() {
    Scroll() {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        Column() {
          OfficialSectionTitle({ title: '结论' })
        }
        .width('100%')
        if (this.selected !== null) {
          Column({ space: OfficialTokens.metric.gapVp }) {
            Text(this.selected.question)
              .fontSize(OfficialTokens.font.bodyM)
              .lineHeight(OfficialTokens.metric.lineBody)
              .fontColor(OfficialTokens.color.textSecondary)
              .width('100%')
            if (this.detailSealed()) {
              this.sealedMeta()
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
        if (this.gateView !== null) {
          this.conclusionCard()
        } else if (this.selected !== null) {
          this.loadError()
        }
        this.letterCard()
      }
      .width('100%')
      .padding({
        left: OfficialTokens.size.pageStart,
        right: OfficialTokens.size.pageEnd,
        top: OfficialTokens.size.gapL,
        bottom: OfficialTokens.size.pageEnd
      })
      .alignItems(HorizontalAlign.Start)
    }
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
    .id('gate.conclusion.sheet')
    .width('100%')
    .height('100%')
    .backgroundColor(OfficialTokens.color.sheet)
  }

  @Builder
  moreSheet() {
    Scroll() {
      Column() {
        DriftPanel()
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
    .id('gate.more.sheet')
    .width('100%')
    .height('100%')
    .padding({
      left: OfficialTokens.size.pageStart,
      right: OfficialTokens.size.pageEnd,
      top: OfficialTokens.size.gapL,
      bottom: OfficialTokens.size.pageEnd
    })
    .backgroundColor(OfficialTokens.color.sheet)
  }

  @Builder
  sheetBody() {
    if (this.sheetKind === 'menu') {
      this.menuSheet()
    } else if (this.sheetKind === 'all') {
      this.allGatesSheet()
    } else if (this.sheetKind === 'conclusion') {
      this.conclusionSheet()
    } else if (this.sheetKind === 'more') {
      this.moreSheet()
    }
  }

  /** The title bar's one icon: every door, or the drift note that used to sit beside it. */
  @Builder
  menuSheet() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      this.menuRow('gate.menu.all', '全部门', 'all')
      this.menuRow('gate.menu.more', '更多', 'more')
    }
    .width('100%')
    .padding({ top: OfficialTokens.size.gapL, bottom: OfficialTokens.size.gapL })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  menuRow(rowId: string, label: string, kind: string) {
    Row() {
      Text(label)
        .fontSize(OfficialTokens.font.bodyM)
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
      this.sheetKind = kind;
    })
  }

  @Builder
  pageBody() {
    Stack() {
      this.body()
    }
    .width('100%')
    .height('100%')
    .bindSheet($$this.sheetVisible, this.sheetBody(), {
      height: this.sheetHeight(),
      dragBar: true,
      showClose: true,
      preferType: officialSheetType(this.getUIContext()),
      maskColor: OfficialTokens.color.mask,
      backgroundColor: sheetHex(),
      radius: {
        topLeft: AppTheme.radius.sheet,
        topRight: AppTheme.radius.sheet,
        bottomLeft: 0,
        bottomRight: 0
      }
    })
  }

  build() {
    AppDestination({
      route: 'gate',
      title: term('gate'),
      content: () => {
        this.pageBody();
      },
      actionLabel: '更多',
      actionId: 'gate.more.entry',
      actionSymbol: $r('sys.symbol.more'),
      onAction: () => {
        this.openSheet('menu');
      },
      onDestinationReady: (context: NavDestinationContext) => {
        if (context.pathInfo.param === undefined) {
          return;
        }
        const params = context.pathInfo.param as GateEntryParams;
        const gateId: string = params.gateId ?? '';
        const inscriptionId: string = params.inscriptionId ?? '';
        this.requestedInscriptionId = inscriptionId;
        if (gateId.length === 0) {
          return;
        }
        this.requestedGateId = gateId;
        this.load();
      }
    })
  }
}