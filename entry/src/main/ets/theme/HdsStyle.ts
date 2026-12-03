/**
 * Frozen structural values for the HDS components. Colours are not named here: this module is
 * plain TypeScript, where the ArkUI resource function does not exist, so the official colour
 * tokens live in `theme/OfficialTokens.ets` and are resolved by the `.ets` consumers. This file
 * keeps only the switches each HDS component needs.
 */

/** Title bar structure for the shared page header: the scroll blur switch and its material. */
export interface HdsTitleBarStyle {
  /** ScrollEffectType.COMMON_BLUR, the only blur type whose background stays customisable. */
  scrollEffectType: number;
  enableScrollEffect: boolean;
  /**
   * Backdrop blur radius in vp for the title bar. The BlurStyle materials paint an opaque mask
   * instead of blurring the backdrop on the target emulator, so the header blurs its backdrop
   * directly and keeps the scrolled content visible through the bar. 0 turns the blur off.
   */
  scrollBlurRadius: number;
  /**
   * Alpha of the page-colour tint drawn under the blur. The thin materials used to supply this
   * mask themselves; with a direct backdrop blur the tint keeps the title readable over dense
   * content in both light and dark modes. 0 leaves the bar untinted.
   */
  scrollTintAlpha: number;
}

/** Returns the frozen title bar switches consumed by the shared destination shell. */
export function titleBarStyle(): HdsTitleBarStyle {
  return {
    scrollEffectType: 0,
    enableScrollEffect: true,
    scrollBlurRadius: 24,
    scrollTintAlpha: 0.55
  };
}

/** Material for the floating bottom navigation capsule: a backdrop blur over a light tint. */
export interface HdsBottomBarStyle {
  /** Backdrop blur radius in vp; 0 disables the blur and keeps the bar opaque. */
  blurRadius: number;
  /** Alpha of the page-colour tint under the blur; keeps the tab glyphs readable. */
  tintAlpha: number;
}

/** Returns the frozen bottom bar material consumed by the root shell. */
export function bottomBarStyle(): HdsBottomBarStyle {
  return { blurRadius: 24, tintAlpha: 0.4 };
}

/** Bottom bar structure for HdsTabs: divider mode, no swipe switching, no bar animation. */
export interface HdsTabBarStyle {
  /** DividerMode.VISIBLE keeps the hairline on screen at all times. */
  dividerMode: number;
  scrollable: boolean;
  animationDuration: number;
}

/** Returns the frozen bottom bar switches consumed by the root shell. */
export function tabBarStyle(): HdsTabBarStyle {
  return {
    dividerMode: 0,
    scrollable: false,
    animationDuration: 0
  };
}

/** Feedback bar style for HdsSnackBar: neutral surface and ink, timed dismissal, close only. */
export interface HdsSnackbarStyle {
  backgroundKey: string;
  contentKey: string;
  titleKey: string;
  durationMs: number;
  /** SnackBarOperationType.CLOSE_BUTTON_ONLY. */
  operationType: number;
}

/** Returns the frozen feedback values consumed by showFeedback. */
export function snackbarStyle(): HdsSnackbarStyle {
  return {
    backgroundKey: 'surface',
    contentKey: 'ink',
    titleKey: 'ink',
    durationMs: 5000,
    operationType: 1
  };
}

/** Action bar style for HdsActionBar: opaque surface backboard, no blur, horizontal layout. */
export interface HdsActionBarStyle {
  backgroundKey: string;
  /** BlurStyle.NONE. */
  blurStyle: number;
  isHorizontal: boolean;
}

/** Returns the frozen action bar values consumed by the chat input bar. */
export function actionBarStyle(): HdsActionBarStyle {
  return { backgroundKey: 'surface', blurStyle: 0, isHorizontal: true };
}