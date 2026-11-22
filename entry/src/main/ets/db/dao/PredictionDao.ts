import { relationalStore } from '@kit.ArkData';
import { Prediction } from '../../model/Prediction';
import { NO_OUTCOME, outcomeFromLegacy, PredictionOutcome } from '../../model/PredictionOutcome';
import { PredictionStatus } from '../../model/PredictionStatus';
import { SecurityLevel } from '../../model/SecurityLevel';
import { ClaimScope, toClaimScope } from '../../model/ClaimScope';
import { DB_TABLES, PREDICTION_COLS } from '../DbConstants';

/** Data access for the prediction table. */
export class PredictionDao {
  private store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  /**
   * Reads a text column that may be absent when an ALTER was skipped; those migrations swallow
   * their errors, so a missing column must degrade to an empty string rather than throw.
   */
  private static readText(resultSet: relationalStore.ResultSet, column: string): string {
    const index = resultSet.getColumnIndex(column);
    return index < 0 || resultSet.isColumnNull(index) ? '' : resultSet.getString(index);
  }

  /** Inserts a prediction, returns the row id. */
  async insert(prediction: Prediction): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [PREDICTION_COLS.ID]: prediction.id,
      [PREDICTION_COLS.TARGET]: prediction.target,
      [PREDICTION_COLS.JUDGMENT]: prediction.judgment,
      [PREDICTION_COLS.CONFIDENCE]: prediction.confidence,
      [PREDICTION_COLS.REASON]: prediction.reason,
      [PREDICTION_COLS.SETTLEMENT_DATE]: prediction.settlementDate,
      [PREDICTION_COLS.STATUS]: prediction.status,
      [PREDICTION_COLS.ACTUAL_RESULT]: prediction.actualResult,
      [PREDICTION_COLS.HIT]: prediction.hit === null ? null : (prediction.hit ? 1 : 0),
      [PREDICTION_COLS.VERSION]: prediction.version,
      [PREDICTION_COLS.ROOT_ID]: prediction.rootId ?? prediction.id,
      [PREDICTION_COLS.LEVEL]: prediction.level ?? SecurityLevel.LOCAL_ONLY,
      [PREDICTION_COLS.OUTCOME]: prediction.outcome ?? NO_OUTCOME,
      [PREDICTION_COLS.SCOPE]: prediction.scope ?? '',
      [PREDICTION_COLS.FALSIFICATION]: prediction.falsification ?? '',
      [PREDICTION_COLS.UNKNOWNS]: prediction.unknowns ?? '',
      [PREDICTION_COLS.REVISION_REASON]: prediction.revisionReason ?? '',
      [PREDICTION_COLS.INVALIDATED]: prediction.invalidated ?? '',
      [PREDICTION_COLS.PRESERVED]: prediction.preserved ?? '',
      [PREDICTION_COLS.REPOSITIONED]: prediction.repositioned ?? '',
      [PREDICTION_COLS.EVIDENCE_LEVEL]: prediction.evidenceLevel ?? '',
      [PREDICTION_COLS.MISSING]: prediction.missing ?? '',
      [PREDICTION_COLS.EXPLANATORY_GAIN]: prediction.explanatoryGain ?? '',
      [PREDICTION_COLS.CLAIM_SCOPE]: prediction.claimScope ?? 'my_model',
      [PREDICTION_COLS.DOWNGRADE_REASON]: prediction.downgradeReason ?? '',
      [PREDICTION_COLS.MODEL_ID]: prediction.modelId ?? '',
      [PREDICTION_COLS.OCCURRED_AT]: prediction.occurredAt ?? '',
      [PREDICTION_COLS.TYPE_LABEL]: prediction.typeLabel ?? '',
      [PREDICTION_COLS.CREATED_AT]: prediction.createdAt
    };
    return this.store.insert(DB_TABLES.PREDICTION, values);
  }

  /** Stores the reach this claim asserts and why its evidence cannot carry more. */
  async setClaimReach(id: string, scope: ClaimScope, reason: string): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [PREDICTION_COLS.CLAIM_SCOPE]: scope,
      [PREDICTION_COLS.DOWNGRADE_REASON]: reason
    };
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.PREDICTION);
    predicates.equalTo(PREDICTION_COLS.ID, id);
    return this.store.update(values, predicates);
  }

  /**
   * Settles the newest version of a prediction. Only hold and fail set the legacy hit flag;
   * the other three outcomes leave it null so the binary hit rate ignores them.
   */
  async settle(id: string, actualResult: string, outcome: PredictionOutcome,
    evidenceLevel: string = '', settlementDate: string = '', occurredAt: string = ''): Promise<number> {
    const latest = await this.queryById(id);
    if (latest === null) {
      return 0;
    }
    const hitValue: number | null = outcome === 'hold' ? 1 : (outcome === 'fail' ? 0 : null);
    const values: relationalStore.ValuesBucket = {
      [PREDICTION_COLS.STATUS]: PredictionStatus.SETTLED,
      [PREDICTION_COLS.ACTUAL_RESULT]: actualResult,
      [PREDICTION_COLS.HIT]: hitValue,
      [PREDICTION_COLS.OUTCOME]: outcome,
      [PREDICTION_COLS.EVIDENCE_LEVEL]: evidenceLevel
    };
    if (occurredAt.length > 0) {
      values[PREDICTION_COLS.OCCURRED_AT] = occurredAt;
    }
    if (settlementDate.length > 0) {
      values[PREDICTION_COLS.SETTLEMENT_DATE] = settlementDate;
    }
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.PREDICTION);
    predicates.equalTo(PREDICTION_COLS.ID, latest.id);
    return this.store.update(values, predicates);
  }

  /** Records type language as a lead; it changes no other field of the judgment. */
  async setTypeLabel(id: string, label: string): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [PREDICTION_COLS.TYPE_LABEL]: label
    };
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.PREDICTION);
    predicates.equalTo(PREDICTION_COLS.ID, id);
    return this.store.update(values, predicates);
  }

  /** Returns the newest version of every prediction. */
  async queryAll(): Promise<Prediction[]> {
    return this.latestByRoot(await this.queryWith(new relationalStore.RdbPredicates(DB_TABLES.PREDICTION)));
  }

  /** Returns predictions of one status. */
  async queryByStatus(status: PredictionStatus): Promise<Prediction[]> {
    return this.queryPage(status, 1000, 0);
  }

  /** Returns one page of predictions, optionally filtered by status. */
  async queryPage(status: PredictionStatus | null, limit: number, offset: number): Promise<Prediction[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.PREDICTION);
    if (status !== null) {
      predicates.equalTo(PREDICTION_COLS.STATUS, status);
    }
    predicates.orderByAsc(PREDICTION_COLS.SETTLEMENT_DATE);
    const latest = this.latestByRoot(await this.queryWith(predicates));
    return latest.slice(Math.max(0, offset), Math.max(0, offset) + limit);
  }

  /** Returns the newest version of one prediction by any version id, or null when it does not exist. */
  async queryById(id: string): Promise<Prediction | null> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.PREDICTION);
    predicates.equalTo(PREDICTION_COLS.ID, id).limitAs(1);
    const rows = await this.queryWith(predicates);
    if (rows.length === 0) {
      return null;
    }
    const rootId = rows[0].rootId !== undefined && rows[0].rootId.length > 0 ? rows[0].rootId : rows[0].id;
    const versions = new relationalStore.RdbPredicates(DB_TABLES.PREDICTION);
    versions.equalTo(PREDICTION_COLS.ROOT_ID, rootId).orderByDesc(PREDICTION_COLS.VERSION).limitAs(1);
    const latest = await this.queryWith(versions);
    return latest.length > 0 ? latest[0] : rows[0];
  }

  /** Returns every version of one prediction, oldest first. */
  async queryVersions(rootId: string): Promise<Prediction[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.PREDICTION);
    predicates.equalTo(PREDICTION_COLS.ROOT_ID, rootId).orderByAsc(PREDICTION_COLS.VERSION);
    return this.queryWith(predicates);
  }

  private latestByRoot(predictions: Prediction[]): Prediction[] {
    const newest: Map<string, Prediction> = new Map();
    for (const prediction of predictions) {
      const root = prediction.rootId !== undefined && prediction.rootId.length > 0 ? prediction.rootId : prediction.id;
      const current = newest.get(root);
      if (current === undefined || prediction.version > current.version) {
        newest.set(root, prediction);
      }
    }
    return Array.from(newest.values());
  }

  private async queryWith(predicates: relationalStore.RdbPredicates): Promise<Prediction[]> {
    const resultSet = await this.store.query(predicates);
    try {
      const predictions: Prediction[] = [];
      while (resultSet.goToNextRow()) {
        predictions.push(this.mapRow(resultSet));
      }
      return predictions;
    } finally {
      resultSet.close();
    }
  }

  private mapRow(resultSet: relationalStore.ResultSet): Prediction {
    const hitIndex = resultSet.getColumnIndex(PREDICTION_COLS.HIT);
    const storedHit = resultSet.isColumnNull(hitIndex) ? null : resultSet.getLong(hitIndex) === 1;
    const confidenceIndex = resultSet.getColumnIndex(PREDICTION_COLS.CONFIDENCE);
    const storedOutcome = PredictionDao.readText(resultSet, PREDICTION_COLS.OUTCOME);
    // The outcome column is authoritative once written: the three non-binary results must read as
    // no hit at all, even though the numeric column may hold a leftover zero.
    const outcome = storedOutcome.length > 0 ? storedOutcome as PredictionOutcome : outcomeFromLegacy(storedHit);
    const hitValue: boolean | null = outcome === 'hold' ? true : (outcome === 'fail' ? false : null);
    return {
      id: resultSet.getString(resultSet.getColumnIndex(PREDICTION_COLS.ID)),
      target: resultSet.getString(resultSet.getColumnIndex(PREDICTION_COLS.TARGET)),
      judgment: resultSet.getString(resultSet.getColumnIndex(PREDICTION_COLS.JUDGMENT)),
      confidence: resultSet.isColumnNull(confidenceIndex) ? null : resultSet.getLong(confidenceIndex),
      reason: resultSet.getString(resultSet.getColumnIndex(PREDICTION_COLS.REASON)),
      settlementDate: resultSet.getString(resultSet.getColumnIndex(PREDICTION_COLS.SETTLEMENT_DATE)),
      status: resultSet.getString(resultSet.getColumnIndex(PREDICTION_COLS.STATUS)) as PredictionStatus,
      actualResult: resultSet.getString(resultSet.getColumnIndex(PREDICTION_COLS.ACTUAL_RESULT)),
      hit: hitValue,
      version: resultSet.getLong(resultSet.getColumnIndex(PREDICTION_COLS.VERSION)),
      rootId: resultSet.getString(resultSet.getColumnIndex(PREDICTION_COLS.ROOT_ID)),
      level: resultSet.getString(resultSet.getColumnIndex(PREDICTION_COLS.LEVEL)) as SecurityLevel,
      outcome: outcome,
      scope: PredictionDao.readText(resultSet, PREDICTION_COLS.SCOPE),
      falsification: PredictionDao.readText(resultSet, PREDICTION_COLS.FALSIFICATION),
      unknowns: PredictionDao.readText(resultSet, PREDICTION_COLS.UNKNOWNS),
      revisionReason: PredictionDao.readText(resultSet, PREDICTION_COLS.REVISION_REASON),
      invalidated: PredictionDao.readText(resultSet, PREDICTION_COLS.INVALIDATED),
      preserved: PredictionDao.readText(resultSet, PREDICTION_COLS.PRESERVED),
      repositioned: PredictionDao.readText(resultSet, PREDICTION_COLS.REPOSITIONED),
      evidenceLevel: PredictionDao.readText(resultSet, PREDICTION_COLS.EVIDENCE_LEVEL),
      missing: PredictionDao.readText(resultSet, PREDICTION_COLS.MISSING),
      explanatoryGain: PredictionDao.readText(resultSet, PREDICTION_COLS.EXPLANATORY_GAIN),
      claimScope: toClaimScope(PredictionDao.readText(resultSet, PREDICTION_COLS.CLAIM_SCOPE)),
      downgradeReason: PredictionDao.readText(resultSet, PREDICTION_COLS.DOWNGRADE_REASON),
      modelId: PredictionDao.readText(resultSet, PREDICTION_COLS.MODEL_ID),
      occurredAt: PredictionDao.readText(resultSet, PREDICTION_COLS.OCCURRED_AT),
      typeLabel: PredictionDao.readText(resultSet, PREDICTION_COLS.TYPE_LABEL),
      createdAt: resultSet.getLong(resultSet.getColumnIndex(PREDICTION_COLS.CREATED_AT))
    };
  }
}
