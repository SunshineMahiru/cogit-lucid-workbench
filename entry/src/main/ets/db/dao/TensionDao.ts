import { relationalStore } from '@kit.ArkData';
import {
  IndicatorKind,
  Tension,
  TensionCondition,
  TensionReview,
  toTensionNature,
  toTensionRank,
  toTensionStatus
} from '../../model/Tension';
import { SecurityLevel } from '../../model/SecurityLevel';
import { DB_TABLES, TENSION_COLS, TENSION_CONDITION_COLS, TENSION_LINK_COLS, TENSION_REVIEW_COLS } from '../DbConstants';
import { TensionRef } from '../../analysis/tension/Decisiveness';

/** Tensions with their conditions and look-backs; a judgement change appends a review. */
export class TensionDao {
  private store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async insert(tension: Tension): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [TENSION_COLS.ID]: tension.id,
      [TENSION_COLS.SIDE_A]: tension.sideA,
      [TENSION_COLS.SIDE_B]: tension.sideB,
      [TENSION_COLS.NATURE]: tension.nature,
      [TENSION_COLS.RANK]: tension.rank,
      [TENSION_COLS.JUDGED_AT]: tension.judgedAt,
      [TENSION_COLS.JUDGE_BASIS]: tension.judgeBasis,
      [TENSION_COLS.STATUS]: tension.status,
      [TENSION_COLS.LEVEL]: tension.level,
      [TENSION_COLS.CREATED_AT]: tension.createdAt
    };
    return this.store.insert(DB_TABLES.TENSION, values);
  }

  /** Updates the judgement in place; the previous judgement is kept as a review row. */
  async updateJudgement(id: string, rank: string, nature: string, basis: string,
    status: string, now: number): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [TENSION_COLS.RANK]: rank,
      [TENSION_COLS.NATURE]: nature,
      [TENSION_COLS.JUDGE_BASIS]: basis,
      [TENSION_COLS.STATUS]: status,
      [TENSION_COLS.JUDGED_AT]: now
    };
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.TENSION);
    predicates.equalTo(TENSION_COLS.ID, id);
    return this.store.update(values, predicates);
  }

  async queryAll(): Promise<Tension[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.TENSION);
    predicates.notEqualTo(TENSION_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByDesc(TENSION_COLS.JUDGED_AT);
    const resultSet = await this.store.query(predicates);
    const rows: Tension[] = [];
    while (resultSet.goToNextRow()) {
      rows.push(TensionDao.readTension(resultSet));
    }
    resultSet.close();
    return rows;
  }

  async insertCondition(condition: TensionCondition): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [TENSION_CONDITION_COLS.ID]: condition.id,
      [TENSION_CONDITION_COLS.TENSION_ID]: condition.tensionId,
      [TENSION_CONDITION_COLS.TEXT]: condition.text,
      [TENSION_CONDITION_COLS.INDICATOR_KIND]: condition.indicatorKind,
      [TENSION_CONDITION_COLS.INDICATOR_ID]: condition.indicatorId,
      [TENSION_CONDITION_COLS.FIRED_AT]: condition.firedAt
    };
    return this.store.insert(DB_TABLES.TENSION_CONDITION, values);
  }

  async conditionsFor(tensionId: string): Promise<TensionCondition[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.TENSION_CONDITION);
    predicates.equalTo(TENSION_CONDITION_COLS.TENSION_ID, tensionId);
    const resultSet = await this.store.query(predicates);
    const rows: TensionCondition[] = [];
    while (resultSet.goToNextRow()) {
      rows.push({
        id: TensionDao.text(resultSet, TENSION_CONDITION_COLS.ID),
        tensionId: TensionDao.text(resultSet, TENSION_CONDITION_COLS.TENSION_ID),
        text: TensionDao.text(resultSet, TENSION_CONDITION_COLS.TEXT),
        indicatorKind: TensionDao.text(resultSet, TENSION_CONDITION_COLS.INDICATOR_KIND) as IndicatorKind,
        indicatorId: TensionDao.text(resultSet, TENSION_CONDITION_COLS.INDICATOR_ID),
        firedAt: TensionDao.long(resultSet, TENSION_CONDITION_COLS.FIRED_AT)
      });
    }
    resultSet.close();
    return rows;
  }

  async fireCondition(id: string, now: number): Promise<number> {
    const values: relationalStore.ValuesBucket = { [TENSION_CONDITION_COLS.FIRED_AT]: now };
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.TENSION_CONDITION);
    predicates.equalTo(TENSION_CONDITION_COLS.ID, id);
    return this.store.update(values, predicates);
  }

  async insertReview(review: TensionReview): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [TENSION_REVIEW_COLS.ID]: review.id,
      [TENSION_REVIEW_COLS.TENSION_ID]: review.tensionId,
      [TENSION_REVIEW_COLS.REVIEWED_AT]: review.reviewedAt,
      [TENSION_REVIEW_COLS.ACTUAL_TENSION_ID]: review.actualTensionId,
      [TENSION_REVIEW_COLS.MISS_REASON]: review.missReason
    };
    return this.store.insert(DB_TABLES.TENSION_REVIEW, values);
  }

  async reviews(): Promise<TensionReview[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.TENSION_REVIEW);
    predicates.orderByDesc(TENSION_REVIEW_COLS.REVIEWED_AT);
    const resultSet = await this.store.query(predicates);
    const rows: TensionReview[] = [];
    while (resultSet.goToNextRow()) {
      rows.push({
        id: TensionDao.text(resultSet, TENSION_REVIEW_COLS.ID),
        tensionId: TensionDao.text(resultSet, TENSION_REVIEW_COLS.TENSION_ID),
        reviewedAt: TensionDao.long(resultSet, TENSION_REVIEW_COLS.REVIEWED_AT),
        actualTensionId: TensionDao.text(resultSet, TENSION_REVIEW_COLS.ACTUAL_TENSION_ID),
        missReason: TensionDao.text(resultSet, TENSION_REVIEW_COLS.MISS_REASON)
      });
    }
    resultSet.close();
    return rows;
  }

  /** Links a claim, act or plan item to a tension; the ranking counts these. */
  async insertLink(id: string, tensionId: string, module: string, targetId: string,
    now: number): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [TENSION_LINK_COLS.ID]: id,
      [TENSION_LINK_COLS.TENSION_ID]: tensionId,
      [TENSION_LINK_COLS.MODULE]: module,
      [TENSION_LINK_COLS.TARGET_ID]: targetId,
      [TENSION_LINK_COLS.CREATED_AT]: now
    };
    return this.store.insert(DB_TABLES.TENSION_LINK, values);
  }

  async links(): Promise<TensionRef[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.TENSION_LINK);
    const resultSet = await this.store.query(predicates);
    const rows: TensionRef[] = [];
    while (resultSet.goToNextRow()) {
      rows.push({
        tensionId: TensionDao.text(resultSet, TENSION_LINK_COLS.TENSION_ID),
        at: TensionDao.long(resultSet, TENSION_LINK_COLS.CREATED_AT)
      });
    }
    resultSet.close();
    return rows;
  }

  private static text(resultSet: relationalStore.ResultSet, column: string): string {
    const index = resultSet.getColumnIndex(column);
    return index < 0 ? '' : resultSet.getString(index);
  }

  private static long(resultSet: relationalStore.ResultSet, column: string): number {
    const index = resultSet.getColumnIndex(column);
    return index < 0 ? 0 : resultSet.getLong(index);
  }

  private static readTension(resultSet: relationalStore.ResultSet): Tension {
    return {
      id: TensionDao.text(resultSet, TENSION_COLS.ID),
      sideA: TensionDao.text(resultSet, TENSION_COLS.SIDE_A),
      sideB: TensionDao.text(resultSet, TENSION_COLS.SIDE_B),
      nature: toTensionNature(TensionDao.text(resultSet, TENSION_COLS.NATURE)),
      rank: toTensionRank(TensionDao.text(resultSet, TENSION_COLS.RANK)),
      judgedAt: TensionDao.long(resultSet, TENSION_COLS.JUDGED_AT),
      judgeBasis: TensionDao.text(resultSet, TENSION_COLS.JUDGE_BASIS),
      status: toTensionStatus(TensionDao.text(resultSet, TENSION_COLS.STATUS)),
      level: TensionDao.text(resultSet, TENSION_COLS.LEVEL) as SecurityLevel,
      createdAt: TensionDao.long(resultSet, TENSION_COLS.CREATED_AT)
    };
  }
}