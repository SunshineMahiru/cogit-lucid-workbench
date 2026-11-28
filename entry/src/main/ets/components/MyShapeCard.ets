import { AppTheme, FONT_WEIGHT, LINE_HEIGHT, sheetHex, refreshBrand } from '../theme/AppTheme';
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
import { saveExportBytesToUser } from '../export/ExportFileWriter';
import { isDatabaseUnsupported } from '../app/AppHealth';
import { BrandStore } from '../settings/BrandStore';
import { brandHint, nearestCompliant } from '../theme/BrandPalette';
import { HdsColorPicker, HdsColorPickerTabType } from '@kit.UIDesignKit';
import { pickerOptions, normalizePickedColor, initialFavorites } from '../theme/HdsStyle';
import { isHexColor } from '../theme/Contrast';
import { resourceManager } from '@kit.LocalizationKit';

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
  /** True while a half-modal owned by the page is open over this figure. */
  @Param blocked: boolean = false;
  @Event onPick: (section: string) => void = (_section: string) => {
  };
  @Event onSheetChange: (open: boolean) => void = (_open: boolean) => {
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
  /** One sheet at a time: 'shape' lists the figure's actions, 'color' holds the picker. */
  @Local sheetKind: string = '';
  @Local sheetVisible: boolean = false;
  @Local brandDraft: string = '';
  @Local brandDark: boolean = false;
  @Local brandNotice: string = '';
  /** Shown under the colour entry when the pick cannot be applied; the figure stays as it is. */
  @Local colorError: string = '';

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
    return `${this.shape.rings.year} 年 ${this.shape.rings.total} 条痕迹长成的图。`;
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
        .fontColor(this.slotMissing(index) ? AppTheme.color.inkQuiet : AppTheme.color.ink)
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
      const saved = await saveExportBytesToUser(context, shapeExportFileName(Date.now()), data);
      if (saved.length === 0) {
        return;
      }
      this.exportResult = `已保存到 ${saved}`;
    } catch (error) {
      const failure = error as BusinessError;
      const state = shapeExportState(failure.message ?? '导出没有完成');
      this.exportError = state.reason;
    } finally {
      this.exporting = false;
    }
  }

  private openFigureSheet(): void {
    if (!this.ready || this.blocked || this.sheetVisible) {
      return;
    }
    this.showSheet('shape');
  }

  private showSheet(kind: string): void {
    this.sheetKind = kind;
    this.sheetVisible = true;
    this.onSheetChange(true);
  }

  private closeSheet(): void {
    this.sheetVisible = false;
    this.sheetKind = '';
    this.onSheetChange(false);
  }

  private sheetHeight(): number {
    return this.sheetKind === 'color' ? 640 : 320;
  }

  private async openColorSheet(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.colorError = '取色不可用：没有可用的应用上下文。';
      return;
    }
    this.colorError = '';
    this.brandNotice = '';
    this.brandDark = context.resourceManager.getConfigurationSync().colorMode ===
      resourceManager.ColorMode.DARK;
    try {
      this.brandDraft = await (await BrandStore.open(context)).load();
      this.showSheet('color');
    } catch (error) {
      this.colorError = '取色没有打开，颜色保持不变。';
    }
  }

  /** Saves the pick, then redraws only the figure; the rest of the page keeps its state. */
  private async applyColor(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.colorError = '取色不可用：没有可用的应用上下文。';
      return;
    }
    const value = this.brandDraft.trim();
    if (value.length > 0 && !isHexColor(value)) {
      this.brandNotice = '颜色写成 #RRGGBB 六位十六进制。';
      return;
    }
    try {
      const saved = await (await BrandStore.open(context)).save(value);
      refreshBrand();
      this.brandDraft = saved;
      this.brandNotice = saved.length === 0 ? '已放回默认色。' : '已换成你的颜色。';
      this.colorError = '';
      this.refreshFigurePalette();
    } catch (error) {
      this.colorError = '取色没有保存，颜色保持不变。';
    }
  }

  /** A new rings reference makes the chart repaint in the current brand colour. */
  private refreshFigurePalette(): void {
    if (this.shape === null) {
      return;
    }
    const rings = this.shape.rings;
    this.shape = {
      rings: {
        year: rings.year,
        rings: rings.rings.slice(),
        total: rings.total,
        maxCount: rings.maxCount
      },
      sentences: this.shape.sentences.slice(),
      words: this.shape.words.slice(),
      empty: this.shape.empty
    };
  }

  @Builder
  colorSheet() {
    Column({ space: AppTheme.spacing.s12 }) {
      Text('取色')
        .fontSize(AppTheme.font.subtitle)
        .fontWeight(FONT_WEIGHT.subtitle)
        .fontColor(AppTheme.color.ink)
        .width('100%')
      HdsColorPicker({
        initialColor: this.brandDraft.length > 0 ? this.brandDraft : '#4A6FA5',
        initialFavoriteColors: initialFavorites(),
        options: {
          tabs: [HdsColorPickerTabType.SPECTRUM, HdsColorPickerTabType.SLIDERS],
          circleRadius: pickerOptions().circleRadius
        },
        onColorSelected: (color: string) => {
          this.brandDraft = normalizePickedColor(color);
          this.brandNotice = '';
        }
      })
        .id('mine_color_picker')
        .width('100%')
        .height(440)
      Text(brandHint(this.brandDraft, this.brandDark))
        .id('mine_color_hint')
        .fontSize(AppTheme.font.note)
        .fontColor(AppTheme.color.inkQuiet)
        .width('100%')
      Row({ space: AppTheme.spacing.s8 }) {
        TextButton({
          label: '用这个颜色',
          buttonId: 'mine_color_apply',
          onTap: () => {
            this.applyColor();
          }
        })
        TextButton({
          label: '采用最近的合格取值',
          buttonId: 'mine_color_nearest',
          muted: true,
          onTap: () => {
            this.brandDraft = nearestCompliant(this.brandDraft, this.brandDark);
            this.applyColor();
          }
        })
      }
      .width('100%')
      if (this.brandNotice.length > 0) {
        Text(this.brandNotice)
          .id('mine_color_notice')
          .fontSize(AppTheme.font.note)
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
      }
      if (this.colorError.length > 0) {
        Text(this.colorError)
          .id('mine_color_error')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.ink)
          .width('100%')
      }
    }
    .width('100%')
    .padding(AppTheme.spacing.s16)
    .alignItems(HorizontalAlign.Start)
  }

  /** The canvas keeps the shape's own height: a line, the ring and a line of words, with gaps. */
  private figureHeight(): number {
    const layout = shapeLayout();
    return shapeSentenceSpec().lineHeight * shapeSentenceSpec().maxLines
      + layout.sentenceGap + layout.thumbDiameter + layout.sentenceGap
      + shapeWordSpec().lineHeight * 2;
  }

  @Builder
  shapeSheet() {
    Column({ space: AppTheme.spacing.s12 }) {
      Text('这张图')
        .fontSize(AppTheme.font.subtitle)
        .fontWeight(FONT_WEIGHT.subtitle)
        .fontColor(AppTheme.color.ink)
        .width('100%')
      Text(this.caption())
        .id('shape_caption')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.inkQuiet)
        .width('100%')
      Row({ space: AppTheme.spacing.s8 }) {
        TextButton({
          label: '换句子',
          buttonId: 'shape_pick',
          onTap: () => {
            this.closeSheet();
            this.onPick('sentences');
          }
        })
        TextButton({
          label: '换词',
          buttonId: 'shape_pick_words',
          onTap: () => {
            this.closeSheet();
            this.onPick('words');
          }
        })
        TextButton({
          label: '取色',
          buttonId: 'shape_take_color',
          onTap: () => {
            this.openColorSheet();
          }
        })
      }
      .width('100%')

      Text(this.exportLabel())
        .id('mine.shape.export')
        .fontSize(AppTheme.font.reading)
        .fontWeight(FONT_WEIGHT.reading)
        .fontColor(this.exportEnabled() ? sheetHex() : AppTheme.color.inkFaint)
        .backgroundColor(this.exportEnabled() ? AppTheme.color.ink : AppTheme.color.page)
        .height(AppTheme.spacing.touch)
        .width('100%')
        .borderRadius(AppTheme.radius.control)
        .textAlign(TextAlign.Center)
        .accessibilityText('导出我的图为图片')
        .margin({ top: AppTheme.spacing.s4 })
        .onClick(() => {
          this.runExport();
        })

      if (this.exportBlockedReason().length > 0) {
        Text(this.exportBlockedReason())
          .fontSize(AppTheme.font.note)
          .fontColor(AppTheme.color.inkQuiet)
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
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
      }
    }
    .width('100%')
    .padding(AppTheme.spacing.s16)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  sheetBody() {
    Column() {
      if (this.sheetKind === 'color') {
        this.colorSheet()
      } else {
        this.shapeSheet()
      }
    }
    .width('100%')
    .backgroundColor(sheetHex())
    .borderRadius({ topLeft: AppTheme.radius.sheet, topRight: AppTheme.radius.sheet })
  }

  build() {
    Column() {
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
      .height(this.figureHeight())
      .accessibilityText('打开这张图')
      .onClick(() => {
        this.openFigureSheet();
      })

      if (this.ready && this.figure().empty) {
        Text(SHAPE_EMPTY_NOTICE)
          .id('mine.shape.empty')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
          .margin({ top: AppTheme.spacing.s12 })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .bindSheet($$this.sheetVisible, this.sheetBody(), {
      height: this.sheetHeight(),
      detents: [this.sheetHeight()],
      detentSelection: this.sheetHeight(),
      dragBar: true,
      backgroundColor: sheetHex(),
      onDisappear: () => {
        this.sheetKind = '';
        this.onSheetChange(false);
      }
    })
  }
}
