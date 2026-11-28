/** Keys of the four persistent root positions; the order is fixed and never user-editable. */
export enum TabKey {
  TRACE = 'trace',
  RUN = 'run',
  LIMIT = 'limit',
  MINE = 'mine'
}

/** One bottom-bar position: label, its lexicon key and the page-background group it follows. */
export interface TabItem {
  key: TabKey;
  label: string;
  /** Concept the bottom label is read from, so a renamed word reaches the bar. */
  termKey: string;
  /** Existing page-background group key owned by PageBackgroundService. */
  backgroundKey: string;
}

/** The four root positions in their fixed order, one equal share of the bottom bar each. */
export const TAB_ITEMS: TabItem[] = [
  { key: TabKey.TRACE, label: '痕迹', termKey: 'trace', backgroundKey: 'note' },
  { key: TabKey.RUN, label: '省察', termKey: 'review', backgroundKey: 'home' },
  { key: TabKey.LIMIT, label: '限度', termKey: 'limit', backgroundKey: 'status' },
  { key: TabKey.MINE, label: '我的', termKey: 'mine', backgroundKey: 'settings' }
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

/** Content index of a root position; every position owns one tab content. */
export function contentIndexFor(key: TabKey): number {
  return tabIndex(key);
}

/** Root position at a content index; out-of-range indexes fall back to the trace position. */
export function keyAtContentIndex(index: number): TabKey {
  return tabKeyAt(index);
}
