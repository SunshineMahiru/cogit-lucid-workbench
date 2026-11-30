import { OfficialTokens } from '../theme/OfficialTokens';
import { HdsPageHeader } from '../components/HdsPageHeader';
import { ReviewStartCard } from '../components/ReviewStartCard';
import { ROUTES } from '../navigation/Routes';
import { TabKey } from '../navigation/TabItems';
import { subscribeTabTop, unsubscribeTabTop } from '../app/TabTopBus';
import { term } from '../settings/Terms';

/**
 * Review root position: one question, one card, the three openings and the one primary action.
 * A finished run is reached from the run screen's history.
 */
@ComponentV2
export struct ReviewHomeView {
  @Require @Param pathStack: NavPathStack;
  /** Space under the last row so it clears the floating tab bar; zero with side tabs. */
  @Param bottomInset: number = 89;
  private lastPushAt: number = 0;
  /** Page scroll source; a second tap on the position returns here. */
  private pageScroller: Scroller = new Scroller();
  private topListener: () => void = (): void => {
    this.pageScroller.scrollEdge(Edge.Top);
  };

  aboutToAppear(): void {
    subscribeTabTop(TabKey.RUN, this.topListener);
  }

  aboutToDisappear(): void {
    unsubscribeTabTop(TabKey.RUN, this.topListener);
  }

  private startRun(): void {
    const now = Date.now();
    if (now - this.lastPushAt < 600) {
      return;
    }
    this.lastPushAt = now;
    this.pathStack.pushPathByName(ROUTES.REVIEW, null);
  }

  build() {
    Stack() {
      Scroll(this.pageScroller) {
        Column() {
          Text('一次只回答一个问题')
            .id('review.header.note')
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(24)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
            .margin({ bottom: OfficialTokens.metric.gapMVp })
          ReviewStartCard({
            onStart: () => {
              this.startRun();
            }
          })
        }
        .width('100%')
        .padding({
          left: OfficialTokens.size.pageStart,
          right: OfficialTokens.size.pageEnd,
          top: OfficialTokens.size.gapS,
          bottom: this.bottomInset
        })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .height('100%')
      .padding({ top: 60 })
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      .scrollBar(BarState.Off)
      .align(Alignment.Top)

      HdsPageHeader({
        title: term('review')
      })
    }
    .width('100%')
    .height('100%')
    .alignContent(Alignment.Top)
  }
}
