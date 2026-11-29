import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard, OfficialListRow, OfficialSectionTitle, OfficialSkeleton } from '../components/OfficialBlocks';
import { OfficialPrimaryButton } from '../components/OfficialButtons';
import { TextButton } from '../components/TextButton';
import { LexiconStore } from '../settings/LexiconStore';
import { term } from '../settings/Terms';
import { LexiconEntry, TERM_KEYS, defaultTerm } from '../model/Lexicon';
import { requestActiveTabRefresh } from '../app/TabRefreshBus';

/** One concept row: the app's word, the author's word, and a note. */
interface TermRow {
  key: string;
  fallback: string;
  current: string;
  note: string;
}

/** The author's vocabulary. Every word here can be changed or put back. */
@ComponentV2
export struct LexiconPage {
  @Local rows: TermRow[] = [];
  @Local selectedKey: string = '';
  @Local draftTerm: string = '';
  @Local draftNote: string = '';
  @Local notice: string = '';
  @Local isLoading: boolean = true;

  aboutToAppear(): void {
    this.load();
  }

  /** The page scroll source; the system title bar blurs as it scrolls. */
  private pageScroller: Scroller = new Scroller();

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.rows = TERM_KEYS.map((key: string): TermRow => {
        return { key: key, fallback: defaultTerm(key), current: defaultTerm(key), note: '' };
      });
      this.isLoading = false;
      return;
    }
    try {
      const store = await LexiconStore.open(hostContext);
      const entries = await store.activate();
      this.rows = TERM_KEYS.map((key: string): TermRow => {
        const entry = entries.find((item: LexiconEntry): boolean => item.key === key);
        return {
          key: key,
          fallback: defaultTerm(key),
          current: term(key),
          note: entry === undefined ? '' : entry.note
        };
      });
    } catch (error) {
      this.rows = [];
    } finally {
      this.isLoading = false;
    }
  }

  private pick(row: TermRow): void {
    this.selectedKey = row.key;
    this.draftTerm = row.current === row.fallback ? '' : row.current;
    this.draftNote = row.note;
    this.notice = '';
  }

  private async save(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selectedKey.length === 0) {
      return;
    }
    try {
      const store = await LexiconStore.open(hostContext);
      await store.setTerm(this.selectedKey, this.draftTerm, this.draftNote);
      this.notice = this.draftTerm.trim().length === 0 ? '已放回默认词。' : '已改成你的说法。';
      this.selectedKey = '';
      await this.load();
      requestActiveTabRefresh();
    } catch (error) {
      showFeedback(this.getUIContext(), '保存失败');
    }
  }

  private async clearAll(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const store = await LexiconStore.open(hostContext);
      await store.clear();
      this.notice = '全部放回默认词。';
      this.selectedKey = '';
      await this.load();
      requestActiveTabRefresh();
    } catch (error) {
      showFeedback(this.getUIContext(), '操作失败');
    }
  }

  private rowLabel(row: TermRow): string {
    return row.current === row.fallback ? row.fallback : `${row.fallback} → ${row.current}`;
  }

  /** The row's second line: the author's own word or the reminder that it is still the default. */
  private rowNote(row: TermRow): string {
    if (row.note.length > 0) {
      return row.note;
    }
    return row.current === row.fallback ? '默认词' : '你改过这个词';
  }

  @Builder
  editor() {
    if (this.selectedKey.length > 0) {
      OfficialListCard() {
        OfficialListRow({
          inGroup: true
        }) {
          Column({ space: OfficialTokens.metric.gapVp }) {
            Text('换成你的说法')
              .fontSize(OfficialTokens.font.bodyL)
              .fontWeight(FontWeight.Medium)
              .lineHeight(OfficialTokens.metric.lineBody)
              .fontColor(OfficialTokens.color.textPrimary)
              .width('100%')
            TextInput({ text: this.draftTerm, placeholder: '你愿意用的词（留空放回默认）' })
              .id('lexicon_term')
              .fontSize(OfficialTokens.font.bodyM)
              .backgroundColor(OfficialTokens.color.secondary)
              .onChange((value: string) => {
                this.draftTerm = value;
              })
            TextInput({ text: this.draftNote, placeholder: '为什么用这个词（可空）' })
              .id('lexicon_note')
              .fontSize(OfficialTokens.font.bodyM)
              .backgroundColor(OfficialTokens.color.secondary)
              .onChange((value: string) => {
                this.draftNote = value;
              })
            Row({ space: OfficialTokens.metric.gapMVp }) {
              Blank()
              OfficialPrimaryButton({
                label: '记下这个词',
                buttonId: 'lexicon_save',
                onTap: () => {
                  this.save();
                }
              })
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
      }
    }
  }

  @Builder
  body() {
    Column() {
      if (this.isLoading) {
        Column() {
          OfficialSkeleton({ rowCount: 6, skeletonId: 'lexicon_loading' })
        }
        .width('100%')
        .layoutWeight(1)
        .padding({
          left: OfficialTokens.size.pageStart,
          right: OfficialTokens.size.pageEnd,
          top: OfficialTokens.size.gapL
        })
        .alignItems(HorizontalAlign.Start)
      } else {
        Scroll(this.pageScroller) {
          Column({ space: OfficialTokens.metric.gapMVp }) {
            Column() {
              OfficialSectionTitle({ title: '应用的语言也属于你' })
            }
            .width('100%')

            OfficialListRow({
              roundTop: true,
              roundBottom: true
            }) {
              Text('改一个词，界面就换一种称呼。留空放回默认，清空词典后每个概念仍有名字。')
                .fontSize(OfficialTokens.font.bodyS)
                .lineHeight(OfficialTokens.metric.lineNote)
                .fontColor(OfficialTokens.color.textSecondary)
                .width('100%')
            }

            OfficialListCard() {
              ForEach(this.rows, (row: TermRow, index: number) => {
                OfficialListRow({
                  rowId: `lexicon_row_${row.key}`,
                  inGroup: true,
                  dividerTop: index > 0,
                  primaryText: this.rowLabel(row),
                  secondaryText: this.rowNote(row),
                  showChevron: true,
                  a11yText: this.rowLabel(row),
                  onTap: () => {
                    this.pick(row);
                  }
                })
              }, (row: TermRow) => `${row.key}_${row.current}`)
            }

            this.editor()

            OfficialListCard() {
              OfficialListRow({
                inGroup: true
              }) {
                Row() {
                  Blank()
                  TextButton({
                    label: '全部放回默认',
                    buttonId: 'lexicon_clear',
                    muted: true,
                    onTap: () => {
                      this.clearAll();
                    }
                  })
                  Blank()
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)
              }
            }

            if (this.notice.length > 0) {
              OfficialListRow({
                roundTop: true,
                roundBottom: true
              }) {
                Text(this.notice)
                  .id('lexicon_notice')
                  .fontSize(OfficialTokens.font.bodyS)
                  .lineHeight(OfficialTokens.metric.lineNote)
                  .fontColor(OfficialTokens.color.textSecondary)
                  .width('100%')
              }
            }
          }
          .width('100%')
          .padding({
            left: OfficialTokens.size.pageStart,
            right: OfficialTokens.size.pageEnd,
            top: OfficialTokens.size.gapM,
            bottom: OfficialTokens.size.pageEnd
          })
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Transparent)
  }

  build() {
    AppDestination({
      route: 'lexicon',
      title: '我的词典',
      scroller: this.pageScroller,
      content: () => {
        this.body();
      }
    })
  }
}
