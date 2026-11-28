/**
 * Frozen structural values for the HDS components. Colours are not named here: this module is
 * plain TypeScript, where the ArkUI resource function does not exist, so the official colour
 * tokens live in `theme/OfficialTokens.ets` and are resolved by the `.ets` consumers. This file
 * keeps only the switches each HDS component needs.
 */

/** Title bar structure for HdsNavDestination: only the scroll material switch remains here. */
export interface HdsTitleBarStyle {
  /** ScrollEffectType.COMMON_BLUR, the only blur type whose background stays customisable. */
  scrollEffectType: number;
  enableScrollEffect: boolean;
}

/** Returns the frozen title bar switches consumed by the shared destination shell. */
export function titleBarStyle(): HdsTitleBarStyle {
  return {
    scrollEffectType: 0,
    enableScrollEffect: true
  };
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