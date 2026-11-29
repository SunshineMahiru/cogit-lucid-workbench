import { OfficialTokens } from '../theme/OfficialTokens';
import { HdsPageHeader } from '../components/HdsPageHeader';
import { ReviewStartCard } from '../components/ReviewStartCard';
import { ROUTES } from '../navigation/Routes';
import { TabKey } from '../navigation/TabItems';
import { activeTab, subscribeTabRefresh, unsubscribeTabRefresh } from '../app/TabRefreshBus';
import { subscribeTabTop, unsubscribeTabTop } from '../app/TabTopBus';
import { term } from '../settings/Terms';

/**
 * Review root position: one question, one card, the three openings and the one primary action.
 * The candidates are read by the card; a finished run is reached from the run screen's history.
 */
@ComponentV2
export struct ReviewHomeView {
  @Require @Param pathStack: NavPathStack;
  /** Space under the last row so it clears the floating tab bar; zero with side tabs. */
  @Param bottomInset: number = 89;
  /** Bumped on a tab refresh so the card re-reads its three candidate sources. */
  @Local refreshToken: number = 0;
  private tabListener: (() => void) | null = null;
  private lastPushAt: number = 0;
  /** Page scroll source; a second tap on the position returns here. */
  private pageScroller: Scroller = new Scroller();
  private topListener: () => void = (): void => {
    this.pageScroller.scrollEdge(Edge.Top);
  };

  aboutToAppear(): void {
    if (this.tabListener === null) {
      this.tabListener = () => {
        if (activeTab() !== TabKey.RUN) {
          return;
        }
        this.refreshToken += 1;
      };
      subscribeTabRefresh(TabKey.RUN, this.tabListener);
    }
    subscribeTabTop(TabKey.RUN, this.topListener);
  }

  aboutToDisappear(): void {
    unsubscribeTabTop(TabKey.RUN, this.topListener);
    if (this.tabListener !== null) {
      unsubscribeTabRefresh(TabKey.RUN, this.tabListener);
      this.tabListener = null;
    }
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
    Column() {
      HdsPageHeader({
        title: term('review'),
        subtitle: '一次只回答一个问题'
      })

      Scroll(this.pageScroller) {
        Column() {
          ReviewStartCard({
            refreshToken: this.refreshToken,
            onStart: () => {
              this.startRun();
            }
          })
        }
        .width('100%')
        .padding({
          left: OfficialTokens.size.pageStart,
          right: OfficialTokens.size.pageEnd,
          top: OfficialTokens.size.gapL,
          bottom: this.bottomInset
        })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .layoutWeight(1)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
  }
}
