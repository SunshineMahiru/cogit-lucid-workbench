import { relationalStore } from '@kit.ArkData';
import { Gate, Inscription, toGateStatus, toSealShape } from '../../model/Gate';
import { Reread, RereadTarget, toRereadTarget } from '../../model/Reread';
import { SecurityLevel } from '../../model/SecurityLevel';
import { DB_TABLES, GATE_COLS, INSCRIPTION_COLS, MATERIAL_COLS, REREAD_COLS } from '../DbConstants';
import { queryCount } from '../QuerySupport';

/**
 * Gates, letters and rereads. The waiting moment and the seal are guarded in the update
 * predicates themselves, so no caller can shorten a wait or rewrite a sealed letter.
 */
export class GateDao {
  private store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async insert(gate: Gate): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [GATE_COLS.ID]: gate.id,
      [GATE_COLS.QUESTION]: gate.question,
      [GATE_COLS.ASKED_AT]: gate.askedAt,
      [GATE_COLS.EARLIEST_CONCLUSION_AT]: gate.earliestConclusionAt,
      [GATE_COLS.CONCLUSION]: gate.conclusion,
      [GATE_COLS.CONCLUDED_AT]: gate.concludedAt,
      [GATE_COLS.MODEL_ID]: gate.modelId,
      [GATE_COLS.STATUS]: gate.status,
      [GATE_COLS.LEVEL]: gate.level
    };
    return this.store.insert(DB_TABLES.GATE, values);
  }

  /** Writes the answer only while the gate is still outside and its day has arrived. */
  async answer(gate: Gate, now: number): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [GATE_COLS.CONCLUSION]: gate.conclusion,
      [GATE_COLS.CONCLUDED_AT]: gate.concludedAt,
      [GATE_COLS.STATUS]: gate.status
    };
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.GATE);
    predicates.equalTo(GATE_COLS.ID, gate.id);
    predicates.equalTo(GATE_COLS.STATUS, 'outside');
    predicates.lessThanOrEqualTo(GATE_COLS.EARLIEST_CONCLUSION_AT, now);
    return this.store.update(values, predicates);
  }

  /** Moves the waiting moment later; an earlier moment matches no row. */
  async extendWait(id: string, earliest: number): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [GATE_COLS.EARLIEST_CONCLUSION_AT]: earliest
    };
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.GATE);
    predicates.equalTo(GATE_COLS.ID, id);
    predicates.lessThanOrEqualTo(GATE_COLS.EARLIEST_CONCLUSION_AT, earliest);
    return this.store.update(values, predicates);
  }

  /** Links the question to the model it tests; the waiting moment is untouched. */
  async setModel(id: string, modelId: string): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [GATE_COLS.MODEL_ID]: modelId
    };
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.GATE);
    predicates.equalTo(GATE_COLS.ID, id);
    return this.store.update(values, predicates);
  }

  async queryAll(): Promise<Gate[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.GATE);
    predicates.notEqualTo(GATE_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByAsc(GATE_COLS.EARLIEST_CONCLUSION_AT);
    const resultSet = await this.store.query(predicates);
    const rows: Gate[] = [];
    while (resultSet.goToNextRow()) {
      rows.push({
        id: GateDao.text(resultSet, GATE_COLS.ID),
        question: GateDao.text(resultSet, GATE_COLS.QUESTION),
        askedAt: GateDao.long(resultSet, GATE_COLS.ASKED_AT),
        earliestConclusionAt: GateDao.long(resultSet, GATE_COLS.EARLIEST_CONCLUSION_AT),
        conclusion: GateDao.text(resultSet, GATE_COLS.CONCLUSION),
        concludedAt: GateDao.long(resultSet, GATE_COLS.CONCLUDED_AT),
        modelId: GateDao.text(resultSet, GATE_COLS.MODEL_ID),
        status: toGateStatus(GateDao.text(resultSet, GATE_COLS.STATUS)),
        level: GateDao.text(resultSet, GATE_COLS.LEVEL) as SecurityLevel
      });
    }
    resultSet.close();
    return rows;
  }

  /** Scenes recorded since the gate was asked; sealed and deleted rows never count. */
  async countScenesSince(since: number): Promise<number> {
    return queryCount(this.store,
      `SELECT COUNT(*) FROM ${DB_TABLES.EXPERIENCE_MATERIAL} ` +
      `WHERE ${MATERIAL_COLS.KIND} = 'scene' AND ${MATERIAL_COLS.DELETED} = 0 ` +
      `AND ${MATERIAL_COLS.LEVEL} <> ? AND ${MATERIAL_COLS.OBSERVED_AT} >= ?`,
      [SecurityLevel.SEALED, since]);
  }

  async insertInscription(item: Inscription): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [INSCRIPTION_COLS.ID]: item.id,
      [INSCRIPTION_COLS.GATE_ID]: item.gateId,
      [INSCRIPTION_COLS.TITLE]: item.title,
      [INSCRIPTION_COLS.TEXT]: item.text,
      [INSCRIPTION_COLS.WRITTEN_AT]: item.writtenAt,
      [INSCRIPTION_COLS.SEALED_AT]: item.sealedAt,
      [INSCRIPTION_COLS.SEAL_SHAPE]: item.sealShape,
      [INSCRIPTION_COLS.UNLOCK_AT]: item.unlockAt,
      [INSCRIPTION_COLS.REPLY_TO]: item.replyTo,
      [INSCRIPTION_COLS.RECORD_TYPE]: item.recordType,
      [INSCRIPTION_COLS.RECORD_ID]: item.recordId,
      [INSCRIPTION_COLS.LEVEL]: item.level
    };
    return this.store.insert(DB_TABLES.INSCRIPTION, values);
  }

  /** Edits a draft; a sealed letter matches no row. */
  async updateDraft(item: Inscription): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [INSCRIPTION_COLS.TITLE]: item.title,
      [INSCRIPTION_COLS.TEXT]: item.text,
      [INSCRIPTION_COLS.UNLOCK_AT]: item.unlockAt
    };
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.INSCRIPTION);
    predicates.equalTo(INSCRIPTION_COLS.ID, item.id);
    predicates.equalTo(INSCRIPTION_COLS.SEALED_AT, 0);
    return this.store.update(values, predicates);
  }

  async seal(id: string, at: number, shape: string = 'round'): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [INSCRIPTION_COLS.SEALED_AT]: at,
      [INSCRIPTION_COLS.SEAL_SHAPE]: shape
    };
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.INSCRIPTION);
    predicates.equalTo(INSCRIPTION_COLS.ID, id);
    predicates.equalTo(INSCRIPTION_COLS.SEALED_AT, 0);
    return this.store.update(values, predicates);
  }

  /** Letters written back to one early record, oldest first. */
  async lettersForRecord(recordType: string, recordId: string): Promise<Inscription[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.INSCRIPTION);
    predicates.equalTo(INSCRIPTION_COLS.RECORD_TYPE, recordType);
    predicates.equalTo(INSCRIPTION_COLS.RECORD_ID, recordId);
    predicates.notEqualTo(INSCRIPTION_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByAsc(INSCRIPTION_COLS.WRITTEN_AT);
    return this.readInscriptions(predicates);
  }

  async inscriptionsFor(gateId: string): Promise<Inscription[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.INSCRIPTION);
    predicates.equalTo(INSCRIPTION_COLS.GATE_ID, gateId);
    predicates.orderByAsc(INSCRIPTION_COLS.WRITTEN_AT);
    return this.readInscriptions(predicates);
  }

  async allInscriptions(): Promise<Inscription[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.INSCRIPTION);
    predicates.notEqualTo(INSCRIPTION_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByAsc(INSCRIPTION_COLS.UNLOCK_AT);
    return this.readInscriptions(predicates);
  }

  async insertReread(item: Reread): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [REREAD_COLS.ID]: item.id,
      [REREAD_COLS.TARGET_TYPE]: item.targetType,
      [REREAD_COLS.TARGET_ID]: item.targetId,
      [REREAD_COLS.REREAD_AT]: item.rereadAt,
      [REREAD_COLS.THEN_UNDERSTANDING]: item.thenUnderstanding,
      [REREAD_COLS.NOW_UNDERSTANDING]: item.nowUnderstanding,
      [REREAD_COLS.LEVEL]: item.level
    };
    return this.store.insert(DB_TABLES.REREAD, values);
  }

  async rereadsFor(targetType: RereadTarget, targetId: string): Promise<Reread[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.REREAD);
    predicates.equalTo(REREAD_COLS.TARGET_TYPE, targetType);
    predicates.equalTo(REREAD_COLS.TARGET_ID, targetId);
    predicates.notEqualTo(REREAD_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByAsc(REREAD_COLS.REREAD_AT);
    const resultSet = await this.store.query(predicates);
    const rows: Reread[] = [];
    while (resultSet.goToNextRow()) {
      rows.push({
        id: GateDao.text(resultSet, REREAD_COLS.ID),
        targetType: toRereadTarget(GateDao.text(resultSet, REREAD_COLS.TARGET_TYPE)),
        targetId: GateDao.text(resultSet, REREAD_COLS.TARGET_ID),
        rereadAt: GateDao.long(resultSet, REREAD_COLS.REREAD_AT),
        thenUnderstanding: GateDao.text(resultSet, REREAD_COLS.THEN_UNDERSTANDING),
        nowUnderstanding: GateDao.text(resultSet, REREAD_COLS.NOW_UNDERSTANDING),
        level: GateDao.text(resultSet, REREAD_COLS.LEVEL) as SecurityLevel
      });
    }
    resultSet.close();
    return rows;
  }

  private async readInscriptions(predicates: relationalStore.RdbPredicates): Promise<Inscription[]> {
    const resultSet = await this.store.query(predicates);
    const rows: Inscription[] = [];
    while (resultSet.goToNextRow()) {
      rows.push({
        id: GateDao.text(resultSet, INSCRIPTION_COLS.ID),
        gateId: GateDao.text(resultSet, INSCRIPTION_COLS.GATE_ID),
        title: GateDao.text(resultSet, INSCRIPTION_COLS.TITLE),
        text: GateDao.text(resultSet, INSCRIPTION_COLS.TEXT),
        writtenAt: GateDao.long(resultSet, INSCRIPTION_COLS.WRITTEN_AT),
        sealedAt: GateDao.long(resultSet, INSCRIPTION_COLS.SEALED_AT),
        sealShape: toSealShape(GateDao.text(resultSet, INSCRIPTION_COLS.SEAL_SHAPE)),
        unlockAt: GateDao.long(resultSet, INSCRIPTION_COLS.UNLOCK_AT),
        replyTo: GateDao.text(resultSet, INSCRIPTION_COLS.REPLY_TO),
        recordType: GateDao.text(resultSet, INSCRIPTION_COLS.RECORD_TYPE),
        recordId: GateDao.text(resultSet, INSCRIPTION_COLS.RECORD_ID),
        level: GateDao.text(resultSet, INSCRIPTION_COLS.LEVEL) as SecurityLevel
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