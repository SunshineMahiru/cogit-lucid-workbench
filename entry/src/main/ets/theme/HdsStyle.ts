/** Frozen style values for the HDS structural components; keys map to AppTheme colour tokens. */

/** Title bar style for HdsNavDestination: opaque neutral surface, never the brand colour. */
export interface HdsTitleBarStyle {
  /** ScrollEffectType.COMMON_BLUR, the only blur type whose background stays customisable. */
  scrollEffectType: number;
  enableScrollEffect: boolean;
  backgroundKey: string;
  mainTitleKey: string;
  dividerKey: string;
}

/** Returns the frozen title bar values consumed by the shared destination shell. */
export function titleBarStyle(): HdsTitleBarStyle {
  return {
    scrollEffectType: 0,
    enableScrollEffect: false,
    backgroundKey: 'surface',
    mainTitleKey: 'text',
    dividerKey: 'border'
  };
}

/** Bottom bar style for HdsTabs: opaque surface, hairline divider, no swipe switching. */
export interface HdsTabBarStyle {
  barBackgroundKey: string;
  /** DividerMode.VISIBLE keeps the hairline on screen at all times. */
  dividerMode: number;
  dividerWidthVp: number;
  dividerKey: string;
  barHeightVp: number;
  scrollable: boolean;
  animationDuration: number;
}

/** Returns the frozen bottom bar values consumed by the root shell. */
export function tabBarStyle(): HdsTabBarStyle {
  return {
    barBackgroundKey: 'surface',
    dividerMode: 0,
    dividerWidthVp: 0.5,
    dividerKey: 'border',
    barHeightVp: 56,
    scrollable: false,
    animationDuration: 0
  };
}