import { relationalStore } from '@kit.ArkData';
import {
  Critique,
  CritiqueTarget,
  toCritiqueKind,
  toCritiqueStatus,
  toCritiqueTarget,
  toCritiqueToward
} from '../../model/Critique';
import { SecurityLevel } from '../../model/SecurityLevel';
import { CRITIQUE_COLS, DB_TABLES } from '../DbConstants';

/** Critique entries; an unfinished one is kept, never silently dropped. */
export class CritiqueDao {
  private store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async insert(critique: Critique): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [CRITIQUE_COLS.ID]: critique.id,
      [CRITIQUE_COLS.TARGET_TYPE]: critique.targetType,
      [CRITIQUE_COLS.TARGET_ID]: critique.targetId,
      [CRITIQUE_COLS.KIND]: critique.kind,
      [CRITIQUE_COLS.TOWARD]: critique.toward,
      [CRITIQUE_COLS.CREATED_AT]: critique.createdAt,
      [CRITIQUE_COLS.LEVEL]: critique.level
    };
    this.writeFields(values, critique);
    return this.store.insert(DB_TABLES.CRITIQUE, values);
  }

  async update(critique: Critique): Promise<number> {
    const values: relationalStore.ValuesBucket = {};
    this.writeFields(values, critique);
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.CRITIQUE);
    predicates.equalTo(CRITIQUE_COLS.ID, critique.id);
    return this.store.update(values, predicates);
  }

  async queryFor(targetType: CritiqueTarget, targetId: string): Promise<Critique[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.CRITIQUE);
    predicates.equalTo(CRITIQUE_COLS.TARGET_TYPE, targetType);
    predicates.equalTo(CRITIQUE_COLS.TARGET_ID, targetId);
    predicates.notEqualTo(CRITIQUE_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByAsc(CRITIQUE_COLS.CREATED_AT);
    return this.readAll(predicates);
  }

  async queryRecent(limit: number): Promise<Critique[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.CRITIQUE);
    predicates.notEqualTo(CRITIQUE_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByDesc(CRITIQUE_COLS.CREATED_AT);
    predicates.limitAs(limit);
    return this.readAll(predicates);
  }

  private writeFields(values: relationalStore.ValuesBucket, critique: Critique): void {
    values[CRITIQUE_COLS.TEXT] = critique.text;
    values[CRITIQUE_COLS.IF_TRUE] = critique.ifTrue;
    values[CRITIQUE_COLS.IF_FALSE] = critique.ifFalse;
    values[CRITIQUE_COLS.ADDED_VARIABLE] = critique.addedVariable;
    values[CRITIQUE_COLS.STATUS] = critique.status;
    values[CRITIQUE_COLS.KIND] = critique.kind;
    values[CRITIQUE_COLS.TOWARD] = critique.toward;
    values[CRITIQUE_COLS.LEVEL] = critique.level;
  }

  private async readAll(predicates: relationalStore.RdbPredicates): Promise<Critique[]> {
    const resultSet = await this.store.query(predicates);
    const rows: Critique[] = [];
    while (resultSet.goToNextRow()) {
      rows.push({
        id: CritiqueDao.text(resultSet, CRITIQUE_COLS.ID),
        targetType: toCritiqueTarget(CritiqueDao.text(resultSet, CRITIQUE_COLS.TARGET_TYPE)),
        targetId: CritiqueDao.text(resultSet, CRITIQUE_COLS.TARGET_ID),
        kind: toCritiqueKind(CritiqueDao.text(resultSet, CRITIQUE_COLS.KIND)),
        toward: toCritiqueToward(CritiqueDao.text(resultSet, CRITIQUE_COLS.TOWARD)),
        text: CritiqueDao.text(resultSet, CRITIQUE_COLS.TEXT),
        ifTrue: CritiqueDao.text(resultSet, CRITIQUE_COLS.IF_TRUE),
        ifFalse: CritiqueDao.text(resultSet, CRITIQUE_COLS.IF_FALSE),
        addedVariable: CritiqueDao.text(resultSet, CRITIQUE_COLS.ADDED_VARIABLE),
        status: toCritiqueStatus(CritiqueDao.text(resultSet, CRITIQUE_COLS.STATUS)),
        level: CritiqueDao.text(resultSet, CRITIQUE_COLS.LEVEL) as SecurityLevel,
        createdAt: CritiqueDao.long(resultSet, CRITIQUE_COLS.CREATED_AT)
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
}