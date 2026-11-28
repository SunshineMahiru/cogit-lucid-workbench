import { AppTheme } from '../theme/AppTheme';
import { showFeedback } from './Feedback';
import { SectionCard } from './SectionCard';
import { ChoiceChip } from './ChoiceChip';
import { TextButton } from './TextButton';
import { CritiqueService } from '../claim/CritiqueService';
import {
  CRITIQUE_KINDS,
  CRITIQUE_TOWARDS,
  Critique,
  CritiqueKind,
  CritiqueToward,
  critiqueKindLabel,
  critiqueTowardLabel
} from '../model/Critique';
import { isUnfinished } from '../analysis/model/Critique';
import { SelfReviewRatio, StanceQuota } from '../analysis/model/Critique';
import { term } from '../settings/Terms';

/** Critique aimed at one model: the entry to the method, kept even when unfinished. */
@ComponentV2
export struct CritiqueSection {
  @Require @Param modelId: string;
  @Local entries: Critique[] = [];
  @Local selected: Critique | null = null;
  @Local kind: CritiqueKind = 'logic';
  @Local toward: CritiqueToward = 'self';
  @Local notice: string = '';
  @Local ratio: SelfReviewRatio | null = null;
  @Local quota: StanceQuota | null = null;

  aboutToAppear(): void {
    this.load();
  }

  @Monitor('modelId')
  onModelChange(): void {
    this.selected = null;
    this.notice = '';
    this.load();
  }

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.modelId.length === 0) {
      this.entries = [];
      return;
    }
    try {
      const service = await CritiqueService.open(hostContext);
      this.entries = await service.listFor('model', this.modelId);
      this.ratio = await service.selfReview();
      this.quota = await service.stanceQuota(Date.now());
    } catch (error) {
      this.entries = [];
    }
  }

  private async start(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await CritiqueService.open(hostContext);
      const entry = await service.start('model', this.modelId, this.kind, this.toward);
      this.notice = '';
      await this.load();
      this.selected = entry;
    } catch (error) {
      showFeedback(this.getUIContext(), '建立批判失败');
    }
  }

  private async save(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selected === null) {
      return;
    }
    try {
      const service = await CritiqueService.open(hostContext);
      const verdict = await service.save(this.selected);
      this.notice = verdict.accepted ? '已保存。' : verdict.reason;
      await this.load();
    } catch (error) {
      showFeedback(this.getUIContext(), '保存失败');
    }
  }

  private entrySummary(item: Critique): string {
    const state = isUnfinished(item) ? '未完成的批判' : '可作为修订依据';
    return `${critiqueKindLabel(item.kind)} · ${critiqueTowardLabel(item.toward)} · ${state}`;
  }

  private ratioText(): string {
    if (this.ratio === null || this.ratio.ratio === null) {
      return '还没有批判条目，自审比例留空。';
    }
    return `共 ${this.ratio.total} 条，朝向自己 ${this.ratio.towardSelf} 条（${Math.round(this.ratio.ratio * 100)}%）。`;
  }

  private quotaText(): string {
    if (this.quota === null || this.quota.readings === 0) {
      return '近期没有阅读材料，立场配额留空。';
    }
    return `近期阅读 ${this.quota.readings} 条：支持 ${this.quota.supporting}、对立 ${this.quota.challenging}、未表态 ${this.quota.undecided}。`;
  }

  @Builder
  editor() {
    if (this.selected !== null) {
      if (this.selected.kind === 'logic') {
        TextArea({ text: this.selected.text, placeholder: '哪一步不成立' })
          .id('critique_text')
          .fontSize(AppTheme.font.caption)
          .height(72)
          .padding(AppTheme.spacing.s8)
          .backgroundColor(AppTheme.color.surfaceAlt)
          .borderRadius(AppTheme.radius.sm)
          .onChange((value: string) => {
            if (this.selected !== null) {
              this.selected.text = value;
            }
          })
      } else {
        TextInput({ text: this.selected.ifTrue, placeholder: '如果它对，会看到什么' })
          .id('critique_if_true')
          .fontSize(AppTheme.font.caption)
          .padding(AppTheme.spacing.s8)
          .backgroundColor(AppTheme.color.surfaceAlt)
          .borderRadius(AppTheme.radius.sm)
          .onChange((value: string) => {
            if (this.selected !== null) {
              this.selected.ifTrue = value;
            }
          })
        TextInput({ text: this.selected.ifFalse, placeholder: '如果它错，会看到什么' })
          .id('critique_if_false')
          .fontSize(AppTheme.font.caption)
          .padding(AppTheme.spacing.s8)
          .backgroundColor(AppTheme.color.surfaceAlt)
          .borderRadius(AppTheme.radius.sm)
          .onChange((value: string) => {
            if (this.selected !== null) {
              this.selected.ifFalse = value;
            }
          })
      }
      TextInput({ text: this.selected.addedVariable, placeholder: '补上的变量（可空）' })
        .id('critique_variable')
        .fontSize(AppTheme.font.caption)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.addedVariable = value;
          }
        })
      TextButton({
        label: '保存批判',
        buttonId: 'critique_save',
        emphasized: true,
        onTap: () => {
          this.save();
        }
      })
      Text('只有否定也可以保存，它会标为未完成的批判，不进入修订依据。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
    }
  }

  build() {
    SectionCard() {
      Column({ space: AppTheme.spacing.s8 }) {
        Text(`凡事先${term('critique')}`)
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.text)
          .width('100%')
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(CRITIQUE_KINDS, (value: CritiqueKind) => {
            ChoiceChip({
              label: critiqueKindLabel(value),
              chipId: `critique_kind_${value}`,
              selected: this.kind === value,
              onTap: () => {
                this.kind = value;
              }
            })
          }, (value: CritiqueKind) => `${value}_${this.kind === value ? 1 : 0}`)
        }
        .width('100%')
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(CRITIQUE_TOWARDS, (value: CritiqueToward) => {
            ChoiceChip({
              label: critiqueTowardLabel(value),
              chipId: `critique_toward_${value}`,
              selected: this.toward === value,
              onTap: () => {
                this.toward = value;
              }
            })
          }, (value: CritiqueToward) => `${value}_${this.toward === value ? 1 : 0}`)
        }
        .width('100%')
        TextButton({
          label: '新建批判',
          buttonId: 'critique_start',
          onTap: () => {
            this.start();
          }
        })
        ForEach(this.entries, (item: Critique) => {
          Column({ space: AppTheme.spacing.s2 }) {
            Text(item.text.length > 0 ? item.text : `${item.ifTrue} / ${item.ifFalse}`)
              .fontSize(AppTheme.font.body)
              .fontColor(AppTheme.color.text)
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
            Text(this.entrySummary(item))
              .fontSize(AppTheme.font.caption)
              .fontColor(isUnfinished(item) ? AppTheme.color.warning : AppTheme.color.textMuted)
              .width('100%')
          }
          .id(`critique_row_${item.id}`)
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding(AppTheme.spacing.s8)
          .backgroundColor(AppTheme.color.surfaceAlt)
          .borderRadius(AppTheme.radius.sm)
          .onClick(() => {
            this.selected = item;
            this.notice = '';
          })
        }, (item: Critique) => `${item.id}_${item.addedVariable.length}_${item.ifFalse.length}`)
        this.editor()
        if (this.notice.length > 0) {
          Text(this.notice)
            .id('critique_notice')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.warning)
            .width('100%')
        }
        Text(this.ratioText())
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textSecondary)
          .width('100%')
        if (this.ratio !== null && this.ratio.notice.length > 0) {
          Text(this.ratio.notice)
            .id('critique_self_notice')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.warning)
            .width('100%')
        }
        Text(this.quotaText())
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textSecondary)
          .width('100%')
        if (this.quota !== null && this.quota.notice.length > 0) {
          Text(this.quota.notice)
            .id('critique_stance_notice')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.warning)
            .width('100%')
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }
}