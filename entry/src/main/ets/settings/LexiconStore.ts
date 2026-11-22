import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { LexiconEntry, createEntry } from '../model/Lexicon';
import { applyLexicon } from './Terms';

const STORE_NAME = 'cogit_lexicon';
const ENTRIES_KEY = 'lexicon_v1';

/** The author's own words, kept on the device; emptying it restores every default. */
export class LexiconStore {
  private prefs: preferences.Preferences;

  private constructor(prefs: preferences.Preferences) {
    this.prefs = prefs;
  }

  static async open(context: common.Context): Promise<LexiconStore> {
    const prefs = await preferences.getPreferences(context, { name: STORE_NAME });
    return new LexiconStore(prefs);
  }

  async load(): Promise<LexiconEntry[]> {
    const raw = await this.prefs.get(ENTRIES_KEY, '');
    const text = typeof raw === 'string' ? raw : '';
    if (text.trim().length === 0) {
      return [];
    }
    let parsed: Object;
    try {
      parsed = JSON.parse(text) as Object;
    } catch (error) {
      return [];
    }
    if (!Array.isArray(parsed)) {
      return [];
    }
    const entries: LexiconEntry[] = [];
    for (const item of parsed as Object[]) {
      const row = item as Record<string, Object>;
      const key = row.key;
      const term = row.term;
      if (typeof key !== 'string' || typeof term !== 'string') {
        continue;
      }
      const note = typeof row.note === 'string' ? row.note : '';
      const createdAt = typeof row.createdAt === 'number' ? row.createdAt : 0;
      entries.push({ key: key, term: term, note: note, createdAt: createdAt });
    }
    return entries;
  }

  /** Loads the words and puts them into effect for the running interface. */
  async activate(): Promise<LexiconEntry[]> {
    const entries = await this.load();
    applyLexicon(entries);
    return entries;
  }

  async setTerm(key: string, term: string, note: string, now: number = Date.now()): Promise<LexiconEntry[]> {
    const entries = await this.load();
    const kept = entries.filter((item: LexiconEntry): boolean => item.key !== key);
    if (term.trim().length > 0) {
      kept.push(createEntry(key, term, note, now));
    }
    await this.write(kept);
    return kept;
  }

  async remove(key: string): Promise<LexiconEntry[]> {
    const entries = await this.load();
    const kept = entries.filter((item: LexiconEntry): boolean => item.key !== key);
    await this.write(kept);
    return kept;
  }

  async clear(): Promise<void> {
    await this.write([]);
  }

  private async write(entries: LexiconEntry[]): Promise<void> {
    await this.prefs.put(ENTRIES_KEY, JSON.stringify(entries));
    await this.prefs.flush();
    applyLexicon(entries);
  }
}