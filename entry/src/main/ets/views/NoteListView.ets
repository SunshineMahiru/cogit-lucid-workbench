import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from '../components/Feedback';
import { NoteListItem, QuickNoteService } from '../note';
import { NoteDetailParams, NoteEditParams } from '../navigation/RouteParams';
import { ROUTES } from '../navigation/Routes';
import { NoteCard } from '../components/NoteCard';
import { echoSuffix } from '../analysis/note/DailyLine';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { OfficialSkeleton } from '../components/OfficialBlocks';
import { TextButton } from '../components/TextButton';
import { previewStore } from '../preview/PreviewStore';

const PAGE_SIZE = 20;

/**
 * Note browser body shared by the note list page and the logs tab: search, type chips, paging and
 * the four empty states. The host supplies the stack and bumps refreshToken whenever the list has
 * to be reloaded.
 */
@ComponentV2
export struct NoteListView {
  @Require @Param pathStack: NavPathStack;
  /** Host-owned counter; every change reloads the first page. */
  @Param refreshToken: number = 0;
  /** Type selected when the page opens; an empty string shows every note. */
  @Param initialFilter: string = '';
  /** The logs tab keeps the create entry in its header, so the floating button is optional. */
  @Param showFab: boolean = true;
  /** One sentence shown when nothing has been written yet; empty keeps the shared empty card. */
  @Param bareEmptyLine: string = '';
  /** The trace list carries its own visible refresh; other hosts refresh through their header. */
  @Param showRefresh: boolean = false;
  /** Wide trace windows report the row to the side face instead of pushing the detail page. */
  @Param inlineSelect: boolean = false;
  @Event onInlineSelect: (noteId: string) => void = (_noteId: string) => {
  };
  @Local service: QuickNoteService | null = null;
  @Local items: NoteListItem[] = [];
  @Local filter: string = '';
  @Local search: string = '';
  @Local isLoading: boolean = true;
  /** True after the first successful load; later refreshes keep the list on screen. */
  @Local hasLoaded: boolean = false;
  @Local isLoadingMore: boolean = false;
  @Local hasMore: boolean = false;
  @Local isPreview: boolean = false;
  @Local listVersion: number = 0;
  /** A failed refresh keeps the rows on screen and reports the failure in place. */
  @Local refreshFailed: boolean = false;
  private loadToken: number = 0;
  private lastPushAt: number = 0;

  aboutToAppear(): void {
    this.filter = this.initialFilter;
    this.openService();
  }

  @Monitor('refreshToken')
  onRefreshToken(): void {
    this.refresh();
  }

  @Monitor('initialFilter')
  onInitialFilterChanged(): void {
    this.filter = this.initialFilter;
    this.refresh();
  }

  private async openService(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.loadPreview();
      return;
    }
    try {
      this.service = await QuickNoteService.open(hostContext);
      await this.refresh();
    } catch (error) {
      this.loadPreview();
      showFeedback(this.getUIContext(), '加载失败，已切换到演示数据');
    }
  }

  private loadPreview(): void {
    this.isPreview = true;
    this.items = previewStore.listNotes(this.filter);
    this.listVersion += 1;
    this.isLoading = false;
    this.hasLoaded = true;
    this.refreshFailed = false;
  }

  async refresh(): Promise<void> {
    if (this.isPreview) {
      this.items = previewStore.listNotes(this.filter);
      this.listVersion += 1;
      this.isLoading = false;
      this.hasLoaded = true;
      this.refreshFailed = false;
      return;
    }
    if (this.service === null) {
      return;
    }
    const token = ++this.loadToken;
    this.isLoading = true;
    try {
      const rows: NoteListItem[] = this.filter.length === 0 ?
        await this.service.listRecentPage(PAGE_SIZE, 0) :
        await this.service.listByTypePage(this.filter, PAGE_SIZE, 0);
      if (token !== this.loadToken) {
        return;
      }
      this.items = rows;
      this.listVersion += 1;
      this.hasMore = rows.length === PAGE_SIZE;
      this.hasLoaded = true;
      this.refreshFailed = false;
    } catch (error) {
      if (token !== this.loadToken) {
        return;
      }
      this.refreshFailed = true;
    } finally {
      if (token === this.loadToken) {
        this.isLoading = false;
      }
    }
  }

  private async loadMore(): Promise<void> {
    if (this.service === null || this.isLoadingMore || !this.hasMore) {
      return;
    }
    const token = this.loadToken;
    const filter = this.filter;
    this.isLoadingMore = true;
    try {
      const next: NoteListItem[] = filter.length === 0 ?
        await this.service.listRecentPage(PAGE_SIZE, this.items.length) :
        await this.service.listByTypePage(filter, PAGE_SIZE, this.items.length);
      // A refresh or filter change while paging must not append the old page.
      if (token !== this.loadToken || filter !== this.filter) {
        return;
      }
      // Keep existing row keys stable when appending. Only a refresh replaces earlier notes.
      this.items = this.items.concat(next);
      this.hasMore = next.length === PAGE_SIZE;
    } catch (error) {
      showFeedback(this.getUIContext(), '加载更多失败，请重试');
    } finally {
      this.isLoadingMore = false;
    }
  }

  private selectFilter(type: string): void {
    this.filter = type;
    this.refresh();
  }

  private visibleItems(): NoteListItem[] {
    const query = this.search.trim().toLowerCase();
    if (query.length === 0) {
      return this.items;
    }
    return this.items.filter((item: NoteListItem) =>
      item.title.toLowerCase().includes(query) ||
      item.summary.toLowerCase().includes(query) ||
      item.tags.some((tag: string) => tag.toLowerCase().includes(query)));
  }

  /** While searching, an old hit says how long ago it was written; otherwise nothing. */
  private echoFor(item: NoteListItem): string {
    if (this.search.trim().length === 0) {
      return '';
    }
    return echoSuffix(item.timestamp, Date.now());
  }

  private openEditor(): void {
    const now = Date.now();
    if (now - this.lastPushAt < 600) {
      return;
    }
    this.lastPushAt = now;
    const params: NoteEditParams = { templateId: null };
    this.pathStack.pushPathByName(ROUTES.NOTE_EDIT, params, () => {
      this.refresh();
    });
  }

  private openDetail(noteId: string): void {
    if (this.inlineSelect) {
      this.onInlineSelect(noteId);
      return;
    }
    const now = Date.now();
    if (now - this.lastPushAt < 600) {
      return;
    }
    this.lastPushAt = now;
    const params: NoteDetailParams = { noteId: noteId };
    this.pathStack.pushPathByName(ROUTES.NOTE_DETAIL, params, () => {
      this.refresh();
    });
  }

  @Builder
  filterChip(label: string, type: string) {
    Text(label)
      .fontSize(OfficialTokens.font.bodyM)
      .fontColor(this.filter === type ? OfficialTokens.color.onBrand : OfficialTokens.color.textSecondary)
      .padding({
        left: OfficialTokens.size.gapM,
        right: OfficialTokens.size.gapM,
        top: OfficialTokens.size.gapS,
        bottom: OfficialTokens.size.gapS
      })
      .constraintSize({ minHeight: OfficialTokens.size.touch })
      .backgroundColor(this.filter === type ? OfficialTokens.color.brand : OfficialTokens.color.secondary)
      .borderRadius(OfficialTokens.radius.button)
      .textAlign(TextAlign.Center)
      .onClick(() => {
        this.selectFilter(type);
      })
  }

  build() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        if (this.showRefresh) {
          Row() {
            Blank()
            TextButton({
              label: '刷新',
              buttonId: 'trace.list.refresh',
              muted: true,
              onTap: () => {
                this.refresh();
              }
            })
          }
          .width('100%')

          if (this.refreshFailed) {
            Row({ space: OfficialTokens.metric.gapVp }) {
              Text('刷新没有成功，已显示的内容还在。')
                .id('trace.list.refresh_error')
                .fontSize(OfficialTokens.font.bodyS)
                .lineHeight(OfficialTokens.metric.lineNote)
                .fontColor(OfficialTokens.color.textSecondary)
                .layoutWeight(1)
              TextButton({
                label: '重试',
                buttonId: 'trace.list.refresh_retry',
                muted: true,
                onTap: () => {
                  this.refresh();
                }
              })
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
          }
        }

        Search({ value: this.search, placeholder: '搜索标题、摘要或标签' })
          .accessibilityText('搜索速记标题、摘要或标签')
          .onChange((value: string) => {
            this.search = value;
          })

        Scroll() {
          Row({ space: OfficialTokens.metric.gapVp }) {
            this.filterChip('全部', '')
            this.filterChip('决策', '决策')
            this.filterChip('人际', '人际')
            this.filterChip('情绪', '情绪')
            this.filterChip('身体', '身体')
            this.filterChip('自由', '速记')
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%')

        if (this.isLoading && !this.hasLoaded) {
          Column() {
            OfficialSkeleton({ rowCount: 3, skeletonId: 'trace.list.skeleton' })
          }
          .width('100%')
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
          .padding(OfficialTokens.size.gapM)
        } else if (this.visibleItems().length === 0) {
          Column() {
            if (this.bareEmptyLine.length > 0 && this.search.trim().length === 0 && this.filter.length === 0) {
              NoteEmptyState({ hint: this.bareEmptyLine, plain: true })
            } else {
              NoteEmptyState({
                title: this.search.trim().length > 0 ? '没有匹配的速记' :
                  (this.filter.length === 0 ? '还没有速记' : '没有匹配的速记'),
                hint: this.search.trim().length > 0 ? '换个关键词试试' :
                  (this.filter.length === 0 ? '直接在上方记第一条' : '换个类型看看，或者记一条新的'),
                actionLabel: '记一条',
                dashed: true,
                onAction: () => {
                  this.openEditor();
                }
              })
            }
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else {
          List({ space: OfficialTokens.metric.gapMVp }) {
            ForEach(this.visibleItems(), (item: NoteListItem) => {
              ListItem() {
                Column() {
                  NoteCard({
                    note: item,
                    echo: this.echoFor(item),
                    onTap: () => {
                      this.openDetail(item.id);
                    }
                  })
                }
                .width('100%')
                .borderRadius(OfficialTokens.metric.radiusCardVp)
                .clip(true)
              }
            }, (item: NoteListItem) => `${item.id}_${this.listVersion}`)
            if (this.hasMore) {
              ListItem() {
                Text(this.isLoadingMore ? '正在加载，请稍候…' : '加载更多')
                  .fontSize(OfficialTokens.font.bodyM)
                  .fontColor(OfficialTokens.color.brand)
                  .width('100%')
                  .textAlign(TextAlign.Center)
                  .constraintSize({ minHeight: OfficialTokens.size.touch })
                  .padding({ top: OfficialTokens.size.gapM, bottom: OfficialTokens.size.gapM })
                  .onClick(() => {
                    this.loadMore();
                  })
                  .accessibilityText(this.isLoadingMore ? '正在加载更多速记' : '加载更多速记')
              }
            }
          }
          .width('100%')
          .layoutWeight(1)
          .scrollBar(BarState.Off)
          .align(Alignment.Top)
        }
      }
      .width('100%')
      .height('100%')
      .padding({
        left: OfficialTokens.size.pageStart,
        right: OfficialTokens.size.pageEnd,
        top: OfficialTokens.size.gapM,
        // The 80 vp bottom inset reserves room for the floating action button, so it stays off the scale.
        bottom: this.showFab ? OfficialTokens.metric.gapLVp * 5 : OfficialTokens.size.gapM
      })

      if (this.showFab) {
        Column() {
          Text('＋')
            .fontSize(OfficialTokens.font.titleM)
            .fontColor(OfficialTokens.color.onBrand)
            .textAlign(TextAlign.Center)
        }
        .width(OfficialTokens.size.touch)
        .height(OfficialTokens.size.touch)
        .justifyContent(FlexAlign.Center)
        .backgroundColor(OfficialTokens.color.brand)
        .borderRadius(OfficialTokens.radius.button)
        .margin({ right: OfficialTokens.size.gapL, bottom: OfficialTokens.size.pageEnd })
        .accessibilityText('新建速记')
        .onClick(() => {
          this.openEditor();
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Transparent)
  }
}