import { relationalStore } from '@kit.ArkData';
import { ClaimConversion, toConversionStatus, toOtherInput } from '../../model/ClaimConversion';
import { SecurityLevel } from '../../model/SecurityLevel';
import { CONVERSION_COLS, DB_TABLES } from '../DbConstants';

/** One conversion attempt per claim; a draft stays a draft until the five steps hold. */
export class ConversionDao {
  private store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async insert(item: ClaimConversion): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [CONVERSION_COLS.ID]: item.id,
      [CONVERSION_COLS.CLAIM_ID]: item.claimId,
      [CONVERSION_COLS.CREATED_AT]: item.createdAt,
      [CONVERSION_COLS.LEVEL]: item.level
    };
    this.writeFields(values, item);
    return this.store.insert(DB_TABLES.CLAIM_CONVERSION, values);
  }

  async update(item: ClaimConversion): Promise<number> {
    const values: relationalStore.ValuesBucket = {};
    this.writeFields(values, item);
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.CLAIM_CONVERSION);
    predicates.equalTo(CONVERSION_COLS.ID, item.id);
    return this.store.update(values, predicates);
  }

  async queryFor(claimId: string): Promise<ClaimConversion | null> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.CLAIM_CONVERSION);
    predicates.equalTo(CONVERSION_COLS.CLAIM_ID, claimId);
    predicates.notEqualTo(CONVERSION_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByDesc(CONVERSION_COLS.CREATED_AT);
    const resultSet = await this.store.query(predicates);
    let found: ClaimConversion | null = null;
    if (resultSet.goToNextRow()) {
      found = this.readRow(resultSet);
    }
    resultSet.close();
    return found;
  }

  /** Claim ids whose five steps are complete; only these may enter calibration. */
  async queryConvertedIds(): Promise<string[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.CLAIM_CONVERSION);
    predicates.equalTo(CONVERSION_COLS.STATUS, 'converted');
    predicates.notEqualTo(CONVERSION_COLS.LEVEL, SecurityLevel.SEALED);
    const resultSet = await this.store.query(predicates);
    const ids: string[] = [];
    while (resultSet.goToNextRow()) {
      ids.push(resultSet.getString(resultSet.getColumnIndex(CONVERSION_COLS.CLAIM_ID)));
    }
    resultSet.close();
    return ids;
  }

  private writeFields(values: relationalStore.ValuesBucket, item: ClaimConversion): void {
    values[CONVERSION_COLS.OBSERVED_SCOPE] = item.observedScope;
    values[CONVERSION_COLS.ALTERNATIVE] = item.alternative;
    values[CONVERSION_COLS.OTHER_INPUT] = item.otherInput;
    values[CONVERSION_COLS.OTHER_VOICE_ID] = item.otherVoiceId;
    values[CONVERSION_COLS.CRITERION] = item.criterion;
    values[CONVERSION_COLS.DUE_AT] = item.dueAt;
    values[CONVERSION_COLS.REACH_CONFIRMED] = item.reachConfirmed ? 1 : 0;
    values[CONVERSION_COLS.STATUS] = item.status;
    values[CONVERSION_COLS.LEVEL] = item.level;
  }

  private readRow(resultSet: relationalStore.ResultSet): ClaimConversion {
    return {
      id: ConversionDao.text(resultSet, CONVERSION_COLS.ID),
      claimId: ConversionDao.text(resultSet, CONVERSION_COLS.CLAIM_ID),
      observedScope: ConversionDao.text(resultSet, CONVERSION_COLS.OBSERVED_SCOPE),
      alternative: ConversionDao.text(resultSet, CONVERSION_COLS.ALTERNATIVE),
      otherInput: toOtherInput(ConversionDao.text(resultSet, CONVERSION_COLS.OTHER_INPUT)),
      otherVoiceId: ConversionDao.text(resultSet, CONVERSION_COLS.OTHER_VOICE_ID),
      criterion: ConversionDao.text(resultSet, CONVERSION_COLS.CRITERION),
      dueAt: ConversionDao.text(resultSet, CONVERSION_COLS.DUE_AT),
      reachConfirmed: ConversionDao.long(resultSet, CONVERSION_COLS.REACH_CONFIRMED) === 1,
      status: toConversionStatus(ConversionDao.text(resultSet, CONVERSION_COLS.STATUS)),
      level: ConversionDao.text(resultSet, CONVERSION_COLS.LEVEL) as SecurityLevel,
      createdAt: ConversionDao.long(resultSet, CONVERSION_COLS.CREATED_AT)
    };
  }

  private static text(resultSet: relationalStore.ResultSet, column: string): string {
    const index = resultSet.getColumnIndex(column);
    return index < 0 ? '' : resultSet.getString(index);
  }

  private static long(resultSet: relationalStore.ResultSet, column: string): number {
    const index = resultSet.getColumnIndex(column);
    return index < 0 ? 0 : resultSet.getLong(index);
  }
}