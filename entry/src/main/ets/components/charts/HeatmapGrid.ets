import { HeatmapData } from './ChartModels';
import { AppTheme, canvasHex, offThemeChanged, onThemeChanged, THEME_FALLBACK } from '../../theme/AppTheme';

/** Calendar-style grid drawn on Canvas; the only chart type mpchart does not cover. */
@ComponentV2
export struct HeatmapGrid {
  @Param data: HeatmapData = { rows: [], columns: [], cells: [], legend: '' };
  @Param maxValue: number = 1;
  @Param gridHeight: number = 150;
  @Param showColumnLabels: boolean = true;
  @Local canvasWidth: number = 320;
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private context: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private themeListener: (() => void) | null = null;

  aboutToAppear(): void {
    this.themeListener = () => {
      this.draw();
    };
    onThemeChanged(this.themeListener);
  }

  aboutToDisappear(): void {
    if (this.themeListener !== null) {
      offThemeChanged(this.themeListener);
      this.themeListener = null;
    }
  }

  @Monitor('data')
  onDataChanged(): void {
    this.draw();
  }

  /** Canvas fill needs a hex value, so each shade resolves with its official fallback. */
  private colorFor(value: number): string {
    const context = this.getUIContext().getHostContext();
    if (value <= 0) {
      return canvasHex(AppTheme.color.heatEmpty, context, THEME_FALLBACK.line, THEME_FALLBACK.lineDark);
    }
    const ratio = Math.min(1, value / Math.max(1, this.maxValue));
    if (ratio <= 0.34) {
      return canvasHex(AppTheme.color.heatLow, context, THEME_FALLBACK.line, THEME_FALLBACK.lineDark);
    }
    if (ratio <= 0.67) {
      return canvasHex(AppTheme.color.heatMid, context, THEME_FALLBACK.textSecondary, THEME_FALLBACK.textSecondaryDark);
    }
    return canvasHex(AppTheme.color.heatHigh, context, THEME_FALLBACK.brand, THEME_FALLBACK.brandDark);
  }

  private draw(): void {
    if (this.data.rows.length === 0 || this.data.columns.length === 0) {
      return;
    }
    const width = this.canvasWidth;
    const height = this.gridHeight;
    const gap = 2;
    const cellWidth = (width - gap * (this.data.columns.length - 1)) / this.data.columns.length;
    const cellHeight = (height - gap * (this.data.rows.length - 1)) / this.data.rows.length;
    this.context.clearRect(0, 0, width, height);
    for (const cell of this.data.cells) {
      if (cell.row < 0 || cell.row >= this.data.rows.length ||
        cell.column < 0 || cell.column >= this.data.columns.length) {
        continue;
      }
      this.context.fillStyle = this.colorFor(cell.value);
      this.context.fillRect(cell.column * (cellWidth + gap), cell.row * (cellHeight + gap), cellWidth, cellHeight);
    }
  }

  build() {
    if (this.data.rows.length === 0) {
      Text('数据不足，暂不绘图')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.textSecondaryStrong)
        .width('100%')
        .padding({ top: AppTheme.spacing.s16, bottom: AppTheme.spacing.s16 })
    } else {
      Column({ space: 4 }) {
        Row({ space: 4 }) {
          Column() {
            ForEach(this.data.rows, (label: string) => {
              Text(label)
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.textSecondaryStrong)
                .textAlign(TextAlign.Center)
                .layoutWeight(1)
            }, (label: string) => label)
          }
          .width(16)
          .height(this.gridHeight)

          Canvas(this.context)
            .layoutWeight(1)
            .height(this.gridHeight)
            .onReady(() => {
              this.draw();
            })
            .onAreaChange((oldValue: Area, newValue: Area) => {
              const next = Number(newValue.width);
              if (!Number.isNaN(next) && next > 0) {
                this.canvasWidth = next;
                this.draw();
              }
            })
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)

        if (this.showColumnLabels) {
          Row() {
            Blank().width(20)
            ForEach(this.data.columns, (label: string) => {
              Text(label)
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.textSecondaryStrong)
                .textAlign(TextAlign.Center)
                .layoutWeight(1)
            }, (label: string) => label)
          }
          .width('100%')
        }
        Row({ space: 10 }) {
          Text(this.data.legend)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondaryStrong)
            .layoutWeight(1)
          Row({ space: 3 }) {
            Text('少').fontSize(AppTheme.font.caption).fontColor(AppTheme.color.textSecondaryStrong)
            Row().width(9).height(9).backgroundColor(AppTheme.color.heatEmpty).borderRadius(AppTheme.radius.none)
            Row().width(9).height(9).backgroundColor(AppTheme.color.heatLow).borderRadius(AppTheme.radius.none)
            Row().width(9).height(9).backgroundColor(AppTheme.color.heatMid).borderRadius(AppTheme.radius.none)
            Row().width(9).height(9).backgroundColor(AppTheme.color.heatHigh).borderRadius(AppTheme.radius.none)
            Text('多').fontSize(AppTheme.font.caption).fontColor(AppTheme.color.textSecondaryStrong)
          }
        }
        .width('100%')
      }
      .width('100%')
    }
  }
}
