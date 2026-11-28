import { common } from '@kit.AbilityKit';
import { SecurityLevel } from '../model/SecurityLevel';
import { NoteDepth, NoteDraft } from './NoteDraft';
import { QuickNoteService, YEAR_RING_TAG } from './QuickNoteService';

/** Tag that picks out one year's sentence. */
export function yearRingTag(year: number): string {
  return `${YEAR_RING_TAG}-${year}`;
}

/** The one sentence kept for a year; it lives in the encrypted note store and nowhere else. */
export class YearSentenceService {
  private notes: QuickNoteService;

  private constructor(notes: QuickNoteService) {
    this.notes = notes;
  }

  static async open(context: common.Context): Promise<YearSentenceService> {
    const notes = await QuickNoteService.open(context);
    return new YearSentenceService(notes);
  }

  /** Returns the newest sentence saved for the year; a year without one returns an empty string. */
  async load(year: number): Promise<string> {
    const event = await this.notes.findLatestByTag(yearRingTag(year));
    return event === null ? '' : event.content.trim();
  }

  /** Writes the year's sentence; a later save rewrites the same note, and blank text writes nothing. */
  async save(year: number, text: string): Promise<void> {
    const sentence = text.trim();
    if (sentence.length === 0) {
      return;
    }
    const draft = this.draft(year, sentence);
    const existing = await this.notes.findLatestByTag(yearRingTag(year));
    if (existing === null) {
      await this.notes.save(draft);
    } else {
      await this.notes.updateNote(existing.id, draft);
    }
  }

  private draft(year: number, sentence: string): NoteDraft {
    return {
      templateId: null,
      title: '',
      content: sentence,
      entries: [],
      tags: [YEAR_RING_TAG, yearRingTag(year)],
      relatedRelationIds: [],
      level: SecurityLevel.LOCAL_ONLY,
      materials: [],
      depth: NoteDepth.QUICK,
      timestamp: Date.now()
    };
  }
}
