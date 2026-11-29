import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard, OfficialListRow } from '../components/OfficialBlocks';
import { OfficialPrimaryButton } from '../components/OfficialButtons';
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
      OfficialListCard() {
        OfficialListRow({
          inGroup: true
        }) {
          Column({ space: OfficialTokens.metric.tightGapVp }) {
            Text('留下还是丢掉？')
              .fontSize(OfficialTokens.font.subtitleL)
              .fontWeight(FontWeight.Medium)
              .lineHeight(OfficialTokens.metric.lineSubtitle)
              .fontColor(OfficialTokens.color.textPrimary)
              .width('100%')
            Text('两个都可以。丢掉不留记录，也不留计数。')
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        OfficialListRow({
          inGroup: true,
          dividerTop: true
        }) {
          Row({ space: OfficialTokens.metric.gapMVp }) {
            OfficialPrimaryButton({
              label: '留下',
              buttonId: 'free_keep',
              allowsTap: !this.saving,
              onTap: () => {
                this.keep();
              }
            })
            Blank()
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
          .alignItems(VerticalAlign.Center)
        }
      }
    }
  }

  @Builder
  body() {
    Column({ space: OfficialTokens.metric.gapMVp }) {
      Text(`没有步骤，没有预算，没有倒计时，也不要求产出。这里不属于${term('run')}。`)
        .fontSize(OfficialTokens.font.bodyM)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textSecondary)
        .width('100%')

      TextArea({ text: this.text, placeholder: '想到什么写什么' })
        .id('free_text')
        .fontSize(OfficialTokens.font.bodyL)
        .lineHeight(OfficialTokens.metric.lineBody)
        .layoutWeight(1)
        .padding(OfficialTokens.size.gapL)
        .backgroundColor(OfficialTokens.color.listCard)
        .borderRadius(OfficialTokens.metric.radiusCardVp)
        .onChange((value: string) => {
          this.text = value;
          this.asking = false;
        })

      this.leaveDialog()

      if (!this.asking) {
        Row() {
          TextButton({
            label: '写完了',
            buttonId: 'free_finish',
            muted: true,
            onTap: () => {
              this.requestLeave();
            }
          })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }
    }
    .width('100%')
    .height('100%')
    .padding({
      left: OfficialTokens.size.pageStart,
      right: OfficialTokens.size.pageEnd,
      top: OfficialTokens.size.gapM,
      bottom: OfficialTokens.size.pageEnd
    })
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
