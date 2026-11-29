import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { OfficialListRow, OfficialSkeleton } from '../components/OfficialBlocks';
import { RelationCard } from '../components/RelationCard';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { RelationListItem, RelationService, trustLevelText } from '../relation';
import { TrustLevel } from '../model/TrustLevel';
import { RelationDetailParams } from '../navigation/RouteParams';
import { ROUTES } from '../navigation/Routes';
import { PREVIEW_RELATION_ITEMS } from '../preview/PreviewData';

/** History list of relations recorded before the other-person tables; nothing here writes. */
@ComponentV2
export struct RelationListPage {
  @Local service: RelationService | null = null;
  @Local items: RelationListItem[] = [];
  @Local filter: TrustLevel | null = null;
  @Local isLoading: boolean = true;
  @Local isPreview: boolean = false;
  @Local showHelp: boolean = false;
  @Local listVersion: number = 0;
  private navStack: NavPathStack | null = null;
  /** The page scroll source; the system title bar blurs as it scrolls. */
  private pageScroller: Scroller = new Scroller();
  private hasShownOnce: boolean = false;

  aboutToAppear(): void {
    this.load();
  }

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.loadPreview();
      return;
    }
    try {
      this.service = await RelationService.open(hostContext);
      this.items = await this.service.list(this.filter);
      this.listVersion += 1;
      this.isLoading = false;
    } catch (error) {
      this.loadPreview();
      showFeedback(this.getUIContext(), '关系数据加载失败，已切换到演示数据');
    }
  }

  private loadPreview(): void {
    this.isPreview = true;
    this.items = this.filter === null ? PREVIEW_RELATION_ITEMS.slice() :
      PREVIEW_RELATION_ITEMS.filter((item: RelationListItem) => item.trustLevel === this.filter);
    this.listVersion += 1;
    this.isLoading = false;
  }

  private async refresh(): Promise<void> {
    if (this.isPreview) {
      this.loadPreview();
      return;
    }
    if (this.service === null) {
      return;
    }
    this.isLoading = true;
    try {
      this.items = await this.service.list(this.filter);
      this.listVersion += 1;
    } catch (error) {
      showFeedback(this.getUIContext(), '关系数据加载失败');
    } finally {
      this.isLoading = false;
    }
  }

  private selectFilter(level: TrustLevel | null): void {
    this.filter = level;
    this.refresh();
  }

  private openDetail(relationId: string): void {
    if (this.navStack === null) {
      return;
    }
    const params: RelationDetailParams = { relationId: relationId };
    this.navStack.pushPathByName(ROUTES.RELATION_DETAIL, params);
  }

  private openOther(): void {
    if (this.navStack === null) {
      return;
    }
    this.navStack.pushPathByName(ROUTES.OTHER, null);
  }

  @Builder
  filterChip(label: string, level: TrustLevel | null) {
    Text(label)
      .fontSize(OfficialTokens.font.bodyM)
      .fontColor(this.filter === level ? OfficialTokens.color.onBrand : OfficialTokens.color.textPrimary)
      .padding({
        left: OfficialTokens.size.gapM,
        right: OfficialTokens.size.gapM,
        top: OfficialTokens.size.gapS,
        bottom: OfficialTokens.size.gapS
      })
      .constraintSize({ minHeight: OfficialTokens.size.touch })
      .backgroundColor(this.filter === level ? OfficialTokens.color.brand : OfficialTokens.color.secondary)
      .borderRadius(OfficialTokens.radius.button)
      .textAlign(TextAlign.Center)
      .onClick(() => {
        this.selectFilter(level);
      })
  }

  @Builder
  headerCard() {
    OfficialListRow({
      roundTop: true,
      roundBottom: true
    }) {
      Column({ space: OfficialTokens.metric.gapVp }) {
        Row({ space: OfficialTokens.metric.gapVp }) {
          Text('关系层')
            .fontSize(OfficialTokens.font.titleS)
            .fontWeight(FontWeight.Bold)
            .lineHeight(OfficialTokens.metric.lineTitle)
            .fontColor(OfficialTokens.color.textPrimary)
          Blank()
          Text(`${this.items.length} 人`)
            .fontSize(OfficialTokens.font.bodyS)
            .fontColor(OfficialTokens.color.textSecondary)
          Text('＋ 他者页')
            .fontSize(OfficialTokens.font.bodyM)
            .fontColor(OfficialTokens.color.brand)
            .constraintSize({ minHeight: OfficialTokens.size.touch })
            .accessibilityText('去他者页记录新的内容')
            .onClick(() => {
              this.openOther();
            })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        Row({ space: OfficialTokens.metric.gapVp }) {
          Text('旧关系记录只读。对方自述、我的记录与对方回应现在分三张表，新的内容记在他者页。')
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textSecondary)
            .layoutWeight(1)
          Text(this.showHelp ? '收起' : '怎么用')
            .fontSize(OfficialTokens.font.bodyM)
            .fontColor(OfficialTokens.color.brand)
            .constraintSize({ minHeight: OfficialTokens.size.touch })
            .onClick(() => {
              this.showHelp = !this.showHelp;
            })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        if (this.showHelp) {
          Column({ space: OfficialTokens.metric.gapSVp }) {
            Text('1. 查阅：点开任一条看披露层级、引用边界与当时的互动记录。')
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .width('100%')
            Text('2. 投影：对方说过的话进对方自述，其余进我的记录，分区一律未标注。')
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .width('100%')
            Text('3. 新记录：去他者页，先选分区再写，禁推断的分区写不进去。')
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  build() {
    AppDestination({
      route: 'relation',
      title: '关系层',
      scroller: this.pageScroller,
      content: () => {
        this.relationListBody();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
      },
      onDestinationShown: () => {
        if (this.hasShownOnce) {
          this.refresh();
        } else {
          this.hasShownOnce = true;
        }
      }
    })
  }

  @Builder
  relationListBody() {
    Column() {
      Column() {
        this.headerCard()
      }
      .width('100%')
      .padding({
        left: OfficialTokens.size.pageStart,
        right: OfficialTokens.size.pageEnd,
        top: OfficialTokens.size.gapM
      })

      Scroll() {
        Row({ space: OfficialTokens.metric.gapVp }) {
          this.filterChip('全部', null)
          this.filterChip('友好', TrustLevel.FRIENDLY)
          this.filterChip('真诚', TrustLevel.SINCERE)
          this.filterChip('透明', TrustLevel.TRANSPARENT)
        }
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%')
      .padding({
        left: OfficialTokens.size.pageStart,
        right: OfficialTokens.size.pageEnd,
        top: OfficialTokens.size.gapM
      })

      if (this.isLoading) {
        Column() {
          OfficialSkeleton({ rowCount: 4, skeletonId: 'relation.list.skeleton' })
        }
        .width('100%')
        .layoutWeight(1)
        .padding(OfficialTokens.size.gapM)
        .alignItems(HorizontalAlign.Start)
      } else if (this.items.length === 0) {
        Column() {
          NoteEmptyState({
            title: this.filter === null ? '还没有旧关系记录' : `没有${trustLevelText(this.filter)}层级的关系`,
            hint: '新的内容记在他者页：对方自述、我的记录与对方回应分开存放。',
            dashed: true
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding({
          left: OfficialTokens.size.pageStart,
          right: OfficialTokens.size.pageEnd
        })
      } else {
        List({ space: OfficialTokens.metric.gapMVp, scroller: this.pageScroller }) {
          ForEach(this.items, (item: RelationListItem) => {
            ListItem() {
              Column() {
                RelationCard({
                  item: item,
                  onTap: () => {
                    this.openDetail(item.id);
                  }
                })
              }
              .width('100%')
              .borderRadius(OfficialTokens.radius.card)
              .clip(true)
            }
          }, (item: RelationListItem) => `${item.id}_${this.listVersion}`)
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
        .padding({
          left: OfficialTokens.size.pageStart,
          right: OfficialTokens.size.pageEnd,
          top: OfficialTokens.size.gapM,
          bottom: OfficialTokens.size.pageEnd
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Transparent)
  }
}
