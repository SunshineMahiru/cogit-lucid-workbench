import { relationalStore } from '@kit.ArkData';
import { RelationAbstraction, toAbstractionStatus } from '../../model/RelationAbstraction';
import { SecurityLevel } from '../../model/SecurityLevel';
import { ABSTRACTION_COLS, DB_TABLES } from '../DbConstants';
import { parseStringArray } from '../SafeJson';

/** Relation sentences the author wrote across scenes; the app never proposes one. */
export class AbstractionDao {
  private store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async insert(item: RelationAbstraction): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [ABSTRACTION_COLS.ID]: item.id,
      [ABSTRACTION_COLS.SCENE_IDS]: JSON.stringify(item.sceneIds),
      [ABSTRACTION_COLS.STATEMENT]: item.statement,
      [ABSTRACTION_COLS.MODEL_ID]: item.modelId,
      [ABSTRACTION_COLS.STATUS]: item.status,
      [ABSTRACTION_COLS.PROMOTED_TO]: item.promotedTo,
      [ABSTRACTION_COLS.LEVEL]: item.level,
      [ABSTRACTION_COLS.CREATED_AT]: item.createdAt
    };
    return this.store.insert(DB_TABLES.RELATION_ABSTRACTION, values);
  }

  /** Only the promotion state moves; the sentence and its scenes stay as written. */
  async markPromoted(id: string, revisionId: string): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [ABSTRACTION_COLS.STATUS]: 'promoted',
      [ABSTRACTION_COLS.PROMOTED_TO]: revisionId
    };
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.RELATION_ABSTRACTION);
    predicates.equalTo(ABSTRACTION_COLS.ID, id);
    return this.store.update(values, predicates);
  }

  async queryFor(modelId: string): Promise<RelationAbstraction[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.RELATION_ABSTRACTION);
    predicates.equalTo(ABSTRACTION_COLS.MODEL_ID, modelId);
    predicates.notEqualTo(ABSTRACTION_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByDesc(ABSTRACTION_COLS.CREATED_AT);
    const resultSet = await this.store.query(predicates);
    const rows: RelationAbstraction[] = [];
    while (resultSet.goToNextRow()) {
      rows.push({
        id: AbstractionDao.text(resultSet, ABSTRACTION_COLS.ID),
        sceneIds: parseStringArray(AbstractionDao.text(resultSet, ABSTRACTION_COLS.SCENE_IDS)),
        statement: AbstractionDao.text(resultSet, ABSTRACTION_COLS.STATEMENT),
        modelId: AbstractionDao.text(resultSet, ABSTRACTION_COLS.MODEL_ID),
        status: toAbstractionStatus(AbstractionDao.text(resultSet, ABSTRACTION_COLS.STATUS)),
        promotedTo: AbstractionDao.text(resultSet, ABSTRACTION_COLS.PROMOTED_TO),
        level: AbstractionDao.text(resultSet, ABSTRACTION_COLS.LEVEL) as SecurityLevel,
        createdAt: AbstractionDao.long(resultSet, ABSTRACTION_COLS.CREATED_AT)
      });
    }
    resultSet.close();
    return rows;
  }

  async queryById(id: string): Promise<RelationAbstraction | null> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.RELATION_ABSTRACTION);
    predicates.equalTo(ABSTRACTION_COLS.ID, id);
    const resultSet = await this.store.query(predicates);
    let found: RelationAbstraction | null = null;
    if (resultSet.goToNextRow()) {
      found = {
        id: AbstractionDao.text(resultSet, ABSTRACTION_COLS.ID),
        sceneIds: parseStringArray(AbstractionDao.text(resultSet, ABSTRACTION_COLS.SCENE_IDS)),
        statement: AbstractionDao.text(resultSet, ABSTRACTION_COLS.STATEMENT),
        modelId: AbstractionDao.text(resultSet, ABSTRACTION_COLS.MODEL_ID),
        status: toAbstractionStatus(AbstractionDao.text(resultSet, ABSTRACTION_COLS.STATUS)),
        promotedTo: AbstractionDao.text(resultSet, ABSTRACTION_COLS.PROMOTED_TO),
        level: AbstractionDao.text(resultSet, ABSTRACTION_COLS.LEVEL) as SecurityLevel,
        createdAt: AbstractionDao.long(resultSet, ABSTRACTION_COLS.CREATED_AT)
      };
    }
    resultSet.close();
    return found;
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