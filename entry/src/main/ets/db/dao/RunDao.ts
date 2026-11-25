import { relationalStore } from '@kit.ArkData';
import { Run, RunBreadth, RunDepth, RunEndKind, RunPrecision, Situation, toRunEndKind } from '../../model/Run';
import { SecurityLevel } from '../../model/SecurityLevel';
import { DB_TABLES, RUN_COLS } from '../DbConstants';
import { parseMetaAnswers, parseRunExtensions, parseRunPath } from '../SafeJson';

/** Append-only access to the run table; a run is never edited after it ends. */
export class RunDao {
  private store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async insert(run: Run): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [RUN_COLS.ID]: run.id,
      [RUN_COLS.SOURCE_PLAN_NODE_ID]: run.sourcePlanNodeId,
      [RUN_COLS.PERIOD]: run.period,
      [RUN_COLS.REVIEW_ID]: run.reviewId,
      [RUN_COLS.SITUATION]: run.situation,
      [RUN_COLS.DEPTH]: run.depth,
      [RUN_COLS.BREADTH]: run.breadth,
      [RUN_COLS.PRECISION]: run.precision,
      [RUN_COLS.BUDGET_SECONDS]: run.budgetSeconds,
      [RUN_COLS.ELAPSED_SECONDS]: run.elapsedSeconds,
      [RUN_COLS.END_KIND]: run.endKind,
      [RUN_COLS.DISCARD_REASON]: run.discardReason,
      [RUN_COLS.PATH]: JSON.stringify(run.path),
      [RUN_COLS.EXTENSIONS]: JSON.stringify(run.extensions),
      [RUN_COLS.PRINCIPLE]: run.principle,
      [RUN_COLS.META_SECONDS]: run.metaSeconds,
      [RUN_COLS.META_ANSWERS]: JSON.stringify(run.metaAnswers),
      [RUN_COLS.META_SKIPPED]: run.metaSkipped ? 1 : 0,
      [RUN_COLS.DECIDED_RECORDED]: run.decidedRecorded ? 1 : 0,
      [RUN_COLS.JOINT_RECORDED]: run.jointRecorded ? 1 : 0,
      [RUN_COLS.LEVEL]: run.level,
      [RUN_COLS.CREATED_AT]: run.createdAt
    };
    return this.store.insert(DB_TABLES.RUN, values);
  }

  /** One run by id; level filtering is left to the caller's privacy boundary. */
  async queryById(id: string): Promise<Run | null> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.RUN);
    predicates.equalTo(RUN_COLS.ID, id);
    const resultSet = await this.store.query(predicates);
    try {
      if (resultSet.goToNextRow()) {
        return RunDao.read(resultSet);
      }
      return null;
    } finally {
      resultSet.close();
    }
  }

  /** Newest runs first, sealed rows excluded. */
  async queryRecent(limit: number): Promise<Run[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.RUN);
    predicates.notEqualTo(RUN_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByDesc(RUN_COLS.CREATED_AT);
    predicates.limitAs(limit);
    const resultSet = await this.store.query(predicates);
    const rows: Run[] = [];
    while (resultSet.goToNextRow()) {
      rows.push(RunDao.read(resultSet));
    }
    resultSet.close();
    return rows;
  }

  /** Sessions started at or after the given moment, oldest first; sealed rows excluded. */
  async querySince(startMs: number): Promise<Run[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.RUN);
    predicates.notEqualTo(RUN_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.greaterThanOrEqualTo(RUN_COLS.CREATED_AT, startMs);
    predicates.orderByAsc(RUN_COLS.CREATED_AT);
    const resultSet = await this.store.query(predicates);
    const rows: Run[] = [];
    while (resultSet.goToNextRow()) {
      rows.push(RunDao.read(resultSet));
    }
    resultSet.close();
    return rows;
  }

  /** Sessions that ended one particular way, newest first; sealed rows never appear. */
  async queryByEndKind(kind: RunEndKind, limit: number): Promise<Run[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.RUN);
    predicates.equalTo(RUN_COLS.END_KIND, kind);
    predicates.notEqualTo(RUN_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByDesc(RUN_COLS.CREATED_AT);
    predicates.limitAs(limit);
    const resultSet = await this.store.query(predicates);
    const rows: Run[] = [];
    while (resultSet.goToNextRow()) {
      rows.push(RunDao.read(resultSet));
    }
    resultSet.close();
    return rows;
  }

  /** Source plan node ids already projected; ordinary runs never count as sources. */
  async sourceIds(): Promise<string[]> {
    const resultSet = await this.store.querySql(
      `SELECT ${RUN_COLS.SOURCE_PLAN_NODE_ID} AS source FROM ${DB_TABLES.RUN} WHERE ${RUN_COLS.SOURCE_PLAN_NODE_ID} <> ''`);
    const ids: string[] = [];
    try {
      while (resultSet.goToNextRow()) {
        ids.push(RunDao.readText(resultSet, 'source'));
      }
    } finally {
      resultSet.close();
    }
    return ids;
  }

  async countByEndKind(kind: RunEndKind): Promise<number> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.RUN);
    predicates.equalTo(RUN_COLS.END_KIND, kind);
    predicates.notEqualTo(RUN_COLS.LEVEL, SecurityLevel.SEALED);
    const resultSet = await this.store.query(predicates);
    let total = 0;
    while (resultSet.goToNextRow()) {
      total += 1;
    }
    resultSet.close();
    return total;
  }

  private static readText(resultSet: relationalStore.ResultSet, column: string): string {
    const index = resultSet.getColumnIndex(column);
    return index < 0 ? '' : resultSet.getString(index);
  }

  private static readLong(resultSet: relationalStore.ResultSet, column: string): number {
    const index = resultSet.getColumnIndex(column);
    return index < 0 ? 0 : resultSet.getLong(index);
  }

  private static read(resultSet: relationalStore.ResultSet): Run {
    return {
      id: RunDao.readText(resultSet, RUN_COLS.ID),
      sourcePlanNodeId: RunDao.readText(resultSet, RUN_COLS.SOURCE_PLAN_NODE_ID),
      period: RunDao.readText(resultSet, RUN_COLS.PERIOD),
      reviewId: RunDao.readText(resultSet, RUN_COLS.REVIEW_ID),
      situation: RunDao.readText(resultSet, RUN_COLS.SITUATION) as Situation,
      depth: RunDao.readText(resultSet, RUN_COLS.DEPTH) as RunDepth,
      breadth: RunDao.readText(resultSet, RUN_COLS.BREADTH) as RunBreadth,
      precision: RunDao.readText(resultSet, RUN_COLS.PRECISION) as RunPrecision,
      budgetSeconds: RunDao.readLong(resultSet, RUN_COLS.BUDGET_SECONDS),
      elapsedSeconds: RunDao.readLong(resultSet, RUN_COLS.ELAPSED_SECONDS),
      endKind: toRunEndKind(RunDao.readText(resultSet, RUN_COLS.END_KIND)),
      discardReason: RunDao.readText(resultSet, RUN_COLS.DISCARD_REASON),
      path: parseRunPath(RunDao.readText(resultSet, RUN_COLS.PATH)),
      extensions: parseRunExtensions(RunDao.readText(resultSet, RUN_COLS.EXTENSIONS)),
      principle: RunDao.readText(resultSet, RUN_COLS.PRINCIPLE),
      metaSeconds: RunDao.readLong(resultSet, RUN_COLS.META_SECONDS),
      metaAnswers: parseMetaAnswers(RunDao.readText(resultSet, RUN_COLS.META_ANSWERS)),
      metaSkipped: RunDao.readLong(resultSet, RUN_COLS.META_SKIPPED) === 1,
      decidedRecorded: RunDao.readLong(resultSet, RUN_COLS.DECIDED_RECORDED) === 1,
      jointRecorded: RunDao.readLong(resultSet, RUN_COLS.JOINT_RECORDED) === 1,
      level: RunDao.readText(resultSet, RUN_COLS.LEVEL) as SecurityLevel,
      createdAt: RunDao.readLong(resultSet, RUN_COLS.CREATED_AT)
    };
  }
}