import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { SHAPE_SENTENCE_COUNT, SHAPE_WORD_COUNT } from '../analysis/note/MyShape';

const STORE_NAME = 'cogit_shape';
const SENTENCES_KEY = 'shape_sentences';
const WORDS_KEY = 'shape_words';

function readIds(raw: Object, limit: number): string[] {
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
  const ids: string[] = [];
  for (const item of parsed as Object[]) {
    if (ids.length >= limit) {
      break;
    }
    if (typeof item === 'string' && item.length > 0 && !ids.includes(item)) {
      ids.push(item);
    }
  }
  return ids;
}

/**
 * The lines and words the author picked for their own figure, kept on the device.
 * An empty saved list is a deliberate empty slot, distinct from never having picked.
 */
export class ShapeStore {
  private prefs: preferences.Preferences;

  private constructor(prefs: preferences.Preferences) {
    this.prefs = prefs;
  }

  static async open(context: common.Context): Promise<ShapeStore> {
    const prefs = await preferences.getPreferences(context, { name: STORE_NAME });
    return new ShapeStore(prefs);
  }

  async loadSentences(): Promise<string[]> {
    return readIds(await this.prefs.get(SENTENCES_KEY, ''), SHAPE_SENTENCE_COUNT);
  }

  /** Null when the author has never picked words, so the caller may show its own defaults. */
  async loadWords(): Promise<string[] | null> {
    const raw = await this.prefs.get(WORDS_KEY, '');
    const text = typeof raw === 'string' ? raw : '';
    return text.trim().length === 0 ? null : readIds(text, SHAPE_WORD_COUNT);
  }

  async saveSentences(ids: string[]): Promise<string[]> {
    const kept = ids.slice(0, SHAPE_SENTENCE_COUNT);
    await this.prefs.put(SENTENCES_KEY, JSON.stringify(kept));
    await this.prefs.flush();
    return kept;
  }

  async saveWords(keys: string[]): Promise<string[]> {
    const kept = keys.slice(0, SHAPE_WORD_COUNT);
    await this.prefs.put(WORDS_KEY, JSON.stringify(kept));
    await this.prefs.flush();
    return kept;
  }
}