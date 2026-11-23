import { AppTheme } from '../theme/AppTheme';
import { TextButton } from './TextButton';
import { YearRingsChart } from './charts/YearRingsChart';
import { DbHelper } from '../db/DbHelper';
import { ExperienceMaterialDao } from '../db/dao/ExperienceMaterialDao';
import { ExperienceMaterial } from '../model/ExperienceMaterial';
import { LexiconEntry } from '../model/Lexicon';
import { buildRings } from '../analysis/note/Rings';
import { MyShape, ShapeSentence, ShapeWord, SHAPE_EMPTY_NOTICE, buildShape, defaultWordKeys } from '../analysis/note/MyShape';
import { ShapeStore } from '../settings/ShapeStore';
import { LexiconStore } from '../settings/LexiconStore';
import { common } from '@kit.AbilityKit';

const THUMB = 104;

/**
 * The figure the author's own records grew into: this year's rings, the colour they picked,
 * three lines and three words they chose. Every slot may stay empty and the figure still stands.
 */
@ComponentV2
export struct MyShapeCard {
  @Param refreshToken: number = 0;
  @Event onPick: () => void = () => {
  };
  @Local shape: MyShape | null = null;
  @Local ready: boolean = false;

  aboutToAppear(): void {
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
      const recent = await dao.queryRecentVisible(200);
      const sentenceIds = await this.readSentences(hostContext);
      const entries = await this.readEntries(hostContext);
      const savedWords = await this.readWords(hostContext);
      const wordKeys = savedWords === null ? defaultWordKeys(entries) : savedWords;
      const pool = this.merge(thisYear, recent);
      this.shape = buildShape(buildRings(thisYear, year), pool, sentenceIds, entries, wordKeys);
    } catch (error) {
      this.shape = buildShape(buildRings([], year), [], [], [], []);
    } finally {
      this.ready = true;
    }
  }

  /** A picked line may come from any year, so both queries feed the same lookup. */
  private merge(thisYear: ExperienceMaterial[], recent: ExperienceMaterial[]): ExperienceMaterial[] {
    const pool: ExperienceMaterial[] = [];
    const seen: Set<string> = new Set<string>();
    for (const item of thisYear.concat(recent)) {
      if (!seen.has(item.id)) {
        seen.add(item.id);
        pool.push(item);
      }
    }
    return pool;
  }

  private async readSentences(hostContext: common.Context): Promise<string[]> {
    const store = await ShapeStore.open(hostContext);
    return store.loadSentences();
  }

  private async readWords(hostContext: common.Context): Promise<string[] | null> {
    const store = await ShapeStore.open(hostContext);
    return store.loadWords();
  }

  private async readEntries(hostContext: common.Context): Promise<LexiconEntry[]> {
    const store = await LexiconStore.open(hostContext);
    return store.load();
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

  build() {
    Column({ space: AppTheme.spacing.s8 }) {
      Row({ space: AppTheme.spacing.s12 }) {
        Column() {
          if (this.ready && this.shape !== null) {
            YearRingsChart({
              data: this.shape.rings,
              idPrefix: 'shape_rings',
              diameter: THUMB
            })
          }
        }
        .width(THUMB)
        .height(THUMB)
        .justifyContent(FlexAlign.Center)
        .backgroundColor(AppTheme.color.tint)
        .borderRadius(AppTheme.radius.badge)

        Column({ space: AppTheme.spacing.s4 }) {
          Text('我的形状')
            .fontSize(AppTheme.font.bodyStrong)
            .fontColor(AppTheme.color.text)
            .width('100%')
          Text(this.caption())
            .id('shape_caption')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
            .width('100%')
          if (this.shape !== null && this.shape.words.length > 0) {
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.shape.words, (word: ShapeWord) => {
                Text(word.term)
                  .fontSize(AppTheme.font.caption)
                  .fontColor(AppTheme.color.primaryDeep)
                  .backgroundColor(AppTheme.color.chip)
                  .padding({
                    left: AppTheme.spacing.s8,
                    right: AppTheme.spacing.s8,
                    top: AppTheme.spacing.s2,
                    bottom: AppTheme.spacing.s2
                  })
                  .borderRadius(AppTheme.radius.badge)
                  .margin({ right: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
              }, (word: ShapeWord) => word.key)
            }
            .width('100%')
          }
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      if (this.shape !== null) {
        ForEach(this.shape.sentences, (line: ShapeSentence) => {
          Text(line.text)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
            .width('100%')
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }, (line: ShapeSentence) => line.id)
      }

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