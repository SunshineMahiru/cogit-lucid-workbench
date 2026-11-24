import { MIN_BODY_CONTRAST, contrastRatio, isHexColor, mixHex } from './Contrast';

/** Surfaces the derived brand colour has to stay readable on, per mode. */
const LIGHT_SURFACE = '#FFFFFF';
const DARK_SURFACE = '#1A1A1A';
const INK = '#10233A';
const PAPER = '#FFFFFF';

export interface BrandPalette {
  /** The colour the author picked, kept as written. */
  brand: string;
  /** Primary adjusted until body text on the surface clears the minimum ratio. */
  primary: string;
  /** A deeper step for emphasis and selected labels. */
  primaryDeep: string;
  /** Label colour drawn on the primary fill. */
  onPrimary: string;
  /** Fill used when an action is unavailable. */
  primaryDisabled: string;
  /** Border drawn around a selected control. */
  borderSelected: string;
  /** Wash behind chips and tinted blocks; the deep label has to read on it. */
  wash: string;
  /** Ratio the adjusted primary reaches on its surface. */
  ratio: number;
  /** True when the picked colour itself already clears the minimum. */
  compliant: boolean;
}

/** Moves a label colour toward ink or paper until it reads on the given background. */
function labelOn(background: string, start: string, dark: boolean): string {
  const target = dark ? PAPER : INK;
  let current = start;
  for (let step = 0; step <= 20; step += 1) {
    if (contrastRatio(current, background) >= MIN_BODY_CONTRAST) {
      return current;
    }
    current = mixHex(start, target, step / 20);
  }
  return current;
}

/**
 * Moves a colour toward black or white until its own label reads on it. Clearing the
 * label ratio also clears the surface ratio, because the label is the stricter of the two.
 */
function untilReadable(brand: string, dark: boolean): string {
  const target = dark ? PAPER : INK;
  const label = dark ? INK : PAPER;
  let current = brand;
  for (let step = 0; step <= 20; step += 1) {
    if (contrastRatio(label, current) >= MIN_BODY_CONTRAST) {
      return current;
    }
    current = mixHex(brand, target, step / 20);
  }
  return current;
}

/**
 * One picked colour grows the whole palette. The pick is never overwritten: the derived
 * primary is what the interface uses, and the nearest compliant value is offered separately
 * so the author decides whether to adopt it.
 */
/** The six preset brand colours offered as initial favourites in the colour picker. */
export const BRAND_SWATCHES: string[] = ['#4A6FA5', '#185FA5', '#2E7D5B', '#8A4FA8', '#B4532A', '#FF75D9'];

export function derivePalette(brand: string, dark: boolean): BrandPalette {
  const source = isHexColor(brand) ? brand.trim().toUpperCase() : '#4A6FA5';
  const surface = dark ? DARK_SURFACE : LIGHT_SURFACE;
  const primary = untilReadable(source, dark);
  const deepTarget = dark ? PAPER : INK;
  const wash = mixHex(primary, surface, dark ? 0.82 : 0.88);
  const primaryDeep = labelOn(wash, mixHex(primary, deepTarget, dark ? 0.25 : 0.2), dark);
  const onPrimary = dark ? INK : PAPER;
  return {
    brand: source,
    primary: primary,
    primaryDeep: primaryDeep,
    onPrimary: onPrimary,
    primaryDisabled: mixHex(primary, surface, 0.55),
    borderSelected: primary,
    wash: wash,
    ratio: contrastRatio(primary, surface),
    compliant: contrastRatio(source, surface) >= MIN_BODY_CONTRAST &&
      contrastRatio(onPrimary, source) >= MIN_BODY_CONTRAST
  };
}

/** The nearest value that clears the minimum, offered for one-tap adoption. */
export function nearestCompliant(brand: string, dark: boolean): string {
  return derivePalette(brand, dark).primary;
}

/** What the picker shows beside the swatch; it never blocks the pick. */
export function brandHint(brand: string, dark: boolean): string {
  const palette = derivePalette(brand, dark);
  const surface = dark ? DARK_SURFACE : LIGHT_SURFACE;
  const picked = contrastRatio(palette.brand, surface).toFixed(2);
  if (palette.compliant) {
    return `正文对比度 ${picked}:1，合格。`;
  }
  return `所选色在正文上只有 ${picked}:1，界面已改用 ${palette.primary}（${palette.ratio.toFixed(2)}:1）。`;
}