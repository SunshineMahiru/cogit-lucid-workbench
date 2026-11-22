import { relationalStore } from '@kit.ArkData';
import { TrackSwitch, toTrack } from '../../model/TrackSwitch';
import { SecurityLevel } from '../../model/SecurityLevel';
import { DB_TABLES, TRACK_SWITCH_COLS } from '../DbConstants';

/** Moves of attention while writing; they are appended, never rewritten. */
export class TrackSwitchDao {
  private store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async insert(item: TrackSwitch): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [TRACK_SWITCH_COLS.ID]: item.id,
      [TRACK_SWITCH_COLS.SCENE_ID]: item.sceneId,
      [TRACK_SWITCH_COLS.FROM_TRACK]: item.from,
      [TRACK_SWITCH_COLS.TO_TRACK]: item.to,
      [TRACK_SWITCH_COLS.AT]: item.at,
      [TRACK_SWITCH_COLS.LEVEL]: item.level
    };
    return this.store.insert(DB_TABLES.TRACK_SWITCH, values);
  }

  async queryFor(sceneId: string): Promise<TrackSwitch[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.TRACK_SWITCH);
    predicates.equalTo(TRACK_SWITCH_COLS.SCENE_ID, sceneId);
    predicates.notEqualTo(TRACK_SWITCH_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByAsc(TRACK_SWITCH_COLS.AT);
    return this.readAll(predicates);
  }

  async queryRecent(limit: number): Promise<TrackSwitch[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.TRACK_SWITCH);
    predicates.notEqualTo(TRACK_SWITCH_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByDesc(TRACK_SWITCH_COLS.AT);
    predicates.limitAs(limit);
    return this.readAll(predicates);
  }

  private async readAll(predicates: relationalStore.RdbPredicates): Promise<TrackSwitch[]> {
    const resultSet = await this.store.query(predicates);
    const rows: TrackSwitch[] = [];
    while (resultSet.goToNextRow()) {
      rows.push({
        id: TrackSwitchDao.text(resultSet, TRACK_SWITCH_COLS.ID),
        sceneId: TrackSwitchDao.text(resultSet, TRACK_SWITCH_COLS.SCENE_ID),
        from: toTrack(TrackSwitchDao.text(resultSet, TRACK_SWITCH_COLS.FROM_TRACK)),
        to: toTrack(TrackSwitchDao.text(resultSet, TRACK_SWITCH_COLS.TO_TRACK)),
        at: TrackSwitchDao.long(resultSet, TRACK_SWITCH_COLS.AT),
        level: TrackSwitchDao.text(resultSet, TRACK_SWITCH_COLS.LEVEL) as SecurityLevel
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