import { OfficialTokens } from '../theme/OfficialTokens';
import { AppDestination } from '../components/AppDestination';
import { OfficialPrimaryButton } from '../components/OfficialButtons';
import { TextButton } from '../components/TextButton';
import { QuickNoteService } from '../note/QuickNoteService';
import { createFreeformNoteDraft } from '../note/NoteDraftFactory';
import { NoteDraft } from '../note/NoteDraft';
import { MetaStateStore } from '../settings/MetaStateStore';
import { notifyHomeRefresh } from '../app/HomeRefreshBus';
import { reduceMotionOn } from '../theme/MotionState';

/**
 * The visual form of the no-reason mode: paper and pen, nothing else. No numbers, charts,
 * badges, progress or counts, and no line of persuasion. Leaving is the author's own call.
 */
@ComponentV2
export struct QuietRoomPage {
  @Local text: string = '';
  @Local notice: string = '';
  @Local saving: boolean = false;
  private navStack: NavPathStack | null = null;

  /** Records what was done. It never asks what it meant or why. */
  private async record(): Promise<void> {
    if (this.saving || this.text.trim().length === 0) {
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    this.saving = true;
    try {
      const service = await QuickNoteService.open(hostContext);
      const draft: NoteDraft = createFreeformNoteDraft();
      draft.content = this.text.trim();
      draft.materials = [{
        kind: 'existing_action',
        text: this.text.trim(),
        source: 'direct',
        form: '',
        unproductive: true
      }];
      await service.save(draft);
      notifyHomeRefresh();
      this.text = '';
      this.notice = '记下了。';
    } catch (error) {
      this.notice = '没记下，文字还在。';
    } finally {
      this.saving = false;
    }
  }

  /** Leaving restores full monitoring only because the author pressed it. */
  private async leaveQuiet(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext !== undefined) {
      try {
        const store = await MetaStateStore.open(hostContext);
        await store.setNoReasonMode(false);
        await store.setMonitorLevel('full');
        notifyHomeRefresh();
      } catch (error) {
      }
    }
    if (this.navStack !== null) {
      this.navStack.pop();
    }
  }

  @Builder
  body() {
    Column({ space: OfficialTokens.metric.gapLVp }) {
      Text('今天不讲道理。')
        .fontSize(OfficialTokens.font.subtitleL)
        .fontWeight(FontWeight.Bold)
        .fontColor(OfficialTokens.color.textPrimary)
        .width('100%')
      TextArea({ text: this.text, placeholder: '做了什么' })
        .id('quiet_text')
        .fontSize(OfficialTokens.font.bodyL)
        .layoutWeight(1)
        .padding(OfficialTokens.size.gapL)
        .backgroundColor(OfficialTokens.color.card)
        .borderRadius(OfficialTokens.metric.radiusCardVp)
        .onChange((value: string) => {
          this.text = value;
          this.notice = '';
        })
      Row({ space: OfficialTokens.metric.gapVp }) {
        OfficialPrimaryButton({
          label: '记下',
          buttonId: 'quiet_record',
          onTap: () => {
            this.record();
          }
        })
        TextButton({
          label: '离开这里',
          buttonId: 'quiet_leave',
          muted: true,
          onTap: () => {
            this.leaveQuiet();
          }
        })
      }
      .width('100%')
      if (this.notice.length > 0) {
        Text(this.notice)
          .id('quiet_notice')
          .fontSize(OfficialTokens.font.captionL)
          .lineHeight(OfficialTokens.metric.lineCaption)
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
      }
    }
    .width('100%')
    .height('100%')
    .padding({
      left: OfficialTokens.size.pageStart,
      right: OfficialTokens.size.pageEnd,
      top: OfficialTokens.size.gapL,
      bottom: OfficialTokens.size.gapL
    })
    .alignItems(HorizontalAlign.Start)
    .backgroundColor(OfficialTokens.color.page)
    .transition(TransitionEffect.OPACITY.animation({ duration: reduceMotionOn() ? 0 : 250, curve: Curve.EaseOut }))
  }

  build() {
    AppDestination({
      route: 'quiet_room',
      title: '安静房间',
      content: () => {
        this.body();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
      }
    })
  }
}