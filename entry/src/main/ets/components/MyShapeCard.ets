import { AppTheme, FONT_WEIGHT, LINE_HEIGHT } from '../theme/AppTheme';
import { componentSnapshot } from '@kit.ArkUI';
import { image } from '@kit.ImageKit';
import { BusinessError } from '@kit.BasicServicesKit';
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
import { ShapeExportItem, shapeExportFilter, shapeExportState, shapeExportFileName } from '../export/ShapeExport';
import { writeExportBytes } from '../export/ExportFileWriter';
import { isDatabaseUnsupported } from '../app/AppHealth';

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
  @Local pool: ExperienceMaterial[] = [];
  @Local ready: boolean = false;
  @Local exporting: boolean = false;
  @Local exportError: string = '';
  @Local exportResult: string = '';
  /** True where componentSnapshot cannot run, e.g. the DevEco Previewer. */
  @Local snapshotUnsupported: boolean = false;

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
      this.pool = await this.poolFor(dao, writing, sentenceIds === null ? [] : sentenceIds);
      this.sentenceIds = sentenceIds === null ? [] : sentenceIds;
      this.shape = buildShape(buildRings(thisYear, year), this.pool,
        this.sentenceIds, entries, wordKeys);
    } catch (error) {
      const failure = error as BusinessError;
      if (isDatabaseUnsupported(failure.code ?? 0)) {
        this.snapshotUnsupported = true;
      }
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

  /** The export checks a slot against its source record: sealed and voice lines leave the image. */
  private slotExportItem(index: number): ShapeExportItem {
    const picked = this.pickedAt(index);
    if (picked.length === 0) {
      return { kind: 'material' };
    }
    const material = this.pool.find((item: ExperienceMaterial) => item.id === picked);
    if (material === undefined) {
      return { kind: 'material' };
    }
    return {
      level: material.level,
      deleted: material.deleted,
      kind: material.interactionSource === 'stated' ? 'voice' : 'material'
    };
  }

  private exportHidden(index: number): boolean {
    if (!this.exporting) {
      return false;
    }
    return !shapeExportFilter(this.slotExportItem(index));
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
        .visibility(this.exportHidden(index) ? Visibility.Hidden : Visibility.Visible)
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
        .visibility(this.exportHidden(index) ? Visibility.Hidden : Visibility.Visible)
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

  private exportEnabled(): boolean {
    return this.ready && !this.snapshotUnsupported && !this.exporting;
  }

  private exportLabel(): string {
    return this.exporting ? '导出中' : '导出为图片';
  }

  /** Why the export cannot run right now; empty means it can. */
  private exportBlockedReason(): string {
    if (this.snapshotUnsupported) {
      return '预览器不支持截取组件，模拟器与真机可以导出。';
    }
    if (!this.ready) {
      return '图形还在组合，组合完成前不能导出。';
    }
    return '';
  }

  /** Lets the hidden lines leave the rendered tree before the capture. */
  private settleFrame(): Promise<void> {
    return new Promise<void>((resolve: () => void) => {
      setTimeout(() => {
        resolve();
      }, 350);
    });
  }

  private async runExport(): Promise<void> {
    if (!this.exportEnabled()) {
      return;
    }
    this.exporting = true;
    this.exportError = '';
    this.exportResult = '';
    try {
      await this.settleFrame();
      const pixelMap = await componentSnapshot.get('mine.shape');
      const packer = image.createImagePacker();
      const data = await packer.packing(pixelMap, { format: 'image/png', quality: 100 });
      await packer.release();
      const context = this.getUIContext().getHostContext();
      if (context === undefined) {
        throw new Error('没有可用的应用上下文');
      }
      const filePath = await writeExportBytes(context, shapeExportFileName(Date.now()), data);
      this.exportResult = `已导出：${filePath}`;
    } catch (error) {
      const failure = error as BusinessError;
      const state = shapeExportState(failure.message ?? '导出没有完成');
      this.exportError = state.reason;
    } finally {
      this.exporting = false;
    }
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

      Text(this.exportLabel())
        .id('mine.shape.export')
        .fontSize(AppTheme.font.reading)
        .fontWeight(FONT_WEIGHT.reading)
        .fontColor(this.exportEnabled() ? AppTheme.color.surface : AppTheme.color.inkFaint)
        .backgroundColor(this.exportEnabled() ? AppTheme.color.ink : AppTheme.color.page)
        .height(AppTheme.spacing.touch)
        .width('100%')
        .borderRadius(AppTheme.radius.control)
        .textAlign(TextAlign.Center)
        .accessibilityText('导出我的形状为图片')
        .onClick(() => {
          this.runExport();
        })

      if (this.exportBlockedReason().length > 0) {
        Text(this.exportBlockedReason())
          .fontSize(AppTheme.font.note)
          .fontColor(AppTheme.color.inkFaint)
          .width('100%')
      }

      if (this.exportError.length > 0) {
        Text(this.exportError)
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.ink)
          .width('100%')
        TextButton({
          label: '重试',
          buttonId: 'mine.shape.export.retry',
          muted: true,
          onTap: () => {
            this.runExport();
          }
        })
      }

      if (this.exportResult.length > 0) {
        Text(this.exportResult)
          .fontSize(AppTheme.font.note)
          .fontColor(AppTheme.color.inkFaint)
          .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}
