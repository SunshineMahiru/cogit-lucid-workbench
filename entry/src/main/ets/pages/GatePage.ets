import { curves } from '@kit.ArkUI';
import { AppTheme, FONT_WEIGHT, LINE_HEIGHT } from '../theme/AppTheme';
import { sharedElementMotion } from '../theme/Motion';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { SectionCard } from '../components/SectionCard';
import { SurfaceFace, ROLE_LINE_HEIGHT } from '../theme/Surface';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { TextButton } from '../components/TextButton';
import { ModelPicker } from '../components/ModelPicker';
import { GateService } from '../gate/GateService';
import { Gate, Inscription } from '../model/Gate';
import { SEAL_SHAPES, sealShapeLabel } from '../model/Gate';
import { ChoiceChip } from '../components/ChoiceChip';
import { sealFeedback } from '../app/Haptics';
import { SettingsStore } from '../settings/SettingsStore';
import { GateState, InscriptionState, checkConclusion, inscriptionState, replyLinkLabel } from '../analysis/time/TimeGate';
import { visibleGateRows } from '../analysis/time/GateDue';
import { distanceText } from '../analysis/time/Distance';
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
      return;
    }
    try {
      const service = await GateService.open(hostContext);
      this.gates = await service.list();
      const settings = await SettingsStore.open(hostContext);
      this.reduceMotion = (await settings.load()).reduceMotion;
      const requested = this.requestedGateId;
      if (requested.length > 0) {
        this.requestedGateId = '';
        const wantsLetter = this.requestedInscriptionId.length > 0;
        const target = this.gates.find((item: Gate): boolean => item.id === requested);
        if (target !== undefined) {
          await this.openGate(target);
          if (!wantsLetter) {
            setTimeout(() => {
              this.scrollDetailIntoView();
            }, 50);
          }
        } else {
          this.requestedInscriptionId = '';
        }
      } else if (this.selected !== null) {
        const current = this.gates.find((item: Gate): boolean => item.id === this.selected?.id);
        if (current !== undefined) {
          await this.openGate(current);
        }
      }
    } catch (error) {
      this.gates = [];
    } finally {
      this.isLoading = false;
    }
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
      await this.load();
      await this.openGate(gate);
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
      const yOffset = Math.max(0, offset.yOffset + delta - AppTheme.spacing.s16);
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
    SectionCard() {
      Column({ space: AppTheme.spacing.s8 }) {
        Text('立一扇门')
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.text)
          .width('100%')
        TextInput({ text: this.newQuestion, placeholder: '一个能看见、还不能结论的问题' })
          .id('gate_question')
          .fontSize(AppTheme.font.caption)
          .padding(AppTheme.spacing.s8)
          .backgroundColor(AppTheme.color.surfaceAlt)
          .borderRadius(AppTheme.radius.sm)
          .onChange((value: string) => {
            this.newQuestion = value;
          })
        TextInput({ text: this.waitDaysText, placeholder: '最早可结论：默认 90 天（可留空）' })
          .id('gate_wait_days')
          .fontSize(AppTheme.font.caption)
          .padding(AppTheme.spacing.s8)
          .backgroundColor(AppTheme.color.surfaceAlt)
          .borderRadius(AppTheme.radius.sm)
          .onChange((value: string) => {
            this.waitDaysText = value;
          })
        TextButton({
          label: '立门',
          buttonId: 'gate_ask',
          onTap: () => {
            this.ask();
          }
        })
        Text('思考深度不能替代身体经历、关系积累与时间形成的经验饱和度。等待只能延长，不能缩短。')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  gateRow(item: Gate) {
    Column({ space: AppTheme.spacing.s2 }) {
      Text(item.question)
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
        .geometryTransition(`gate_shared_${item.id}`)
      Text(item.status === 'answered' ? '已结论' :
        (Date.now() >= item.earliestConclusionAt ? '已到可结论时间' : '门外'))
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
    }
    .id(`gate_row_${item.id}`)
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(AppTheme.spacing.s10)
    .backgroundColor(AppTheme.color.surfaceAlt)
    .borderRadius(AppTheme.radius.sm)
    .onClick(() => {
      this.openGate(item, true);
    })
  }

  @Builder
  letterRow(item: Inscription) {
    Column({ space: AppTheme.spacing.s2 }) {
      Row({ space: AppTheme.spacing.s6 }) {
        Text(item.title)
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.text)
          .layoutWeight(1)
        if (item.sealedAt > 0) {
          Stack()
            .id(`gate_seal_mark_${item.id}`)
            .width(20)
            .height(20)
            .backgroundColor(AppTheme.color.tint)
            .border({ width: 1, color: AppTheme.color.primary })
            .borderRadius(this.markRadius(item.sealShape))
            .transition(TransitionEffect.scale({ x: 0.2, y: 0.2 })
              .animation({ duration: this.reduceMotion ? 0 : 250, curve: Curve.EaseOut }))
        }
      }
      .width('100%')
      Text(this.letterSummary(item))
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
      if (!this.detailSealed() && this.letterState(item).readable) {
        Text(item.text)
          .fontSize(AppTheme.font.body)
          .fontWeight(FONT_WEIGHT.body)
          .lineHeight(LINE_HEIGHT.body)
          .fontColor(AppTheme.color.ink)
          .width('100%')
      } else {
        Text('正文封着，到期才可读。')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
      Row({ space: AppTheme.spacing.s8 }) {
        if (item.sealedAt === 0) {
          TextButton({
            label: '封口',
            buttonId: `gate_seal_${item.id}`,
            onTap: () => {
              this.sealLetter(item);
            }
          })
        }
        if (!this.detailSealed() && this.letterState(item).unlocked) {
          TextButton({
            label: '回应',
            buttonId: `gate_reply_${item.id}`,
            onTap: () => {
              this.replyTarget = item;
              this.letterTitle = `回应：${item.title}`;
            }
          })
        }
      }
      .width('100%')

      if (item.replyTo.length > 0) {
        Text(replyLinkLabel(this.replyOrigin(item)))
          .id(`gate_reply_link_${item.id}`)
          .fontSize(AppTheme.font.caption)
          .fontColor(this.replyOrigin(item) === null ? AppTheme.color.textMuted : AppTheme.color.primary)
          .width('100%')
          .constraintSize({ minHeight: AppTheme.spacing.touchMin })
          .accessibilityText(replyLinkLabel(this.replyOrigin(item)))
          .onClick(() => {
            if (this.replyOrigin(item) !== null) {
              this.originOpenId = this.originOpenId === item.id ? '' : item.id;
            }
          })
        if (this.originOpenId === item.id && this.replyOrigin(item) !== null) {
          Text((this.replyOrigin(item) as Inscription).text)
            .id(`gate_reply_origin_${item.id}`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
            .width('100%')
        }
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(AppTheme.spacing.s8)
    .backgroundColor(AppTheme.color.surfaceAlt)
    .borderRadius(AppTheme.radius.sm)
    .id(`gate_letter_${item.id}`)
    .border({
      width: this.highlightedLetterId === item.id ? 1 : 0,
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
      Row({ space: AppTheme.spacing.s8 }) {
        SymbolGlyph($r('sys.symbol.lock'))
          .id('gate.detail.lock')
          .fontSize(20)
          .fontColor([AppTheme.color.inkFaint])
        Text(`最早可结论 ${formatDate(this.selected.earliestConclusionAt)}`)
          .id('gate.detail.date')
          .fontSize(AppTheme.font.caption)
          .fontWeight(FONT_WEIGHT.caption)
          .lineHeight(ROLE_LINE_HEIGHT.label)
          .fontColor(AppTheme.color.ink)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
  }

  @Builder
  conclusionCard() {
    if (this.selected !== null && this.gateView !== null) {
      Column() {
        Column({ space: AppTheme.spacing.s8 }) {
          Text(this.gateView.waitText)
            .fontSize(AppTheme.font.body)
            .fontColor(this.gateView.open ? AppTheme.color.ink : AppTheme.color.inkQuiet)
            .width('100%')
          if (this.gateView.refusal.length > 0) {
            Text(this.gateView.refusal)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textSecondary)
              .width('100%')
          }
          ForEach(this.gateView.accumulation, (line: string) => {
            Text(line)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
          }, (line: string) => line)
          Row({ space: AppTheme.spacing.s6 }) {
            ForEach(this.gateView.allowed, (line: string) => {
              Text(line)
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.textSecondary)
                .backgroundColor(AppTheme.color.chip)
                .padding(AppTheme.spacing.s8)
                .borderRadius(AppTheme.radius.sm)
            }, (line: string) => line)
          }
          .width('100%')

          if (this.selected.status === 'answered') {
            Text(this.selected.conclusion)
              .fontSize(AppTheme.font.body)
              .fontColor(AppTheme.color.text)
              .width('100%')
            Text('这扇门已经写下过结论；新的理解另立一门。')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
          } else if (this.gateView.open) {
            TextInput({ text: this.conclusionText, placeholder: '写下结论' })
              .id('gate_conclusion')
              .fontSize(AppTheme.font.caption)
              .padding(AppTheme.spacing.s8)
              .backgroundColor(AppTheme.color.surfaceAlt)
              .borderRadius(AppTheme.radius.sm)
              .onChange((value: string) => {
                this.conclusionText = value;
              })
            TextButton({
              label: '开始结论',
              buttonId: 'gate_conclude',
              onTap: () => {
                this.tryConclude();
              }
            })
          } else {
            Text('等待只能延长，不能缩短。')
              .id('gate_conclude_waiting')
              .fontSize(AppTheme.font.note)
              .fontWeight(FONT_WEIGHT.note)
              .lineHeight(LINE_HEIGHT.note)
              .fontColor(AppTheme.color.inkQuiet)
              .width('100%')
          }
          if (this.refusal.length > 0) {
            Text(this.refusal)
              .id('gate_refusal')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.warning)
              .width('100%')
          }
          Row({ space: AppTheme.spacing.s8 }) {
            TextButton({
              label: '再等一段',
              buttonId: 'gate_extend',
              muted: true,
              onTap: () => {
                this.extendWait();
              }
            })
          }
          .width('100%')
          ModelPicker({
            selectedId: this.selected.modelId,
            idPrefix: 'gate_model',
            onPick: (modelId: string) => {
              this.linkModel(modelId);
            }
          })
          ForEach(this.gateView.cannotSay, (line: string) => {
            Text(`· ${line}`)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
          }, (line: string) => line)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
  }

  @Builder
  letterCard() {
    if (this.selected !== null) {
      Column() {
        Column({ space: AppTheme.spacing.s8 }) {
          Text(this.replyTarget === null ? '刻字' : `回应：${this.replyTarget.title}`)
            .fontSize(AppTheme.font.bodyStrong)
            .fontColor(AppTheme.color.text)
            .width('100%')
          if (this.letters.length === 0) {
            Text('没有刻字。可以写下第一句。')
              .id('gate_letters_empty')
              .fontSize(AppTheme.font.body)
              .fontWeight(FONT_WEIGHT.body)
              .lineHeight(LINE_HEIGHT.body)
              .fontColor(AppTheme.color.inkQuiet)
              .width('100%')
          }
          ForEach(this.letters, (item: Inscription) => {
            this.letterRow(item)
          }, (item: Inscription) => `${item.id}_${item.sealedAt}`)
          TextInput({ text: this.letterTitle, placeholder: '标题（到期前只显示标题与日期）' })
            .id('gate_letter_title')
            .fontSize(AppTheme.font.caption)
            .padding(AppTheme.spacing.s8)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
            .onChange((value: string) => {
              this.letterTitle = value;
            })
          if (this.replyTarget !== null) {
            Text(distanceText(this.replyTarget.writtenAt, Date.now()))
              .id('gate_echo_distance')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textSecondary)
              .width('100%')
            Row({ space: AppTheme.spacing.s8 }) {
              Column({ space: AppTheme.spacing.s2 }) {
                Text('当时')
                  .fontSize(AppTheme.font.caption)
                  .fontColor(AppTheme.color.textMuted)
                Text(this.replyTarget.text)
                  .fontSize(AppTheme.font.caption)
                  .fontColor(AppTheme.color.textSecondary)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Column({ space: AppTheme.spacing.s2 }) {
                Text('现在')
                  .fontSize(AppTheme.font.caption)
                  .fontColor(AppTheme.color.textMuted)
                TextArea({ text: this.letterText, placeholder: '现在想说的话' })
                  .id('gate_letter_text')
                  .fontSize(AppTheme.font.caption)
                  .height(96)
                  .padding(AppTheme.spacing.s8)
                  .backgroundColor(AppTheme.color.surfaceAlt)
                  .borderRadius(AppTheme.radius.sm)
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
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
          } else {
            TextArea({ text: this.letterText, placeholder: '写给未来自己的话' })
              .id('gate_letter_text')
              .fontSize(AppTheme.font.caption)
              .height(96)
              .padding(AppTheme.spacing.s8)
              .backgroundColor(AppTheme.color.surfaceAlt)
              .borderRadius(AppTheme.radius.sm)
              .onChange((value: string) => {
                this.letterText = value;
              })
          }
          TextInput({ text: this.unlockDaysText, placeholder: '默认 365 天后解锁（可留空）' })
            .id('gate_unlock_days')
            .fontSize(AppTheme.font.caption)
            .padding(AppTheme.spacing.s8)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
            .onChange((value: string) => {
              this.unlockDaysText = value;
            })
          TextButton({
            label: this.replyTarget === null ? '写下刻字' : '写下回应',
            buttonId: 'gate_inscribe',
            onTap: () => {
              this.addLetter();
            }
          })
          Text('封口后正文不可改，想补充就另写一封。到期不发通知，只在痕迹里出现一行。')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
          Text('长按刻字 500 毫秒封口，或点上面的封口按钮。印记形状纯装饰，无含义。')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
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

  @Builder
  body() {
    Scroll(this.scroller) {
      Column({ space: AppTheme.spacing.s12 }) {
        this.askCard()

        if (this.isLoading) {
          LoadingProgress().width(28).height(28).color(AppTheme.color.primary)
        } else if (this.gates.length === 0) {
          NoteEmptyState({
            title: '还没有门',
            hint: '有些理解只能由未来的生命完成。把它立成一扇门，然后继续生活。',
            dashed: true
          })
        } else {
          SectionCard() {
            Column({ space: AppTheme.spacing.s8 }) {
              Text('按最早可结论时间排序')
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.textMuted)
                .width('100%')
              ForEach(visibleGateRows(this.gates, this.selected?.id ?? ''), (item: Gate) => {
                this.gateRow(item)
              }, (item: Gate) => `${item.id}_${item.status}_${item.earliestConclusionAt}`)
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
        }

        // The question stands as the detail's title outside the face; the face stays sealed
        // while time keeps the gate and opens to its letters on the due day.
        if (this.selected !== null) {
          Column({ space: AppTheme.spacing.s16 }) {
            Text(this.selected.question)
              .id('gate.detail.question')
              .fontSize(AppTheme.font.title)
              .fontWeight(FONT_WEIGHT.title)
              .lineHeight(LINE_HEIGHT.title)
              .fontColor(AppTheme.color.ink)
              .width('100%')
              .geometryTransition(`gate_shared_${this.selected.id}`)

            SurfaceFace({ form: this.detailSealed() ? 'sealed' : 'open', nodeId: 'gate.detail' }) {
              Column({ space: AppTheme.spacing.s12 }) {
                if (this.detailSealed()) {
                  this.sealedMeta()
                }
                this.conclusionCard()
                this.letterCard()
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
        DriftPanel()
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

    .id('gate.scroll')
  }

  build() {
    AppDestination({
      route: 'gate',
      title: `${term('gate')}与${term('inscription')}`,
      content: () => {
        this.body();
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