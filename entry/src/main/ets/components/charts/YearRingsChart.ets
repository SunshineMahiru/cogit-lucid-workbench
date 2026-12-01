import { AppTheme, canvasHex, isDarkMode, offThemeChanged, onThemeChanged, THEME_FALLBACK } from '../../theme/AppTheme';
import { Ring, YearRings } from '../../analysis/note/Rings';

const BASE_SIZE = 280;
const INNER_SHARE = 12 / BASE_SIZE;
const EDGE_SHARE = 8 / BASE_SIZE;

/**
 * A year drawn as concentric rings. Width comes from how much was recorded, the grain
 * from the mix of scene and feeling; an empty week is a pale narrow circle, still there.
 */
@ComponentV2
export struct YearRingsChart {
  @Param data: YearRings | null = null;
  @Param idPrefix: string = 'rings';
  /** Drawn size in vp; strokes scale with it so a thumbnail keeps the same grain. */
  @Param diameter: number = BASE_SIZE;
  /** Week index drawn again in brand as the current choice; -1 draws none. */
  @Param selectedWeek: number = -1;
  @Event onPick: (ring: Ring) => void = () => {
  };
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

  @Monitor('data', 'diameter')
  onDataChange(): void {
    this.draw();
  }

  @Monitor('selectedWeek')
  onSelectionChange(): void {
    this.draw();
  }

  private centre(): number {
    return this.diameter / 2;
  }

  private radiusOf(index: number, total: number): number {
    const inner = this.diameter * INNER_SHARE;
    if (total <= 1) {
      return inner;
    }
    const outer = this.centre() - this.diameter * EDGE_SHARE;
    return inner + (outer - inner) * (index / (total - 1));
  }

  private draw(): void {
    this.context.clearRect(0, 0, this.diameter, this.diameter);
    if (this.data === null) {
      return;
    }
    const scale = this.diameter / BASE_SIZE;
    const rings = this.data.rings;
    const maxCount = Math.max(1, this.data.maxCount);
    for (let index = 0; index < rings.length; index += 1) {
      const ring = rings[index];
      this.context.beginPath();
      this.context.lineWidth = (ring.count === 0 ? ring.width : Math.min(ring.width, 3)) * scale;
      if (ring.count === 0) {
        // The divider token carries alpha; a canvas stroke takes six digits, so the pale line
        // role paints the empty week instead of an opaque near-black.
        this.context.strokeStyle = isDarkMode() ? THEME_FALLBACK.lineDark : THEME_FALLBACK.line;
        this.context.setLineDash([]);
        // At thumbnail size the empty weeks sit under a vp apart; fading them keeps the
        // recorded weeks readable while every week stays on the ring.
        this.context.globalAlpha = Math.max(0.35, scale);
      } else {
        // Recorded weeks stay solid; the count only deepens the blue, so the year reads as one
        // graduated figure rather than a mix of dashed and solid lines.
        this.context.globalAlpha = 0.45 + 0.55 * (ring.count / maxCount);
        this.context.strokeStyle = canvasHex(AppTheme.color.primary, this.getUIContext().getHostContext(),
          THEME_FALLBACK.brand, THEME_FALLBACK.brandDark);
        this.context.setLineDash([]);
      }
      this.context.arc(this.centre(), this.centre(), this.radiusOf(index, rings.length), 0, Math.PI * 2);
      this.context.stroke();
    }
    this.context.setLineDash([]);
    this.context.globalAlpha = 1;
    this.drawSelection(rings, scale);
  }

  /** The chosen week sits solid on top of its own ring; nothing moves or pulses. */
  private drawSelection(rings: Ring[], scale: number): void {
    if (this.selectedWeek < 0 || this.selectedWeek >= rings.length) {
      return;
    }
    const chosen = rings[this.selectedWeek];
    this.context.beginPath();
    this.context.strokeStyle = canvasHex(AppTheme.color.primary, this.getUIContext().getHostContext(),
      THEME_FALLBACK.brand, THEME_FALLBACK.brandDark);
    this.context.globalAlpha = 1;
    this.context.lineWidth = Math.max(chosen.width * scale, 2 * scale);
    this.context.arc(this.centre(), this.centre(), this.radiusOf(chosen.week, rings.length), 0, Math.PI * 2);
    this.context.stroke();
  }

  /** Tapping picks the ring whose radius is closest to the touch. */
  private pick(x: number, y: number): void {
    if (this.data === null) {
      return;
    }
    const distance = Math.sqrt((x - this.centre()) * (x - this.centre())
      + (y - this.centre()) * (y - this.centre()));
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
      .width(this.diameter)
      .height(this.diameter)
      .onReady(() => {
        this.draw();
      })
      .onClick((event: ClickEvent) => {
        this.pick(event.x, event.y);
      })
  }
}