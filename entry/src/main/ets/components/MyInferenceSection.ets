import { AppTheme, FONT_WEIGHT } from '../theme/AppTheme';
import { ROLE_LINE_HEIGHT } from '../theme/Surface';
import { showFeedback } from './Feedback';
import { SectionCard } from './SectionCard';
import { OtherService } from '../other/OtherService';
import { notifyOtherRecords } from '../other/OtherRecordSignal';
import {
  OtherRequestKind,
  OtherSectionKind,
  OtherSectionRequestListener,
  listenOtherSectionRequests,
  publishOtherSection,
  stopListeningOtherSectionRequests
} from '../other/OtherSectionFeed';
import { INFERENCE_ZONES, InferenceZone, MyInference, Other, inferenceZoneLabel } from '../model/Other';
import { RecognitionEffect, ReplyComparison } from '../analysis/other/Recognition';

function parseCost(text: string): number | null {
  const trimmed = text.trim();
  if (trimmed.length === 0) {
    return null;
  }
  const parsed = Number(trimmed);
  if (Number.isNaN(parsed)) {
    return null;
  }
  return Math.min(4, Math.max(0, Math.round(parsed)));
}

function costText(value: number | null): string {
  return value === null ? '未评' : `${value}`;
}

/** The author's own account, the answer it received, and the recognition check. */
@ComponentV2
export struct MyInferenceSection {
  @Require @Param other: Other | null;
  @Local inferences: MyInference[] = [];
  @Local zone: InferenceZone | '' = '';
  @Local text: string = '';
  @Local notice: string = '';
  @Local selected: MyInference | null = null;
  @Local comparison: ReplyComparison | null = null;
  @Local replyText: string = '';
  @Local consistent: boolean | null = null;
  @Local restatement: string = '';
  @Local costBeforeText: string = '';
  @Local costAfterText: string = '';
  @Local effect: RecognitionEffect | null = null;
  private requestListener: OtherSectionRequestListener =
    (kind: OtherRequestKind, section: OtherSectionKind, otherId: string, targetId: string): void => {
      if (this.other === null || otherId !== this.other.id) {
        return;
      }
      if (kind === 'load') {
        if (section === 'inference') {
          this.load();
        }
      } else if (section === 'inference' && targetId.length > 0) {
        const item = this.inferences.find((row: MyInference): boolean => row.id === targetId);
        if (item !== undefined) {
          this.open(item);
        }
      }
    };

  aboutToAppear(): void {
    listenOtherSectionRequests(this.requestListener);
    this.load();
  }

  aboutToDisappear(): void {
    stopListeningOtherSectionRequests(this.requestListener);
  }

  @Monitor('other')
  onOtherChange(): void {
    this.selected = null;
    this.comparison = null;
    this.notice = '';
    this.zone = '';
    this.text = '';
    this.load();
  }

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.other === null) {
      this.inferences = [];
      this.effect = null;
      publishOtherSection('inference', this.other === null ? '' : this.other.id, [], this.inferences, [], false);
      return;
    }
    try {
      const service = await OtherService.open(hostContext);
      this.inferences = await service.inferences(this.other.id);
      this.effect = await service.recognitionEffect(this.other.id);
      publishOtherSection('inference', this.other.id, [], this.inferences, [], false);
    } catch (error) {
      publishOtherSection('inference', this.other.id, [], [], [], true);
    }
  }

  private banned(zone: InferenceZone): boolean {
    return this.other !== null && this.other.noInferenceZones.includes(zone);
  }

  private async pickZone(zone: InferenceZone): Promise<void> {
    if (this.banned(zone)) {
      this.notice = `${inferenceZoneLabel(zone)}分区禁止推断，任何路径不得放宽。`;
      return;
    }
    this.zone = zone;
    this.notice = '';
  }

  private async add(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.other === null) {
      return;
    }
    try {
      const service = await OtherService.open(hostContext);
      const verdict = await service.addInference(this.other, this.zone, this.text);
      this.notice = verdict.reason;
      if (verdict.accepted) {
        this.text = '';
        await this.load();
        notifyOtherRecords(this.other.id);
      }
    } catch (error) {
      showFeedback(this.getUIContext(), '保存失败');
    }
  }

  private async open(item: MyInference): Promise<void> {
    this.selected = item;
    this.replyText = '';
    this.consistent = null;
    this.restatement = '';
    this.costBeforeText = '';
    this.costAfterText = '';
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.comparison = null;
      return;
    }
    try {
      const service = await OtherService.open(hostContext);
      this.comparison = await service.comparison(item);
    } catch (error) {
      this.comparison = null;
    }
  }

  private async setAwaiting(awaiting: boolean): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selected === null) {
      return;
    }
    try {
      const service = await OtherService.open(hostContext);
      await service.markAwaiting(this.selected, awaiting);
      this.comparison = await service.comparison(this.selected);
      await this.load();
    } catch (error) {
      showFeedback(this.getUIContext(), '标记失败');
    }
  }

  private async answer(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selected === null) {
      return;
    }
    try {
      const service = await OtherService.open(hostContext);
      const verdict = await service.answer(this.selected, this.replyText);
      this.notice = verdict.reason;
      if (verdict.accepted) {
        this.replyText = '';
        this.comparison = await service.comparison(this.selected);
        await this.load();
      }
    } catch (error) {
      showFeedback(this.getUIContext(), '回应保存失败');
    }
  }

  private async saveRecognition(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selected === null) {
      return;
    }
    try {
      const service = await OtherService.open(hostContext);
      await service.recognize(this.selected.id, this.consistent, this.restatement,
        parseCost(this.costBeforeText), parseCost(this.costAfterText));
      this.effect = await service.recognitionEffect(this.selected.otherId);
      this.restatement = '';
      this.costBeforeText = '';
      this.costAfterText = '';
      this.consistent = null;
    } catch (error) {
      showFeedback(this.getUIContext(), '承认检查保存失败');
    }
  }

  private zoneColor(zone: InferenceZone): ResourceColor {
    if (this.banned(zone)) {
      return AppTheme.color.inkQuiet;
    }
    return this.zone === zone ? AppTheme.color.ink : AppTheme.color.inkQuiet;
  }

  private zoneBorder(zone: InferenceZone): ResourceColor {
    if (this.banned(zone)) {
      return AppTheme.color.border;
    }
    return this.zone === zone ? AppTheme.color.inkQuiet : AppTheme.color.border;
  }

  private consistentColor(value: boolean): ResourceColor {
    return this.consistent === value ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary;
  }

  private consistentBackground(value: boolean): ResourceColor {
    return this.consistent === value ? AppTheme.color.tint : AppTheme.color.chip;
  }

  @Builder
  replyBlock() {
    if (this.selected !== null && this.comparison !== null) {
      Text('回应权')
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
      Row({ space: AppTheme.spacing.s8 }) {
        Column({ space: AppTheme.spacing.s2 }) {
          Text('我的记录')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
          Text(this.comparison.inferenceText)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        Column({ space: AppTheme.spacing.s2 }) {
          Text('对方回应')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
          Text(this.comparison.comparable ? this.comparison.replyText : '还没有回应')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.text)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      ForEach(this.comparison.consequences, (line: string) => {
        Text(`· ${line}`)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textSecondary)
          .width('100%')
      }, (line: string) => line)
      ForEach(this.comparison.cannotSay, (line: string) => {
        Text(`· ${line}`)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }, (line: string) => line)

      Text(this.selected.awaitingReply ? '取消待回应' : '标为待对方回应')
        .id('inference_await')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.primary)
        .padding(AppTheme.spacing.s8)
        .onClick(() => {
          this.setAwaiting(!this.selected?.awaitingReply);
        })
      TextArea({ text: this.replyText, placeholder: '对方回应了什么' })
        .id('inference_reply_text')
        .fontSize(AppTheme.font.caption)
        .height(72)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          this.replyText = value;
        })
      Text('记下回应')
        .id('inference_reply_add')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.primary)
        .padding(AppTheme.spacing.s10)
        .onClick(() => {
          this.answer();
        })
    }
  }

  @Builder
  recognitionBlock() {
    if (this.selected !== null) {
      Text('承认检查')
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
      Text('这与对方自己的运行逻辑一致吗？')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textSecondary)
        .width('100%')
      Row({ space: AppTheme.spacing.s6 }) {
        Text('一致')
          .id('recognition_yes')
          .fontSize(AppTheme.font.caption)
          .fontColor(this.consistentColor(true))
          .backgroundColor(this.consistentBackground(true))
          .padding(AppTheme.spacing.s8)
          .borderRadius(AppTheme.radius.sm)
          .onClick(() => {
            this.consistent = true;
          })
        Text('不一致')
          .id('recognition_no')
          .fontSize(AppTheme.font.caption)
          .fontColor(this.consistentColor(false))
          .backgroundColor(this.consistentBackground(false))
          .padding(AppTheme.spacing.s8)
          .borderRadius(AppTheme.radius.sm)
          .onClick(() => {
            this.consistent = false;
          })
      }
      .width('100%')
      TextInput({ text: this.restatement, placeholder: '一句重述（可空）' })
        .id('recognition_restatement')
        .fontSize(AppTheme.font.caption)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          this.restatement = value;
        })
      Row({ space: AppTheme.spacing.s8 }) {
        TextInput({ text: this.costBeforeText, placeholder: '重述前情绪代价 0–4' })
          .id('recognition_before')
          .fontSize(AppTheme.font.caption)
          .layoutWeight(1)
          .padding(AppTheme.spacing.s8)
          .backgroundColor(AppTheme.color.surfaceAlt)
          .borderRadius(AppTheme.radius.sm)
          .onChange((value: string) => {
            this.costBeforeText = value;
          })
        TextInput({ text: this.costAfterText, placeholder: '重述后 0–4' })
          .id('recognition_after')
          .fontSize(AppTheme.font.caption)
          .layoutWeight(1)
          .padding(AppTheme.spacing.s8)
          .backgroundColor(AppTheme.color.surfaceAlt)
          .borderRadius(AppTheme.radius.sm)
          .onChange((value: string) => {
            this.costAfterText = value;
          })
      }
      .width('100%')
      Text('记下这次检查')
        .id('recognition_save')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.primary)
        .padding(AppTheme.spacing.s10)
        .onClick(() => {
          this.saveRecognition();
        })
      if (this.effect !== null) {
        if (this.effect.samples === 0) {
          Text('还没有两侧都评过的检查，均值留空，不按零计。')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
        } else {
          Text(`已记录 ${this.effect.samples} 次：重述前均值 ${costText(this.effect.meanBefore)}，` +
            `重述后 ${costText(this.effect.meanAfter)}，平均下降 ${costText(this.effect.meanDrop)}。`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
            .width('100%')
        }
        ForEach(this.effect.cannotSay, (line: string) => {
          Text(`· ${line}`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
        }, (line: string) => line)
      }
    }
  }

  build() {
    SectionCard() {
      Column({ space: AppTheme.spacing.s8 }) {
        Text('我的记录')
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.text)
          .width('100%')
        Text('这里全部是我这一侧的说法，任何一条都不会被显示成对方说过。')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')

        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(INFERENCE_ZONES, (value: InferenceZone) => {
            Text(this.banned(value) ? `${inferenceZoneLabel(value)}（禁）` : inferenceZoneLabel(value))
              .id(`inference_zone_${value}`)
              .fontSize(AppTheme.font.caption)
              .fontWeight(FONT_WEIGHT.caption)
              .lineHeight(ROLE_LINE_HEIGHT.label)
              .fontColor(this.zoneColor(value))
              .padding(AppTheme.spacing.s8)
              .constraintSize({ minHeight: AppTheme.spacing.touchMin })
              .margin({ right: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
              .borderRadius(AppTheme.radius.badge)
              .border({ width: 1, color: this.zoneBorder(value) })
              .onClick(() => {
                this.pickZone(value);
              })
          }, (value: InferenceZone) => `${value}_${this.banned(value) ? 1 : 0}_${this.zone === value ? 1 : 0}`)
        }
        .width('100%')
        TextArea({ text: this.text, placeholder: '我这一侧的记录' })
          .id('inference_text')
          .fontSize(AppTheme.font.caption)
          .height(72)
          .padding(AppTheme.spacing.s8)
          .backgroundColor(AppTheme.color.surfaceAlt)
          .borderRadius(AppTheme.radius.sm)
          .onChange((value: string) => {
            this.text = value;
          })
        Text('记下我的记录')
          .id('inference_add')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.primary)
          .padding(AppTheme.spacing.s10)
          .onClick(() => {
            this.add();
          })
        if (this.notice.length > 0) {
          Text(this.notice)
            .id('inference_notice')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.warning)
            .width('100%')
        }

        this.replyBlock()
        this.recognitionBlock()
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }
}