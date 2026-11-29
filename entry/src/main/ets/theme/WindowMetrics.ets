import { Breakpoint } from './Breakpoints';

/**
 * Live width band of the window that owns the given context. The platform reports its own
 * breakpoint enum; the numeric bands and the behaviour each band implies stay in
 * `Breakpoints.ts`, so this module only names the current band.
 */

/** Width band of the window, folded onto the four bands the layout uses. */
export function windowBand(context: UIContext): Breakpoint {
  const band = context.getWindowWidthBreakpoint();
  if (band === WidthBreakpoint.WIDTH_LG || band === WidthBreakpoint.WIDTH_XL) {
    return 'lg';
  }
  if (band === WidthBreakpoint.WIDTH_MD) {
    return 'md';
  }
  return band === WidthBreakpoint.WIDTH_SM ? 'sm' : 'xs';
}

/** True from the medium band on. */
export function wideWindow(context: UIContext): boolean {
  const band = windowBand(context);
  return band === 'md' || band === 'lg';
}
