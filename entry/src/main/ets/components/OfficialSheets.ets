/**
 * Shared half-modal placement. A sheet takes the bottom edge on a phone-width window and the
 * centre from the medium band on, where a bottom sheet would span an unnecessarily wide face.
 */

/** Placement of a half-modal for the window the given context belongs to. */
export function officialSheetType(context: UIContext): SheetType {
  const band = context.getWindowWidthBreakpoint();
  return band === WidthBreakpoint.WIDTH_MD || band === WidthBreakpoint.WIDTH_LG ?
    SheetType.CENTER : SheetType.BOTTOM;
}
