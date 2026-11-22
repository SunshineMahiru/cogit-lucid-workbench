import { relationalStore } from '@kit.ArkData';
import { ModelVersion, ModelStatus, toModelStatus } from '../../model/ModelVersion';
import { ModelChallenge, toVetoSource } from '../../model/ModelChallenge';
import { ClaimScope, toClaimScope } from '../../model/ClaimScope';
import { FailureSource, FailureTarget } from '../../analysis/model/Negation';
import { SecurityLevel } from '../../model/SecurityLevel';
import { DB_TABLES, MODEL_CHALLENGE_COLS, MODEL_VERSION_COLS } from '../DbConstants';
import { parseCoverageItems, parseModelVariables, parsePreservedItems, parseStringArray } from '../SafeJson';

/** Versions are append-only; a revision never rewrites the version it supersedes. */
export class ModelVersionDao {
  private store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async insert(model: ModelVersion): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [MODEL_VERSION_COLS.ID]: model.id,
      [MODEL_VERSION_COLS.ROOT_ID]: model.rootId,
      [MODEL_VERSION_COLS.VERSION]: model.version,
      [MODEL_VERSION_COLS.TITLE]: model.title,
      [MODEL_VERSION_COLS.STATEMENT]: model.statement,
      [MODEL_VERSION_COLS.VARIABLES]: JSON.stringify(model.variables),
      [MODEL_VERSION_COLS.SCOPE]: model.scope,
      [MODEL_VERSION_COLS.FALSIFICATION]: model.falsification,
      [MODEL_VERSION_COLS.UNKNOWNS]: model.unknowns,
      [MODEL_VERSION_COLS.SUPERSEDES]: model.supersedes,
      [MODEL_VERSION_COLS.REVISION_REASON]: model.revisionReason,
      [MODEL_VERSION_COLS.FAILURE_TARGET]: model.failureTarget,
      [MODEL_VERSION_COLS.FAILURE_SOURCES]: JSON.stringify(model.failureSources),
      [MODEL_VERSION_COLS.FAILURE_NOTE]: model.failureNote,
      [MODEL_VERSION_COLS.PRESERVED]: JSON.stringify(model.preserved),
      [MODEL_VERSION_COLS.KEPT_CASES]: JSON.stringify(model.keptCases),
      [MODEL_VERSION_COLS.FAILING_CASE]: model.failingCase,
      [MODEL_VERSION_COLS.COVERAGE]: JSON.stringify(model.coverage),
      [MODEL_VERSION_COLS.STATUS]: model.status,
      [MODEL_VERSION_COLS.LEVEL]: model.level,
      [MODEL_VERSION_COLS.CREATED_AT]: model.createdAt
    };
    return this.store.insert(DB_TABLES.MODEL_VERSION, values);
  }

  /** Every version of one model, oldest first, so the tree reads as a history. */
  async queryByRoot(rootId: string): Promise<ModelVersion[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.MODEL_VERSION);
    predicates.equalTo(MODEL_VERSION_COLS.ROOT_ID, rootId);
    predicates.notEqualTo(MODEL_VERSION_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByAsc(MODEL_VERSION_COLS.VERSION);
    return this.readAll(predicates);
  }

  /** Newest version of each model, newest model first. */
  async queryRecent(limit: number): Promise<ModelVersion[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.MODEL_VERSION);
    predicates.notEqualTo(MODEL_VERSION_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByDesc(MODEL_VERSION_COLS.CREATED_AT);
    predicates.limitAs(limit);
    return this.readAll(predicates);
  }

  async queryById(id: string): Promise<ModelVersion | null> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.MODEL_VERSION);
    predicates.equalTo(MODEL_VERSION_COLS.ID, id);
    const rows = await this.readAll(predicates);
    return rows.length > 0 ? rows[0] : null;
  }

  /** Only the status moves; the version text and its number are never rewritten here. */
  async setStatus(id: string, status: ModelStatus): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [MODEL_VERSION_COLS.STATUS]: status
    };
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.MODEL_VERSION);
    predicates.equalTo(MODEL_VERSION_COLS.ID, id);
    return this.store.update(values, predicates);
  }

  async insertChallenge(challenge: ModelChallenge): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [MODEL_CHALLENGE_COLS.ID]: challenge.id,
      [MODEL_CHALLENGE_COLS.MODEL_ID]: challenge.modelId,
      [MODEL_CHALLENGE_COLS.SOURCE]: challenge.source,
      [MODEL_CHALLENGE_COLS.TARGET_ID]: challenge.targetId,
      [MODEL_CHALLENGE_COLS.NOTE]: challenge.note,
      [MODEL_CHALLENGE_COLS.CREATED_AT]: challenge.createdAt,
      [MODEL_CHALLENGE_COLS.LEVEL]: challenge.level
    };
    return this.store.insert(DB_TABLES.MODEL_CHALLENGE, values);
  }

  async challengesFor(modelId: string): Promise<ModelChallenge[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.MODEL_CHALLENGE);
    predicates.equalTo(MODEL_CHALLENGE_COLS.MODEL_ID, modelId);
    predicates.notEqualTo(MODEL_CHALLENGE_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByAsc(MODEL_CHALLENGE_COLS.CREATED_AT);
    const resultSet = await this.store.query(predicates);
    const rows: ModelChallenge[] = [];
    while (resultSet.goToNextRow()) {
      rows.push({
        id: ModelVersionDao.challengeText(resultSet, MODEL_CHALLENGE_COLS.ID),
        modelId: ModelVersionDao.challengeText(resultSet, MODEL_CHALLENGE_COLS.MODEL_ID),
        source: toVetoSource(ModelVersionDao.challengeText(resultSet, MODEL_CHALLENGE_COLS.SOURCE)),
        targetId: ModelVersionDao.challengeText(resultSet, MODEL_CHALLENGE_COLS.TARGET_ID),
        note: ModelVersionDao.challengeText(resultSet, MODEL_CHALLENGE_COLS.NOTE),
        createdAt: ModelVersionDao.challengeLong(resultSet, MODEL_CHALLENGE_COLS.CREATED_AT),
        level: ModelVersionDao.challengeText(resultSet, MODEL_CHALLENGE_COLS.LEVEL) as SecurityLevel
      });
    }
    resultSet.close();
    return rows;
  }

  private static challengeText(resultSet: relationalStore.ResultSet, column: string): string {
    const index = resultSet.getColumnIndex(column);
    return index < 0 ? '' : resultSet.getString(index);
  }

  private static challengeLong(resultSet: relationalStore.ResultSet, column: string): number {
    const index = resultSet.getColumnIndex(column);
    return index < 0 ? 0 : resultSet.getLong(index);
  }

  private async readAll(predicates: relationalStore.RdbPredicates): Promise<ModelVersion[]> {
    const resultSet = await this.store.query(predicates);
    const rows: ModelVersion[] = [];
    while (resultSet.goToNextRow()) {
      rows.push(ModelVersionDao.read(resultSet));
    }
    resultSet.close();
    return rows;
  }

  private static readText(resultSet: relationalStore.ResultSet, column: string): string {
    const index = resultSet.getColumnIndex(column);
    return index < 0 ? '' : resultSet.getString(index);
  }

  private static readLong(resultSet: relationalStore.ResultSet, column: string): number {
    const index = resultSet.getColumnIndex(column);
    return index < 0 ? 0 : resultSet.getLong(index);
  }

  private static read(resultSet: relationalStore.ResultSet): ModelVersion {
    const sources: FailureSource[] = [];
    for (const value of parseStringArray(ModelVersionDao.readText(resultSet, MODEL_VERSION_COLS.FAILURE_SOURCES))) {
      sources.push(value as FailureSource);
    }
    return {
      id: ModelVersionDao.readText(resultSet, MODEL_VERSION_COLS.ID),
      rootId: ModelVersionDao.readText(resultSet, MODEL_VERSION_COLS.ROOT_ID),
      version: ModelVersionDao.readLong(resultSet, MODEL_VERSION_COLS.VERSION),
      title: ModelVersionDao.readText(resultSet, MODEL_VERSION_COLS.TITLE),
      statement: ModelVersionDao.readText(resultSet, MODEL_VERSION_COLS.STATEMENT),
      variables: parseModelVariables(ModelVersionDao.readText(resultSet, MODEL_VERSION_COLS.VARIABLES)),
      scope: toClaimScope(ModelVersionDao.readText(resultSet, MODEL_VERSION_COLS.SCOPE)),
      falsification: ModelVersionDao.readText(resultSet, MODEL_VERSION_COLS.FALSIFICATION),
      unknowns: ModelVersionDao.readText(resultSet, MODEL_VERSION_COLS.UNKNOWNS),
      supersedes: ModelVersionDao.readText(resultSet, MODEL_VERSION_COLS.SUPERSEDES),
      revisionReason: ModelVersionDao.readText(resultSet, MODEL_VERSION_COLS.REVISION_REASON),
      failureTarget: ModelVersionDao.readText(resultSet, MODEL_VERSION_COLS.FAILURE_TARGET) as FailureTarget | '',
      failureSources: sources,
      failureNote: ModelVersionDao.readText(resultSet, MODEL_VERSION_COLS.FAILURE_NOTE),
      preserved: parsePreservedItems(ModelVersionDao.readText(resultSet, MODEL_VERSION_COLS.PRESERVED)),
      keptCases: parseStringArray(ModelVersionDao.readText(resultSet, MODEL_VERSION_COLS.KEPT_CASES)),
      failingCase: ModelVersionDao.readText(resultSet, MODEL_VERSION_COLS.FAILING_CASE),
      coverage: parseCoverageItems(ModelVersionDao.readText(resultSet, MODEL_VERSION_COLS.COVERAGE)),
      status: toModelStatus(ModelVersionDao.readText(resultSet, MODEL_VERSION_COLS.STATUS)),
      level: ModelVersionDao.readText(resultSet, MODEL_VERSION_COLS.LEVEL) as SecurityLevel,
      createdAt: ModelVersionDao.readLong(resultSet, MODEL_VERSION_COLS.CREATED_AT)
    };
  }
}