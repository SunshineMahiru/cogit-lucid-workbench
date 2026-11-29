import { common } from '@kit.AbilityKit';
import { mixHex } from './Contrast';
import { applyOfficialTokenMode } from './OfficialTokens';
import {
  DARK_INK, DARK_STRAIN, HATCH_RATIO,
  LIGHT_INK, LIGHT_STRAIN, STRAIN_WASH_RATIO
} from './ClaimInkSpec';

/** Semantic colour set shared by pages and components; every value is an official token. */
export interface ThemePalette {
  page: ResourceColor;
  surface: ResourceColor;
  /** Ink states how much evidence a claim carries; it never follows the brand colour. */
  ink: ResourceColor;
  inkQuiet: ResourceColor;
  inkFaint: ResourceColor;
  hatch: ResourceColor;
  strain: ResourceColor;
  /** Wash of the strain colour that fills the scissor gap; text on it must be ink or strain. */
  strainWash: ResourceColor;
  primary: ResourceColor;
  primaryDeep: ResourceColor;
  text: ResourceColor;
  textStrong: ResourceColor;
  textSecondary: ResourceColor;
  textSecondaryStrong: ResourceColor;
  textMuted: ResourceColor;
  border: ResourceColor;
  borderStrong: ResourceColor;
  borderSelected: ResourceColor;
  tint: ResourceColor;
  surfaceAlt: ResourceColor;
  surfaceTint: ResourceColor;
  surfaceWarm: ResourceColor;
  selectedSurface: ResourceColor;
  chip: ResourceColor;
  track: ResourceColor;
  primaryDisabled: ResourceColor;
  /** Label colour on the active primary fill. */
  onPrimary: ResourceColor;
  /** Label colour on the disabled primary fill. */
  onPrimaryDisabled: ResourceColor;
  /** Label colour on the danger fill. */
  onDanger: ResourceColor;
  accentPurple: ResourceColor;
  accentGold: ResourceColor;
  warning: ResourceColor;
  warningSurface: ResourceColor;
  success: ResourceColor;
  successSurface: ResourceColor;
  danger: ResourceColor;
  dangerSurface: ResourceColor;
  heatEmpty: ResourceColor;
  heatLow: ResourceColor;
  heatMid: ResourceColor;
  heatHigh: ResourceColor;
  evPractice: ResourceColor;
  evPracticeSurface: ResourceColor;
  evOther: ResourceColor;
  evOtherSurface: ResourceColor;
  evBody: ResourceColor;
  evBodySurface: ResourceColor;
  evTime: ResourceColor;
  evTimeSurface: ResourceColor;
  evBook: ResourceColor;
  evBookSurface: ResourceColor;
  evPublic: ResourceColor;
  evPublicSurface: ResourceColor;
}

/** Corner radius tokens, resolved from system float resources. */
export interface RadiusTokens {
  /** Square corners, for legend swatches and hairline rules. */
  none: Resource;
  xs: Resource;
  sm: Resource;
  md: Resource;
  lg: Resource;
  xl: Resource;
  xxl: Resource;
  /** Badge and tag: the smallest official radius. */
  badge: Resource;
  /** Image, icon and list module: the small official module radius. */
  media: Resource;
  /** Card content container: the official card radius. */
  card: Resource;
  /** Button, menu and tab: the official capsule button radius. */
  control: Resource;
  /** Half-modal sheet and large dialog: the official panel radius. */
  sheet: Resource;
}

/** Spacing scale, in official system float resources, plus semantic aliases onto the same steps. */
export interface SpacingTokens {
  s2: Resource;
  s4: Resource;
  s6: Resource;
  s8: Resource;
  s10: Resource;
  s12: Resource;
  s16: Resource;
  s20: Resource;
  s24: Resource;
  page: Resource;
  /** Trailing page inset; the start inset is `page`. */
  pageEnd: Resource;
  card: Resource;
  section: Resource;
  gap: Resource;
  /** Page top margin. */
  pageTop: Resource;
  /** Page bottom margin. */
  pageBottom: Resource;
  /** Recommended touch target side. */
  touch: Resource;
  /** Minimum touch target side. */
  touchMin: Resource;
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

/**
 * Official light and dark values behind the token roles. They are used only where a colour
 * cannot resolve at draw time (Canvas, system bar strings, alpha mixing); the render tree always
 * reads the system resource, so there is no second colour set to keep in sync.
 */
export interface ThemeHexFallback {
  page: string;
  pageDark: string;
  surface: string;
  surfaceDark: string;
  text: string;
  textDark: string;
  textSecondary: string;
  textSecondaryDark: string;
  line: string;
  lineDark: string;
  brand: string;
  brandDark: string;
  warning: string;
  warningDark: string;
  success: string;
  successDark: string;
}

export const THEME_FALLBACK: ThemeHexFallback = {
  page: '#F2F3F5',
  pageDark: '#191A1C',
  surface: '#FFFFFF',
  surfaceDark: '#202224',
  text: '#191919',
  textDark: '#E5FFFFFF',
  textSecondary: '#666666',
  textSecondaryDark: '#99FFFFFF',
  line: '#D8DEE6',
  lineDark: '#2E3238',
  brand: '#0A58F6',
  brandDark: '#317AF7',
  warning: '#E84026',
  warningDark: '#D94838',
  success: '#64BB5C',
  successDark: '#5BA854'
};

const RADIUS: RadiusTokens = {
  none: $r('sys.float.corner_radius_none'),
  xs: $r('sys.float.ohos_id_corner_radius_default_xs'),
  sm: $r('sys.float.ohos_id_corner_radius_default_s'),
  md: $r('sys.float.ohos_id_corner_radius_card'),
  lg: $r('sys.float.ohos_id_corner_radius_card'),
  xl: $r('sys.float.ohos_id_corner_radius_button'),
  xxl: $r('sys.float.ohos_id_corner_radius_panel'),
  badge: $r('sys.float.ohos_id_corner_radius_default_xs'),
  media: $r('sys.float.ohos_id_corner_radius_default_s'),
  card: $r('sys.float.ohos_id_corner_radius_card'),
  control: $r('sys.float.ohos_id_corner_radius_button'),
  sheet: $r('sys.float.ohos_id_corner_radius_panel')
};

const SPACING: SpacingTokens = {
  s2: $r('sys.float.padding_level2'),
  s4: $r('sys.float.padding_level4'),
  s6: $r('sys.float.padding_level6'),
  s8: $r('sys.float.padding_level8'),
  s10: $r('sys.float.padding_level10'),
  s12: $r('sys.float.padding_level12'),
  s16: $r('sys.float.padding_level16'),
  // The scale ships no 20 step; the next official step keeps spacing on the token scale.
  s20: $r('sys.float.padding_level24'),
  s24: $r('sys.float.padding_level24'),
  page: $r('sys.float.ohos_id_default_padding_start'),
  pageEnd: $r('sys.float.ohos_id_default_padding_end'),
  card: $r('sys.float.padding_level12'),
  section: $r('sys.float.padding_level12'),
  gap: $r('sys.float.padding_level8'),
  pageTop: $r('sys.float.padding_level36'),
  pageBottom: $r('sys.float.padding_level24'),
  touch: $r('sys.float.ohos_id_button_height'),
  touchMin: $r('sys.float.ohos_id_button_height')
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

/**
 * Resolves a palette colour for Canvas and alpha paths; when the resource cannot resolve, the
 * official light or dark value of the same role keeps the drawing intact.
 */
export function canvasHex(color: ResourceColor, context: common.Context | undefined | null,
  light: string, dark: string): string {
  const hex = resolveColorHex(color, context);
  if (hex.length > 0) {
    return hex;
  }
  return isDarkMode() ? dark : light;
}

/** Turns a six-digit #RRGGBB string into an opaque ARGB number for drawing libraries. */
function hexToArgb(hex: string): number {
  const body = hex.startsWith('#') ? hex.substring(1) : hex;
  const rgbText = body.length === 8 ? body.substring(2) : body;
  const rgb = parseInt(rgbText, 16);
  if (Number.isNaN(rgb)) {
    return 0xFF000000;
  }
  return 0xFF000000 + rgb;
}

/**
 * Resolves a palette colour for chart APIs that take a numeric ARGB value; it goes through the
 * same official-token bridge as Canvas, so a role never carries a second hand-written colour.
 */
export function canvasArgb(color: ResourceColor, context: common.Context | undefined | null,
  light: string, dark: string): number {
  return hexToArgb(canvasHex(color, context, light, dark));
}

/** The sheet base as the official panel colour, kept under its historical name for callers. */
export function sheetHex(): ResourceColor {
  return $r('sys.color.sheet_panel_background_color');
}

/** Builds the palette once; every field is a system token, so light and dark share one table. */
function createColor(): ThemePalette {
  return {
    page: $r('sys.color.background_secondary'),
    surface: $r('sys.color.comp_background_list_card'),
    ink: $r('sys.color.font_primary'),
    inkQuiet: $r('sys.color.font_secondary'),
    inkFaint: $r('sys.color.font_tertiary'),
    hatch: $r('sys.color.comp_background_gray'),
    strain: $r('sys.color.warning'),
    strainWash: $r('sys.color.comp_background_gray'),
    primary: $r('sys.color.brand'),
    primaryDeep: $r('sys.color.brand'),
    text: $r('sys.color.font_primary'),
    textStrong: $r('sys.color.font_primary'),
    textSecondary: $r('sys.color.font_secondary'),
    textSecondaryStrong: $r('sys.color.font_secondary'),
    textMuted: $r('sys.color.font_fourth'),
    border: $r('sys.color.comp_divider'),
    borderStrong: $r('sys.color.comp_divider'),
    borderSelected: $r('sys.color.brand'),
    tint: $r('sys.color.comp_background_secondary'),
    surfaceAlt: $r('sys.color.comp_background_gray'),
    surfaceTint: $r('sys.color.comp_background_tertiary'),
    surfaceWarm: $r('sys.color.background_secondary'),
    selectedSurface: $r('sys.color.interactive_select'),
    chip: $r('sys.color.comp_background_secondary'),
    track: $r('sys.color.comp_background_gray'),
    primaryDisabled: $r('sys.color.comp_background_gray'),
    onPrimary: $r('sys.color.font_on_primary'),
    onPrimaryDisabled: $r('sys.color.font_secondary'),
    onDanger: $r('sys.color.font_on_primary'),
    accentPurple: $r('sys.color.icon_secondary'),
    accentGold: $r('sys.color.warning'),
    warning: $r('sys.color.warning'),
    warningSurface: $r('sys.color.comp_background_gray'),
    success: $r('sys.color.confirm'),
    successSurface: $r('sys.color.comp_background_gray'),
    danger: $r('sys.color.alert'),
    dangerSurface: $r('sys.color.comp_background_gray'),
    heatEmpty: $r('sys.color.comp_divider'),
    heatLow: $r('sys.color.comp_background_gray'),
    heatMid: $r('sys.color.icon_secondary'),
    heatHigh: $r('sys.color.brand'),
    evPractice: $r('sys.color.brand'),
    evPracticeSurface: $r('sys.color.comp_background_emphasize'),
    evOther: $r('sys.color.font_secondary'),
    evOtherSurface: $r('sys.color.comp_background_gray'),
    evBody: $r('sys.color.warning'),
    evBodySurface: $r('sys.color.comp_background_gray'),
    evTime: $r('sys.color.confirm'),
    evTimeSurface: $r('sys.color.comp_background_gray'),
    evBook: $r('sys.color.font_tertiary'),
    evBookSurface: $r('sys.color.comp_background_gray'),
    evPublic: $r('sys.color.icon_secondary'),
    evPublicSurface: $r('sys.color.comp_background_gray')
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

/** Builds #AARRGGBB from a #RRGGBB token so a surface can be made translucent. */
export function withAlpha(hex: string, alpha: number): string {
  const body = hex.startsWith('#') ? hex.substring(1) : hex;
  if (body.length !== 6 && body.length !== 8) {
    return hex;
  }
  const clamped = Math.min(1, Math.max(0, alpha));
  const channel = Math.round(clamped * 255).toString(16).toUpperCase();
  const prefix: string = channel.length === 1 ? `0${channel}` : channel;
  return `#${prefix}${body}`;
}

/** Glyph size for the initial inside an avatar of the given diameter. */
export function avatarGlyphSize(size: number): number {
  return Math.round(size / 2.6);
}

/**
 * Re-derives the decorated shades that Canvas needs: the hatch mixes the strongest ink toward
 * the page, and the strain wash mixes the warning colour toward the sheet. Everything else stays
 * a system token, so the four text tiers keep their official values in both modes.
 */
export function applyInk(context: common.Context | undefined | null, dark: boolean): void {
  const pageHex = resolveColorHex(AppTheme.color.page, context);
  const page = pageHex.length > 0 ? pageHex : (dark ? THEME_FALLBACK.pageDark : THEME_FALLBACK.page);
  const ink = dark ? DARK_INK : LIGHT_INK;
  const strain = dark ? DARK_STRAIN : LIGHT_STRAIN;
  AppTheme.color.ink = $r('sys.color.font_primary');
  AppTheme.color.inkQuiet = $r('sys.color.font_secondary');
  AppTheme.color.inkFaint = $r('sys.color.font_tertiary');
  AppTheme.color.hatch = mixHex(ink, page, HATCH_RATIO);
  AppTheme.color.strain = $r('sys.color.warning');
  AppTheme.color.strainWash =
    mixHex(strain, dark ? THEME_FALLBACK.surfaceDark : THEME_FALLBACK.surface, STRAIN_WASH_RATIO);
  notifyThemeChanged();
}

/** Switches the mode before the page tree renders; no colour table is swapped by hand. */
export function applyTheme(dark: boolean): void {
  darkMode = dark;
  applyOfficialTokenMode(dark);
  applyInk(undefined, dark);
  notifyThemeChanged();
}
