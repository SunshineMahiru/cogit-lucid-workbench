import { AppTheme } from '../theme/AppTheme';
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
import { OtherVoice } from '../model/Other';
import { CitationScope } from '../model/Relation';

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
  private requestListener: OtherSectionRequestListener =
    (kind: OtherRequestKind, section: OtherSectionKind, otherId: string, targetId: string): void => {
      if (kind === 'load' && section === 'voice' && otherId === this.otherId) {
        this.load();
      }
    };

  aboutToAppear(): void {
    listenOtherSectionRequests(this.requestListener);
    this.load();
  }

  aboutToDisappear(): void {
    stopListeningOtherSectionRequests(this.requestListener);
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
      publishOtherSection('voice', this.otherId, this.voices, [], [], false);
      return;
    }
    try {
      const service = await OtherService.open(hostContext);
      this.voices = await service.voices(this.otherId);
      publishOtherSection('voice', this.otherId, this.voices, [], [], false);
    } catch (error) {
      publishOtherSection('voice', this.otherId, [], [], [], true);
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