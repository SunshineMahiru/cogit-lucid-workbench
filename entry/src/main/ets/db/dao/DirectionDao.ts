import { relationalStore } from '@kit.ArkData';
import { Direction } from '../../model/Direction';
import { SecurityLevel } from '../../model/SecurityLevel';
import { DB_TABLES, DIRECTION_COLS } from '../DbConstants';

export class DirectionDao {
  private store: relationalStore.RdbStore;
  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async insert(direction: Direction): Promise<number> {
    return this.store.insert(DB_TABLES.DIRECTION, this.fields(direction));
  }

  async update(direction: Direction): Promise<number> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.DIRECTION);
    predicates.equalTo(DIRECTION_COLS.ID, direction.id);
    return this.store.update(this.fields(direction), predicates);
  }

  /** Sealed directions stay in history only. */
  async queryAll(): Promise<Direction[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.DIRECTION);
    predicates.notEqualTo(DIRECTION_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByDesc(DIRECTION_COLS.CREATED_AT);
    const resultSet = await this.store.query(predicates);
    const rows: Direction[] = [];
    try {
      while (resultSet.goToNextRow()) {
        rows.push({
          id: DirectionDao.text(resultSet, DIRECTION_COLS.ID),
          text: DirectionDao.text(resultSet, DIRECTION_COLS.TEXT),
          goal: DirectionDao.text(resultSet, DIRECTION_COLS.GOAL),
          anchorId: DirectionDao.text(resultSet, DIRECTION_COLS.ANCHOR_ID),
          sourcePlanId: DirectionDao.text(resultSet, DIRECTION_COLS.SOURCE_PLAN_ID),
          level: DirectionDao.text(resultSet, DIRECTION_COLS.LEVEL) as SecurityLevel,
          createdAt: DirectionDao.long(resultSet, DIRECTION_COLS.CREATED_AT)
        });
      }
    } finally {
      resultSet.close();
    }
    return rows;
  }

  private fields(direction: Direction): relationalStore.ValuesBucket {
    return {
      [DIRECTION_COLS.ID]: direction.id, [DIRECTION_COLS.TEXT]: direction.text,
      [DIRECTION_COLS.GOAL]: direction.goal, [DIRECTION_COLS.ANCHOR_ID]: direction.anchorId,
      [DIRECTION_COLS.SOURCE_PLAN_ID]: direction.sourcePlanId,
      [DIRECTION_COLS.LEVEL]: direction.level, [DIRECTION_COLS.CREATED_AT]: direction.createdAt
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