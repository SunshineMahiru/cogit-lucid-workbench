import { AppTheme } from '../theme/AppTheme';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { TextButton } from '../components/TextButton';
import { QuickNoteService } from '../note/QuickNoteService';
import { createFreeformNoteDraft } from '../note/NoteDraftFactory';
import { NoteDraft } from '../note/NoteDraft';
import { notifyHomeRefresh } from '../app/HomeRefreshBus';
import { term } from '../settings/Terms';

/**
 * A sheet of paper with nothing to produce. No steps, no budget, no countdown, no save
 * nagging; leaving asks once whether to keep it or drop it, and both are legitimate.
 */
@ComponentV2
export struct FreeWritePage {
  @Local text: string = '';
  @Local asking: boolean = false;
  @Local saving: boolean = false;
  private navStack: NavPathStack | null = null;

  /** Leaving asks once. Dropping writes nothing at all: no record, no count. */
  private requestLeave(): boolean {
    if (this.asking) {
      return true;
    }
    if (this.text.trim().length === 0) {
      return false;
    }
    this.asking = true;
    return true;
  }

  private async keep(): Promise<void> {
    if (this.saving) {
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.leave();
      return;
    }
    this.saving = true;
    try {
      const service = await QuickNoteService.open(hostContext);
      const draft: NoteDraft = createFreeformNoteDraft();
      draft.content = this.text.trim();
      draft.materials = [{
        kind: 'feeling',
        text: this.text.trim(),
        source: 'direct',
        form: '',
        unproductive: true
      }];
      await service.save(draft);
      notifyHomeRefresh();
    } catch (error) {
      showFeedback(this.getUIContext(), '留下失败，文字还在纸上');
      this.saving = false;
      this.asking = false;
      return;
    }
    this.saving = false;
    this.leave();
  }

  private leave(): void {
    if (this.navStack !== null) {
      this.navStack.pop();
    }
  }

  @Builder
  leaveDialog() {
    if (this.asking) {
      Column({ space: AppTheme.spacing.s10 }) {
        Text('留下还是丢掉？')
          .fontSize(AppTheme.font.subtitle)
          .fontColor(AppTheme.color.text)
          .width('100%')
        Text('两个都可以。丢掉不留记录，也不留计数。')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
        Row({ space: AppTheme.spacing.s8 }) {
        TextButton({
          label: '留下',
          buttonId: 'free_keep',
          emphasized: true,
          onTap: () => {
              this.keep();
            }
          })
          TextButton({
            label: '丢掉',
            buttonId: 'free_drop',
            muted: true,
            onTap: () => {
              this.leave();
            }
          })
          TextButton({
            label: '继续写',
            buttonId: 'free_continue',
            muted: true,
            onTap: () => {
              this.asking = false;
            }
          })
        }
        .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(AppTheme.spacing.s16)
      .backgroundColor(AppTheme.color.surface)
      .borderRadius(AppTheme.radius.card)
    }
  }

  @Builder
  body() {
    Column({ space: AppTheme.spacing.s12 }) {
      Text('随便想想')
        .fontSize(AppTheme.font.title)
        .fontColor(AppTheme.color.text)
        .width('100%')
      Text(`没有步骤，没有预算，没有倒计时，也不要求产出。这里不属于${term('run')}。`)
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
      TextArea({ text: this.text, placeholder: '想到什么写什么' })
        .id('free_text')
        .fontSize(AppTheme.font.bodyStrong)
        .layoutWeight(1)
        .padding(AppTheme.spacing.s16)
        .backgroundColor(AppTheme.color.surface)
        .borderRadius(AppTheme.radius.card)
        .onChange((value: string) => {
          this.text = value;
          this.asking = false;
        })
      this.leaveDialog()
      if (!this.asking) {
        TextButton({
          label: '写完了',
          buttonId: 'free_finish',
          muted: true,
          onTap: () => {
            this.requestLeave();
          }
        })
      }
    }
    .width('100%')
    .height('100%')
    .padding(AppTheme.spacing.page)
    .alignItems(HorizontalAlign.Start)
    .backgroundColor(Color.Transparent)
  }

  build() {
    AppDestination({
      route: 'free_write',
      title: '随便想想',
      content: () => {
        this.body();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
      },
      onDestinationBackPressed: () => {
        return this.requestLeave();
      }
    })
  }
}