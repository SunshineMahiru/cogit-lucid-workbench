import { LexiconEntry, TERM_KEYS, defaultTerm } from '../model/Lexicon';

/**
 * The words the interface uses right now. An unset concept keeps the app's default, so
 * the lexicon can be emptied at any time without leaving a screen unnamed.
 */
let overrides: Map<string, string> = new Map<string, string>();

export function applyLexicon(entries: LexiconEntry[]): void {
  const next: Map<string, string> = new Map<string, string>();
  for (const entry of entries) {
    if (!TERM_KEYS.includes(entry.key)) {
      continue;
    }
    if (entry.term.trim().length > 0) {
      next.set(entry.key, entry.term.trim());
    }
  }
  overrides = next;
}

export function term(key: string): string {
  const value = overrides.get(key);
  return value === undefined ? defaultTerm(key) : value;
}

/** How many concepts the author has actually renamed; a count of words, not of activity. */
export function renamedCount(): number {
  let count = 0;
  overrides.forEach((value: string, key: string) => {
    if (value !== defaultTerm(key)) {
      count += 1;
    }
  });
  return count;
}

export function clearLexicon(): void {
  overrides = new Map<string, string>();
}