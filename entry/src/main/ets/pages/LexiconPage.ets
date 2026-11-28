import { AppTheme } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { SectionCard } from '../components/SectionCard';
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

  @Builder
  editor() {
    if (this.selectedKey.length > 0) {
      TextInput({ text: this.draftTerm, placeholder: '你愿意用的词（留空放回默认）' })
        .id('lexicon_term')
        .fontSize(AppTheme.font.caption)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          this.draftTerm = value;
        })
      TextInput({ text: this.draftNote, placeholder: '为什么用这个词（可空）' })
        .id('lexicon_note')
        .fontSize(AppTheme.font.caption)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          this.draftNote = value;
        })
      TextButton({
        label: '记下这个词',
        buttonId: 'lexicon_save',
        emphasized: true,
        onTap: () => {
          this.save();
        }
      })
    }
  }

  @Builder
  body() {
    Scroll() {
      Column({ space: AppTheme.spacing.s12 }) {
        SectionCard() {
          Column({ space: AppTheme.spacing.s8 }) {
            Text('应用的语言也属于你')
              .fontSize(AppTheme.font.bodyStrong)
              .fontColor(AppTheme.color.text)
              .width('100%')
            Text('改一个词，界面就换一种称呼。留空放回默认，清空词典后每个概念仍有名字。')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
            if (this.isLoading) {
              LoadingProgress().width(OfficialTokens.size.tabIcon).height(OfficialTokens.size.tabIcon).color(AppTheme.color.primary)
            } else {
              ForEach(this.rows, (row: TermRow) => {
                Text(this.rowLabel(row))
                  .id(`lexicon_row_${row.key}`)
                  .fontSize(AppTheme.font.caption)
                  .fontColor(row.current === row.fallback ?
                    AppTheme.color.textSecondary : AppTheme.color.primaryDeep)
                  .width('100%')
                  .padding(AppTheme.spacing.s10)
                  .backgroundColor(AppTheme.color.surfaceAlt)
                  .borderRadius(AppTheme.radius.sm)
                  .onClick(() => {
                    this.pick(row);
                  })
              }, (row: TermRow) => `${row.key}_${row.current}`)
            }
            this.editor()
            TextButton({
              label: '全部放回默认',
              buttonId: 'lexicon_clear',
              muted: true,
              onTap: () => {
                this.clearAll();
              }
            })
            if (this.notice.length > 0) {
              Text(this.notice)
                .id('lexicon_notice')
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.textSecondary)
                .width('100%')
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
      }
      .width('100%')
      .padding(AppTheme.spacing.page)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
    .backgroundColor(Color.Transparent)
  }

  build() {
    AppDestination({
      route: 'lexicon',
      title: '我的词典',
      content: () => {
        this.body();
      }
    })
  }
}