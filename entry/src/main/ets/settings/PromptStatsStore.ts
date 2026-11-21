import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { PromptStats } from '../analysis/meta/SubtractionMode';

const STORE_NAME = 'cogit_prompt_stats';
const SHOWN_KEY = 'prompt_shown';
const REFUSED_KEY = 'prompt_refused';

/** Counts review prompts actually displayed and actually refused, kept across restarts. */
export class PromptStatsStore {
  private prefs: preferences.Preferences;

  private constructor(prefs: preferences.Preferences) {
    this.prefs = prefs;
  }

  static async open(context: common.Context): Promise<PromptStatsStore> {
    const prefs = await preferences.getPreferences(context, { name: STORE_NAME });
    return new PromptStatsStore(prefs);
  }

  async load(): Promise<PromptStats> {
    const shown = await this.prefs.get(SHOWN_KEY, 0);
    const refused = await this.prefs.get(REFUSED_KEY, 0);
    return {
      shown: typeof shown === 'number' ? shown : 0,
      refused: typeof refused === 'number' ? refused : 0
    };
  }

  async recordShown(): Promise<PromptStats> {
    const current = await this.load();
    const next: PromptStats = { shown: current.shown + 1, refused: current.refused };
    await this.write(next);
    return next;
  }

  async recordRefused(): Promise<PromptStats> {
    const current = await this.load();
    const next: PromptStats = { shown: current.shown, refused: current.refused + 1 };
    await this.write(next);
    return next;
  }

  /** Clears both counters; used when the author leaves subtraction mode by writing. */
  async reset(): Promise<void> {
    await this.write({ shown: 0, refused: 0 });
  }

  private async write(stats: PromptStats): Promise<void> {
    await this.prefs.put(SHOWN_KEY, stats.shown);
    await this.prefs.put(REFUSED_KEY, stats.refused);
    await this.prefs.flush();
  }
}