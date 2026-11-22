import { common } from '@kit.AbilityKit';
import { DbHelper } from '../db/DbHelper';
import { VowDao } from '../db/dao/VowDao';
import { ReviewResultDao } from '../db/dao/ReviewResultDao';
import { StatusRecordDao } from '../db/dao/StatusRecordDao';
import { Vow, VowCycle, VowTrace, createVow, isCompleteCycle } from '../model/Vow';
import { ReviewResult } from '../model/ReviewResult';
import { StatusRecord } from '../model/StatusRecord';
import { SecurityLevel } from '../model/SecurityLevel';
import { CycleSample, FatigueSignal, FatigueThresholds, fatigueSignal } from '../analysis/meta/Fatigue';
import { ThresholdReadingRules } from '../analysis/status/ThresholdReadingRules';
import { ObservationRule, defaultObservationRule } from '../analysis/status/ObservationRule';

/** Vows, their turns and the fatigue signal read from the author's own records. */
export class VowService {
  private vows: VowDao;
  private reviews: ReviewResultDao;
  private status: StatusRecordDao;

  private constructor(vows: VowDao, reviews: ReviewResultDao, status: StatusRecordDao) {
    this.vows = vows;
    this.reviews = reviews;
    this.status = status;
  }

  static async open(context: common.Context): Promise<VowService> {
    const store = await DbHelper.init(context);
    return new VowService(new VowDao(store), new ReviewResultDao(store), new StatusRecordDao(store));
  }

  async create(text: string, now: number = Date.now()): Promise<Vow> {
    const vow = createVow(text, now);
    await this.vows.insert(vow);
    return vow;
  }

  async list(): Promise<Vow[]> {
    return this.vows.queryAll();
  }

  async save(vow: Vow): Promise<void> {
    await this.vows.update(vow);
  }

  async cycles(vowId: string): Promise<VowCycle[]> {
    return this.vows.cyclesFor(vowId);
  }

  /** Opens a turn; loss and rebuild are filled in later, not assumed. */
  async openCycle(vowId: string, now: number = Date.now()): Promise<VowCycle> {
    const cycle: VowCycle = {
      id: `vc_${now}`,
      vowId: vowId,
      builtAt: now,
      realizedAt: 0,
      lostAt: 0,
      rebuiltAt: 0,
      pleasure: null,
      bodyCost: '',
      relationCost: ''
    };
    await this.vows.insertCycle(cycle);
    return cycle;
  }

  async saveCycle(cycle: VowCycle): Promise<void> {
    await this.vows.updateCycle(cycle);
  }

  async addTrace(vowId: string, targetType: string, targetId: string,
    now: number = Date.now()): Promise<VowTrace> {
    const trace: VowTrace = {
      id: `vt_${now}`,
      vowId: vowId,
      targetType: targetType,
      targetId: targetId,
      createdAt: now
    };
    await this.vows.insertTrace(trace);
    return trace;
  }

  async traces(vowId: string): Promise<VowTrace[]> {
    return this.vows.tracesFor(vowId);
  }

  /**
   * Reads the five conditions off real records. Nothing here is self-reported about
   * fatigue itself: every input comes from turns, acts and body readings already written.
   */
  async signal(thresholds: FatigueThresholds, rule: ObservationRule = defaultObservationRule(),
    now: number = Date.now()): Promise<FatigueSignal> {
    const cycles = await this.vows.allCycles();
    const samples: CycleSample[] = cycles.map((cycle: VowCycle): CycleSample => {
      return { complete: isCompleteCycle(cycle), pleasure: cycle.pleasure };
    });
    const records = await this.reviews.queryRecent(30);
    const motivations: string[] = [];
    const reasonCounts: number[] = [];
    for (const record of records) {
      if (record.level === SecurityLevel.SEALED || record.payload === undefined) {
        continue;
      }
      const motivation = record.payload.motivation;
      if (motivation !== undefined && motivation.length > 0) {
        motivations.push(motivation);
      }
      if (record.payload.cost.trim().length > 0 || record.payload.revision.trim().length > 0) {
        reasonCounts.push(1);
      }
    }
    const days = await this.status.queryAll();
    const recent = days.filter((item: StatusRecord): boolean =>
      item.deleted !== true && item.level !== SecurityLevel.SEALED &&
      now - Date.parse(`${item.date}T00:00:00`) <= 7 * 86400000);
    const rules = new ThresholdReadingRules(rule);
    let alertDays = 0;
    for (const day of recent) {
      if (rules.evaluate(day).length > 0) {
        alertDays += 1;
      }
    }
    const pleasureTrend: (number | null)[] = samples
      .filter((item: CycleSample): boolean => item.complete)
      .map((item: CycleSample): number | null => item.pleasure);
    return fatigueSignal({
      cycles: samples,
      reasonCounts: reasonCounts,
      pleasureTrend: pleasureTrend,
      motivations: motivations,
      bodyAlertDays: alertDays,
      thresholds: thresholds
    });
  }
}