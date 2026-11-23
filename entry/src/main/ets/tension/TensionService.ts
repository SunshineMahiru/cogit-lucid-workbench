import { common } from '@kit.AbilityKit';
import { DbHelper } from '../db/DbHelper';
import { TensionDao } from '../db/dao/TensionDao';
import {
  IndicatorKind,
  Tension,
  TensionCondition,
  TensionNature,
  TensionRank,
  TensionReview,
  TensionStatus,
  createTension
} from '../model/Tension';
import { RankAccuracy, RankReview, TensionScore, rankAccuracy, rankTensions } from '../analysis/tension/Decisiveness';
import { AnalysisResult } from '../analysis/types';

/** Tensions, their conditions and look-backs; the ranking only proposes a candidate. */
export class TensionService {
  private dao: TensionDao;

  private constructor(dao: TensionDao) {
    this.dao = dao;
  }

  static async open(context: common.Context): Promise<TensionService> {
    const store = await DbHelper.init(context);
    return new TensionService(new TensionDao(store));
  }

  async create(sideA: string, sideB: string, now: number = Date.now()): Promise<Tension> {
    const tension = createTension(sideA, sideB, now);
    await this.dao.insert(tension);
    return tension;
  }

  async list(): Promise<Tension[]> {
    return this.dao.queryAll();
  }

  /** Decisiveness ranking over the records that actually point at each tension. */
  async ranked(now: number = Date.now()): Promise<AnalysisResult<TensionScore[]>> {
    const refs = await this.dao.links();
    return rankTensions(refs, now);
  }

  /** Records the author's own judgement; the app never sets it from the ranking. */
  async judge(id: string, rank: TensionRank, nature: TensionNature, basis: string,
    status: TensionStatus, now: number = Date.now()): Promise<void> {
    await this.dao.updateJudgement(id, rank, nature, basis, status, now);
  }

  async addCondition(tensionId: string, text: string, kind: IndicatorKind, indicatorId: string,
    now: number = Date.now()): Promise<TensionCondition> {
    const condition: TensionCondition = {
      id: `tc_${now}`,
      tensionId: tensionId,
      text: text.trim(),
      indicatorKind: kind,
      indicatorId: indicatorId,
      firedAt: 0
    };
    await this.dao.insertCondition(condition);
    return condition;
  }

  async conditions(tensionId: string): Promise<TensionCondition[]> {
    return this.dao.conditionsFor(tensionId);
  }

  /** Marks a condition observed; the tension then surfaces as possibly transformed. */
  async fire(conditionId: string, now: number = Date.now()): Promise<void> {
    await this.dao.fireCondition(conditionId, now);
  }

  /** One look-back: which tension actually decided things, compared with the one judged then. */
  async review(tensionId: string, actualTensionId: string, missReason: string,
    now: number = Date.now()): Promise<TensionReview> {
    const review: TensionReview = {
      id: `tr_${now}`,
      tensionId: tensionId,
      reviewedAt: now,
      actualTensionId: actualTensionId,
      missReason: missReason.trim()
    };
    await this.dao.insertReview(review);
    return review;
  }

  async accuracy(): Promise<RankAccuracy> {
    const rows = await this.dao.reviews();
    const pairs: RankReview[] = rows.map((row: TensionReview): RankReview => {
      return { judgedPrimary: row.tensionId, actualPrimary: row.actualTensionId };
    });
    return rankAccuracy(pairs);
  }

  /** Links a record to a tension so the ranking rests on something real. */
  async link(tensionId: string, module: string, targetId: string,
    now: number = Date.now()): Promise<void> {
    await this.dao.insertLink(`tl_${now}`, tensionId, module, targetId, now);
  }

  async primaryCount(): Promise<number> {
    const rows = await this.dao.queryAll();
    return rows.filter((item: Tension): boolean => item.rank === 'primary' && item.status === 'active').length;
  }
}