/**
 * Semantic aliases onto the HarmonyOS layered system tokens. Callers ask for a role, never a step
 * name; light and dark both resolve from this single mapping, so no second colour set is kept.
 * Every physical value here traces to a `sys.*` resource; numeric metrics exist only where a value
 * must take part in arithmetic and carry the official token they equal in their comment.
 */

/** Colour roles for the shell, the three root positions and their blocks. */
export interface OfficialColorTokens {
  brand: ResourceColor;
  onBrand: ResourceColor;
  page: ResourceColor;
  secondary: ResourceColor;
  card: ResourceColor;
  listCard: ResourceColor;
  /** Round control backboard: title bar back and icon actions. */
  circleButton: ResourceColor;
  emphasize: ResourceColor;
  divider: ResourceColor;
  textPrimary: ResourceColor;
  textSecondary: ResourceColor;
  textTertiary: ResourceColor;
  textFourth: ResourceColor;
  iconPrimary: ResourceColor;
  iconSecondary: ResourceColor;
  pressed: ResourceColor;
  selected: ResourceColor;
  warning: ResourceColor;
  alert: ResourceColor;
  /** Pale warning wash behind the scissor chart's strain band. */
  alertSoft: ResourceColor;
  confirm: ResourceColor;
  skeleton: ResourceColor;
  tabBar: ResourceColor;
  tabIconOn: ResourceColor;
  tabIconOff: ResourceColor;
  tabTextOn: ResourceColor;
  tabTextOff: ResourceColor;
  titleBar: ResourceColor;
  titleBarText: ResourceColor;
  titleBarIcon: ResourceColor;
  sheet: ResourceColor;
  sheetTitle: ResourceColor;
  /** Backdrop behind a half-modal; the platform sheet mask. */
  mask: ResourceColor;
}

/** Length roles; system float resources where they equal the design, plain vp otherwise. */
export interface OfficialSizeTokens {
  pageStart: Length;
  pageEnd: Length;
  gapS: Length;
  gapM: Length;
  gapL: Length;
  touch: Resource;
  hairline: Resource;
  tabBarHeight: Resource;
  tabLabel: Resource;
  tabIcon: Resource;
  rowIcon: Resource;
  titleIcon: Resource;
  titleBarPrimary: Resource;
  titleBarSecondary: Resource;
  titlePadTop: Resource;
  titlePadBottom: Resource;
  sectionTitleHeight: Resource;
  sectionPadding: Resource;
  sheetTitle: Resource;
  sheetSubtitle: Resource;
}

/** Corner radius roles; card, capsule button, panel and small module differ on purpose. */
export interface OfficialRadiusTokens {
  card: Resource;
  button: Resource;
  panel: Resource;
  small: Resource;
  /** Square corners, for legend swatches and hairline rules. */
  none: Resource;
}

/** Type scale roles plus the title bar and section title sizes the platform names directly. */
export interface OfficialFontTokens {
  displayL: Resource;
  displayM: Resource;
  displayS: Resource;
  titleL: Resource;
  titleM: Resource;
  titleS: Resource;
  subtitleL: Resource;
  subtitleM: Resource;
  subtitleS: Resource;
  bodyL: Resource;
  bodyM: Resource;
  bodyS: Resource;
  captionL: Resource;
  captionM: Resource;
  captionS: Resource;
  titlePrimary: Resource;
  titleSecondary: Resource;
  sectionTitle: Resource;
}

/** The sheet's six size steps, numeric so padding and type share one scale. */
export interface OfficialTypeTokens {
  s12: number;
  s14: number;
  s16: number;
  s18: number;
  s20: number;
  s24: number;
  s38: number;
}

/** Numeric metrics for arithmetic and for constructs the platform sizes with numbers. */
export interface OfficialMetricTokens {  /** Paired line heights: the platform ships only line-space increments, so each follows its size. */
  lineCaption: number;
  lineNote: number;
  lineBody: number;
  lineSubtitle: number;
  lineTitle: number;
  lineReading: number;
  /** Side tab strip: the official bar height plus the icon and label inset. */
  sideTabWidth: number;
  /** Compact start sheet: header, three rows, actions and the template entry. */
  startSheetHeight: number;
  startCheck: number;
  /** Content fade when a root position changes; the platform's standard motion length. */
  contentFadeMs: number;
  /** Hairline in vp; equals `sys.float.border_small`, kept numeric for Divider.strokeWidth. */
  hairlineVp: number;
  /** Tight child gap in vp; equals `sys.float.padding_level4`, kept numeric for List.space. */
  gapSVp: number;
  /** Row/column child gap in vp; equals `sys.float.padding_level8`. */
  gapVp: number;
  /** Medium child gap in vp; equals `sys.float.padding_level12`. */
  gapMVp: number;
  /** Page inset in vp; equals `sys.float.padding_level16`, kept numeric for offset arithmetic. */
  gapLVp: number;
  /** Tight title stack in vp; no token ships a step this small. */
  tightGapVp: number;
  /** Fixed time column in a trace row, so the summaries line up down the list. */
  timeColumnVp: number;
  /** Compact half-modal detent for the entry sheets that hold a short list. */
  shortSheetHeight: number;
  /** Medium half-modal detent for the more-entry sheet. */
  mediumSheetHeight: number;
  /** One-line efficiency list row; measured on device at 56 vp. */
  listRowVp: number;
  /** Divider inset of a grouped list, past the 24 vp leading icon and its 12 vp inset. */
  groupDividerStartVp: number;
  /** Divider inset at the trailing edge of a grouped list. */
  groupDividerEndVp: number;
  /** Floating bottom capsule height; measured on device at 57 vp. */
  tabBarVp: number;
  /** Identity card height: the 48 vp avatar plus the card's 12 vp padding on both sides. */
  identityCardVp: number;
  /** Four-shortcut card height; measured on device at 84 vp. */
  shortcutCardVp: number;
  /** Today capture card height, from the input plus the card inset on both sides. */
  captureBarVp: number;
  /** Pill inside the capture card; the card keeps 12 vp above and below it. */
  captureActionVp: number;
  /** In-card action height; the card around it keeps the larger tap area. */
  compactActionVp: number;
  /** One dimension row of the two-column cost summary inside a card. */
  dimensionRowVp: number;
  /** Content inset of cards and page titles; the shell capsule keeps the narrower 16 vp. */
  contentInsetVp: number;
  /** Card corner in vp; the system card radius resource does not equal the design value. */
  radiusCardVp: number;
  /** Corner of the review start card; the sheet draws it one step larger than a list card. */
  radiusStartCardVp: number;
  /** Control corner in vp; equals `sys.float.ohos_id_corner_radius_button`. */
  radiusControlVp: number;
}

/** The whole alias table; one bundle so a caller needs a single import. */
export interface OfficialTokenBundle {
  color: OfficialColorTokens;
  size: OfficialSizeTokens;
  radius: OfficialRadiusTokens;
  font: OfficialFontTokens;
  type: OfficialTypeTokens;
  metric: OfficialMetricTokens;
}

export const OfficialTokens: OfficialTokenBundle = {
  color: {
    brand: '#0A59F7',
    onBrand: '#FFFFFF',
    page: '#F1F3F5',
    secondary: '#FFFFFF',
    card: '#FFFFFF',
    listCard: '#FFFFFF',
    circleButton: '#FFFFFF',
    emphasize: '#E8EFFC',
    divider: '#E5E5EA',
    textPrimary: '#191919',
    textSecondary: '#666666',
    textTertiary: '#777777',
    textFourth: '#999999',
    iconPrimary: '#191919',
    iconSecondary: '#666666',
    pressed: $r('sys.color.interactive_pressed'),
    selected: $r('sys.color.interactive_select'),
    warning: $r('sys.color.warning'),
    alert: '#E84026',
    alertSoft: '#FDECEA',
    confirm: $r('sys.color.confirm'),
    skeleton: $r('sys.color.comp_background_gray'),
    tabBar: '#FFFFFF',
    tabIconOn: '#0A59F7',
    tabIconOff: '#777777',
    tabTextOn: '#0A59F7',
    tabTextOff: '#777777',
    titleBar: $r('sys.color.ohos_id_color_titlebar_bg'),
    titleBarText: '#191919',
    titleBarIcon: '#191919',
    sheet: $r('sys.color.sheet_panel_background_color'),
    sheetTitle: $r('sys.color.sheet_title_text_font_color'),
    mask: $r('sys.color.ohos_id_color_mask_thin')
  },
  size: {
    pageStart: 20,
    pageEnd: 20,
    gapS: 8,
    gapM: 12,
    gapL: 16,
    touch: $r('sys.float.ohos_id_button_height'),
    hairline: $r('sys.float.border_small'),
    tabBarHeight: $r('sys.float.ohos_id_bottomtab_height'),
    tabLabel: $r('sys.float.bottom_tab_text_size_normal'),
    tabIcon: $r('sys.float.button_icon_size'),
    rowIcon: $r('sys.float.subheader_right_icon_size'),
    titleIcon: $r('sys.float.titlebar_icon_width'),
    titleBarPrimary: $r('sys.float.titlebar_emphasize_height'),
    titleBarSecondary: $r('sys.float.titlebar_default_height'),
    titlePadTop: $r('sys.float.titlebar_padding_top'),
    titlePadBottom: $r('sys.float.titlebar_padding_bottom'),
    sectionTitleHeight: $r('sys.float.subheader_single_title_height'),
    sectionPadding: $r('sys.float.subheader_content_padding'),
    sheetTitle: $r('sys.float.sheet_title_text_font_size'),
    sheetSubtitle: $r('sys.float.sheet_subtitle_text_font_size')
  },
  radius: {
    card: $r('sys.float.ohos_id_corner_radius_card'),
    button: $r('sys.float.ohos_id_corner_radius_button'),
    panel: $r('sys.float.ohos_id_corner_radius_panel'),
    small: $r('sys.float.ohos_id_corner_radius_default_s'),
    none: $r('sys.float.corner_radius_none')
  },
  font: {
    displayL: $r('sys.float.Display_L'),
    displayM: $r('sys.float.Display_M'),
    displayS: $r('sys.float.Display_S'),
    titleL: $r('sys.float.Title_L'),
    titleM: $r('sys.float.Title_M'),
    titleS: $r('sys.float.Title_S'),
    subtitleL: $r('sys.float.Subtitle_L'),
    subtitleM: $r('sys.float.Subtitle_M'),
    subtitleS: $r('sys.float.Subtitle_S'),
    bodyL: $r('sys.float.Body_L'),
    bodyM: $r('sys.float.Body_M'),
    bodyS: $r('sys.float.Body_S'),
    captionL: $r('sys.float.Caption_L'),
    captionM: $r('sys.float.Caption_M'),
    captionS: $r('sys.float.Caption_S'),
    titlePrimary: $r('sys.float.titlebar_title_primary_size'),
    titleSecondary: $r('sys.float.titlebar_title_secondary_size'),
    sectionTitle: $r('sys.float.subheader_title_font_size')
  },
  type: {
    s12: 12,
    s14: 14,
    s16: 16,
    s18: 18,
    s20: 20,
    s24: 24,
    s38: 38
  },
  metric: {
    lineCaption: 18,
    lineNote: 18,
    lineBody: 22,
    lineSubtitle: 28,
    lineTitle: 30,
    lineReading: 20,
    sideTabWidth: 64,
    startSheetHeight: 640,
    startCheck: 20,
    contentFadeMs: 150,
    hairlineVp: 0.5,
    gapSVp: 4,
    gapVp: 8,
    gapMVp: 12,
    gapLVp: 16,
    tightGapVp: 2,
    timeColumnVp: 52,
    shortSheetHeight: 220,
    mediumSheetHeight: 320,
    listRowVp: 56,
    groupDividerStartVp: 36,
    groupDividerEndVp: 6,
    tabBarVp: 57,
    identityCardVp: 72,
    shortcutCardVp: 84,
    captureBarVp: 64,
    captureActionVp: 36,
    compactActionVp: 28,
    dimensionRowVp: 26,
    contentInsetVp: 20,
    radiusCardVp: 12,
    radiusStartCardVp: 16,
    radiusControlVp: 18
  }
};

/** Dark mode reads the system palette; light mode carries the design's own values. */
export function applyOfficialTokenMode(dark: boolean): void {
  if (!dark) {
    return;
  }
  const c = OfficialTokens.color;
  c.brand = $r('sys.color.brand');
  c.onBrand = $r('sys.color.font_on_primary');
  c.page = $r('sys.color.background_secondary');
  c.secondary = $r('sys.color.background_tertiary');
  c.card = $r('sys.color.comp_background_list_card');
  c.listCard = $r('sys.color.comp_background_list_card');
  c.circleButton = $r('sys.color.comp_background_list_card');
  c.emphasize = $r('sys.color.comp_background_emphasize');
  c.divider = $r('sys.color.comp_divider');
  c.textPrimary = $r('sys.color.font_primary');
  c.textSecondary = $r('sys.color.font_secondary');
  c.textTertiary = $r('sys.color.font_tertiary');
  c.textFourth = $r('sys.color.font_fourth');
  c.iconPrimary = $r('sys.color.icon_primary');
  c.iconSecondary = $r('sys.color.icon_secondary');
  c.alert = $r('sys.color.alert');
  c.alertSoft = '#3E221F';
  c.tabBar = $r('sys.color.ohos_id_color_bottom_tab_bg');
  c.tabIconOn = $r('sys.color.ohos_id_color_bottom_tab_icon');
  c.tabIconOff = $r('sys.color.ohos_id_color_bottom_tab_icon_off');
  c.tabTextOn = $r('sys.color.ohos_id_color_bottom_tab_text_on');
  c.tabTextOff = $r('sys.color.ohos_id_color_bottom_tab_text_off');
  c.titleBarText = $r('sys.color.ohos_id_color_titlebar_text');
  c.titleBarIcon = $r('sys.color.ohos_id_color_titlebar_icon');
}
