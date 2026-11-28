import { ScatterBucket } from './ChartModels';
import { AppTheme, canvasHex, offThemeChanged, onThemeChanged, THEME_FALLBACK } from '../../theme/AppTheme';

/** Reliability diagram on Canvas: predicted rate against observed rate, with the diagonal as reference. */
@ComponentV2
export struct CalibrationScatter {
  @Param buckets: ScatterBucket[] = [];
  @Param minSamples: number = 5;
  @Param plotHeight: number = 170;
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

  @Monitor('buckets')
  onBucketsChanged(): void {
    this.draw();
  }

  private visible(): ScatterBucket[] {
    return this.buckets.filter((item: ScatterBucket): boolean => item.samples >= this.minSamples);
  }

  private draw(): void {
    const left = 36;
    const top = 8;
    const width = Math.max(40, this.canvasWidth - left - 8);
    const height = Math.max(40, this.plotHeight - top - 20);
    this.context.clearRect(0, 0, this.canvasWidth, this.plotHeight);
    const context = this.getUIContext().getHostContext();

    this.context.strokeStyle = canvasHex(AppTheme.color.heatEmpty, context, THEME_FALLBACK.line, THEME_FALLBACK.lineDark);
    this.context.lineWidth = 1;
    this.context.beginPath();
    this.context.moveTo(left, top);
    this.context.lineTo(left, top + height);
    this.context.lineTo(left + width, top + height);
    this.context.stroke();

    this.context.strokeStyle =
      canvasHex(AppTheme.color.borderSelected, context, THEME_FALLBACK.brand, THEME_FALLBACK.brandDark);
    this.context.beginPath();
    this.context.moveTo(left, top + height);
    this.context.lineTo(left + width, top);
    this.context.stroke();

    this.context.fillStyle = canvasHex(AppTheme.color.ink, context, THEME_FALLBACK.text, THEME_FALLBACK.textDark);
    for (const bucket of this.visible()) {
      const x = left + Math.min(1, Math.max(0, bucket.predicted)) * width;
      const y = top + (1 - Math.min(1, Math.max(0, bucket.actual))) * height;
      const radius = 3 + Math.min(4, bucket.samples / 10);
      this.context.beginPath();
      this.context.arc(x, y, radius, 0, Math.PI * 2);
      this.context.fill();
    }
  }

  build() {
    if (this.visible().length === 0) {
      Text('样本不足，暂不绘图')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.textSecondaryStrong)
        .width('100%')
        .padding({ top: AppTheme.spacing.s16, bottom: AppTheme.spacing.s16 })
    } else {
      Column({ space: AppTheme.spacing.s4 }) {
        Row() {
          Column() {
            Text('100%')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
            Blank().layoutWeight(1)
            Text('0')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
          }
          .width(36)
          .height(this.plotHeight)
          .alignItems(HorizontalAlign.Start)

          Canvas(this.context)
            .layoutWeight(1)
            .height(this.plotHeight)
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

        Row() {
          Blank().width(36)
          Text('预测概率 0 → 100%')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .layoutWeight(1)
        }
        .width('100%')

        ForEach(this.visible(), (bucket: ScatterBucket) => {
          Row({ space: AppTheme.spacing.s6 }) {
            Text(bucket.label)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textSecondary)
              .layoutWeight(1)
            Text(`预测 ${Math.round(bucket.predicted * 100)}% · 实际 ${Math.round(bucket.actual * 100)}% · n=${bucket.samples}`)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
          }
          .width('100%')
        }, (bucket: ScatterBucket) => `${bucket.label}_${bucket.samples}`)

        Text('点落在对角线上说明概率与实际频率一致；点径按样本量放大。')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
      .width('100%')
    }
  }
}