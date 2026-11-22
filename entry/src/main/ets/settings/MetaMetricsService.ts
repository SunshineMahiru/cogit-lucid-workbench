import { common } from '@kit.AbilityKit';
import { DbHelper } from '../db/DbHelper';
import { PromptAskDao } from '../db/dao/PromptAskDao';
import { RunDao } from '../db/dao/RunDao';
import {
  Internalization,
  internalization,
  mandatoryStepCount,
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
   * The mandatory count comes from the strictest form the app can take: a recorded joint
   * decision. Runs supply the meta share from the paths they actually walked.
   */
  async read(windowDays: number = 30, runLimit: number = 30,
    now: number = Date.now()): Promise<Internalization> {
    const asks = await this.asks.querySince(now - windowDays * 86400000);
    const runs = await this.runs.queryRecent(runLimit);
    let metaSeconds = 0;
    let totalSeconds = 0;
    for (const run of runs) {
      metaSeconds += metaSecondsOf(run.path);
      totalSeconds += Math.max(0, run.elapsedSeconds);
    }
    return internalization(mandatoryStepCount(true, true),
      repeatedPromptCount(asks, now, windowDays), metaSeconds, totalSeconds);
  }
}