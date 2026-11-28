import { AppTheme } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from './Feedback';
import { SectionCard } from './SectionCard';
import { GateService } from '../gate/GateService';
import { AnchorService } from '../anchor/AnchorService';
import { Anchor } from '../model/Anchor';
import { ExperienceMaterial } from '../model/ExperienceMaterial';
import { RereadTarget, rereadTargetText } from '../model/Reread';
import { SecurityLevel } from '../model/SecurityLevel';
import { DriftEntry, DriftTimeline } from '../analysis/time/Drift';

/** One reread target in the picker, whatever kind of record it points at. */
interface DriftTarget {
  id: string;
  text: string;
}

/** Rereading an anchor or an early scene: both understandings stay side by side. */
@ComponentV2
export struct DriftPanel {
  @Local targetType: RereadTarget = 'anchor';
  @Local targets: DriftTarget[] = [];
  @Local selectedId: string = '';
  @Local selectedText: string = '';
  @Local thenText: string = '';
  @Local nowText: string = '';
  @Local letterText: string = '';
  @Local letterDays: string = '';
  @Local letterNotice: string = '';
  @Local timeline: DriftTimeline | null = null;
  @Local isLoading: boolean = true;

  aboutToAppear(): void {
    this.loadTargets();
  }

  private async loadTargets(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.isLoading = false;
      return;
    }
    try {
      if (this.targetType === 'anchor') {
        const service = await AnchorService.open(hostContext);
        const anchors = await service.list();
        this.targets = anchors
          .filter((item: Anchor): boolean => item.level !== SecurityLevel.SEALED)
          .map((item: Anchor): DriftTarget => {
            return { id: item.id, text: item.text };
          });
      } else {
        const service = await GateService.open(hostContext);
        const scenes = await service.sceneTargets(60);
        this.targets = scenes.map((item: ExperienceMaterial): DriftTarget => {
          return { id: item.id, text: item.text };
        });
      }
    } catch (error) {
      this.targets = [];
    } finally {
      this.isLoading = false;
    }
  }

  private async switchType(value: RereadTarget): Promise<void> {
    this.targetType = value;
    this.selectedId = '';
    this.selectedText = '';
    this.timeline = null;
    this.targets = [];
    this.isLoading = true;
    await this.loadTargets();
  }

  private async pick(target: DriftTarget): Promise<void> {
    this.selectedId = target.id;
    this.selectedText = target.text;
    this.thenText = '';
    this.nowText = '';
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.timeline = null;
      return;
    }
    try {
      const service = await GateService.open(hostContext);
      this.timeline = await service.drift(this.targetType, target.id);
    } catch (error) {
      this.timeline = null;
    }
  }

  private async save(): Promise<void> {
    if (this.selectedId.length === 0) {
      showFeedback(this.getUIContext(), '先选一条要重读的记录');
      return;
    }
    if (this.nowText.trim().length === 0) {
      showFeedback(this.getUIContext(), '先写下现在读到的意思');
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await GateService.open(hostContext);
      await service.reread(this.targetType, this.selectedId, this.thenText, this.nowText);
      this.timeline = await service.drift(this.targetType, this.selectedId);
      this.thenText = '';
      this.nowText = '';
    } catch (error) {
      showFeedback(this.getUIContext(), '重读记录保存失败');
    }
  }

  /** A letter back to this record; it becomes an inscription with its own unlock day. */
  private async sendLetter(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selectedId.length === 0) {
      return;
    }
    if (this.letterText.trim().length === 0) {
      this.letterNotice = '先写下想对那时说的话。';
      return;
    }
    const parsed = Number(this.letterDays.trim());
    const days = this.letterDays.trim().length === 0 || Number.isNaN(parsed) ?
      365 : Math.max(1, Math.round(parsed));
    const now = Date.now();
    try {
      const service = await GateService.open(hostContext);
      await service.letterToRecord(this.targetType, this.selectedId, '给过去的回信',
        this.letterText, now + days * 86400000, now);
      this.letterText = '';
      this.letterNotice = `已写下，${days} 天后解锁。`;
    } catch (error) {
      this.letterNotice = '回信保存失败。';
    }
  }

  private lastReading(): string {
    if (this.timeline === null || this.timeline.entries.length === 0) {
      return '';
    }
    return this.timeline.entries[this.timeline.entries.length - 1].nowUnderstanding;
  }

  private typeColor(value: RereadTarget): ResourceColor {
    return this.targetType === value ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary;
  }

  private typeBackground(value: RereadTarget): ResourceColor {
    return this.targetType === value ? AppTheme.color.tint : AppTheme.color.chip;
  }

  @Builder
  entryRow(entry: DriftEntry) {
    Column({ space: AppTheme.spacing.s4 }) {
      Text(entry.gap.length === 0 ? `首次重读 · ${entry.ago}` : `${entry.gap} · ${entry.ago}`)
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
      Row({ space: AppTheme.spacing.s8 }) {
        Column({ space: AppTheme.spacing.s2 }) {
          Text('当时')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
          Text(entry.thenUnderstanding.length === 0 ? '未写' : entry.thenUnderstanding)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        Column({ space: AppTheme.spacing.s2 }) {
          Text('现在')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
          Text(entry.nowUnderstanding.length === 0 ? '未写' : entry.nowUnderstanding)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.text)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      if (entry.changed) {
        Text('这一次理解变了')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.primaryDeep)
          .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(AppTheme.spacing.s8)
    .backgroundColor(AppTheme.color.surfaceAlt)
    .borderRadius(AppTheme.radius.sm)
  }

  @Builder
  editor() {
    if (this.selectedId.length > 0) {
      Text(this.selectedText)
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.text)
        .width('100%')
      if (this.lastReading().length > 0) {
        Text(`上一次重读时你这样理解：${this.lastReading()}`)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
      TextArea({ text: this.thenText, placeholder: '当时读到的意思' })
        .id('drift_then')
        .fontSize(AppTheme.font.caption)
        .height(72)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          this.thenText = value;
        })
      TextArea({ text: this.nowText, placeholder: '现在读到的意思' })
        .id('drift_now')
        .fontSize(AppTheme.font.caption)
        .height(72)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          this.nowText = value;
        })
      Text('记下这次重读')
        .id('drift_save')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.primary)
        .padding(AppTheme.spacing.s10)
        .onClick(() => {
          this.save();
        })
      Text('给过去回信')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
      TextArea({ text: this.letterText, placeholder: '写给那时的自己' })
        .id('drift_letter_text')
        .fontSize(AppTheme.font.caption)
        .height(72)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          this.letterText = value;
        })
      TextInput({ text: this.letterDays, placeholder: '默认 365 天后解锁（可留空）' })
        .id('drift_letter_days')
        .fontSize(AppTheme.font.caption)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          this.letterDays = value;
        })
      Text('写下回信')
        .id('drift_letter_send')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.primary)
        .padding(AppTheme.spacing.s10)
        .onClick(() => {
          this.sendLetter();
        })
      Text('回信本身是一封刻字，有自己的解锁日；原记录不被改写。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
      if (this.letterNotice.length > 0) {
        Text(this.letterNotice)
          .id('drift_letter_notice')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.warning)
          .width('100%')
      }
    }
  }

  @Builder
  timelineBlock() {
    if (this.timeline !== null) {
      ForEach(this.timeline.entries, (entry: DriftEntry) => {
        this.entryRow(entry)
      }, (entry: DriftEntry) => entry.id)
      Text(`重读 ${this.timeline.rereadCount} 次，其中 ${this.timeline.changedCount} 次理解变了。`)
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textSecondary)
        .width('100%')
      ForEach(this.timeline.cannotSay, (line: string) => {
        Text(`· ${line}`)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }, (line: string) => line)
    }
  }

  build() {
    SectionCard() {
      Column({ space: AppTheme.spacing.s8 }) {
        Text('重读漂移')
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.text)
          .width('100%')
        Row({ space: AppTheme.spacing.s6 }) {
          Text(rereadTargetText('anchor'))
            .id('drift_type_anchor')
            .fontSize(AppTheme.font.caption)
            .fontColor(this.typeColor('anchor'))
            .backgroundColor(this.typeBackground('anchor'))
            .padding(AppTheme.spacing.s8)
            .borderRadius(AppTheme.radius.sm)
            .onClick(() => {
              this.switchType('anchor');
            })
          Text(rereadTargetText('scene'))
            .id('drift_type_scene')
            .fontSize(AppTheme.font.caption)
            .fontColor(this.typeColor('scene'))
            .backgroundColor(this.typeBackground('scene'))
            .padding(AppTheme.spacing.s8)
            .borderRadius(AppTheme.radius.sm)
            .onClick(() => {
              this.switchType('scene');
            })
        }
        .width('100%')

        if (this.isLoading) {
          LoadingProgress().width(OfficialTokens.size.tabIcon).height(OfficialTokens.size.tabIcon).color(AppTheme.color.primary)
        } else if (this.targets.length === 0) {
          Text('还没有可重读的记录。')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
        } else {
          ForEach(this.targets, (item: DriftTarget) => {
            Text(item.text)
              .id(`drift_target_${item.id}`)
              .fontSize(AppTheme.font.caption)
              .fontColor(item.id === this.selectedId ?
                AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
              .padding(AppTheme.spacing.s8)
              .backgroundColor(AppTheme.color.surfaceAlt)
              .borderRadius(AppTheme.radius.sm)
              .onClick(() => {
                this.pick(item);
              })
          }, (item: DriftTarget) => `${item.id}_${item.id === this.selectedId ? 1 : 0}`)
        }

        this.editor()
        this.timelineBlock()
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }
}