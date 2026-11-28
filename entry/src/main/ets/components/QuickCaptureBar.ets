import { AppTheme, LINE_HEIGHT } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { SectionCard } from './SectionCard';
import { TextButton } from './TextButton';
import { QuickNoteService } from '../note/QuickNoteService';
import { NoteDepth, NoteDraft } from '../note/NoteDraft';
import { createFreeformNoteDraft } from '../note/NoteDraftFactory';
import { SecurityLevel } from '../model/SecurityLevel';
import { previewStore } from '../preview/PreviewStore';

/**
 * One-line capture shared by the workbench and the logs tab. The draft is saved through the
 * existing QuickNoteService; the input clears and the host is notified only after a successful
 * save. In the Previewer, where there is no database, the note goes to the in-session store.
 */
@ComponentV2
export struct QuickCaptureBar {
  @Param placeholder: string = '此刻发生了什么';
  @Param hint: string = '';
  /** Element ids; hosts sharing the screen pass distinct values. */
  @Param inputId: string = 'quick_capture_input';
  @Param saveId: string = 'quick_capture_save';
  /** Visible action word; the trace screen uses 记下, the workbench keeps 保存. */
  @Param actionLabel: string = '保存';
  /** Free mode keeps the words as a trace and counts as nothing produced. */
  @Param unproductive: boolean = false;
  @Event onSaved: () => void = () => {
  };
  @Local captureText: string = '';
  @Local saving: boolean = false;
  /** A failed save keeps the sentence on screen instead of a timed toast. */
  @Local saveFailed: boolean = false;

  private draft(text: string): NoteDraft {
    if (this.unproductive) {
      const free: NoteDraft = createFreeformNoteDraft();
      free.content = text;
      free.materials = [{ kind: 'feeling', text: text, source: 'direct', form: '', unproductive: true }];
      return free;
    }
    return {
      templateId: null,
      title: '',
      content: text,
      entries: [],
      tags: [],
      relatedRelationIds: [],
      level: SecurityLevel.LOCAL_ONLY,
      materials: [{ kind: 'scene', text: text }],
      depth: NoteDepth.QUICK,
      timestamp: Date.now()
    };
  }

  private async save(): Promise<void> {
    const text = this.captureText.trim();
    if (text.length === 0 || this.saving) {
      return;
    }
    this.saving = true;
    this.saveFailed = false;
    try {
      const context = this.getUIContext().getHostContext();
      if (context === undefined) {
        previewStore.addNote(this.draft(text));
      } else {
        const service = await QuickNoteService.open(context);
        await service.save(this.draft(text));
      }
      this.captureText = '';
      this.onSaved();
    } catch (error) {
      this.saveFailed = true;
    } finally {
      this.saving = false;
    }
  }

  build() {
    Column({ space: AppTheme.spacing.s8 }) {
      if (this.saveFailed) {
        Row({ space: AppTheme.spacing.s8 }) {
          Column({ space: AppTheme.spacing.s2 }) {
            Text('没有存上，文字还在。')
              .id('quick_capture_error')
              .fontSize(AppTheme.font.body)
              .fontWeight(FontWeight.Regular)
              .lineHeight(LINE_HEIGHT.body)
              .fontColor(AppTheme.color.ink)
              .width('100%')
            Text('再点一次保存。')
              .fontSize(AppTheme.font.note)
              .fontWeight(FontWeight.Regular)
              .lineHeight(LINE_HEIGHT.note)
              .fontColor(AppTheme.color.inkQuiet)
              .width('100%')
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          TextButton({
            label: '重试',
            buttonId: `${this.saveId}_retry`,
            muted: true,
            onTap: () => {
              this.save();
            }
          })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }

      SectionCard({ contentPadding: AppTheme.spacing.s12 }) {
      Column({ space: AppTheme.spacing.s6 }) {
        TextInput({ text: this.captureText, placeholder: this.placeholder })
          .id(this.inputId)
          .fontSize(AppTheme.font.bodyStrong)
          .height(OfficialTokens.size.touch)
          .backgroundColor(Color.Transparent)
          .accessibilityText('快速速记输入框')
          .onChange((value: string) => {
            this.captureText = value;
          })

        Row({ space: AppTheme.spacing.s8 }) {
          Text(this.hint)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)

          Text(this.saving ? '保存中' : this.actionLabel)
            .id(this.saveId)
            .fontSize(AppTheme.font.body)
            .fontColor(this.captureText.trim().length > 0 && !this.saving ?
              AppTheme.color.onPrimary : AppTheme.color.onPrimaryDisabled)
            .padding({
              left: AppTheme.spacing.s12,
              right: AppTheme.spacing.s12,
              top: AppTheme.spacing.s6,
              bottom: AppTheme.spacing.s6
            })
            .backgroundColor(this.captureText.trim().length > 0 && !this.saving ?
              AppTheme.color.primary : AppTheme.color.primaryDisabled)
            .borderRadius(AppTheme.radius.control)
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.97 })
            .accessibilityText('保存这条速记')
            .onClick(() => {
              this.save();
            })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }
  .width('100%')
  .alignItems(HorizontalAlign.Start)
  }
}