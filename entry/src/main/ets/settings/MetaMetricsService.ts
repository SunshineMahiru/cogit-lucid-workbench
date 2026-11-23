import { common } from '@kit.AbilityKit';
import { DbHelper } from '../db/DbHelper';
import { PromptAskDao } from '../db/dao/PromptAskDao';
import { RunDao } from '../db/dao/RunDao';
import {
  Internalization,
  internalization,
  meanMandatorySteps,
  metaSecondsOf,
  repeatedPromptCount
} from '../analysis/meta/Internalization';

/** Reads the app's own behaviour back as three quantities; nothing here is self-reported. */
export class MetaMetricsService {
  private asks: PromptAskDao;
  private runs: RunDao;

  private constructor(asks: PromptAskDao, runs: RunDao) {
    this.asks = asks;
    this.runs = runs;
  }

  static async open(context: common.Context): Promise<MetaMetricsService> {
    const store = await DbHelper.init(context);
    return new MetaMetricsService(new PromptAskDao(store), new RunDao(store));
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
}