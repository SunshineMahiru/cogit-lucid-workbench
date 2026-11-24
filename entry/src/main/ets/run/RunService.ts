import { common } from '@kit.AbilityKit';
import { DbHelper } from '../db/DbHelper';
import { RunDao } from '../db/dao/RunDao';
import { Run } from '../model/Run';

/** Append-only records of how each session ran and how it ended. */
export class RunService {
  private dao: RunDao;

  private constructor(dao: RunDao) {
    this.dao = dao;
  }

  static async open(context: common.Context): Promise<RunService> {
    const store = await DbHelper.init(context);
    return new RunService(new RunDao(store));
  }

  async record(run: Run): Promise<void> {
    await this.dao.insert(run);
  }

  /** One saved run by id; null when it no longer exists. */
  async find(runId: string): Promise<Run | null> {
    return this.dao.queryById(runId);
  }

  async recent(limit: number = 20): Promise<Run[]> {
    return this.dao.queryRecent(limit);
  }

  /** How many sessions the author chose to discard; a fact, never a failure count. */
  async discardedCount(): Promise<number> {
    return this.dao.countByEndKind('discarded');
  }

  /** What was let go, with the reason and the time already invested. */
  async letGo(limit: number = 50): Promise<Run[]> {
    return this.dao.queryByEndKind('discarded', limit);
  }
}