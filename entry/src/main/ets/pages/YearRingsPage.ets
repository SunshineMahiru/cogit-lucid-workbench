import { AppTheme, FONT_WEIGHT, LINE_HEIGHT, sheetHex } from '../theme/AppTheme';
import { roleLineHeight } from '../theme/SurfaceSpec';
import { AppDestination } from '../components/AppDestination';
import { TextButton } from '../components/TextButton';
import { showFeedback } from '../components/Feedback';
import { YearRingsChart } from '../components/charts/YearRingsChart';
import { DbHelper } from '../db/DbHelper';
import { ExperienceMaterialDao } from '../db/dao/ExperienceMaterialDao';
import { Ring, RINGS_CANNOT_SAY, YearRings, buildRings, materialsInWeek, ringsNotice } from '../analysis/note/Rings';
import { ExperienceMaterial } from '../model/ExperienceMaterial';
import { NoteDetailParams } from '../navigation/RouteParams';
import { ROUTES } from '../navigation/Routes';
import { ringsExportFileName, ringsExportState } from '../export/RingsExport';
import { saveExportBytesToUser } from '../export/ExportFileWriter';
import { componentSnapshot } from '@kit.ArkUI';
import { image } from '@kit.ImageKit';
import { BusinessError } from '@kit.BasicServicesKit';

const READ_ERROR_TEXT = '这一年的纹理没有读出来。';

/**
 * The shape a year of traces grew into; nothing here rates it. The year sits at the centre,
 * the selected week is read below the figure, and the figure itself may leave the device as an
 * image with the same access rules as any other export.
 */
@ComponentV2
export struct YearRingsPage {
  @Local data: YearRings | null = null;
  @Local year: number = new Date().getFullYear();
  @Local picked: Ring | null = null;
  @Local weekRows: ExperienceMaterial[] = [];
  @Local isLoading: boolean = true;
  @Local readError: string = '';
  @Local weeksVisible: boolean = false;
  @Local exporting: boolean = false;
  @Local exportError: string = '';
  /** Side of the square figure; set from the measured content width. */
  @Local diameter: number = 280;
  private yearMaterials: ExperienceMaterial[] = [];
  private navStack: NavPathStack | null = null;

  aboutToAppear(): void {
    this.load();
  }

  private async load(): Promise<void> {
    this.isLoading = true;
    this.readError = '';
    this.exportError = '';
    this.yearMaterials = [];
    // Fifty-two empty rings stand in at final size while the year is being read.
    this.data = buildRings([], this.year);
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.isLoading = false;
      return;
    }
    try {
      const store = await DbHelper.init(hostContext);
      const materials = await new ExperienceMaterialDao(store).queryYear(this.year);
      this.yearMaterials = materials;
      this.data = buildRings(materials, this.year);
    } catch (error) {
      this.readError = READ_ERROR_TEXT;
      this.data = buildRings([], this.year);
    } finally {
      this.isLoading = false;
    }
  }

  private async shiftYear(delta: number): Promise<void> {
    this.year += delta;
    this.picked = null;
    this.weekRows = [];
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
    this.weeksVisible = false;
  }

  private weekTitle(): string {
    return this.picked === null ? `${this.year} 年` : `${this.picked.weekStart} 那一周`;
  }

  private weekLine(): string {
    if (this.picked !== null) {
      if (this.picked.count === 0) {
        return '没有记录，它仍然在圈上。';
      }
      return `共 ${this.picked.count} 条：现场 ${this.picked.sceneCount}、感受 ${this.picked.feltCount}。`;
    }
    if (this.isLoading) {
      return '正在读这一年的痕迹。';
    }
    if (this.readError.length > 0) {
      return '这一年的条数没有读出来。';
    }
    const data = this.figureData();
    return `${data.total} 条痕迹，分布在 ${data.rings.length} 圈上。`;
  }

  /** The empty-year line; hidden while reading or when the read failed. */
  private noticeText(): string {
    if (this.isLoading || this.readError.length > 0) {
      return '';
    }
    return ringsNotice(this.figureData());
  }

  private exportEnabled(): boolean {
    return !this.isLoading && this.readError.length === 0 && !this.exporting;
  }

  private exportLabel(): string {
    return this.exporting ? '导出中' : '导出这一年';
  }

  /** Why the export cannot run right now; empty means it can. */
  private exportBlockedReason(): string {
    if (this.isLoading) {
      return '年轮还在读取，读完才能导出。';
    }
    if (this.readError.length > 0) {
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

  @Builder
  yearChoice() {
    Row({ space: AppTheme.spacing.s8 }) {
      TextButton({
        label: '上一年',
        buttonId: 'rings_prev_year',
        onTap: () => {
          this.shiftYear(-1);
        }
      })
      Text(`${this.year}`)
        .fontSize(AppTheme.font.reading)
        .fontWeight(FONT_WEIGHT.reading)
        .fontColor(AppTheme.color.inkQuiet)
        .lineHeight(roleLineHeight('count'))
      TextButton({
        label: '下一年',
        buttonId: 'rings_next_year',
        onTap: () => {
          this.shiftYear(1);
        }
      })
    }
    .width('100%')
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
            this.chooseWeek(ring);
          }
        })
        Text(`${this.year}`)
          .id('rings_year')
          .fontSize(AppTheme.font.display)
          .fontWeight(FONT_WEIGHT.display)
          .fontColor(AppTheme.color.primary)
          .lineHeight(LINE_HEIGHT.display)
      }
      .id('rings_figure')
      .width(this.diameter)
      .height(this.diameter)
    }
    .width('100%')
    .margin({ top: AppTheme.spacing.s16 })
    .onAreaChange((oldValue: Area, newValue: Area) => {
      const next = Number(newValue.width);
      if (!Number.isNaN(next) && next > 0 && Math.abs(next - this.diameter) > 1) {
        this.diameter = next;
      }
    })
  }

  @Builder
  readFailure() {
    if (this.readError.length > 0) {
      Column({ space: AppTheme.spacing.s8 }) {
        Text(this.readError)
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.ink)
          .width('100%')
          .margin({ top: AppTheme.spacing.s16 })
        TextButton({
          label: '重试',
          buttonId: 'rings_retry',
          onTap: () => {
            this.load();
          }
        })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  weekCaption() {
    Column({ space: AppTheme.spacing.s2 }) {
      Text(this.weekTitle())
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
    .margin({ top: AppTheme.spacing.s16 })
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
            if (this.navStack !== null) {
              const params: NoteDetailParams = { noteId: item.eventId };
              this.navStack.pushPathByName(ROUTES.NOTE_DETAIL, params);
            }
          })
      }, (item: ExperienceMaterial) => item.id)
    }
    .width('100%')
    .margin({ top: AppTheme.spacing.s8 })
  }

  @Builder
  actions() {
    Column({ space: AppTheme.spacing.s8 }) {
      Text('按周打开')
        .id('rings_weeks_open')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.ink)
        .height(AppTheme.spacing.touch)
        .width('100%')
        .textAlign(TextAlign.Center)
        .border({ width: 1, color: AppTheme.color.border })
        .borderRadius(AppTheme.radius.control)
        .onClick(() => {
          this.weeksVisible = true;
        })
      Text(this.exportLabel())
        .id('rings_export')
        .fontSize(AppTheme.font.reading)
        .fontWeight(FONT_WEIGHT.reading)
        .fontColor(this.exportEnabled() ? sheetHex() : AppTheme.color.inkFaint)
        .backgroundColor(this.exportEnabled() ? AppTheme.color.ink : AppTheme.color.page)
        .height(AppTheme.spacing.touch)
        .width('100%')
        .borderRadius(AppTheme.radius.control)
        .textAlign(TextAlign.Center)
        .enabled(this.exportEnabled())
        .onClick(() => {
          this.runExport();
        })
        .gesture(LongPressGesture({ duration: 500 })
          .onAction(() => {
            this.runExport();
          }))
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
          buttonId: 'rings_export_retry',
          onTap: () => {
            this.runExport();
          }
        })
      }
    }
    .width('100%')
    .margin({ top: AppTheme.spacing.s16 })
  }

  /** Fifty-two week rows; a row and a ring pick the same week. */
  @Builder
  weekSheet() {
    Column({ space: AppTheme.spacing.s8 }) {
      Text('五十二周')
        .fontSize(AppTheme.font.reading)
        .fontWeight(FONT_WEIGHT.reading)
        .fontColor(AppTheme.color.ink)
        .lineHeight(roleLineHeight('reading'))
        .width('100%')
      List() {
        ForEach(this.figureData().rings, (ring: Ring) => {
          ListItem() {
            Row() {
              Text(`${ring.weekStart} · ${ring.count} 条`)
                .fontSize(AppTheme.font.body)
                .fontColor(AppTheme.color.ink)
            }
            .id(`rings_week_${ring.week}`)
            .width('100%')
            .height(AppTheme.spacing.touch)
            .onClick(() => {
              this.chooseWeek(ring);
            })
          }
        }, (ring: Ring) => `${ring.week}`)
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .padding(AppTheme.spacing.s16)
    .backgroundColor(sheetHex())
    .borderRadius({ topLeft: AppTheme.radius.sheet, topRight: AppTheme.radius.sheet })
  }

  @Builder
  body() {
    Scroll() {
      Column() {
        this.yearChoice()
        Text('中心是年初，最外是当下。圈宽由那一周写了多少长成，纹理由现场与感受的比例决定。')
          .fontSize(AppTheme.font.note)
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
          .margin({ top: AppTheme.spacing.s8 })
        this.figureBlock()
        if (this.noticeText().length > 0) {
          Text(this.noticeText())
            .id('rings_notice')
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.inkQuiet)
            .width('100%')
            .margin({ top: AppTheme.spacing.s16 })
        }
        this.readFailure()
        this.weekCaption()
        this.weekTraces()
        this.actions()
        Text(RINGS_CANNOT_SAY.map((line: string) => `· ${line}`).join('\n'))
          .fontSize(AppTheme.font.note)
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
          .margin({ top: AppTheme.spacing.s16 })
      }
      .width('100%')
      .padding(AppTheme.spacing.page)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .bindSheet($$this.weeksVisible, this.weekSheet(), {
      height: SheetSize.LARGE,
      dragBar: true,
      backgroundColor: sheetHex()
    })
  }

  build() {
    AppDestination({
      route: 'year_rings',
      title: '年轮',
      content: () => {
        this.body();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
      }
    })
  }
}
