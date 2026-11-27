/**
 * The contrast rules of the token plan, stated on token names rather than on resolved colours.
 * A rule such as "no faint ink on the strain wash" becomes a call a page or a test can make
 * before anything is drawn. Values come from the same mixes the theme applies at runtime; the
 * system-backed surfaces fall back to the plan's light and dark literals when nothing resolves.
 */
import { DARK_BODY_CONTRAST, MIN_BODY_CONTRAST, compositeText, contrastRatio, mixHex } from './Contrast';
import {
  DARK_INK, DARK_INK_FAINT, DARK_INK_QUIET, DARK_STRAIN, HATCH_RATIO,
  LIGHT_INK, LIGHT_INK_FAINT, LIGHT_INK_QUIET, LIGHT_STRAIN, STRAIN_WASH_RATIO
} from './ClaimInkSpec';

/** Every colour a contrast rule may name. */
export type InkKey =
  'ink' | 'inkQuiet' | 'inkFaint' | 'hatch' | 'strain' | 'strainWash' | 'page' | 'surface' | 'hairline';

/** Light literals of the three system-backed surfaces, from the frozen plan. */
export const LIGHT_PAGE_HEX = '#F1F3F5';
export const LIGHT_SURFACE_HEX = '#FFFFFF';
export const LIGHT_HAIRLINE_HEX = '#D8DEE6';

/** Dark literals of the same three surfaces. */
export const DARK_PAGE_HEX = '#191A1C';
export const DARK_SURFACE_HEX = '#202224';
export const DARK_HAIRLINE_HEX = '#2E3238';

/**
 * The hex a token resolves to in one mode, derived exactly as the theme derives it. Quiet and
 * faint ink carry alpha, so they are flattened onto the page before any ratio is measured.
 */
export function tokenHex(key: InkKey, dark: boolean = false): string {
  const ink = dark ? DARK_INK : LIGHT_INK;
  const page = dark ? DARK_PAGE_HEX : LIGHT_PAGE_HEX;
  const surface = dark ? DARK_SURFACE_HEX : LIGHT_SURFACE_HEX;
  const strain = dark ? DARK_STRAIN : LIGHT_STRAIN;
  const hex: Record<InkKey, string> = {
    ink: ink,
    inkQuiet: compositeText(dark ? DARK_INK_QUIET : LIGHT_INK_QUIET, page),
    inkFaint: compositeText(dark ? DARK_INK_FAINT : LIGHT_INK_FAINT, page),
    hatch: mixHex(ink, page, HATCH_RATIO),
    strain: strain,
    strainWash: mixHex(strain, surface, STRAIN_WASH_RATIO),
    page: page,
    surface: surface,
    hairline: dark ? DARK_HAIRLINE_HEX : LIGHT_HAIRLINE_HEX
  };
  return hex[key];
}

/** Contrast ratio between two named tokens in one mode. */
export function contrastOf(fgKey: InkKey, bgKey: InkKey, dark: boolean = false): number {
  return contrastRatio(tokenHex(fgKey, dark), tokenHex(bgKey, dark));
}

/**
 * True when the foreground may carry body text on that background: 4.5:1 in light, 5.0:1 in
 * dark. Anything below is decoration, never meaning.
 */
export function readableOn(fgKey: InkKey, bgKey: InkKey, dark: boolean = false): boolean {
  return contrastOf(fgKey, bgKey, dark) >= (dark ? DARK_BODY_CONTRAST : MIN_BODY_CONTRAST);
}
