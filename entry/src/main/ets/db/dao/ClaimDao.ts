import { relationalStore } from '@kit.ArkData';
import { Claim, toClaimStatus } from '../../model/Claim';
import { toClaimScope } from '../../model/ClaimScope';
import { toProbabilityBand } from '../../model/ProbabilityBand';
import { SecurityLevel } from '../../model/SecurityLevel';
import { CLAIM_COLS, DB_TABLES } from '../DbConstants';

/** Data access for the claim table. */
export class ClaimDao {
  private store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async insert(claim: Claim): Promise<number> {
    const values: relationalStore.ValuesBucket = {};
    this.writeFields(values, claim);
    values[CLAIM_COLS.ID] = claim.id;
    return this.store.insert(DB_TABLES.CLAIM, values);
  }

  async update(claim: Claim): Promise<number> {
    const values: relationalStore.ValuesBucket = {};
    this.writeFields(values, claim);
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.CLAIM);
    predicates.equalTo(CLAIM_COLS.ID, claim.id);
    return this.store.update(values, predicates);
  }

  async queryById(id: string): Promise<Claim | null> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.CLAIM);
    predicates.equalTo(CLAIM_COLS.ID, id);
    const resultSet = await this.store.query(predicates);
    try {
      return resultSet.goToNextRow() ? this.readRow(resultSet) : null;
    } finally {
      resultSet.close();
    }
  }

  /** Claims made under one model version, newest first. */
  async queryByModel(modelId: string): Promise<Claim[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.CLAIM);
    predicates.equalTo(CLAIM_COLS.MODEL_ID, modelId);
    predicates.notEqualTo(CLAIM_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByDesc(CLAIM_COLS.CREATED_AT);
    return this.queryList(predicates);
  }

  /** The claim projected from one prediction, or null when that prediction was never projected. */
  async queryByOrigin(originId: string): Promise<Claim | null> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.CLAIM);
    predicates.equalTo(CLAIM_COLS.ORIGIN_ID, originId);
    const resultSet = await this.store.query(predicates);
    try {
      return resultSet.goToNextRow() ? this.readRow(resultSet) : null;
    } finally {
      resultSet.close();
    }
  }

  /** Origin ids already in the table; the projection skips these. */
  async originIds(): Promise<string[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.CLAIM);
    predicates.notEqualTo(CLAIM_COLS.ORIGIN_ID, '');
    const resultSet = await this.store.query(predicates);
    try {
      const ids: string[] = [];
      const index = resultSet.getColumnIndex(CLAIM_COLS.ORIGIN_ID);
      while (resultSet.goToNextRow()) {
        ids.push(resultSet.getString(index));
      }
      return ids;
    } finally {
      resultSet.close();
    }
  }

  private async queryList(predicates: relationalStore.RdbPredicates): Promise<Claim[]> {
    const resultSet = await this.store.query(predicates);
    try {
      const claims: Claim[] = [];
      while (resultSet.goToNextRow()) {
        claims.push(this.readRow(resultSet));
      }
      return claims;
    } finally {
      resultSet.close();
    }
  }

  private writeFields(values: relationalStore.ValuesBucket, claim: Claim): void {
    values[CLAIM_COLS.TEXT] = claim.text;
    values[CLAIM_COLS.SCOPE] = claim.scope;
    values[CLAIM_COLS.PROBABILITY_BAND] = claim.probabilityBand;
    values[CLAIM_COLS.PROBABILITY_VALUE] = claim.probabilityValue;
    values[CLAIM_COLS.DOWNGRADE_REASON] = claim.downgradeReason;
    values[CLAIM_COLS.TESTABLE] = claim.testable ? 1 : 0;
    values[CLAIM_COLS.CRITERION] = claim.criterion;
    values[CLAIM_COLS.DUE_AT] = claim.dueAt;
    values[CLAIM_COLS.MODEL_ID] = claim.modelId;
    values[CLAIM_COLS.ROOT_ID] = claim.rootId;
    values[CLAIM_COLS.VERSION] = claim.version;
    values[CLAIM_COLS.STATUS] = claim.status;
    values[CLAIM_COLS.ORIGIN_ID] = claim.originId;
    values[CLAIM_COLS.LEVEL] = claim.level ?? SecurityLevel.LOCAL_ONLY;
    values[CLAIM_COLS.CREATED_AT] = claim.createdAt;
  }

  private readRow(resultSet: relationalStore.ResultSet): Claim {
    return {
      id: ClaimDao.text(resultSet, CLAIM_COLS.ID),
      text: ClaimDao.text(resultSet, CLAIM_COLS.TEXT),
      scope: toClaimScope(ClaimDao.text(resultSet, CLAIM_COLS.SCOPE)),
      probabilityBand: toProbabilityBand(ClaimDao.text(resultSet, CLAIM_COLS.PROBABILITY_BAND)),
      probabilityValue: ClaimDao.number(resultSet, CLAIM_COLS.PROBABILITY_VALUE),
      downgradeReason: ClaimDao.text(resultSet, CLAIM_COLS.DOWNGRADE_REASON),
      testable: ClaimDao.long(resultSet, CLAIM_COLS.TESTABLE) === 1,
      criterion: ClaimDao.text(resultSet, CLAIM_COLS.CRITERION),
      dueAt: ClaimDao.text(resultSet, CLAIM_COLS.DUE_AT),
      modelId: ClaimDao.text(resultSet, CLAIM_COLS.MODEL_ID),
      rootId: ClaimDao.text(resultSet, CLAIM_COLS.ROOT_ID),
      version: ClaimDao.long(resultSet, CLAIM_COLS.VERSION),
      status: toClaimStatus(ClaimDao.text(resultSet, CLAIM_COLS.STATUS)),
      originId: ClaimDao.text(resultSet, CLAIM_COLS.ORIGIN_ID),
      level: ClaimDao.text(resultSet, CLAIM_COLS.LEVEL) as SecurityLevel,
      createdAt: ClaimDao.long(resultSet, CLAIM_COLS.CREATED_AT)
    };
  }

  private static text(resultSet: relationalStore.ResultSet, column: string): string {
    const index = resultSet.getColumnIndex(column);
    return index < 0 || resultSet.isColumnNull(index) ? '' : resultSet.getString(index);
  }

  private static long(resultSet: relationalStore.ResultSet, column: string): number {
    const index = resultSet.getColumnIndex(column);
    return index < 0 || resultSet.isColumnNull(index) ? 0 : resultSet.getLong(index);
  }

  private static number(resultSet: relationalStore.ResultSet, column: string): number | null {
    const index = resultSet.getColumnIndex(column);
    return index < 0 || resultSet.isColumnNull(index) ? null : resultSet.getLong(index);
  }
}
