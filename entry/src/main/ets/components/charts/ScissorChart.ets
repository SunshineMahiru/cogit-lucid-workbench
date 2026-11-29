import { AppTheme, canvasHex, offThemeChanged, onThemeChanged, THEME_FALLBACK } from '../../theme/AppTheme';
import { OfficialTokens } from '../../theme/OfficialTokens';
import { ScissorPoint } from '../../analysis/cost/CostLedger';

/**
 * Two self-rating lines over the same days. The widening space between them is the
 * long-term price of holding function up while pleasure falls; it is not a health reading.
 */
@ComponentV2
export struct ScissorChart {
  @Param points: ScissorPoint[] = [];
  @Param maxValue: number = 4;
  @Param plotHeight: number = 150;
  /** The host may move the health caveat onto the page below the chart. */
  @Param showNote: boolean = true;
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

  @Monitor('points')
  onPointsChanged(): void {
    this.draw();
  }

  private xAt(index: number, width: number): number {
    if (this.points.length <= 1) {
      return width / 2;
    }
    return index * width / (this.points.length - 1);
  }

  /** Each point is a trailing seven-day mean; the last point states how many days fed it. */
  private windowText(): string {
    if (this.points.length === 0) {
      return '两条线各取七日均值，还没有已评的日子。';
    }
    const last = this.points[this.points.length - 1];
    return `两条线各取七日均值。最近一点：功能 ${last.functionSamples} 天、愉悦 ${last.pleasureSamples} 天。`;
  }

  private yAt(value: number, height: number): number {
    const ratio = Math.min(1, Math.max(0, value / Math.max(1, this.maxValue)));
    return height - ratio * height;
  }

  private line(values: number[], color: ResourceColor, light: string, dark: string,
    width: number, height: number): void {
    if (values.length === 0) {
      return;
    }
    this.context.strokeStyle = canvasHex(color, this.getUIContext().getHostContext(), light, dark);
    this.context.lineWidth = 2;
    this.context.beginPath();
    for (let index = 0; index < values.length; index += 1) {
      const x = this.xAt(index, width);
      const y = this.yAt(values[index], height);
      if (index === 0) {
        this.context.moveTo(x, y);
      } else {
        this.context.lineTo(x, y);
      }
    }
    this.context.stroke();
  }

  /** The widening space between the two lines, filled with the strain wash before the lines. */
  private gapFill(functionValues: number[], pleasureValues: number[], width: number, height: number): void {
    if (functionValues.length < 2) {
      return;
    }
    this.context.fillStyle =
      canvasHex(AppTheme.color.strainWash, this.getUIContext().getHostContext(), THEME_FALLBACK.warning,
        THEME_FALLBACK.warningDark);
    this.context.beginPath();
    for (let index = 0; index < functionValues.length; index += 1) {
      const x = this.xAt(index, width);
      const y = this.yAt(functionValues[index], height);
      if (index === 0) {
        this.context.moveTo(x, y);
      } else {
        this.context.lineTo(x, y);
      }
    }
    for (let index = pleasureValues.length - 1; index >= 0; index -= 1) {
      this.context.lineTo(this.xAt(index, width), this.yAt(pleasureValues[index], height));
    }
    this.context.closePath();
    this.context.fill();
  }

  private draw(): void {
    const width = Math.max(40, this.canvasWidth - 8);
    const height = Math.max(40, this.plotHeight - 12);
    this.context.clearRect(0, 0, this.canvasWidth, this.plotHeight);
    if (this.points.length === 0) {
      return;
    }
    this.context.strokeStyle =
      canvasHex(OfficialTokens.color.divider, this.getUIContext().getHostContext(), THEME_FALLBACK.line,
        THEME_FALLBACK.lineDark);
    this.context.lineWidth = 1;
    this.context.beginPath();
    this.context.moveTo(0, height);
    this.context.lineTo(width, height);
    this.context.stroke();

    const functionValues: number[] = [];
    const pleasureValues: number[] = [];
    for (const point of this.points) {
      functionValues.push(point.functionScore);
      pleasureValues.push(point.pleasureScore);
    }
    this.gapFill(functionValues, pleasureValues, width, height);
    this.line(functionValues, OfficialTokens.color.textPrimary, THEME_FALLBACK.text, THEME_FALLBACK.textDark,
      width, height);
    this.line(pleasureValues, OfficialTokens.color.textSecondary, THEME_FALLBACK.textSecondary,
      THEME_FALLBACK.textSecondaryDark, width, height);
  }

  build() {
    if (this.points.length === 0) {
      Text('还没有两天以上同时评过功能与愉悦的日子')
        .fontSize(OfficialTokens.font.bodyS)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')
        .padding({ top: OfficialTokens.size.gapM, bottom: OfficialTokens.size.gapM })
    } else {
      Column({ space: OfficialTokens.metric.gapSVp }) {
        Canvas(this.context)
          .id('limit.scissors.gap')
          .width('100%')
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
        Row({ space: OfficialTokens.metric.gapMVp }) {
          Row({ space: OfficialTokens.metric.gapSVp }) {
            Row().width(12).height(3).backgroundColor(OfficialTokens.color.textPrimary)
            Text('当下功能')
              .fontSize(OfficialTokens.font.bodyS)
              .fontColor(OfficialTokens.color.textTertiary)
          }
          Row({ space: OfficialTokens.metric.gapSVp }) {
            Row().width(12).height(3).backgroundColor(OfficialTokens.color.textSecondary)
            Text('自然愉悦')
              .fontSize(OfficialTokens.font.bodyS)
              .fontColor(OfficialTokens.color.textTertiary)
          }
        }
        .width('100%')
        Text(this.windowText())
          .id('scissor_window')
          .fontSize(OfficialTokens.font.bodyS)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
        if (this.showNote) {
          Text('这只描述本人记录的自评，不构成健康判断。')
            .fontSize(OfficialTokens.font.bodyS)
            .fontColor(OfficialTokens.color.textTertiary)
            .width('100%')
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }
}