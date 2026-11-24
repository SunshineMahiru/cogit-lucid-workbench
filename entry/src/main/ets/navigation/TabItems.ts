/** Keys of the three persistent root positions; the order is fixed and never user-editable. */
export enum TabKey {
  TRACE = 'trace',
  RUN = 'run',
  LIMIT = 'limit'
}

/** One bottom-bar position: label and the page-background group it follows. */
export interface TabItem {
  key: TabKey;
  label: string;
  /** Existing page-background group key owned by PageBackgroundService. */
  backgroundKey: string;
}

/**
 * The three root positions in their fixed order. The middle one is the run key: it opens the
 * start sheet instead of switching content, so no page sits behind it.
 */
export const TAB_ITEMS: TabItem[] = [
  { key: TabKey.TRACE, label: '痕迹', backgroundKey: 'note' },
  { key: TabKey.RUN, label: '运行', backgroundKey: 'home' },
  { key: TabKey.LIMIT, label: '限度', backgroundKey: 'status' }
];

/** Index of a tab key; unknown keys fall back to the trace position. */
export function tabIndex(key: TabKey): number {
  for (let index = 0; index < TAB_ITEMS.length; index += 1) {
    if (TAB_ITEMS[index].key === key) {
      return index;
    }
  }
  return tabIndex(TabKey.TRACE);
}

/** Tab key at a position; out-of-range indexes fall back to the trace position. */
export function tabKeyAt(index: number): TabKey {
  if (index < 0 || index >= TAB_ITEMS.length) {
    return TabKey.TRACE;
  }
  return TAB_ITEMS[index].key;
}

/** Tab item at a position; out-of-range indexes fall back to the trace position. */
export function tabItemAt(index: number): TabItem {
  if (index < 0 || index >= TAB_ITEMS.length) {
    return TAB_ITEMS[0];
  }
  return TAB_ITEMS[index];
}

/** Content index of a root position in the two-content tab container; the run key has no content. */
export function contentIndexFor(key: TabKey): number {
  if (key === TabKey.TRACE) {
    return 0;
  }
  if (key === TabKey.LIMIT) {
    return 1;
  }
  return -1;
}

/** Root position at a content index; out-of-range indexes fall back to the trace position. */
export function keyAtContentIndex(index: number): TabKey {
  if (index === 1) {
    return TabKey.LIMIT;
  }
  return TabKey.TRACE;
}