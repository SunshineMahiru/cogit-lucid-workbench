import { AppTheme } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { roleLineHeight } from '../theme/SurfaceSpec';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { SectionCard } from '../components/SectionCard';
import { RelationCard } from '../components/RelationCard';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { TagChip } from '../components/TagChip';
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
    TagChip({
      label: label,
      tone: AppTheme.color.primary,
      surface: AppTheme.color.tint,
      selected: this.filter === level,
      onTap: () => {
        this.selectFilter(level);
      }
    })
  }

  @Builder
  headerCard() {
    SectionCard() {
      Column({ space: AppTheme.spacing.s6 }) {
        Row({ space: AppTheme.spacing.s8 }) {
          Text('关系层')
            .fontSize(AppTheme.font.title)
            .fontWeight(FontWeight.Medium)
            .fontColor(AppTheme.color.text)
          Blank()
          Text(`${this.items.length} 人`)
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.textSecondary)
          Text('＋ 他者页')
            .fontSize(AppTheme.font.bodyStrong)
            .fontColor(AppTheme.color.primary)
            .padding({ left: AppTheme.spacing.s8 })
            .accessibilityText('去他者页记录新的内容')
            .onClick(() => {
              this.openOther();
            })
        }
        .width('100%')

        Row({ space: AppTheme.spacing.s8 }) {
          Text('旧关系记录只读。对方自述、我的记录与对方回应现在分三张表，新的内容记在他者页。')
            .fontSize(AppTheme.font.body)
            .lineHeight(roleLineHeight('body'))
            .fontColor(AppTheme.color.textSecondary)
            .layoutWeight(1)
          Text(this.showHelp ? '收起' : '怎么用')
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.primary)
            .onClick(() => {
              this.showHelp = !this.showHelp;
            })
        }
        .width('100%')

        if (this.showHelp) {
          Column({ space: AppTheme.spacing.s4 }) {
            Text('1. 查阅：点开任一条看披露层级、引用边界与当时的互动记录。')
              .fontSize(AppTheme.font.caption)
              .lineHeight(roleLineHeight('note'))
              .fontColor(AppTheme.color.textSecondary)
              .width('100%')
            Text('2. 投影：对方说过的话进对方自述，其余进我的记录，分区一律未标注。')
              .fontSize(AppTheme.font.caption)
              .lineHeight(roleLineHeight('note'))
              .fontColor(AppTheme.color.textSecondary)
              .width('100%')
            Text('3. 新记录：去他者页，先选分区再写，禁推断的分区写不进去。')
              .fontSize(AppTheme.font.caption)
              .lineHeight(roleLineHeight('note'))
              .fontColor(AppTheme.color.textSecondary)
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding({ top: AppTheme.spacing.s2 })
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
        .padding({ left: AppTheme.spacing.page, right: AppTheme.spacing.page, top: AppTheme.spacing.s12 })

        Scroll() {
          Row({ space: AppTheme.spacing.gap }) {
            this.filterChip('全部', null)
            this.filterChip('友好', TrustLevel.FRIENDLY)
            this.filterChip('真诚', TrustLevel.SINCERE)
            this.filterChip('透明', TrustLevel.TRANSPARENT)
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%')
        .padding({ left: AppTheme.spacing.page, right: AppTheme.spacing.page, top: AppTheme.spacing.s10 })

        if (this.isLoading) {
          Column() {
            LoadingProgress()
              .width(OfficialTokens.size.tabIcon)
              .height(OfficialTokens.size.tabIcon)
              .color(AppTheme.color.primary)
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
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
          .padding({ left: AppTheme.spacing.page, right: AppTheme.spacing.page })
        } else {
          Scroll() {
            Column({ space: AppTheme.spacing.s12 }) {
              ForEach(this.items, (item: RelationListItem) => {
                RelationCard({
                  item: item,
                  onTap: () => {
                    this.openDetail(item.id);
                  }
                })
              }, (item: RelationListItem) => `${item.id}_${this.listVersion}`)
            }
            .width('100%')
          }
          .width('100%')
          .layoutWeight(1)
          .scrollBar(BarState.Off)
          .align(Alignment.Top)
          .padding({ left: AppTheme.spacing.page, right: AppTheme.spacing.page, top: AppTheme.spacing.s10, bottom: AppTheme.spacing.s16 })
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(Color.Transparent)
  }
}
