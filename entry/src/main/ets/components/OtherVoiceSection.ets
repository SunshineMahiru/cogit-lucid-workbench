import { AppTheme } from '../theme/AppTheme';
import { showFeedback } from './Feedback';
import { SectionCard } from './SectionCard';
import { OtherService } from '../other/OtherService';
import { notifyOtherRecords } from '../other/OtherRecordSignal';
import { OtherVoice } from '../model/Other';
import { CitationScope } from '../model/Relation';
import { formatDate } from '../analysis/time/DateTime';
import { securityLevelText } from '../note';

/** Citation reach of one statement, in the order the author widens it. */
const SCOPES: CitationScope[] = ['hidden', 'paraphrase', 'quote'];
const SCOPE_LABELS: string[] = ['不出本机', '只可转述', '可原文引用'];

function scopeLabel(value: CitationScope): string {
  const index = SCOPES.indexOf(value);
  return index < 0 ? SCOPE_LABELS[0] : SCOPE_LABELS[index];
}

/** Only what the other person said themselves. The author's own account lives elsewhere. */
@ComponentV2
export struct OtherVoiceSection {
  @Require @Param otherId: string;
  @Local voices: OtherVoice[] = [];
  @Local text: string = '';
  @Local scope: CitationScope = 'hidden';
  @Local allowContext: boolean = false;
  @Local notice: string = '';

  aboutToAppear(): void {
    this.load();
  }

  @Monitor('otherId')
  onOtherChange(): void {
    this.text = '';
    this.notice = '';
    this.load();
  }

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.otherId.length === 0) {
      this.voices = [];
      return;
    }
    try {
      const service = await OtherService.open(hostContext);
      this.voices = await service.voices(this.otherId);
    } catch (error) {
      this.voices = [];
    }
  }

  private async add(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await OtherService.open(hostContext);
      const verdict = await service.addVoice(this.otherId, this.text, this.scope, this.allowContext);
      this.notice = verdict.reason;
      if (verdict.accepted) {
        this.text = '';
        this.voices = await service.voices(this.otherId);
        notifyOtherRecords(this.otherId);
      }
    } catch (error) {
      showFeedback(this.getUIContext(), '保存失败');
    }
  }

  private scopeColor(value: CitationScope): ResourceColor {
    return this.scope === value ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary;
  }

  private scopeBackground(value: CitationScope): ResourceColor {
    return this.scope === value ? AppTheme.color.tint : AppTheme.color.chip;
  }

  build() {
    SectionCard() {
      Column({ space: AppTheme.spacing.s8 }) {
        Text('对方自述')
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.text)
          .width('100%')
        Text('只放对方自己说过的、关于他们如何定义事物的话。')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')

        ForEach(this.voices, (item: OtherVoice) => {
          Column({ space: AppTheme.spacing.s2 }) {
            Row({ space: AppTheme.spacing.s8 }) {
              Text('对方自述')
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.inkQuiet)
              Text(formatDate(item.saidAt))
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.textMuted)
              Text(securityLevelText(item.level))
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.textMuted)
            }
            .width('100%')
            Text('正文已隐藏')
              .fontSize(AppTheme.font.note)
              .fontColor(AppTheme.color.inkFaint)
              .width('100%')
          }
          .id(`voice_row_${item.id}`)
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding(AppTheme.spacing.s8)
          .backgroundColor(AppTheme.color.surfaceAlt)
          .borderRadius(AppTheme.radius.sm)
        }, (item: OtherVoice) => item.id)

        TextArea({ text: this.text, placeholder: '对方自己说过的话' })
          .id('voice_text')
          .fontSize(AppTheme.font.caption)
          .height(72)
          .padding(AppTheme.spacing.s8)
          .backgroundColor(AppTheme.color.surfaceAlt)
          .borderRadius(AppTheme.radius.sm)
          .onChange((value: string) => {
            this.text = value;
          })
        Row({ space: AppTheme.spacing.s6 }) {
          ForEach(SCOPES, (value: CitationScope) => {
            Text(scopeLabel(value))
              .id(`voice_scope_${value}`)
              .fontSize(AppTheme.font.caption)
              .fontColor(this.scopeColor(value))
              .backgroundColor(this.scopeBackground(value))
              .padding(AppTheme.spacing.s8)
              .borderRadius(AppTheme.radius.sm)
              .onClick(() => {
                this.scope = value;
                if (value === 'hidden') {
                  this.allowContext = false;
                }
              })
          }, (value: CitationScope) => value)
        }
        .width('100%')
        Row({ space: AppTheme.spacing.s8 }) {
          Text(this.allowContext ? '可进模型上下文：开' : '可进模型上下文：关')
            .id('voice_allow_context')
            .fontSize(AppTheme.font.caption)
            .fontColor(this.allowContext ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
            .backgroundColor(this.allowContext ? AppTheme.color.tint : AppTheme.color.chip)
            .padding(AppTheme.spacing.s8)
            .borderRadius(AppTheme.radius.sm)
            .onClick(() => {
              this.allowContext = !this.allowContext;
            })
        }
        .width('100%')
        Text('记下自述')
          .id('voice_add')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.primary)
          .padding(AppTheme.spacing.s10)
          .onClick(() => {
            this.add();
          })
        if (this.notice.length > 0) {
          Text(this.notice)
            .id('voice_notice')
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