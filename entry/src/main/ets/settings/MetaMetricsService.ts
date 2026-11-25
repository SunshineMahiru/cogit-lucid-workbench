import { common } from '@kit.AbilityKit';
import { DbHelper } from '../db/DbHelper';
import { EventDao } from '../db/dao/EventDao';
import { PromptAskDao } from '../db/dao/PromptAskDao';
import { RunDao } from '../db/dao/RunDao';
import { Event } from '../model/Event';
import { Run } from '../model/Run';
import {
  Internalization,
  PromptAsk,
  internalization,
  meanMandatorySteps,
  metaSecondsOf,
  repeatedPromptCount
} from '../analysis/meta/Internalization';
import {
  InternalizationAdvice,
  InternalizationTrend,
  InternalizationWindow,
  internalizationTrend,
  shouldReduceDefaults,
  trendAdvice
} from '../analysis/meta/InternalizationTrend';

/** What the two latest windows say about the app's own behaviour. */
export interface InternalizationReadout {
  current: InternalizationWindow;
  previous: InternalizationWindow;
  trend: InternalizationTrend;
  revisionProduced: boolean;
  reduceDefaults: boolean;
  advice: InternalizationAdvice;
}

/** Reads the app's own behaviour back as three quantities; nothing here is self-reported. */
export class MetaMetricsService {
  private asks: PromptAskDao;
  private runs: RunDao;
  private events: EventDao;

  private constructor(asks: PromptAskDao, runs: RunDao, events: EventDao) {
    this.asks = asks;
    this.runs = runs;
    this.events = events;
  }

  static async open(context: common.Context): Promise<MetaMetricsService> {
    const store = await DbHelper.init(context);
    return new MetaMetricsService(new PromptAskDao(store), new RunDao(store), new EventDao(store));
  }

  async recordAsk(promptKey: string, now: number = Date.now()): Promise<void> {
    if (promptKey.length === 0) {
      return;
    }
    await this.asks.record(promptKey, now);
  }

  /**
   * All three quantities come from what the app itself did: the steps it demanded, the
   * questions it repeated, and the time its own post-run check took.
   */
  async read(windowDays: number = 30, runLimit: number = 30,
    now: number = Date.now()): Promise<Internalization> {
    const asks = await this.asks.querySince(now - windowDays * 86400000);
    const runs = await this.runs.queryRecent(runLimit);
    let totalSeconds = 0;
    for (const run of runs) {
      totalSeconds += Math.max(0, run.elapsedSeconds);
    }
    return internalization(meanMandatorySteps(runs),
      repeatedPromptCount(asks, now, windowDays), metaSecondsOf(runs), totalSeconds);
  }

  /**
   * Compares the latest window against the one before it. The revision guard is wide:
   * any live note revised inside the current window means the author is still revising.
   */
  async readTrend(now: number = Date.now(), windowDays: number = 30): Promise<InternalizationReadout> {
    const span = windowDays * 86400000;
    const boundary = now - span;
    const since = now - span * 2;
    const runs = await this.runs.querySince(since);
    const asks = await this.asks.querySince(since);
    const currentRuns = runs.filter((run: Run): boolean => run.createdAt >= boundary && run.createdAt <= now);
    const previousRuns = runs.filter((run: Run): boolean => run.createdAt < boundary);
    const currentAsks = asks.filter((ask: PromptAsk): boolean => ask.shownAt >= boundary && ask.shownAt <= now);
    const previousAsks = asks.filter((ask: PromptAsk): boolean => ask.shownAt < boundary);
    const current = this.windowOf(currentRuns, currentAsks, now, windowDays);
    const previous = this.windowOf(previousRuns, previousAsks, boundary, windowDays);
    const events = await this.events.queryBetween(boundary, now);
    const revisionProduced = events.some((event: Event): boolean => (event.revisionOf ?? '').length > 0);
    const trend = internalizationTrend(current, previous);
    return {
      current: current,
      previous: previous,
      trend: trend,
      revisionProduced: revisionProduced,
      reduceDefaults: shouldReduceDefaults(trend, revisionProduced),
      advice: trendAdvice(trend)
    };
  }

  private windowOf(runs: Run[], asks: PromptAsk[], now: number, windowDays: number): InternalizationWindow {
    let totalSeconds = 0;
    for (const run of runs) {
      totalSeconds += Math.max(0, run.elapsedSeconds);
    }
    return {
      mandatorySteps: meanMandatorySteps(runs),
      repeatedPrompts: repeatedPromptCount(asks, now, windowDays),
      metaShare: totalSeconds <= 0 ? null : metaSecondsOf(runs) / totalSeconds
    };
  }
}