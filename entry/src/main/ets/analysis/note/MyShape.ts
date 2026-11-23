import { ExperienceMaterial } from '../../model/ExperienceMaterial';
import { SecurityLevel } from '../../model/SecurityLevel';
import { LexiconEntry, isRenamed } from '../../model/Lexicon';
import { YearRings } from './Rings';
import { isAuthorTrace } from './AuthorTrace';

/** How many lines and how many words the figure carries; every slot may stay empty. */
export const SHAPE_SENTENCE_COUNT = 3;
export const SHAPE_WORD_COUNT = 3;

export interface ShapeSentence {
  /** The material this line comes from, so the figure follows the record. */
  id: string;
  text: string;
}

export interface ShapeWord {
  key: string;
  term: string;
}

export interface MyShape {
  rings: YearRings;
  sentences: ShapeSentence[];
  words: ShapeWord[];
  /** True when the year holds no trace; the figure is then one empty circle. */
  empty: boolean;
}

export const SHAPE_EMPTY_NOTICE = '还没有痕迹。';

export const SHAPE_CANNOT_SAY: string[] = [
  '形状只由痕迹的量与分布长成，不反映任何级别',
  '三句话与三个词全部可以空着，空着形状仍然成立'
];

function readable(item: ExperienceMaterial): boolean {
  return item.deleted !== true && item.level !== SecurityLevel.SEALED;
}

/** Resolves the picked ids against the records, keeping the author's order. */
export function resolveSentences(ids: string[], materials: ExperienceMaterial[]): ShapeSentence[] {
  const lines: ShapeSentence[] = [];
  for (const id of ids) {
    if (lines.length >= SHAPE_SENTENCE_COUNT) {
      break;
    }
    if (lines.some((line: ShapeSentence) => line.id === id)) {
      continue;
    }
    const found = materials.find((item: ExperienceMaterial) => item.id === id);
    if (found === undefined || !readable(found) || found.text.trim().length === 0) {
      continue;
    }
    lines.push({ id: id, text: found.text.trim() });
  }
  return lines;
}

/** Only words the author actually renamed appear; the app's own defaults never do. */
export function resolveWords(keys: string[], entries: LexiconEntry[]): ShapeWord[] {
  const words: ShapeWord[] = [];
  for (const key of keys) {
    if (words.length >= SHAPE_WORD_COUNT) {
      break;
    }
    if (words.some((word: ShapeWord) => word.key === key)) {
      continue;
    }
    const found = entries.find((entry: LexiconEntry) => entry.key === key);
    if (found === undefined || !isRenamed(found)) {
      continue;
    }
    words.push({ key: key, term: found.term });
  }
  return words;
}

/** How many times the author's own writing uses one word. Another person's words do not count. */
export function termUseCount(term: string, materials: ExperienceMaterial[]): number {
  const word = term.trim();
  if (word.length === 0) {
    return 0;
  }
  let count = 0;
  for (const item of materials) {
    if (!isAuthorTrace(item)) {
      continue;
    }
    count += item.text.split(word).length - 1;
  }
  return count;
}

/**
 * The words shown before the author picks any: the three they use most in their own writing.
 * Equal counts fall back to the more recently renamed one; nothing here ranks the author.
 */
export function defaultWordKeys(entries: LexiconEntry[], materials: ExperienceMaterial[]): string[] {
  const renamed = entries.filter((entry: LexiconEntry) => isRenamed(entry));
  const uses: Map<string, number> = new Map<string, number>();
  for (const entry of renamed) {
    uses.set(entry.key, termUseCount(entry.term, materials));
  }
  renamed.sort((left: LexiconEntry, right: LexiconEntry) => {
    const gap = (uses.get(right.key) ?? 0) - (uses.get(left.key) ?? 0);
    return gap !== 0 ? gap : right.createdAt - left.createdAt;
  });
  return renamed.slice(0, SHAPE_WORD_COUNT).map((entry: LexiconEntry) => entry.key);
}

/** Traces the author may pick a line from, newest first; sealed and deleted ones never appear. */
export function sentenceCandidates(materials: ExperienceMaterial[], limit: number): ExperienceMaterial[] {
  const picked: ExperienceMaterial[] = [];
  for (const item of materials) {
    if (picked.length >= limit) {
      break;
    }
    if (readable(item) && item.text.trim().length > 0) {
      picked.push(item);
    }
  }
  return picked;
}

/** Assembles the figure. Nothing here rates the author; it only reads what was recorded. */
export function buildShape(rings: YearRings, materials: ExperienceMaterial[], sentenceIds: string[],
  entries: LexiconEntry[], wordKeys: string[]): MyShape {
  return {
    rings: rings,
    sentences: resolveSentences(sentenceIds, materials),
    words: resolveWords(wordKeys, entries),
    empty: rings.total === 0
  };
}