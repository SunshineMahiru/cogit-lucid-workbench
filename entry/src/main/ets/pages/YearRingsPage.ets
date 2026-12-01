import { AppTheme, FONT_WEIGHT, LINE_HEIGHT, sheetHex } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { officialSheetType } from '../components/OfficialSheets';
import { roleLineHeight } from '../theme/SurfaceSpec';
import { AppDestination } from '../components/AppDestination';
import { TextButton } from '../components/TextButton';
import { showFeedback } from '../components/Feedback';
import { YearRingsChart } from '../components/charts/YearRingsChart';
import { DbHelper } from '../db/DbHelper';
import { ExperienceMaterialDao } from '../db/dao/ExperienceMaterialDao';
import { Ring, YearRings, buildRings, materialsInWeek, ringsNotice, weekIndexOf } from '../analysis/note/Rings';
import { ExperienceMaterial } from '../model/ExperienceMaterial';
import { NoteDetailParams } from '../navigation/RouteParams';
import { ROUTES } from '../navigation/Routes';
import { YearSentenceService } from '../note/YearSentenceService';
import { ringsExportFileName, ringsExportState } from '../export/RingsExport';
import { saveExportBytesToUser } from '../export/ExportFileWriter';
import { componentSnapshot } from '@kit.ArkUI';
import { image } from '@kit.ImageKit';
import { BusinessError } from '@kit.BasicServicesKit';

const READ_ERROR_TEXT = '没有读出来。';
const SUMMARY_LENGTH = 16;

/**
 * The shape a year of traces grew into; nothing here rates it. The year sits at the centre,
 * and each week can be read on its own.
 */
@ComponentV2
export struct YearRingsPage {
  @Local data: YearRings | null = null;
  @Local year: number = new Date().getFullYear();
  @Local picked: Ring | null = null;
  @Local weekRows: ExperienceMaterial[] = [];
  @Local weekSummaries: string[] = [];
  @Local isLoading: boolean = true;
  @Local loadFailed: boolean = false;
  /** One half-modal at a time; its kind picks both the body and the height. */
  @Local sheetVisible: boolean = false;
  @Local sheetKind: string = '';
  @Local exporting: boolean = false;
  @Local exportError: string = '';
  /** The year's one sentence: what the author is typing and what is already saved. */
  @Local sentenceText: string = '';
  @Local savedSentence: string = '';
  @Local sentenceSaving: boolean = false;
  @Local sentenceFailed: boolean = false;
  /** Side of the square figure; set from the measured content width. */
  @Local diameter: number = 280;
  private yearMaterials: ExperienceMaterial[] = [];
  private navStack: NavPathStack | null = null;

  aboutToAppear(): void {
    this.load();
  }

  private async load(): Promise<void> {
    this.isLoading = true;
    this.loadFailed = false;
    this.exportError = '';
    this.picked = null;
    this.weekRows = [];
    this.weekSummaries = [];
    this.sentenceText = '';
    this.savedSentence = '';
    this.sentenceFailed = false;
    // Fifty-two empty rings stand in at final size while the year is being read.
    this.data = buildRings([], this.year);
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.isLoading = false;
      this.loadFailed = true;
      return;
    }
    try {
      const store = await DbHelper.init(hostContext);
      const materials = await new ExperienceMaterialDao(store).queryYear(this.year);
      this.yearMaterials = materials;
      this.data = buildRings(materials, this.year);
      this.weekSummaries = this.buildWeekSummaries(materials);
    } catch (error) {
      this.loadFailed = true;
      this.data = buildRings([], this.year);
    }
    try {
      const sentence = await YearSentenceService.open(hostContext);
      this.savedSentence = await sentence.load(this.year);
    } catch (error) {
      this.savedSentence = '';
    }
    this.isLoading = false;
  }

  /** One line per week, taken from its first trace; an empty week keeps an empty line. */
  private buildWeekSummaries(materials: ExperienceMaterial[]): string[] {
    const lines: string[] = [];
    for (let week = 0; week < this.figureData().rings.length; week += 1) {
      const rows = materialsInWeek(materials, this.year, week);
      lines.push(rows.length === 0 ? '' : this.excerpt(rows[0].text));
    }
    return lines;
  }

  private excerpt(text: string): string {
    return text.length > SUMMARY_LENGTH ? `${text.slice(0, SUMMARY_LENGTH)}…` : text;
  }

  private weekSummary(week: number): string {
    return week < this.weekSummaries.length ? this.weekSummaries[week] : '';
  }

  private canShiftNext(): boolean {
    return this.year < new Date().getFullYear();
  }

  private async shiftYear(delta: number): Promise<void> {
    if (delta > 0 && !this.canShiftNext()) {
      return;
    }
    this.year += delta;
    await this.load();
  }

  private figureData(): YearRings {
    if (this.data !== null) {
      return this.data;
    }
    return buildRings([], this.year);
  }

  private selectedWeek(): number {
    return this.picked === null ? -1 : this.picked.week;
  }

  private chooseWeek(ring: Ring): void {
    this.picked = ring;
    this.weekRows = materialsInWeek(this.yearMaterials, this.year, ring.week);
  }

  private openWeekSheet(ring: Ring | null): void {
    if (this.sheetOpen()) {
      return;
    }
    this.picked = ring;
    this.weekRows = ring === null ? [] : materialsInWeek(this.yearMaterials, this.year, ring.week);
    this.openSheet('week');
  }

  /** The week the list opens on: this year's current week, otherwise the year's first. */
  private restingWeek(): number {
    return this.year === new Date().getFullYear() ? weekIndexOf(Date.now(), this.year) : 0;
  }

  private backToWeeks(): void {
    this.picked = null;
    this.weekRows = [];
  }

  /** The empty-year line; hidden when the read failed. */
  private noticeText(): string {
    if (this.loadFailed) {
      return '';
    }
    return ringsNotice(this.figureData());
  }

  private sheetOpen(): boolean {
    return this.sheetVisible;
  }

  private openSheet(kind: string): void {
    if (this.sheetOpen()) {
      return;
    }
    this.sheetKind = kind;
    this.sheetVisible = true;
  }

  private closeSheet(): void {
    this.sheetVisible = false;
    this.sheetKind = '';
  }

  private sheetHeight(): number {
    if (this.sheetKind === 'more') {
      return 400;
    }
    return 640;
  }

  private exportEnabled(): boolean {
    return !this.isLoading && !this.loadFailed && !this.exporting;
  }

  private exportLabel(): string {
    return this.exporting ? '导出中' : '导出这一年';
  }

  private exportBlockedReason(): string {
    if (this.isLoading) {
      return '年轮还在读取，读完才能导出。';
    }
    if (this.loadFailed) {
      return '这一年的纹理没有读出来，导出不了。';
    }
    return '';
  }

  private async runExport(): Promise<void> {
    if (!this.exportEnabled()) {
      return;
    }
    this.exporting = true;
    this.exportError = '';
    try {
      const pixelMap = await componentSnapshot.get('rings_figure');
      const packer = image.createImagePacker();
      const data = await packer.packing(pixelMap, { format: 'image/png', quality: 100 });
      await packer.release();
      const context = this.getUIContext().getHostContext();
      if (context === undefined) {
        throw new Error('没有可用的应用上下文');
      }
      const saved = await saveExportBytesToUser(context, ringsExportFileName(Date.now()), data);
      if (saved.length === 0) {
        return;
      }
      showFeedback(this.getUIContext(), `已保存到 ${saved}`);
    } catch (error) {
      const failure = error as BusinessError;
      this.exportError = ringsExportState(failure.message ?? '导出没有完成').reason;
    } finally {
      this.exporting = false;
    }
  }

  /** Saves the typed sentence; a failure keeps the text in the input and says so in place. */
  private async saveSentence(): Promise<void> {
    const text = this.sentenceText.trim();
    if (text.length === 0 || this.sentenceSaving) {
      return;
    }
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.sentenceFailed = true;
      return;
    }
    this.sentenceSaving = true;
    this.sentenceFailed = false;
    try {
      const service = await YearSentenceService.open(context);
      await service.save(this.year, text);
      this.savedSentence = text;
      this.sentenceText = '';
    } catch (error) {
      this.sentenceFailed = true;
    } finally {
      this.sentenceSaving = false;
    }
  }

  @Builder
  figureSkeleton() {
    Stack({ alignContent: Alignment.Center }) {
      Circle()
        .width('100%')
        .aspectRatio(1)
        .fill(Color.Transparent)
        .stroke(AppTheme.color.track)
        .strokeWidth(1.5)
      Circle()
        .width('78%')
        .aspectRatio(1)
        .fill(Color.Transparent)
        .stroke(AppTheme.color.track)
        .strokeWidth(1.5)
      Circle()
        .width('56%')
        .aspectRatio(1)
        .fill(Color.Transparent)
        .stroke(AppTheme.color.track)
        .strokeWidth(1.5)
      Circle()
        .width('34%')
        .aspectRatio(1)
        .fill(Color.Transparent)
        .stroke(AppTheme.color.track)
        .strokeWidth(1.5)
    }
    .id('rings.skeleton')
    .width('100%')
    .aspectRatio(1)
  }

  /** The figure fills the content width and stays square; the year sits in its centre. */
  @Builder
  figureBlock() {
    Column() {
      Stack({ alignContent: Alignment.Center }) {
        YearRingsChart({
          data: this.figureData(),
          idPrefix: 'rings_canvas',
          diameter: this.diameter,
          selectedWeek: this.selectedWeek(),
          onPick: (ring: Ring) => {
            this.openWeekSheet(ring);
          }
        })
        Column()
          .width(120)
          .height(80)
          .backgroundColor(OfficialTokens.color.page)
          .borderRadius(OfficialTokens.metric.radiusCardVp)
          .hitTestBehavior(HitTestMode.Transparent)
        Text(`${this.year}`)
          .id('rings_year')
          .fontSize(AppTheme.font.subtitle)
          .fontWeight(FONT_WEIGHT.display)
          .fontColor(AppTheme.color.primary)
          .lineHeight(LINE_HEIGHT.display)
          .hitTestBehavior(HitTestMode.Transparent)
      }
      .id('rings_figure')
      .width(this.diameter)
      .height(this.diameter)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
    .onAreaChange((oldValue: Area, newValue: Area) => {
      const next = Number(newValue.width);
      const capped = Math.min(next, 320);
      if (!Number.isNaN(next) && next > 0 && Math.abs(capped - this.diameter) > 1) {
        this.diameter = capped;
      }
    })
  }

  @Builder
  loadError() {
    Row({ space: AppTheme.spacing.s8 }) {
      Text(READ_ERROR_TEXT)
        .id('rings.error')
        .fontSize(AppTheme.font.body)
        .fontWeight(FONT_WEIGHT.body)
        .lineHeight(LINE_HEIGHT.body)
        .fontColor(AppTheme.color.inkQuiet)
        .layoutWeight(1)
      Text('重试')
        .id('rings.retry')
        .fontSize(AppTheme.font.body)
        .fontWeight(FONT_WEIGHT.body)
        .fontColor(AppTheme.color.primary)
        .constraintSize({ minHeight: AppTheme.spacing.touchMin })
        .onClick(() => {
          this.load();
        })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }

  /** The year's one sentence: the saved line leads, the input and save stay in the same card. */
  @Builder
  sentenceBlock() {
    Column({ space: AppTheme.spacing.s8 }) {
      Text('一年一句')
        .id('rings.sentence.label')
        .fontSize(OfficialTokens.font.bodyM)
        .fontColor(OfficialTokens.color.textSecondary)
        .width('100%')
        .margin({ top: -3.6 })
      if (this.savedSentence.length > 0) {
        Text(this.savedSentence)
          .id('rings.sentence.line')
          .fontSize(OfficialTokens.type.s20)
          .fontColor(OfficialTokens.color.textPrimary)
          .width('100%')
          .maxLines(3)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      Row({ space: AppTheme.spacing.s8 }) {
        TextInput({ text: this.sentenceText, placeholder: '写一句这一年想留下的' })
          .id('rings.sentence.input')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.ink)
          .placeholderColor(AppTheme.color.inkQuiet)
          .height(AppTheme.spacing.touch)
          .layoutWeight(1)
          .backgroundColor(AppTheme.color.track)
          .borderRadius(AppTheme.radius.sm)
          .padding({ left: AppTheme.spacing.s12, right: AppTheme.spacing.s12 })
          .accessibilityText('一年一句输入框')
          .onChange((value: string) => {
            this.sentenceText = value;
          })
        Text(this.sentenceSaving ? '保存中' : '保存')
          .id('rings.sentence.save')
          .fontSize(AppTheme.font.body)
          .fontWeight(FONT_WEIGHT.body)
          .fontColor(this.sentenceText.trim().length > 0 && !this.sentenceSaving ?
            AppTheme.color.onPrimary : AppTheme.color.onPrimaryDisabled)
          .padding({
            left: AppTheme.spacing.s12,
            right: AppTheme.spacing.s12,
            top: AppTheme.spacing.s6,
            bottom: AppTheme.spacing.s6
          })
          .backgroundColor(this.sentenceText.trim().length > 0 && !this.sentenceSaving ?
            AppTheme.color.primary : AppTheme.color.primaryDisabled)
          .borderRadius(AppTheme.radius.control)
          .constraintSize({ minHeight: 44 })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.97 })
          .accessibilityText('保存这一年的一句话')
          .onClick(() => {
            this.saveSentence();
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (this.sentenceFailed) {
        Text('没有存上，文字还在。')
          .id('rings.sentence.error')
          .fontSize(AppTheme.font.note)
          .lineHeight(LINE_HEIGHT.note)
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
      }
    }
    .width('100%')
    .id('rings.sentence.card')
    .padding(OfficialTokens.size.gapL)
    .backgroundColor(OfficialTokens.color.card)
    .borderRadius(OfficialTokens.metric.radiusCardVp)
    .constraintSize({ minHeight: 96 })
    .margin({ top: 17.7 })
    .alignItems(HorizontalAlign.Start)
  }

  /** One line into the week list; the export keeps the primary capsule at its side. */
  @Builder
  weekEntry() {
    Row({ space: AppTheme.spacing.s16 }) {
      Text('按周打开')
        .id('rings.week.open')
        .fontSize(OfficialTokens.type.s16)
        .fontWeight(FONT_WEIGHT.body)
        .fontColor(AppTheme.color.primary)
        .constraintSize({ minHeight: AppTheme.spacing.touch })
        .textAlign(TextAlign.Center)
        .padding({ left: 42.4 })
        .onClick(() => {
          if (this.sheetOpen()) {
            return;
          }
          this.openWeekSheet(null);
        })
      Blank()
      Text(this.exportLabel())
        .id('rings.export.open')
        .fontSize(OfficialTokens.type.s16)
        .fontWeight(FONT_WEIGHT.body)
        .fontColor(AppTheme.color.onPrimary)
        .width(152)
        .height(48)
        .borderRadius(OfficialTokens.metric.radiusControlVp)
        .backgroundColor(AppTheme.color.primary)
        .opacity(this.exportEnabled() ? 1 : 0.4)
        .textAlign(TextAlign.Center)
        .onClick(() => {
          this.runExport();
        })
    }
    .id('rings.actions')
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .margin({ top: 24 })
  }

  /** The picked week as one centred line under the actions. */
  @Builder
  weekLineRow() {
    if (this.picked !== null) {
      Text(`第 ${this.picked.week + 1} 周 · ${this.picked.count} 条痕迹`)
        .id('rings.week.line')
        .fontSize(OfficialTokens.font.bodyM)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')
        .textAlign(TextAlign.Center)
        .margin({ top: 10 })
    }
  }

  @Builder
  weekCaption() {
    Column({ space: AppTheme.spacing.s2 }) {
      Text(`${this.picked?.weekStart ?? ''} 那一周`)
        .id('rings_week_title')
        .fontSize(AppTheme.font.reading)
        .fontWeight(FONT_WEIGHT.reading)
        .fontColor(AppTheme.color.ink)
        .lineHeight(roleLineHeight('reading'))
        .width('100%')
      Text(this.weekLine())
        .id('rings_picked')
        .fontSize(AppTheme.font.reading)
        .fontWeight(FONT_WEIGHT.reading)
        .fontColor(AppTheme.color.inkQuiet)
        .lineHeight(roleLineHeight('count'))
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  private weekLine(): string {
    if (this.picked === null) {
      return '';
    }
    if (this.picked.count === 0) {
      return '没有记录，它仍然在圈上。';
    }
    const rest = this.picked.count - this.picked.sceneCount - this.picked.feltCount;
    const base = `共 ${this.picked.count} 条：现场 ${this.picked.sceneCount}、感受 ${this.picked.feltCount}`;
    return rest > 0 ? `${base}，其余是身体与行动。` : `${base}。`;
  }

  @Builder
  weekTraces() {
    Column() {
      ForEach(this.weekRows, (item: ExperienceMaterial) => {
        Text(item.text)
          .id(`rings_item_${item.id}`)
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.ink)
          .width('100%')
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .constraintSize({ minHeight: AppTheme.spacing.touch })
          .onClick(() => {
            if (this.navStack === null) {
              return;
            }
            this.closeSheet();
            const params: NoteDetailParams = { noteId: item.eventId };
            this.navStack.pushPathByName(ROUTES.NOTE_DETAIL, params);
          })
      }, (item: ExperienceMaterial) => item.id)
    }
    .width('100%')
  }

  @Builder
  moreSheet() {
    Column({ space: AppTheme.spacing.s16 }) {
      Text('更多')
        .fontSize(AppTheme.font.subtitle)
        .fontWeight(FONT_WEIGHT.subtitle)
        .lineHeight(LINE_HEIGHT.title)
        .fontColor(AppTheme.color.ink)
        .width('100%')
      Row({ space: AppTheme.spacing.s8 }) {
        TextButton({
          label: '上一年',
          buttonId: 'rings.prev',
          onTap: () => {
            this.shiftYear(-1);
          }
        })
        Text(`${this.year}`)
          .id('rings.year')
          .fontSize(AppTheme.font.reading)
          .fontWeight(FONT_WEIGHT.reading)
          .fontColor(AppTheme.color.ink)
          .lineHeight(roleLineHeight('reading'))
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
        TextButton({
          label: '下一年',
          buttonId: 'rings.next',
          disabled: !this.canShiftNext(),
          onTap: () => {
            this.shiftYear(1);
          }
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      Row({ space: AppTheme.spacing.s8 }) {
        Text(this.exportLabel())
          .id('rings.export')
          .fontSize(AppTheme.font.body)
          .fontWeight(FONT_WEIGHT.body)
          .fontColor(this.exportEnabled() ? AppTheme.color.ink : AppTheme.color.inkFaint)
          .layoutWeight(1)
          .constraintSize({ minHeight: AppTheme.spacing.touch })
          .onClick(() => {
            this.runExport();
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      if (this.exportBlockedReason().length > 0) {
        Text(this.exportBlockedReason())
          .fontSize(AppTheme.font.note)
          .lineHeight(LINE_HEIGHT.note)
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
          buttonId: 'rings.export.retry',
          onTap: () => {
            this.runExport();
          }
        })
      }
    }
    .id('rings.more.sheet')
    .width('100%')
    .height('100%')
    .padding(AppTheme.spacing.s16)
    .backgroundColor(sheetHex())
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  weekSheet() {
    Column({ space: AppTheme.spacing.s12 }) {
      Text('五十二周')
        .fontSize(AppTheme.font.subtitle)
        .fontWeight(FONT_WEIGHT.subtitle)
        .lineHeight(LINE_HEIGHT.title)
        .fontColor(AppTheme.color.ink)
        .width('100%')
      if (this.picked !== null) {
        Row() {
          TextButton({
            label: '全部周次',
            buttonId: 'rings.week.back',
            muted: true,
            onTap: () => {
              this.backToWeeks();
            }
          })
          Blank()
        }
        .width('100%')
      }
      if (this.picked === null) {
        List({ space: OfficialTokens.metric.gapSVp, initialIndex: this.restingWeek() }) {
          ForEach(this.figureData().rings, (ring: Ring) => {
            ListItem() {
              Column({ space: AppTheme.spacing.s2 }) {
                Text(`${ring.weekStart} · ${ring.count} 条`)
                  .fontSize(AppTheme.font.body)
                  .fontColor(AppTheme.color.ink)
                  .width('100%')
                Text(this.weekSummary(ring.week).length > 0 ? this.weekSummary(ring.week) : '没有记录')
                  .fontSize(AppTheme.font.note)
                  .lineHeight(LINE_HEIGHT.note)
                  .fontColor(AppTheme.color.inkQuiet)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
              }
              .id(`rings.week.row_${ring.week}`)
              .width('100%')
              .alignItems(HorizontalAlign.Start)
              .constraintSize({ minHeight: 56 })
              .justifyContent(FlexAlign.Center)
              .onClick(() => {
                this.chooseWeek(ring);
              })
            }
          }, (ring: Ring) => `${ring.week}`)
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      } else {
        Scroll() {
          Column({ space: AppTheme.spacing.s12 }) {
            this.weekCaption()
            this.weekTraces()
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
    }
    .id('rings.week.sheet')
    .width('100%')
    .height('100%')
    .padding(AppTheme.spacing.s16)
    .backgroundColor(sheetHex())
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  sheetBody() {
    if (this.sheetKind === 'more') {
      this.moreSheet()
    } else if (this.sheetKind === 'week') {
      this.weekSheet()
    }
  }

  @Builder
  body() {
    Scroll() {
      Column({ space: OfficialTokens.metric.gapVp }) {
        if (this.isLoading) {
          this.figureSkeleton()
        } else {
          this.figureBlock()
          if (this.loadFailed) {
            this.loadError()
          } else {
            Text(this.noticeText().length > 0 ? this.noticeText() :
              `${this.figureData().rings.length} 周 · 圈宽来自痕迹数量`)
              .id('rings_notice')
              .fontSize(OfficialTokens.font.bodyM)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .width('100%')
              .textAlign(TextAlign.Center)
          }
          this.sentenceBlock()
          this.weekEntry()
          this.weekLineRow()
          Text('图形只表达时间与分布，不表示等级')
            .id('rings.footnote')
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(LINE_HEIGHT.body)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
            .textAlign(TextAlign.Center)
            .margin({ top: 12 })
          if (this.exportError.length > 0) {
            Text(this.exportError)
              .id('rings.export.error')
              .fontSize(AppTheme.font.note)
              .lineHeight(roleLineHeight('note'))
              .fontColor(AppTheme.color.inkQuiet)
              .width('100%')
          }
        }
      }
      .width('100%')
      .padding({
        left: OfficialTokens.metric.contentInsetVp,
        right: OfficialTokens.metric.contentInsetVp,
        top: 24,
        bottom: 24
      })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
    .backgroundColor(Color.Transparent)
  }

  @Builder
  pageBody() {
    Stack() {
      this.body()
    }
    .width('100%')
    .height('100%')
    .bindSheet($$this.sheetVisible, this.sheetBody(), {
      height: this.sheetHeight(),
      dragBar: true,
      showClose: true,
      preferType: officialSheetType(this.getUIContext()),
      maskColor: OfficialTokens.color.mask,
      backgroundColor: sheetHex(),
      radius: {
        topLeft: AppTheme.radius.sheet,
        topRight: AppTheme.radius.sheet,
        bottomLeft: 0,
        bottomRight: 0
      }
    })
  }

  build() {
    AppDestination({
      route: 'year_rings',
      title: '年轮',
      content: () => {
        this.pageBody();
      },
      actionLabel: '更多',
      actionId: 'rings.more.entry',
      actionSymbol: $r('sys.symbol.more'),
      onAction: () => {
        this.openSheet('more');
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
      }
    })
  }
}
