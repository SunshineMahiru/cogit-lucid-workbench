/**
 * Shared breakpoints of the responsive layout. A window falls into one of four width bands and
 * each band fixes the grid column count, the split spans and where the root tab bar sits.
 */

/** The four width bands of the twelve-column grid. */
export type Breakpoint = 'xs' | 'sm' | 'md' | 'lg';

/** One column group's span across the four bands. */
export interface ColumnSpan {
  xs: number;
  sm: number;
  md: number;
  lg: number;
}

/** Left and right columns of a split screen, left first. */
export interface SplitSpans {
  left: ColumnSpan;
  right: ColumnSpan;
}

/** Screens with a split layout; tracks is the four-track detail body, trace the timeline. */
export type SplitScreen = 'limit' | 'mine' | 'tracks' | 'trace';

/** GridRow breakpoints; the four bands start at 320, 600 and 840 vp. */
export const GRID_BREAKPOINTS: string[] = ['320vp', '600vp', '840vp'];

/** Width in vp where the eight-column band starts. */
export const MD_MIN_VP = 600;

/** Width in vp where the twelve-column band and the side tabs start. */
export const LG_MIN_VP = 840;

/** Width band of a window; 359 is small, 600 is medium, 840 is large. */
export function breakpointFor(widthVp: number): Breakpoint {
  if (widthVp >= LG_MIN_VP) {
    return 'lg';
  }
  if (widthVp >= MD_MIN_VP) {
    return 'md';
  }
  if (widthVp >= 320) {
    return 'sm';
  }
  return 'xs';
}

/** Column count of a width band; four below 600, eight to 839, twelve from 840. */
export function gridColumnsFor(bp: Breakpoint): number {
  if (bp === 'lg') {
    return 12;
  }
  if (bp === 'md') {
    return 8;
  }
  return 4;
}

/** Where the root tab bar sits; the side placement starts at 840 vp. */
export function navPlacementFor(widthVp: number): 'bottom' | 'side' {
  return widthVp >= LG_MIN_VP ? 'side' : 'bottom';
}

/** Split layouts start with the eight-column band. */
export function isSplitWindow(bp: Breakpoint): boolean {
  return bp === 'md' || bp === 'lg';
}

/**
 * How long a root page may stay empty before its loading bars appear: 350 ms on a phone-width
 * window and 400 ms from the medium band on, where reads take longer.
 */
export function loadingDelayFor(wide: boolean): number {
  return wide ? 400 : 350;
}

/**
 * Bottom inset a root scroll keeps so its last row clears the floating tab bar and the gesture
 * bar: the 57 vp capsule plus 16 vp above and below. Side navigation needs no inset.
 */
export function floatingTabInset(widthVp: number): number {
  return widthVp >= LG_MIN_VP ? 0 : 89;
}

/** Grid spans of a split screen; phones stack every column at full twelve. */
export function splitSpansFor(screen: 'tracks'): ColumnSpan;
export function splitSpansFor(screen: 'trace'): SplitSpans;
export function splitSpansFor(screen: 'limit' | 'mine'): SplitSpans;
export function splitSpansFor(screen: SplitScreen): SplitSpans | ColumnSpan {
  if (screen === 'tracks') {
    return { xs: 12, sm: 12, md: 6, lg: 6 };
  }
  if (screen === 'trace') {
    return {
      left: { xs: 12, sm: 12, md: 12, lg: 5 },
      right: { xs: 12, sm: 12, md: 12, lg: 7 }
    };
  }
  return {
    left: { xs: 12, sm: 12, md: 5, lg: 5 },
    right: { xs: 12, sm: 12, md: 7, lg: 7 }
  };
}

/** Wide windows open the row beside the timeline; narrow windows keep the detail page push. */
export function traceRowAction(widthVp: number): 'push' | 'inline' {
  return widthVp >= LG_MIN_VP ? 'inline' : 'push';
}

/** The four tracks a trace detail face shows; the explanation track stays absent by default. */
export function traceFaceTracks(): string[] {
  return ['scene', 'feeling', 'body', 'existing_action'];
}

/** The one key that keeps the complete detail reachable from the side face. */
export function traceFaceOpenLabel(): string {
  return '打开完整详情';
}

/** Widest a reading column may grow on a wide window, in vp. */
export function contentMaxWidth(): number {
  return 640;
}