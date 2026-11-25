import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { PracticeAttempt } from '../analysis/calibration/PracticeStats';

const STORE_NAME = 'cogit_practice';
const ATTEMPTS_KEY = 'calibration_practice_v1';

function readAttempts(raw: Object): PracticeAttempt[] {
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
  const attempts: PracticeAttempt[] = [];
  for (const item of parsed as PracticeAttempt[]) {
    if (typeof item.id === 'string' && item.id.length > 0 &&
      typeof item.choice === 'number' && typeof item.outcome === 'number') {
      attempts.push({ id: item.id, choice: item.choice, outcome: item.outcome });
    }
  }
  return attempts;
}

/**
 * Practice answers, kept on the device only. Re-answering one exercise replaces its
 * previous attempt; clearing empties the whole store. Nothing here enters exports,
 * model context or any path off the device.
 */
export class PracticeStore {
  private prefs: preferences.Preferences;

  private constructor(prefs: preferences.Preferences) {
    this.prefs = prefs;
  }

  static async open(context: common.Context): Promise<PracticeStore> {
    const prefs = await preferences.getPreferences(context, { name: STORE_NAME });
    return new PracticeStore(prefs);
  }

  async loadAttempts(): Promise<PracticeAttempt[]> {
    return readAttempts(await this.prefs.get(ATTEMPTS_KEY, ''));
  }

  /** Saves one answer; an existing attempt for the same exercise id is replaced. */
  async saveAttempt(attempt: PracticeAttempt): Promise<PracticeAttempt[]> {
    const kept = (await this.loadAttempts()).filter((item: PracticeAttempt): boolean => {
      return item.id !== attempt.id;
    });
    kept.push({ id: attempt.id, choice: attempt.choice, outcome: attempt.outcome });
    await this.prefs.put(ATTEMPTS_KEY, JSON.stringify(kept));
    await this.prefs.flush();
    return kept;
  }

  /** Empties the whole practice store. */
  async clear(): Promise<void> {
    await this.prefs.put(ATTEMPTS_KEY, JSON.stringify([]));
    await this.prefs.flush();
  }
}