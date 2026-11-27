import { common } from '@kit.AbilityKit';
import { derivePalette } from './BrandPalette';
import { currentBrandColor } from './BrandState';
import { mixHex } from './Contrast';
import {
  DARK_INK, DARK_INK_FAINT, DARK_INK_QUIET, DARK_STRAIN, HATCH_RATIO,
  LIGHT_INK, LIGHT_INK_FAINT, LIGHT_INK_QUIET, LIGHT_STRAIN, STRAIN_WASH_RATIO
} from './ClaimInkSpec';

/** Semantic colour set shared by pages and components. */
export interface ThemePalette {
  page: ResourceColor;
  surface: ResourceColor;
  /** Ink states how much evidence a claim carries; it never follows the brand colour. */
  ink: string;
  inkQuiet: string;
  inkFaint: string;
  hatch: string;
  strain: string;
  /** Wash of the strain colour that fills the scissor gap; text on it must be ink or strain. */
  strainWash: string;
  primary: string;
  primaryDeep: string;
  text: ResourceColor;
  textStrong: ResourceColor;
  textSecondary: ResourceColor;
  textSecondaryStrong: ResourceColor;
  textMuted: ResourceColor;
  border: ResourceColor;
  borderStrong: ResourceColor;
  borderSelected: string;
  tint: ResourceColor;
  surfaceAlt: ResourceColor;
  surfaceTint: ResourceColor;
  surfaceWarm: string;
  selectedSurface: ResourceColor;
  chip: ResourceColor;
  track: ResourceColor;
  primaryDisabled: string;
  /** Label colour on the active primary fill; dark ink in dark mode keeps it above 4.5:1. */
  onPrimary: string;
  /** Label colour on the disabled primary fill, which stays dark in dark mode. */
  onPrimaryDisabled: string;
  /** Label colour on the danger fill; it also flips lightness between modes. */
  onDanger: string;
  accentPurple: string;
  accentGold: string;
  warning: string;
  warningSurface: string;
  success: string;
  successSurface: string;
  danger: string;
  dangerSurface: string;
  heatEmpty: string;
  heatLow: string;
  heatMid: string;
  heatHigh: string;
  evPractice: string;
  evPracticeSurface: string;
  evOther: string;
  evOtherSurface: string;
  evBody: string;
  evBodySurface: string;
  evTime: string;
  evTimeSurface: string;
  evBook: string;
  evBookSurface: string;
  evPublic: string;
  evPublicSurface: string;
}

/** Colour fields that stay on the app palette and follow applyTheme. */
interface RetainedPalette {
  primary: string;
  primaryDeep: string;
  borderSelected: string;
  surfaceWarm: string;
  primaryDisabled: string;
  onPrimary: string;
  onPrimaryDisabled: string;
  onDanger: string;
  accentPurple: string;
  accentGold: string;
  warning: string;
  warningSurface: string;
  success: string;
  successSurface: string;
  danger: string;
  dangerSurface: string;
  heatEmpty: string;
  heatLow: string;
  heatMid: string;
  heatHigh: string;
  evPractice: string;
  evPracticeSurface: string;
  evOther: string;
  evOtherSurface: string;
  evBody: string;
  evBodySurface: string;
  evTime: string;
  evTimeSurface: string;
  evBook: string;
  evBookSurface: string;
  evPublic: string;
  evPublicSurface: string;
}

/** Corner radius tokens, in vp. */
export interface RadiusTokens {
  xs: number;
  sm: number;
  md: number;
  lg: number;
  xl: number;
  xxl: number;
  /** Badge and tag: 4vp. */
  badge: number;
  /** Image, icon and list module: 8vp. */
  media: number;
  /** Card content container: 16vp. */
  card: number;
  /** Button, menu and tab: 20vp. */
  control: number;
  /** Half-modal sheet and large dialog: 32vp. */
  sheet: number;
}

/** Spacing scale, in vp, plus semantic aliases onto the same steps. */
export interface SpacingTokens {
  s2: number;
  s4: number;
  s6: number;
  s8: number;
  s10: number;
  s12: number;
  s16: number;
  s20: number;
  s24: number;
  page: number;
  card: number;
  section: number;
  gap: number;
  /** Phone top margin: 36vp. */
  pageTop: number;
  /** Phone bottom margin: 28vp. */
  pageBottom: number;
  /** Recommended touch target side: 48vp. */
  touch: number;
  /** Minimum touch target side: 40vp. */
  touchMin: number;
}

/** Type scale, resolved from system fp resources. */
export interface FontTokens {
  caption: Resource;
  body: Resource;
  bodyStrong: Resource;
  subtitle: Resource;
  title: Resource;
  headline: Resource;
  display: Resource;
  /** Subtitle 14 at Medium weight: readings and counts, the same size as body but heavier. */
  reading: Resource;
  /** Body_S 12 at Regular weight: reasons and caveats, the same size as caption but lighter. */
  note: Resource;
}

/** Font weights paired one-to-one with the type scale. */
export interface FontWeightTokens {
  caption: FontWeight;
  body: FontWeight;
  bodyStrong: FontWeight;
  subtitle: FontWeight;
  title: FontWeight;
  headline: FontWeight;
  display: FontWeight;
  reading: FontWeight;
  note: FontWeight;
}

/** Absolute line heights in vp, paired one-to-one with the type scale. */
export interface LineHeightTokens {
  caption: number;
  body: number;
  bodyStrong: number;
  subtitle: number;
  title: number;
  headline: number;
  display: number;
  reading: number;
  note: number;
}

/** Token bundle shared by pages and components. */
export interface AppTokens {
  color: ThemePalette;
  radius: RadiusTokens;
  spacing: SpacingTokens;
  font: FontTokens;
}

const LIGHT: RetainedPalette = {
  primary: '#0A59F7',
  primaryDeep: '#0A59F7',
  borderSelected: '#B7CDE8',
  surfaceWarm: '#FFFDF5',
  primaryDisabled: '#8FA6C4',
  onPrimary: '#FFFFFF',
  onPrimaryDisabled: '#10233A',
  onDanger: '#FFFFFF',
  accentPurple: '#6B5B95',
  accentGold: '#E8A93C',
  warning: '#B0761E',
  warningSurface: '#FFF4E0',
  success: '#2E7D32',
  successSurface: '#E8F5E9',
  danger: '#A32D2D',
  dangerSurface: '#FCEBEB',
  heatEmpty: '#EDEBE4',
  heatLow: '#B7D3E8',
  heatMid: '#6FA8CC',
  heatHigh: '#2E6F9E',
  evPractice: '#2E6F9E',
  evPracticeSurface: '#E8F1F8',
  evOther: '#6B5B95',
  evOtherSurface: '#EFECF6',
  evBody: '#B0563B',
  evBodySurface: '#F8ECE7',
  evTime: '#4C7A3F',
  evTimeSurface: '#ECF3E9',
  evBook: '#8A6D3B',
  evBookSurface: '#F5EFE3',
  evPublic: '#5B7083',
  evPublicSurface: '#ECEFF2'
};

const DARK: RetainedPalette = {
  primary: '#317AF7',
  primaryDeep: '#317AF7',
  borderSelected: '#4F6F91',
  surfaceWarm: '#2A2418',
  primaryDisabled: '#586574',
  onPrimary: '#10233A',
  onPrimaryDisabled: '#E8EEF6',
  onDanger: '#10233A',
  accentPurple: '#A99BD2',
  accentGold: '#D8B25E',
  warning: '#E0A85C',
  warningSurface: '#3A2C18',
  success: '#78C98A',
  successSurface: '#1E3424',
  danger: '#F08A8A',
  dangerSurface: '#3E2020',
  heatEmpty: '#23272C',
  heatLow: '#1F3A52',
  heatMid: '#2E6F9E',
  heatHigh: '#6FA8CC',
  evPractice: '#8FB4E3',
  evPracticeSurface: '#1F3A52',
  evOther: '#A99BD2',
  evOtherSurface: '#2A2438',
  evBody: '#E09A85',
  evBodySurface: '#3A241C',
  evTime: '#78C98A',
  evTimeSurface: '#1E3424',
  evBook: '#D8B25E',
  evBookSurface: '#3A2C18',
  evPublic: '#A9BAC9',
  evPublicSurface: '#23272C'
};

const RADIUS: RadiusTokens = {
  xs: 4,
  sm: 8,
  md: 16,
  lg: 16,
  xl: 20,
  xxl: 32,
  badge: 4,
  media: 8,
  card: 16,
  control: 20,
  sheet: 32
};

const S2: number = 2;
const S4: number = 4;
const S6: number = 6;
const S8: number = 8;
const S10: number = 10;
const S12: number = 12;
const S16: number = 16;
const S20: number = 20;
const S24: number = 24;

const SPACING: SpacingTokens = {
  s2: S2,
  s4: S4,
  s6: S6,
  s8: S8,
  s10: S10,
  s12: S12,
  s16: S16,
  s20: S20,
  s24: S24,
  page: S16,
  card: S12,
  section: S12,
  gap: S8,
  pageTop: 36,
  pageBottom: 28,
  touch: 48,
  touchMin: 40
};

const FONT: FontTokens = {
  caption: $r('sys.float.Caption_L'),
  body: $r('sys.float.Body_M'),
  bodyStrong: $r('sys.float.Body_L'),
  subtitle: $r('sys.float.Subtitle_L'),
  title: $r('sys.float.Title_S'),
  headline: $r('sys.float.Title_M'),
  display: $r('sys.float.Display_S'),
  reading: $r('sys.float.Subtitle_S'),
  note: $r('sys.float.Body_S')
};

export const FONT_WEIGHT: FontWeightTokens = {
  caption: FontWeight.Medium,
  body: FontWeight.Regular,
  bodyStrong: FontWeight.Medium,
  subtitle: FontWeight.Medium,
  title: FontWeight.Bold,
  headline: FontWeight.Bold,
  display: FontWeight.Lighter,
  reading: FontWeight.Medium,
  note: FontWeight.Regular
};

/**
 * Absolute line heights in vp. Caption through title are the font size times 1.5 rounded up to
 * the next even number, headline times 1.42, display times 1.26. The platform only ships
 * incremental line-space tokens (ohos_id_text_line_space_s 1.1vp, _l 1.4vp), so these stay local.
 */
export const LINE_HEIGHT: LineHeightTokens = {
  caption: 18,
  body: 22,
  bodyStrong: 24,
  subtitle: 28,
  title: 30,
  headline: 34,
  display: 48,
  reading: 20,
  note: 18
};

/** Formats a 32-bit ARGB value as a six-digit #RRGGBB string, dropping alpha. */
function argbToHex(value: number): string {
  let text = (value >>> 0).toString(16).toUpperCase();
  while (text.length < 8) {
    text = `0${text}`;
  }
  return `#${text.substring(2)}`;
}

/**
 * Resolves a palette colour to a six-digit #RRGGBB string for Canvas strokes and alpha blending.
 * Returns an empty string when the context is absent or the resource cannot be resolved; callers
 * own the fallback.
 */
export function resolveColorHex(color: ResourceColor, context: common.Context | undefined | null): string {
  if (typeof color === 'string') {
    const body = color.startsWith('#') ? color.substring(1) : color;
    const rgb = body.length === 8 ? body.substring(2) : body;
    return rgb.length === 6 ? `#${rgb.toUpperCase()}` : '';
  }
  if (typeof color === 'number') {
    return argbToHex(color);
  }
  if (context === undefined || context === null) {
    return '';
  }
  try {
    return argbToHex(context.resourceManager.getColorSync(color.id));
  } catch (error) {
    return '';
  }
}

/** Lightness fallbacks for the two system-backed surfaces, used when no context is at hand. */
const LIGHT_PAGE_HEX = '#F1F3F5';
const DARK_PAGE_HEX = '#191A1C';
const LIGHT_SURFACE_HEX = '#FFFFFF';
const DARK_SURFACE_HEX = '#202224';

/** The sheet base as a literal hex, for labels drawn on the ink main-action fill. */
export function sheetHex(): string {
  return isDarkMode() ? DARK_SURFACE_HEX : LIGHT_SURFACE_HEX;
}

/** Builds the palette once; system-backed fields stay fixed, retained fields follow applyTheme. */
function createColor(): ThemePalette {
  return {
    page: $r('sys.color.background_secondary'),
    surface: $r('sys.color.comp_background_list_card'),
    ink: LIGHT_INK,
    inkQuiet: LIGHT_INK,
    inkFaint: LIGHT_INK,
    hatch: LIGHT_INK,
    strain: LIGHT_STRAIN,
    strainWash: LIGHT_STRAIN,
    primary: LIGHT.primary,
    primaryDeep: LIGHT.primaryDeep,
    text: $r('sys.color.font_primary'),
    textStrong: $r('sys.color.font_primary'),
    textSecondary: $r('sys.color.font_secondary'),
    textSecondaryStrong: $r('sys.color.font_secondary'),
    textMuted: $r('sys.color.font_tertiary'),
    border: $r('sys.color.comp_divider'),
    borderStrong: $r('sys.color.comp_outline_color'),
    borderSelected: LIGHT.borderSelected,
    tint: $r('sys.color.comp_background_secondary'),
    surfaceAlt: $r('sys.color.comp_background_gray'),
    surfaceTint: $r('sys.color.comp_background_tertiary'),
    surfaceWarm: LIGHT.surfaceWarm,
    selectedSurface: $r('sys.color.interactive_select'),
    chip: $r('sys.color.comp_background_secondary'),
    track: $r('sys.color.comp_background_gray'),
    primaryDisabled: LIGHT.primaryDisabled,
    onPrimary: LIGHT.onPrimary,
    onPrimaryDisabled: LIGHT.onPrimaryDisabled,
    onDanger: LIGHT.onDanger,
    accentPurple: LIGHT.accentPurple,
    accentGold: LIGHT.accentGold,
    warning: LIGHT.warning,
    warningSurface: LIGHT.warningSurface,
    success: LIGHT.success,
    successSurface: LIGHT.successSurface,
    danger: LIGHT.danger,
    heatEmpty: LIGHT.heatEmpty,
    heatLow: LIGHT.heatLow,
    heatMid: LIGHT.heatMid,
    heatHigh: LIGHT.heatHigh,
    evPractice: LIGHT.evPractice,
    evPracticeSurface: LIGHT.evPracticeSurface,
    evOther: LIGHT.evOther,
    evOtherSurface: LIGHT.evOtherSurface,
    evBody: LIGHT.evBody,
    evBodySurface: LIGHT.evBodySurface,
    evTime: LIGHT.evTime,
    evTimeSurface: LIGHT.evTimeSurface,
    evBook: LIGHT.evBook,
    evBookSurface: LIGHT.evBookSurface,
    evPublic: LIGHT.evPublic,
    evPublicSurface: LIGHT.evPublicSurface,
    dangerSurface: LIGHT.dangerSurface
  };
}

export const AppTheme: AppTokens = {
  color: createColor(),
  radius: RADIUS,
  spacing: SPACING,
  font: FONT
};

type ThemeListener = () => void;

const themeListeners: ThemeListener[] = [];

/** Canvas content does not re-render on its own, so each chart redraws from this signal. */
export function onThemeChanged(listener: ThemeListener): void {
  if (themeListeners.indexOf(listener) < 0) {
    themeListeners.push(listener);
  }
}

export function offThemeChanged(listener: ThemeListener): void {
  const index = themeListeners.indexOf(listener);
  if (index >= 0) {
    themeListeners.splice(index, 1);
  }
}

function notifyThemeChanged(): void {
  for (const listener of themeListeners) {
    listener();
  }
}

applyInk(undefined, false);

let darkMode: boolean = false;

/** True when the dark palette is active; pages use it for image strength and scrims. */
export function isDarkMode(): boolean {
  return darkMode;
}

/** Builds #AARRGGBB from a #RRGGBB token so a page surface can be made translucent. */
export function withAlpha(hex: string, alpha: number): string {
  const clamped = Math.min(1, Math.max(0, alpha));
  const channel = Math.round(clamped * 255).toString(16).toUpperCase();
  const prefix: string = channel.length === 1 ? `0${channel}` : channel;
  const body: string = hex.startsWith('#') ? hex.substring(1) : hex;
  return `#${prefix}${body}`;
}

/** Glyph size for the initial inside an avatar of the given diameter. */
export function avatarGlyphSize(size: number): number {
  return Math.round(size / 2.6);
}

/**
 * Re-mixes the ink shades against the resolved page colour. The mixes are relative to the
 * page, so they hold their contrast in both modes; without a context they use the light or
 * dark page fallback.
 */
export function applyInk(context: common.Context | undefined | null, dark: boolean): void {
  const ink = dark ? DARK_INK : LIGHT_INK;
  const page = resolveColorHex(AppTheme.color.page, context);
  const base = page.length > 0 ? page : (dark ? DARK_PAGE_HEX : LIGHT_PAGE_HEX);
  const strain = dark ? DARK_STRAIN : LIGHT_STRAIN;
  AppTheme.color.ink = ink;
  AppTheme.color.inkQuiet = dark ? DARK_INK_QUIET : LIGHT_INK_QUIET;
  AppTheme.color.inkFaint = dark ? DARK_INK_FAINT : LIGHT_INK_FAINT;
  AppTheme.color.hatch = mixHex(ink, base, HATCH_RATIO);
  AppTheme.color.strain = strain;
  // The wash keeps the plan's sheet literal; a system card colour can resolve to its base
  // value, which would mix the dark wash toward white.
  AppTheme.color.strainWash = mixHex(strain, dark ? DARK_SURFACE_HEX : LIGHT_SURFACE_HEX, STRAIN_WASH_RATIO);
  notifyThemeChanged();
}

/** Switches the retained colours before the page tree renders. */
export function applyTheme(dark: boolean): void {
  darkMode = dark;
  applyInk(undefined, dark);
  const source: RetainedPalette = dark ? DARK : LIGHT;
  const target: ThemePalette = AppTheme.color;
  target.primary = source.primary;
  target.primaryDeep = source.primaryDeep;
  target.borderSelected = source.borderSelected;
  target.surfaceWarm = source.surfaceWarm;
  target.primaryDisabled = source.primaryDisabled;
  target.onPrimary = source.onPrimary;
  target.onPrimaryDisabled = source.onPrimaryDisabled;
  target.onDanger = source.onDanger;
  target.accentPurple = source.accentPurple;
  target.accentGold = source.accentGold;
  target.warning = source.warning;
  target.warningSurface = source.warningSurface;
  target.success = source.success;
  target.successSurface = source.successSurface;
  target.danger = source.danger;
  target.dangerSurface = source.dangerSurface;
  target.heatEmpty = source.heatEmpty;
  target.heatLow = source.heatLow;
  target.heatMid = source.heatMid;
  target.heatHigh = source.heatHigh;
  target.evPractice = source.evPractice;
  target.evPracticeSurface = source.evPracticeSurface;
  target.evOther = source.evOther;
  target.evOtherSurface = source.evOtherSurface;
  target.evBody = source.evBody;
  target.evBodySurface = source.evBodySurface;
  target.evTime = source.evTime;
  target.evTimeSurface = source.evTimeSurface;
  target.evBook = source.evBook;
  target.evBookSurface = source.evBookSurface;
  target.evPublic = source.evPublic;
  target.evPublicSurface = source.evPublicSurface;
  applyBrand();
  notifyThemeChanged();
}

/** The colour the author picked; empty keeps the built-in palette. */
let brandColor: string = '';

/** Overrides only the brand-derived tokens, so an unset pick changes nothing. */
function applyBrand(): void {
  brandColor = currentBrandColor();
  if (brandColor.length === 0) {
    return;
  }
  const palette = derivePalette(brandColor, darkMode);
  const target: ThemePalette = AppTheme.color;
  target.primary = palette.primary;
  target.primaryDeep = palette.primaryDeep;
  target.onPrimary = palette.onPrimary;
  target.primaryDisabled = palette.primaryDisabled;
  target.borderSelected = palette.borderSelected;
  target.tint = palette.wash;
  target.chip = palette.wash;
}

/** Re-derives the palette after the author's colour changes. */
export function refreshBrand(): void {
  applyBrand();
}