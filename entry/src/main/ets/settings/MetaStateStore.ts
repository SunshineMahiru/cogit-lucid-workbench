import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import {
  FatigueSnapshot,
  FatigueThresholds,
  defaultThresholds,
  sanitizeThresholds
} from '../analysis/meta/Fatigue';
import { appendFatigueSample } from '../analysis/meta/SelfReview';

/** How much the app monitors; the author can lower it at any time. */
export type MonitorLevel = 'full' | 'reduced' | 'silent';

const STORE_NAME = 'cogit_meta_state';
const LEVEL_KEY = 'monitor_level';
const NO_REASON_KEY = 'no_reason_mode';
const MIN_CYCLES_KEY = 'fatigue_min_cycles';
const COMMAND_SHARE_KEY = 'fatigue_command_share';
const ALERT_DAYS_KEY = 'fatigue_alert_days';
const REDUCE_AT_KEY = 'fatigue_reduce_at';
const SELF_REVIEW_KEY = 'last_self_review_at';
const AUTO_REDUCED_AT_KEY = 'auto_reduced_at';
const AUTO_REDUCED_CONDITIONS_KEY = 'auto_reduced_conditions';
const FATIGUE_SAMPLES_KEY = 'fatigue_samples';
const SELF_REVIEW_NOTE_KEY = 'last_self_review_note_id';

export interface MetaState {
  monitorLevel: MonitorLevel;
  /** Records actions without asking what they mean. */
  noReasonMode: boolean;
  thresholds: FatigueThresholds;
  lastSelfReviewAt: number;
  /** When the app last lowered itself, in epoch milliseconds; zero when it never did. */
  autoReducedAt: number;
  /** Condition keys of that lowering; the same set never lowers the app twice. */
  autoReducedConditions: string[];
  /** Condition-hit snapshots, oldest first; at most twelve. */
  fatigueSamples: FatigueSnapshot[];
  /** Event id of the pause action written by the last self-review; empty when none. */
  lastSelfReviewNoteId: string;
}

export function monitorLevelText(value: MonitorLevel): string {
  if (value === 'reduced') {
    return '减弱';
  }
  if (value === 'silent') {
    return '静默';
  }
  return '完整';
}

export function toMonitorLevel(value: string): MonitorLevel {
  if (value === 'reduced' || value === 'silent') {
    return value;
  }
  return 'full';
}

/**
 * The app's own running state, kept on the device. It is not a record about the person:
 * it holds how much the app is currently asking of them.
 */
export class MetaStateStore {
  private prefs: preferences.Preferences;

  private constructor(prefs: preferences.Preferences) {
    this.prefs = prefs;
  }

  static async open(context: common.Context): Promise<MetaStateStore> {
    const prefs = await preferences.getPreferences(context, { name: STORE_NAME });
    return new MetaStateStore(prefs);
  }

  async load(): Promise<MetaState> {
    const defaults = defaultThresholds();
    const level = await this.prefs.get(LEVEL_KEY, 'full');
    const noReason = await this.prefs.get(NO_REASON_KEY, false);
    const thresholds: FatigueThresholds = sanitizeThresholds({
      minCycles: await this.number(MIN_CYCLES_KEY, defaults.minCycles),
      internalCommandShare: await this.number(COMMAND_SHARE_KEY, defaults.internalCommandShare),
      alertDays: await this.number(ALERT_DAYS_KEY, defaults.alertDays),
      reduceAt: await this.number(REDUCE_AT_KEY, defaults.reduceAt)
    });
    return {
      monitorLevel: toMonitorLevel(typeof level === 'string' ? level : 'full'),
      noReasonMode: noReason === true,
      thresholds: thresholds,
      lastSelfReviewAt: await this.number(SELF_REVIEW_KEY, 0),
      autoReducedAt: await this.number(AUTO_REDUCED_AT_KEY, 0),
      autoReducedConditions: await this.stringList(AUTO_REDUCED_CONDITIONS_KEY),
      fatigueSamples: await this.samples(),
      lastSelfReviewNoteId: await this.text(SELF_REVIEW_NOTE_KEY, '')
    };
  }

  async setMonitorLevel(level: MonitorLevel): Promise<void> {
    await this.prefs.put(LEVEL_KEY, level);
    await this.prefs.flush();
  }

  async setNoReasonMode(on: boolean): Promise<void> {
    await this.prefs.put(NO_REASON_KEY, on);
    await this.prefs.flush();
  }

  async setThresholds(thresholds: FatigueThresholds): Promise<void> {
    const safe = sanitizeThresholds(thresholds);
    await this.prefs.put(MIN_CYCLES_KEY, safe.minCycles);
    await this.prefs.put(COMMAND_SHARE_KEY, safe.internalCommandShare);
    await this.prefs.put(ALERT_DAYS_KEY, safe.alertDays);
    await this.prefs.put(REDUCE_AT_KEY, safe.reduceAt);
    await this.prefs.flush();
  }

  async markSelfReview(now: number, noteId: string = ''): Promise<void> {
    await this.prefs.put(SELF_REVIEW_KEY, now);
    await this.prefs.put(SELF_REVIEW_NOTE_KEY, noteId);
    await this.prefs.flush();
  }

  /** Appends one condition-hit snapshot under the sample rules and keeps the list bounded. */
  async recordFatigueSample(sample: FatigueSnapshot): Promise<void> {
    const next = appendFatigueSample(await this.samples(), sample);
    await this.prefs.put(FATIGUE_SAMPLES_KEY, JSON.stringify(next));
    await this.prefs.flush();
  }

  /** Records one automatic lowering; the condition set decides whether it may happen again. */
  async markAutoReduction(now: number, conditions: string[]): Promise<void> {
    await this.prefs.put(AUTO_REDUCED_AT_KEY, now);
    await this.prefs.put(AUTO_REDUCED_CONDITIONS_KEY, JSON.stringify(conditions));
    await this.prefs.flush();
  }

  private async number(key: string, fallback: number): Promise<number> {
    const value = await this.prefs.get(key, fallback);
    return typeof value === 'number' ? value : fallback;
  }

  private async stringList(key: string): Promise<string[]> {
    const raw = await this.prefs.get(key, '[]');
    if (typeof raw !== 'string') {
      return [];
    }
    try {
      const parsed: string[] = JSON.parse(raw);
      return Array.isArray(parsed) ? parsed : [];
    } catch (error) {
      return [];
    }
  }

  private async text(key: string, fallback: string): Promise<string> {
    const value = await this.prefs.get(key, fallback);
    return typeof value === 'string' ? value : fallback;
  }

  private async samples(): Promise<FatigueSnapshot[]> {
    const raw = await this.prefs.get(FATIGUE_SAMPLES_KEY, '[]');
    if (typeof raw !== 'string') {
      return [];
    }
    try {
      const parsed: FatigueSnapshot[] = JSON.parse(raw);
      if (!Array.isArray(parsed)) {
        return [];
      }
      const rows: FatigueSnapshot[] = [];
      for (const item of parsed) {
        if (typeof item.at === 'number' && typeof item.firedCount === 'number') {
          rows.push({ at: item.at, firedCount: item.firedCount });
        }
      }
      return rows;
    } catch (error) {
      return [];
    }
  }
}