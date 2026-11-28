import { OfficialTokens } from '../theme/OfficialTokens';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard, OfficialListRow, OfficialSectionTitle, OfficialSkeleton } from '../components/OfficialBlocks';
import { TextButton } from '../components/TextButton';
import { DbHelper } from '../db/DbHelper';
import { ExperienceMaterialDao } from '../db/dao/ExperienceMaterialDao';
import { ExperienceMaterial } from '../model/ExperienceMaterial';
import { LexiconEntry, isRenamed } from '../model/Lexicon';
import { SHAPE_SENTENCE_COUNT, SHAPE_WORD_COUNT, defaultWordKeys, sentenceCandidates } from '../analysis/note/MyShape';
import { ShapeStore } from '../settings/ShapeStore';
import { LexiconStore } from '../settings/LexiconStore';
import { ROUTES } from '../navigation/Routes';

const CANDIDATE_LIMIT = 40;

interface ShapePickParams {
  /** Which block the figure's entry opened: 'sentences' (top) or 'words' (the lower one). */
  section?: string;
}

/** Where the author picks the three lines and three words their figure carries. */
@ComponentV2
export struct ShapePickPage {
  @Local candidates: ExperienceMaterial[] = [];
  @Local entries: LexiconEntry[] = [];
  @Local sentenceIds: string[] = [];
  @Local wordKeys: string[] = [];
  @Local ready: boolean = false;
  @Local focusSection: string = '';
  private store: ShapeStore | null = null;
  private navStack: NavPathStack | null = null;
  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    this.load();
  }

  /** Opens on the block the entry asked for; the words block sits at the lower end. */
  private focusOnSection(): void {
    if (this.focusSection !== 'words') {
      return;
    }
    setTimeout(() => {
      this.scroller.scrollEdge(Edge.Bottom);
    }, 0);
  }

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.ready = true;
      return;
    }
    try {
      this.store = await ShapeStore.open(hostContext);
      this.sentenceIds = await this.store.loadSentences();
      const lexicon = await LexiconStore.open(hostContext);
      this.entries = (await lexicon.load()).filter((entry: LexiconEntry) => isRenamed(entry));
      const saved = await this.store.loadWords();
      const db = await DbHelper.init(hostContext);
      const dao = new ExperienceMaterialDao(db);
      const writing = await dao.queryAllVisible();
      this.wordKeys = saved === null ? defaultWordKeys(this.entries, writing) : saved;
      const recent = await dao.queryRecentVisible(200);
      this.candidates = sentenceCandidates(recent, CANDIDATE_LIMIT);
    } catch (error) {
      this.candidates = [];
    } finally {
      this.ready = true;
      this.focusOnSection();
    }
  }

  private async toggleSentence(id: string): Promise<void> {
    const at = this.sentenceIds.indexOf(id);
    let next: string[];
    if (at >= 0) {
      next = this.sentenceIds.filter((item: string) => item !== id);
    } else {
      if (this.sentenceIds.length >= SHAPE_SENTENCE_COUNT) {
        return;
      }
      next = this.sentenceIds.concat([id]);
    }
    this.sentenceIds = next;
    if (this.store !== null) {
      await this.store.saveSentences(next);
    }
  }

  private async toggleWord(key: string): Promise<void> {
    const at = this.wordKeys.indexOf(key);
    let next: string[];
    if (at >= 0) {
      next = this.wordKeys.filter((item: string) => item !== key);
    } else {
      if (this.wordKeys.length >= SHAPE_WORD_COUNT) {
        return;
      }
      next = this.wordKeys.concat([key]);
    }
    this.wordKeys = next;
    if (this.store !== null) {
      await this.store.saveWords(next);
    }
  }

  private async clearSentences(): Promise<void> {
    this.sentenceIds = [];
    if (this.store !== null) {
      await this.store.saveSentences([]);
    }
  }

  private async clearWords(): Promise<void> {
    this.wordKeys = [];
    if (this.store !== null) {
      await this.store.saveWords([]);
    }
  }

  @Builder
  choiceChip(chipId: string, label: string, chosen: boolean, onPick: () => void) {
    Text(label)
      .id(chipId)
      .fontSize(OfficialTokens.font.bodyM)
      .fontColor(chosen ? OfficialTokens.color.onBrand : OfficialTokens.color.textPrimary)
      .padding({
        left: OfficialTokens.size.gapM,
        right: OfficialTokens.size.gapM,
        top: OfficialTokens.size.gapS,
        bottom: OfficialTokens.size.gapS
      })
      .constraintSize({ minHeight: OfficialTokens.size.touch })
      .margin({ right: OfficialTokens.metric.gapVp, bottom: OfficialTokens.metric.gapVp })
      .backgroundColor(chosen ? OfficialTokens.color.brand : OfficialTokens.color.secondary)
      .borderRadius(OfficialTokens.radius.button)
      .textAlign(TextAlign.Center)
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .onClick(() => {
        onPick();
      })
  }

  @Builder
  sentenceRow(item: ExperienceMaterial) {
    OfficialListRow({
      rowId: `shape_line_${item.id}`,
      inGroup: true,
      dividerTop: true,
      a11yText: item.text,
      onTap: () => {
        this.toggleSentence(item.id);
      }
    }) {
      Row({ space: OfficialTokens.metric.gapVp }) {
        Text(item.text)
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .layoutWeight(1)
          .maxLines(3)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.sentenceIds.includes(item.id)) {
          SymbolGlyph($r('sys.symbol.checkmark_circle_fill'))
            .fontSize(OfficialTokens.size.rowIcon)
            .fontColor([OfficialTokens.color.brand])
        }
      }
      .width('100%')
      .constraintSize({ minHeight: OfficialTokens.size.touch })
      .alignItems(VerticalAlign.Center)
    }
  }

  @Builder
  sentenceCard() {
    OfficialListCard() {
      OfficialListRow({
        inGroup: true
      }) {
        Column({ space: OfficialTokens.metric.gapVp }) {
          Text(`从自己的痕迹里挑，最多 ${SHAPE_SENTENCE_COUNT} 条，顺序按挑的顺序。可以一句都不挑。`)
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
          Text(`已挑 ${this.sentenceIds.length} / ${SHAPE_SENTENCE_COUNT}`)
            .id('shape_sentence_count')
            .fontSize(OfficialTokens.font.bodyM)
            .fontWeight(FontWeight.Medium)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textPrimary)
            .width('100%')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }

      if (!this.ready) {
        OfficialListRow({
          inGroup: true,
          dividerTop: true
        }) {
          OfficialSkeleton({ rowCount: 3, skeletonId: 'shape_sentence_loading' })
        }
      } else if (this.candidates.length === 0) {
        OfficialListRow({
          inGroup: true,
          dividerTop: true
        }) {
          Text('还没有可以挑的痕迹。')
            .id('shape_no_trace')
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textTertiary)
            .width('100%')
        }
      } else {
        ForEach(this.candidates, (item: ExperienceMaterial) => {
          this.sentenceRow(item)
        }, (item: ExperienceMaterial) => item.id)
      }

      OfficialListRow({
        inGroup: true,
        dividerTop: true
      }) {
        Row() {
          TextButton({
            label: '清空三句话',
            buttonId: 'shape_clear_sentences',
            muted: true,
            onTap: () => {
              this.clearSentences();
            }
          })
        }
        .width('100%')
      }
    }
  }

  @Builder
  wordCard() {
    OfficialListCard() {
      OfficialListRow({
        inGroup: true
      }) {
        Column({ space: OfficialTokens.metric.gapVp }) {
          Text(`只列词典里自己改过称呼的条目，最多 ${SHAPE_WORD_COUNT} 个。可以一个都不挑。`)
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
          Text('没挑过时，先放自己在正文里用得最多的三个。')
            .id('shape_word_default_hint')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textTertiary)
            .width('100%')
          Text(`已挑 ${this.wordKeys.length} / ${SHAPE_WORD_COUNT}`)
            .id('shape_word_count')
            .fontSize(OfficialTokens.font.bodyM)
            .fontWeight(FontWeight.Medium)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textPrimary)
            .width('100%')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }

      if (!this.ready) {
        OfficialListRow({
          inGroup: true,
          dividerTop: true
        }) {
          OfficialSkeleton({ rowCount: 2, skeletonId: 'shape_word_loading' })
        }
      } else if (this.entries.length === 0) {
        OfficialListRow({
          inGroup: true,
          dividerTop: true
        }) {
          Column({ space: OfficialTokens.metric.gapVp }) {
            Text('词典里还没有自己改过的称呼。')
              .id('shape_no_word')
              .fontSize(OfficialTokens.font.bodyM)
              .lineHeight(OfficialTokens.metric.lineBody)
              .fontColor(OfficialTokens.color.textTertiary)
              .width('100%')
            Row() {
              TextButton({
                label: '去词典',
                buttonId: 'shape_open_lexicon',
                onTap: () => {
                  if (this.navStack !== null) {
                    this.navStack.pushPathByName(ROUTES.LEXICON, null);
                  }
                }
              })
            }
            .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
      } else {
        OfficialListRow({
          inGroup: true,
          dividerTop: true
        }) {
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.entries, (entry: LexiconEntry) => {
              this.choiceChip(`shape_word_${entry.key}`, entry.term,
                this.wordKeys.includes(entry.key), () => {
                  this.toggleWord(entry.key);
                })
            }, (entry: LexiconEntry) => entry.key)
          }
          .width('100%')
        }
      }

      OfficialListRow({
        inGroup: true,
        dividerTop: true
      }) {
        Row() {
          TextButton({
            label: '清空三个词',
            buttonId: 'shape_clear_words',
            muted: true,
            onTap: () => {
              this.clearWords();
            }
          })
        }
        .width('100%')
      }
    }
  }

  @Builder
  body() {
    Scroll(this.scroller) {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        Column() {
          OfficialSectionTitle({ title: '三句话' })
        }
        .width('100%')

        this.sentenceCard()

        Column() {
          OfficialSectionTitle({ title: '三个词' })
        }
        .width('100%')

        this.wordCard()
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
    .height('100%')
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
    .backgroundColor(Color.Transparent)
  }

  build() {
    AppDestination({
      route: ROUTES.SHAPE_PICK,
      title: '我的图',
      content: () => {
        this.body();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
        if (context.pathInfo.param !== undefined) {
          const params = context.pathInfo.param as ShapePickParams;
          if (params.section !== undefined) {
            this.focusSection = params.section;
          }
        }
        this.focusOnSection();
      },
      onDestinationShown: () => {
        this.focusOnSection();
      }
    })
  }
}
