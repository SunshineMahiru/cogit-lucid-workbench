import { TabKey } from '../navigation/TabItems';

type TabTopListener = () => void;

const listeners: Map<string, TabTopListener[]> = new Map<string, TabTopListener[]>();

/** Registers one scroll-to-top listener for a tab; duplicates are ignored. */
export function subscribeTabTop(key: TabKey, listener: TabTopListener): void {
  const current: TabTopListener[] = listeners.get(key) ?? [];
  if (!current.includes(listener)) {
    current.push(listener);
    listeners.set(key, current);
  }
}

/** Removes one scroll-to-top listener from a tab; unknown listeners are ignored. */
export function unsubscribeTabTop(key: TabKey, listener: TabTopListener): void {
  const current: TabTopListener[] = listeners.get(key) ?? [];
  const next: TabTopListener[] = [];
  for (const item of current) {
    if (item !== listener) {
      next.push(item);
    }
  }
  listeners.set(key, next);
}

/** Asks one tab to return to the top of its content; a second tap on the active tab. */
export function requestTabTop(key: TabKey): void {
  for (const listener of (listeners.get(key) ?? []).slice()) {
    listener();
  }
}
