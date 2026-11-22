import { relationalStore } from '@kit.ArkData';
import { Vow, VowCycle, VowTrace, toVowOrigin, toVowStatus } from '../../model/Vow';
import { SecurityLevel } from '../../model/SecurityLevel';
import { DB_TABLES, VOW_COLS, VOW_CYCLE_COLS, VOW_TRACE_COLS } from '../DbConstants';

/** Vows with their turns and traces; a turn is appended, never rewritten. */
export class VowDao {
  private store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async insert(vow: Vow): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [VOW_COLS.ID]: vow.id,
      [VOW_COLS.TEXT]: vow.text,
      [VOW_COLS.ORIGIN]: vow.origin,
      [VOW_COLS.STEP]: vow.step,
      [VOW_COLS.STOPPED_WAITING_FOR]: vow.stoppedWaitingFor,
      [VOW_COLS.NARRATIVE]: vow.narrative,
      [VOW_COLS.STATUS]: vow.status,
      [VOW_COLS.LEVEL]: vow.level,
      [VOW_COLS.CREATED_AT]: vow.createdAt
    };
    return this.store.insert(DB_TABLES.VOW, values);
  }

  async update(vow: Vow): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [VOW_COLS.TEXT]: vow.text,
      [VOW_COLS.ORIGIN]: vow.origin,
      [VOW_COLS.STEP]: vow.step,
      [VOW_COLS.STOPPED_WAITING_FOR]: vow.stoppedWaitingFor,
      [VOW_COLS.NARRATIVE]: vow.narrative,
      [VOW_COLS.STATUS]: vow.status
    };
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.VOW);
    predicates.equalTo(VOW_COLS.ID, vow.id);
    return this.store.update(values, predicates);
  }

  async queryAll(): Promise<Vow[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.VOW);
    predicates.notEqualTo(VOW_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByDesc(VOW_COLS.CREATED_AT);
    const resultSet = await this.store.query(predicates);
    const rows: Vow[] = [];
    while (resultSet.goToNextRow()) {
      rows.push({
        id: VowDao.text(resultSet, VOW_COLS.ID),
        text: VowDao.text(resultSet, VOW_COLS.TEXT),
        origin: toVowOrigin(VowDao.text(resultSet, VOW_COLS.ORIGIN)),
        step: VowDao.long(resultSet, VOW_COLS.STEP),
        stoppedWaitingFor: VowDao.text(resultSet, VOW_COLS.STOPPED_WAITING_FOR),
        narrative: VowDao.text(resultSet, VOW_COLS.NARRATIVE),
        status: toVowStatus(VowDao.text(resultSet, VOW_COLS.STATUS)),
        level: VowDao.text(resultSet, VOW_COLS.LEVEL) as SecurityLevel,
        createdAt: VowDao.long(resultSet, VOW_COLS.CREATED_AT)
      });
    }
    resultSet.close();
    return rows;
  }

  async insertCycle(cycle: VowCycle): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [VOW_CYCLE_COLS.ID]: cycle.id,
      [VOW_CYCLE_COLS.VOW_ID]: cycle.vowId,
      [VOW_CYCLE_COLS.BUILT_AT]: cycle.builtAt,
      [VOW_CYCLE_COLS.REALIZED_AT]: cycle.realizedAt,
      [VOW_CYCLE_COLS.LOST_AT]: cycle.lostAt,
      [VOW_CYCLE_COLS.REBUILT_AT]: cycle.rebuiltAt,
      [VOW_CYCLE_COLS.PLEASURE]: cycle.pleasure,
      [VOW_CYCLE_COLS.BODY_COST]: cycle.bodyCost,
      [VOW_CYCLE_COLS.RELATION_COST]: cycle.relationCost
    };
    return this.store.insert(DB_TABLES.VOW_CYCLE, values);
  }

  async updateCycle(cycle: VowCycle): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [VOW_CYCLE_COLS.REALIZED_AT]: cycle.realizedAt,
      [VOW_CYCLE_COLS.LOST_AT]: cycle.lostAt,
      [VOW_CYCLE_COLS.REBUILT_AT]: cycle.rebuiltAt,
      [VOW_CYCLE_COLS.PLEASURE]: cycle.pleasure,
      [VOW_CYCLE_COLS.BODY_COST]: cycle.bodyCost,
      [VOW_CYCLE_COLS.RELATION_COST]: cycle.relationCost
    };
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.VOW_CYCLE);
    predicates.equalTo(VOW_CYCLE_COLS.ID, cycle.id);
    return this.store.update(values, predicates);
  }

  async cyclesFor(vowId: string): Promise<VowCycle[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.VOW_CYCLE);
    predicates.equalTo(VOW_CYCLE_COLS.VOW_ID, vowId);
    predicates.orderByAsc(VOW_CYCLE_COLS.BUILT_AT);
    return this.readCycles(predicates);
  }

  async allCycles(): Promise<VowCycle[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.VOW_CYCLE);
    predicates.orderByAsc(VOW_CYCLE_COLS.BUILT_AT);
    return this.readCycles(predicates);
  }

  async insertTrace(trace: VowTrace): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [VOW_TRACE_COLS.ID]: trace.id,
      [VOW_TRACE_COLS.VOW_ID]: trace.vowId,
      [VOW_TRACE_COLS.TARGET_TYPE]: trace.targetType,
      [VOW_TRACE_COLS.TARGET_ID]: trace.targetId,
      [VOW_TRACE_COLS.CREATED_AT]: trace.createdAt
    };
    return this.store.insert(DB_TABLES.VOW_TRACE, values);
  }

  async tracesFor(vowId: string): Promise<VowTrace[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.VOW_TRACE);
    predicates.equalTo(VOW_TRACE_COLS.VOW_ID, vowId);
    predicates.orderByDesc(VOW_TRACE_COLS.CREATED_AT);
    const resultSet = await this.store.query(predicates);
    const rows: VowTrace[] = [];
    while (resultSet.goToNextRow()) {
      rows.push({
        id: VowDao.text(resultSet, VOW_TRACE_COLS.ID),
        vowId: VowDao.text(resultSet, VOW_TRACE_COLS.VOW_ID),
        targetType: VowDao.text(resultSet, VOW_TRACE_COLS.TARGET_TYPE),
        targetId: VowDao.text(resultSet, VOW_TRACE_COLS.TARGET_ID),
        createdAt: VowDao.long(resultSet, VOW_TRACE_COLS.CREATED_AT)
      });
    }
    resultSet.close();
    return rows;
  }

  private async readCycles(predicates: relationalStore.RdbPredicates): Promise<VowCycle[]> {
    const resultSet = await this.store.query(predicates);
    const rows: VowCycle[] = [];
    while (resultSet.goToNextRow()) {
      const index = resultSet.getColumnIndex(VOW_CYCLE_COLS.PLEASURE);
      const rated = index >= 0 && !resultSet.isColumnNull(index);
      rows.push({
        id: VowDao.text(resultSet, VOW_CYCLE_COLS.ID),
        vowId: VowDao.text(resultSet, VOW_CYCLE_COLS.VOW_ID),
        builtAt: VowDao.long(resultSet, VOW_CYCLE_COLS.BUILT_AT),
        realizedAt: VowDao.long(resultSet, VOW_CYCLE_COLS.REALIZED_AT),
        lostAt: VowDao.long(resultSet, VOW_CYCLE_COLS.LOST_AT),
        rebuiltAt: VowDao.long(resultSet, VOW_CYCLE_COLS.REBUILT_AT),
        pleasure: rated ? resultSet.getLong(index) : null,
        bodyCost: VowDao.text(resultSet, VOW_CYCLE_COLS.BODY_COST),
        relationCost: VowDao.text(resultSet, VOW_CYCLE_COLS.RELATION_COST)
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