/** The object editors and the two reading panels that open as half-modal sheets, one at a time. */
export type RunSheetKind = 'evidence' | 'cost' | 'anchor' | 'other' | 'act' | 'material' | 'more';

/**
 * Which sheet is open after a request. A new request replaces the current sheet and a
 * null request closes it, so at most one sheet is ever open.
 */
export function nextSheet(current: RunSheetKind | null, requested: RunSheetKind | null): RunSheetKind | null {
  if (requested === current) {
    return current;
  }
  return requested;
}
