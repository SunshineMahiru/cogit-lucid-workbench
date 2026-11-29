import { common } from '@kit.AbilityKit';
import { DbHelper } from '../db/DbHelper';
import { CostNoteDao } from '../db/dao/CostNoteDao';
import { StatusRecordDao } from '../db/dao/StatusRecordDao';
import { CostNote, COST_DIMENSIONS } from '../model/CostNote';
import { StatusRecord } from '../model/StatusRecord';
import { SecurityLevel } from '../model/SecurityLevel';
import { AnalysisResult } from '../analysis/types';
import {
  BearerFlow,
  DayScores,
  DimensionTotal,
  RatedCost,
  ScissorPoint,
  bearerFlow,
  meanGap,
  scissorSeries,
  sumByDimension,
  toCostBearer,
  toCostReversibility
} from '../analysis/cost/CostLedger';

export interface CostReport {
  dimensions: DimensionTotal[];
  flow: AnalysisResult<BearerFlow>;
  scissor: ScissorPoint[];
  gap: number;
  costSamples: number;
  /** Rows written in the last seven days, for the root card's weekly line. */
  weekSamples: number;
  daySamples: number;
}

/** Reads the cost ledger and the two body self-ratings; sealed rows never take part. */
export class CostService {
  private costs: CostNoteDao;
  private status: StatusRecordDao;

  private constructor(costs: CostNoteDao, status: StatusRecordDao) {
    this.costs = costs;
    this.status = status;
  }

  static async open(context: common.Context): Promise<CostService> {
    const store = await DbHelper.init(context);
    return new CostService(new CostNoteDao(store), new StatusRecordDao(store));
  }

  async report(dayLimit: number = 14, now: number = Date.now()): Promise<CostReport> {
    const rows = await this.costs.queryAll();
    const rated: RatedCost[] = [];
    for (const note of rows) {
      rated.push(CostService.toRated(note));
    }
    const weekFloor = now - 7 * 24 * 60 * 60 * 1000;
    let weekSamples = 0;
    for (const note of rows) {
      if (note.createdAt >= weekFloor) {
        weekSamples += 1;
      }
    }
    const records = await this.status.queryAll();
    const days: DayScores[] = [];
    for (const record of records) {
      if (record.level === SecurityLevel.SEALED || record.deleted === true) {
        continue;
      }
      days.push({
        label: record.date,
        functionScore: record.functionScore ?? null,
        pleasureScore: record.pleasureScore ?? null
      });
    }
    days.sort((a: DayScores, b: DayScores): number => a.label < b.label ? -1 : 1);
    const window = days.slice(-dayLimit);
    const scissor = scissorSeries(window);
    return {
      dimensions: sumByDimension(rated, COST_DIMENSIONS),
      flow: bearerFlow(rated, now),
      scissor: scissor,
      gap: meanGap(scissor),
      costSamples: rated.length,
      weekSamples: weekSamples,
      daySamples: scissor.length
    };
  }

  private static toRated(note: CostNote): RatedCost {
    return {
      dimension: note.dimension,
      magnitude: note.magnitude ?? null,
      bearer: toCostBearer(note.bearer ?? 'unclear'),
      reversibility: toCostReversibility(note.reversibility ?? 'recoverable'),
      bearable: note.bearable
    };
  }
}