import { AppTheme, FONT_WEIGHT, LINE_HEIGHT } from '../theme/AppTheme';
import { TextButton } from './TextButton';
import { YearRingsChart } from './charts/YearRingsChart';
import { DbHelper } from '../db/DbHelper';
import { ExperienceMaterialDao } from '../db/dao/ExperienceMaterialDao';
import { ExperienceMaterial } from '../model/ExperienceMaterial';
import { buildRings } from '../analysis/note/Rings';
import { MyShape, ShapeSentence, ShapeWord, SHAPE_SENTENCE_COUNT, SHAPE_EMPTY_NOTICE, buildShape, defaultWordKeys } from '../analysis/note/MyShape';
import { ShapeStore } from '../settings/ShapeStore';
import { LexiconStore } from '../settings/LexiconStore';
import { shapeLayout, shapeSentenceSpec, shapeWordSpec, shapeYearSpec } from '../theme/ShapeSpec';

const THUMB = 104;
const HUB_ID = 'mine.shape.hub';

/**
 * The figure the author's own records grew into: this year's rings with the year in the
 * centre, three picked lines around it and three renamed words along the lower edge. It
 * sits directly on the page; every slot may stay empty and the figure still stands.
 */
@ComponentV2
export struct MyShapeCard {
  @Param refreshToken: number = 0;
  @Event onPick: () => void = () => {
  };
  @Local shape: MyShape | null = null;
  @Local sentenceIds: string[] = [];
  @Local ready: boolean = false;

  aboutToAppear(): void {
    // The empty figure stands in while loading, so the page never flashes a blank block.
    this.shape = buildShape(buildRings([], new Date().getFullYear()), [], [], [], []);
    this.load();
  }

  @Monitor('refreshToken')
  onRefresh(): void {
    this.load();
  }

  private async load(): Promise<void> {
    const year = new Date().getFullYear();
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.shape = buildShape(buildRings([], year), [], [], [], []);
      this.ready = true;
      return;
    }
    try {
      const store = await DbHelper.init(hostContext);
      const dao = new ExperienceMaterialDao(store);
      const thisYear = await dao.queryYear(year);
      const writing = await dao.queryAllVisible();
      const shapeStore = await ShapeStore.open(hostContext);
      const sentenceIds = await shapeStore.loadSentences();
      const savedWords = await shapeStore.loadWords();
      const lexicon = await LexiconStore.open(hostContext);
      const entries = await lexicon.load();
      const wordKeys = savedWords === null ? defaultWordKeys(entries, writing) : savedWords;
      const pool = await this.poolFor(dao, writing, sentenceIds === null ? [] : sentenceIds);
      this.sentenceIds = sentenceIds === null ? [] : sentenceIds;
      this.shape = buildShape(buildRings(thisYear, year), pool,
        this.sentenceIds, entries, wordKeys);
    } catch (error) {
      this.shape = buildShape(buildRings([], year), [], [], [], []);
    } finally {
      this.ready = true;
    }
  }

  /** A picked line stays on the figure however old it is, so each id is fetched by itself. */
  private async poolFor(dao: ExperienceMaterialDao, writing: ExperienceMaterial[],
    ids: string[]): Promise<ExperienceMaterial[]> {
    const pool: ExperienceMaterial[] = writing.slice();
    const seen: Set<string> = new Set<string>();
    for (const item of writing) {
      seen.add(item.id);
    }
    for (const id of ids) {
      if (seen.has(id)) {
        continue;
      }
      const found = await dao.queryById(id);
      if (found !== null) {
        seen.add(id);
        pool.push(found);
      }
    }
    return pool;
  }

  private caption(): string {
    if (this.shape === null) {
      return '';
    }
    if (this.shape.empty) {
      return SHAPE_EMPTY_NOTICE;
    }
    return `${this.shape.rings.year} 年 ${this.shape.rings.total} 条痕迹长成的形状。`;
  }

  private pickedAt(index: number): string {
    return this.sentenceIds.length > index ? this.sentenceIds[index] : '';
  }

  /** A slot whose source was deleted or sealed keeps its place and states that fact. */
  private slotText(index: number): string {
    const picked = this.pickedAt(index);
    if (picked.length === 0 || this.shape === null) {
      return '';
    }
    const resolved = this.shape.sentences.find((line: ShapeSentence) => line.id === picked);
    return resolved === undefined ? '来源已删除' : resolved.text;
  }

  private slotMissing(index: number): boolean {
    const picked = this.pickedAt(index);
    if (picked.length === 0 || this.shape === null) {
      return false;
    }
    return this.shape.sentences.find((line: ShapeSentence) => line.id === picked) === undefined;
  }

  private sentenceRules(index: number): AlignRuleOption {
    if (index === 0) {
      return {
        top: { anchor: '__container__', align: VerticalAlign.Top },
        left: { anchor: '__container__', align: HorizontalAlign.Start }
      };
    }
    if (index === 1) {
      return {
        right: { anchor: HUB_ID, align: HorizontalAlign.Start },
        center: { anchor: HUB_ID, align: VerticalAlign.Center }
      };
    }
    return {
      left: { anchor: HUB_ID, align: HorizontalAlign.End },
      center: { anchor: HUB_ID, align: VerticalAlign.Center }
    };
  }

  private sentenceMargin(index: number): Margin {
    if (index === 1) {
      return { right: AppTheme.spacing.s8 };
    }
    if (index === 2) {
      return { left: AppTheme.spacing.s8 };
    }
    return { top: 0 };
  }

  private wordRules(): AlignRuleOption {
    return {
      top: { anchor: HUB_ID, align: VerticalAlign.Bottom },
      middle: { anchor: '__container__', align: HorizontalAlign.Center }
    };
  }

  @Builder
  sentenceView(index: number) {
    if (this.ready) {
      Text(this.slotText(index))
        .id(`mine.shape.sentence.${index}`)
        .alignRules(this.sentenceRules(index))
        .fontSize(this.slotMissing(index) ? AppTheme.font.note : AppTheme.font.body)
        .fontColor(this.slotMissing(index) ? AppTheme.color.inkFaint : AppTheme.color.ink)
        .lineHeight(this.slotMissing(index) ? LINE_HEIGHT.note : shapeSentenceSpec().lineHeight)
        .maxLines(shapeSentenceSpec().maxLines)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .textAlign(TextAlign.Start)
        .width(index === 0 ? '100%' : '25%')
        .margin(this.sentenceMargin(index))
    } else {
      Row()
        .id(`mine.shape.sentence.${index}`)
        .alignRules(this.sentenceRules(index))
        .height(AppTheme.spacing.s12)
        .width(index === 0 ? '100%' : '25%')
        .margin(this.sentenceMargin(index))
        .backgroundColor(AppTheme.color.border)
        .borderRadius(AppTheme.radius.badge)
    }
  }

  @Builder
  wordRows() {
    if (this.ready) {
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(this.figure().words, (word: ShapeWord, index: number) => {
          Text(word.term)
            .id(`mine.shape.word.${index}`)
            .fontSize(AppTheme.font.caption)
            .fontWeight(FONT_WEIGHT.caption)
            .fontColor(AppTheme.color.inkQuiet)
            .lineHeight(shapeWordSpec().lineHeight)
            .margin({ right: AppTheme.spacing.s8, bottom: AppTheme.spacing.s8 })
        }, (word: ShapeWord) => word.key)
      }
      .alignRules(this.wordRules())
      .margin({ top: shapeLayout().sentenceGap })
    } else {
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach([0, 1, 2], (index: number) => {
          Row()
            .height(AppTheme.spacing.s12)
            .width(AppTheme.spacing.s20)
            .backgroundColor(AppTheme.color.border)
            .borderRadius(AppTheme.radius.badge)
            .margin({ right: AppTheme.spacing.s8, bottom: AppTheme.spacing.s8 })
        }, (index: number) => `${index}`)
      }
      .alignRules(this.wordRules())
      .margin({ top: shapeLayout().sentenceGap })
    }
  }

  private figure(): MyShape {
    if (this.shape !== null) {
      return this.shape;
    }
    return buildShape(buildRings([], new Date().getFullYear()), [], [], [], []);
  }

  build() {
    Column({ space: AppTheme.spacing.s12 }) {
      RelativeContainer() {
        this.sentenceView(0)

        Stack({ alignContent: Alignment.Center }) {
          YearRingsChart({
            data: this.figure().rings,
            idPrefix: 'mine.shape.ring',
            diameter: THUMB
          })
          Text(`${this.figure().rings.year}`)
            .id('mine.shape.year')
            .fontSize(AppTheme.font.display)
            .fontWeight(FONT_WEIGHT.display)
            .fontColor(AppTheme.color.primary)
            .lineHeight(shapeYearSpec().lineHeight)
            .maxLines(1)
        }
        .id(HUB_ID)
        .width(THUMB)
        .height(THUMB)
        .alignRules({
          top: { anchor: 'mine.shape.sentence.0', align: VerticalAlign.Bottom },
          middle: { anchor: '__container__', align: HorizontalAlign.Center }
        })
        .margin({ top: shapeLayout().sentenceGap })

        this.sentenceView(1)
        this.sentenceView(2)
        this.wordRows()
      }
      .id('mine.shape')
      .width('100%')

      Text(this.caption())
        .id('shape_caption')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textSecondary)
        .width('100%')

      TextButton({
        label: '挑三句话与三个词',
        buttonId: 'shape_pick',
        muted: true,
        onTap: () => {
          this.onPick();
        }
      })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}
