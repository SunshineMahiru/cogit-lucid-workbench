import { AppTheme } from '../../theme/AppTheme';
import { Ring, YearRings } from '../../analysis/note/Rings';

const SIZE = 280;
const CENTRE = SIZE / 2;
const INNER = 12;
const OUTER = CENTRE - 8;

/**
 * A year drawn as concentric rings. Width comes from how much was recorded, the grain
 * from the mix of scene and feeling; an empty week is a pale narrow circle, still there.
 */
@ComponentV2
export struct YearRingsChart {
  @Param data: YearRings | null = null;
  @Param idPrefix: string = 'rings';
  @Event onPick: (ring: Ring) => void = () => {
  };
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private context: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);

  @Monitor('data')
  onDataChange(): void {
    this.draw();
  }

  private radiusOf(index: number, total: number): number {
    if (total <= 1) {
      return INNER;
    }
    return INNER + (OUTER - INNER) * (index / (total - 1));
  }

  private draw(): void {
    this.context.clearRect(0, 0, SIZE, SIZE);
    if (this.data === null) {
      return;
    }
    const rings = this.data.rings;
    for (let index = 0; index < rings.length; index += 1) {
      const ring = rings[index];
      this.context.beginPath();
      this.context.lineWidth = ring.width;
      if (ring.count === 0) {
        this.context.strokeStyle = AppTheme.color.primaryDisabled;
        this.context.setLineDash([]);
      } else {
        this.context.strokeStyle = AppTheme.color.borderSelected;
        // More scene than feeling reads as a solid grain; more feeling leaves gaps.
        const gap = Math.round((1 - ring.density) * 6);
        this.context.setLineDash(gap <= 0 ? [] : [4, gap]);
      }
      this.context.arc(CENTRE, CENTRE, this.radiusOf(index, rings.length), 0, Math.PI * 2);
      this.context.stroke();
    }
    this.context.setLineDash([]);
  }

  /** Tapping picks the ring whose radius is closest to the touch. */
  private pick(x: number, y: number): void {
    if (this.data === null) {
      return;
    }
    const distance = Math.sqrt((x - CENTRE) * (x - CENTRE) + (y - CENTRE) * (y - CENTRE));
    const rings = this.data.rings;
    let best = 0;
    let bestGap = Number.MAX_VALUE;
    for (let index = 0; index < rings.length; index += 1) {
      const gap = Math.abs(this.radiusOf(index, rings.length) - distance);
      if (gap < bestGap) {
        bestGap = gap;
        best = index;
      }
    }
    this.onPick(rings[best]);
  }

  build() {
    Canvas(this.context)
      .id(this.idPrefix)
      .width(SIZE)
      .height(SIZE)
      .onReady(() => {
        this.draw();
      })
      .onClick((event: ClickEvent) => {
        this.pick(event.x, event.y);
      })
  }
}