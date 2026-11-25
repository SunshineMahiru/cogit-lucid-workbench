import { LexiconEntry, TERM_KEYS, defaultTerm } from '../model/Lexicon';

/** One private word kept in the export; only concepts the author actually renamed. */
export interface LexiconExportEntry {
  key: string;
  fallback: string;
  own: string;
}

/** Collects the author's own words; unset, unchanged and retired keys stay out. */
export function lexiconExportEntries(entries: LexiconEntry[]): LexiconExportEntry[] {
  const result: LexiconExportEntry[] = [];
  for (const entry of entries) {
    if (!TERM_KEYS.includes(entry.key)) {
      continue;
    }
    const own = entry.term.trim();
    if (own.length === 0 || own === defaultTerm(entry.key)) {
      continue;
    }
    result.push({
      key: entry.key,
      fallback: defaultTerm(entry.key),
      own: own
    });
  }
  return result;
}