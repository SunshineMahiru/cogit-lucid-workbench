import { common } from '@kit.AbilityKit';
import { DbHelper } from '../db/DbHelper';
import { RunDao } from '../db/dao/RunDao';
import { MetaStateStore } from '../settings/MetaStateStore';
import { QuickNoteService } from '../note/QuickNoteService';
import { createFreeformNoteDraft } from '../note/NoteDraftFactory';
import { NoteDraft } from '../note/NoteDraft';
import { SecurityLevel } from '../model/SecurityLevel';
import {
  SELF_REVIEW_WEEKS,
  SelfReviewOutcome,
  selfReview,
  weekStartOf,
  weeklyFiredCounts,
  weeklyRunCounts
} from '../analysis/meta/SelfReview';

/**
 * Reads the app's own four weeks. When monitoring rose without a fall, the app writes one pause
 * action into the trace; it never changes the monitor level, which stays the author's key.
 */
export class SelfReviewService {
  static async review(context: common.Context, now: number = Date.now()): Promise<SelfReviewOutcome> {
    const store = await MetaStateStore.open(context);
    const meta = await store.load();
    const database = await DbHelper.init(context);
    const runs = await new RunDao(database).querySince(
      weekStartOf(now) - (SELF_REVIEW_WEEKS - 1) * 7 * 86400000);
    const stamps: number[] = [];
    for (const run of runs) {
      stamps.push(run.createdAt);
    }
    const outcome = selfReview(weeklyRunCounts(stamps, now),
      weeklyFiredCounts(meta.fatigueSamples, now), meta.lastSelfReviewAt, now);
    if (!outcome.triggered) {
      return outcome;
    }
    const draft: NoteDraft = createFreeformNoteDraft();
    draft.content = outcome.pauseText;
    draft.level = SecurityLevel.LOCAL_ONLY;
    draft.materials = [{
      kind: 'existing_action',
      text: outcome.pauseText,
      source: 'direct',
      form: '',
      unproductive: true
    }];
    try {
      const saved = await (await QuickNoteService.open(context)).save(draft);
      await store.markSelfReview(now, saved.eventId);
    } catch (error) {
      // No marks on failure: the next evaluation retries from the same state.
    }
    return outcome;
  }
}
