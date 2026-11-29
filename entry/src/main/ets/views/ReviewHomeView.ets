import { OfficialTokens } from '../theme/OfficialTokens';
import { HdsPageHeader } from '../components/HdsPageHeader';
import { OfficialListCard, OfficialListRow, OfficialSectionTitle, OfficialSkeleton } from '../components/OfficialBlocks';
import { OfficialPrimaryButton } from '../components/OfficialButtons';
import { TextButton } from '../components/TextButton';
import { ReviewHistoryItem, ReviewService } from '../review';
import { ROUTES } from '../navigation/Routes';
import { ReviewDetailParams } from '../navigation/RouteParams';
import { TabKey } from '../navigation/TabItems';
import { activeTab, subscribeTabRefresh, unsubscribeTabRefresh } from '../app/TabRefreshBus';
import { subscribeTabTop, unsubscribeTabTop } from '../app/TabTopBus';
import { term } from '../settings/Terms';

const HISTORY_ROWS = 5;

/**
 * Review root position: one large card carrying the way into a run, then the last runs. The card's
 * button reports upward so the shell can open the shared start sheet with its three starts; the
 * list opens a finished run read-only.
 */
@ComponentV2
export struct ReviewHomeView {
  @Require @Param pathStack: NavPathStack;
  /** Opens the shell's start sheet, which owns the three starts and their candidates. */
  @Event onStart: () => void = () => {
  };
  @Local history: ReviewHistoryItem[] = [];
  @Local loading: boolean = true;
  @Local failed: boolean = false;
  /** The hero texture did not load; the synthetic placeholder takes its place. */
  @Local heroFailed: boolean = false;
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
        this.loadHistory();
      };
      subscribeTabRefresh(TabKey.RUN, this.tabListener);
    }
    subscribeTabTop(TabKey.RUN, this.topListener);
    this.loadHistory();
  }

  aboutToDisappear(): void {
    unsubscribeTabTop(TabKey.RUN, this.topListener);
    if (this.tabListener !== null) {
      unsubscribeTabRefresh(TabKey.RUN, this.tabListener);
      this.tabListener = null;
    }
  }

  private async loadHistory(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.history = [];
      this.loading = false;
      this.failed = false;
      return;
    }
    this.loading = true;
    this.failed = false;
    try {
      this.history = await (await ReviewService.open(context)).history(HISTORY_ROWS);
    } catch (error) {
      this.history = [];
      this.failed = true;
    } finally {
      this.loading = false;
    }
  }

  private push(route: string, params: Object | null): void {
    const now = Date.now();
    if (now - this.lastPushAt < 600) {
      return;
    }
    this.lastPushAt = now;
    this.pathStack.pushPathByName(route, params);
  }

  private openDetail(item: ReviewHistoryItem): void {
    const params: ReviewDetailParams = { reviewId: item.id };
    this.push(ROUTES.REVIEW_DETAIL, params);
  }

  private rowTitle(item: ReviewHistoryItem): string {
    return item.action.length > 0 ? item.action : item.periodLabel;
  }

  private rowMeta(item: ReviewHistoryItem): string {
    return `${item.periodLabel} · ${item.createdAtLabel}`;
  }

  /** The way in: image card, one sentence on what a run is, and the only primary action. */
  @Builder
  startCard() {
    Stack({ alignContent: Alignment.BottomStart }) {
      Image(this.heroFailed ? $r('app.media.hero_review_placeholder') : $r('app.media.hero_review'))
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Cover)
        .alt($r('app.media.hero_review_placeholder'))
        .onError(() => {
          this.heroFailed = true;
        })
      Column()
        .width('100%')
        .height('100%')
        .linearGradient({
          angle: 180,
          colors: [['#00000000', 0.0], ['#A6000000', 1.0]]
        })
      Column({ space: OfficialTokens.metric.gapVp }) {
        Text('从一次省察开始')
          .fontSize(OfficialTokens.font.titleM)
          .fontWeight(FontWeight.Bold)
          .lineHeight(OfficialTokens.metric.lineTitle)
          .fontColor(OfficialTokens.color.onBrand)
          .width('100%')
        Text('三种起手，任选一种都算完整的一次。')
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.onBrand)
          .opacity(0.9)
          .width('100%')
        OfficialPrimaryButton({
          label: '开始省察',
          buttonId: 'review.home.start',
          onTap: () => {
            this.onStart();
          }
        })
          .margin({ top: OfficialTokens.size.gapS })
      }
      .width('100%')
      .padding(OfficialTokens.size.gapL)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height(220)
    .borderRadius(OfficialTokens.radius.card)
    .clip(true)
  }

  @Builder
  historyBlock() {
    Column() {
      if (this.loading) {
        OfficialSkeleton({ rowCount: 3, skeletonId: 'review.home.skeleton' })
      } else if (this.failed) {
        Row({ space: OfficialTokens.metric.gapVp }) {
          Text('没有读出来。')
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textPrimary)
            .layoutWeight(1)
          TextButton({
            label: '重试',
            buttonId: 'review.home.retry',
            muted: true,
            onTap: () => {
              this.loadHistory();
            }
          })
        }
        .width('100%')
        .backgroundColor(OfficialTokens.color.listCard)
        .borderRadius(OfficialTokens.radius.card)
        .padding(OfficialTokens.size.gapM)
        .alignItems(VerticalAlign.Center)
      } else if (this.history.length === 0) {
        Text('还没有运行。第一次可以从上面开始。')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
          .backgroundColor(OfficialTokens.color.listCard)
          .borderRadius(OfficialTokens.radius.card)
          .padding(OfficialTokens.size.gapL)
      } else {
        OfficialListCard({ cardId: 'review.home.runs' }) {
          ForEach(this.history, (item: ReviewHistoryItem, index: number) => {
            OfficialListRow({
              rowId: `review.home.run.${item.id}`,
              primaryText: this.rowTitle(item),
              secondaryText: this.rowMeta(item),
              showChevron: true,
              officialCard: true,
              inGroup: true,
              dividerTop: index > 0,
              a11yText: this.rowTitle(item),
              onTap: () => {
                this.openDetail(item);
              }
            })
          }, (item: ReviewHistoryItem) => item.id)
        }
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    Column() {
      HdsPageHeader({
        title: term('review'),
        actionLabel: '我的走法',
        actionId: 'review.home.template',
        onAction: () => {
          this.push(ROUTES.RUN_TEMPLATE, null);
        }
      })

      Scroll(this.pageScroller) {
        Column() {
          this.startCard()

          Column() {
            OfficialSectionTitle({
              title: '最近的运行',
              actionLabel: this.history.length > 0 ? '全部' : '',
              actionId: 'review.home.all',
              onAction: () => {
                this.push(ROUTES.REVIEW_HISTORY, null);
              }
            })
          }
          .width('100%')
          .margin({ top: OfficialTokens.size.gapL })

          this.historyBlock()
        }
        .width('100%')
        .padding({
          left: OfficialTokens.size.pageStart,
          right: OfficialTokens.size.pageEnd,
          top: OfficialTokens.size.gapL,
          bottom: OfficialTokens.size.gapL
        })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
  }
}
