import { relationalStore } from '@kit.ArkData';
import { ExperienceMaterial, InteractionSource } from '../../model/ExperienceMaterial';
import { SecurityLevel } from '../../model/SecurityLevel';
import { DB_TABLES, MATERIAL_COLS } from '../DbConstants';

/** Data access for experience materials; one event can carry several of them. */
export class ExperienceMaterialDao {
  private store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  /** Inserts one material, returns the row id. */
  async insert(material: ExperienceMaterial): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [MATERIAL_COLS.ID]: material.id,
      [MATERIAL_COLS.EVENT_ID]: material.eventId,
      [MATERIAL_COLS.KIND]: material.kind,
      [MATERIAL_COLS.FORM]: material.form,
      [MATERIAL_COLS.TEXT]: material.text,
      [MATERIAL_COLS.OBSERVED_AT]: material.observedAt,
      [MATERIAL_COLS.SOURCE]: material.source,
      [MATERIAL_COLS.SOURCE_STANCE]: material.sourceStance,
      [MATERIAL_COLS.INTERACTION_SOURCE]: material.interactionSource ?? '',
      [MATERIAL_COLS.CLAIM_EVIDENCE]: material.claimEvidence ?? '',
      [MATERIAL_COLS.SCENE_GROUP]: material.sceneGroup ?? '',
      [MATERIAL_COLS.UNPRODUCTIVE]: material.unproductive === true ? 1 : 0,
      [MATERIAL_COLS.REASON_TEXT]: material.reasonText ?? '',
      [MATERIAL_COLS.REASON_ADDED_AT]: material.reasonAddedAt ?? 0,
      [MATERIAL_COLS.LEVEL]: material.level ?? SecurityLevel.LOCAL_ONLY,
      [MATERIAL_COLS.REVISION_OF]: material.revisionOf,
      [MATERIAL_COLS.DELETED]: material.deleted ? 1 : 0,
      [MATERIAL_COLS.CREATED_AT]: material.createdAt
    };
    return this.store.insert(DB_TABLES.EXPERIENCE_MATERIAL, values);
  }

  /** Returns the live materials of one event, oldest first. */
  async queryByEvent(eventId: string): Promise<ExperienceMaterial[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.EXPERIENCE_MATERIAL);
    predicates.equalTo(MATERIAL_COLS.EVENT_ID, eventId)
      .and()
      .equalTo(MATERIAL_COLS.DELETED, 0)
      .orderByAsc(MATERIAL_COLS.OBSERVED_AT);
    const resultSet = await this.store.query(predicates);
    try {
      const results: ExperienceMaterial[] = [];
      while (resultSet.goToNextRow()) {
        results.push(this.mapRow(resultSet));
      }
      return results;
    } finally {
      resultSet.close();
    }
  }

  /** Returns the live materials of several events, oldest first; one query for a whole page. */
  async queryByEvents(eventIds: string[]): Promise<ExperienceMaterial[]> {
    if (eventIds.length === 0) {
      return [];
    }
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.EXPERIENCE_MATERIAL);
    predicates.in(MATERIAL_COLS.EVENT_ID, eventIds)
      .and()
      .equalTo(MATERIAL_COLS.DELETED, 0)
      .orderByAsc(MATERIAL_COLS.OBSERVED_AT);
    const resultSet = await this.store.query(predicates);
    try {
      const results: ExperienceMaterial[] = [];
      while (resultSet.goToNextRow()) {
        results.push(this.mapRow(resultSet));
      }
      return results;
    } finally {
      resultSet.close();
    }
  }

  /** Returns the live, unsealed materials newest first, capped at limit. */
  async queryRecentVisible(limit: number): Promise<ExperienceMaterial[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.EXPERIENCE_MATERIAL);
    predicates.equalTo(MATERIAL_COLS.DELETED, 0)
      .and()
      .notEqualTo(MATERIAL_COLS.LEVEL, SecurityLevel.SEALED)
      .orderByDesc(MATERIAL_COLS.OBSERVED_AT)
      .limitAs(limit);
    const resultSet = await this.store.query(predicates);
    try {
      const results: ExperienceMaterial[] = [];
      while (resultSet.goToNextRow()) {
        results.push(this.mapRow(resultSet));
      }
      return results;
    } finally {
      resultSet.close();
    }
  }

  /** The oldest visible materials, so an old trace can be brought back to the first screen. */
  async queryOldestVisible(limit: number): Promise<ExperienceMaterial[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.EXPERIENCE_MATERIAL);
    predicates.equalTo(MATERIAL_COLS.DELETED, 0)
      .and()
      .notEqualTo(MATERIAL_COLS.LEVEL, SecurityLevel.SEALED)
      .orderByAsc(MATERIAL_COLS.OBSERVED_AT)
      .limitAs(limit);
    const resultSet = await this.store.query(predicates);
    try {
      const results: ExperienceMaterial[] = [];
      while (resultSet.goToNextRow()) {
        results.push(this.mapRow(resultSet));
      }
      return results;
    } finally {
      resultSet.close();
    }
  }

  /** Every visible material of one calendar year, for the year's rings. */
  async queryYear(year: number): Promise<ExperienceMaterial[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.EXPERIENCE_MATERIAL);
    predicates.equalTo(MATERIAL_COLS.DELETED, 0)
      .and()
      .notEqualTo(MATERIAL_COLS.LEVEL, SecurityLevel.SEALED)
      .greaterThanOrEqualTo(MATERIAL_COLS.OBSERVED_AT, new Date(year, 0, 1).getTime())
      .lessThanOrEqualTo(MATERIAL_COLS.OBSERVED_AT, new Date(year, 11, 31, 23, 59, 59).getTime())
      .orderByAsc(MATERIAL_COLS.OBSERVED_AT);
    const resultSet = await this.store.query(predicates);
    try {
      const results: ExperienceMaterial[] = [];
      while (resultSet.goToNextRow()) {
        results.push(this.mapRow(resultSet));
      }
      return results;
    } finally {
      resultSet.close();
    }
  }

  /** Visible materials observed at or after a moment, newest first. */
  async querySince(from: number): Promise<ExperienceMaterial[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.EXPERIENCE_MATERIAL);
    predicates.equalTo(MATERIAL_COLS.DELETED, 0)
      .and()
      .notEqualTo(MATERIAL_COLS.LEVEL, SecurityLevel.SEALED)
      .greaterThanOrEqualTo(MATERIAL_COLS.OBSERVED_AT, from)
      .orderByDesc(MATERIAL_COLS.OBSERVED_AT);
    const resultSet = await this.store.query(predicates);
    try {
      const results: ExperienceMaterial[] = [];
      while (resultSet.goToNextRow()) {
        results.push(this.mapRow(resultSet));
      }
      return results;
    } finally {
      resultSet.close();
    }
  }

  /** Every visible material, oldest first; used where a count must cover all writing. */
  async queryAllVisible(): Promise<ExperienceMaterial[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.EXPERIENCE_MATERIAL);
    predicates.equalTo(MATERIAL_COLS.DELETED, 0)
      .and()
      .notEqualTo(MATERIAL_COLS.LEVEL, SecurityLevel.SEALED)
      .orderByAsc(MATERIAL_COLS.OBSERVED_AT);
    const resultSet = await this.store.query(predicates);
    try {
      const results: ExperienceMaterial[] = [];
      while (resultSet.goToNextRow()) {
        results.push(this.mapRow(resultSet));
      }
      return results;
    } finally {
      resultSet.close();
    }
  }

  /** Returns one material by id, including deleted rows, or null when it never existed. */
  async queryById(id: string): Promise<ExperienceMaterial | null> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.EXPERIENCE_MATERIAL);
    predicates.equalTo(MATERIAL_COLS.ID, id).limitAs(1);
    const resultSet = await this.store.query(predicates);
    try {
      let result: ExperienceMaterial | null = null;
      if (resultSet.goToNextRow()) {
        result = this.mapRow(resultSet);
      }
      return result;
    } finally {
      resultSet.close();
    }
  }

  /**
   * Pulls every material of one event down to the given record level. Materials already at or
   * below that level stay as they are; this method never widens a material.
   */
  async clampLevelsByEvent(eventId: string, level: SecurityLevel): Promise<number> {
    if (level === SecurityLevel.ANALYZABLE) {
      return 0;
    }
    const allowed: SecurityLevel[] = level === SecurityLevel.SEALED ?
      [SecurityLevel.SEALED] : [SecurityLevel.LOCAL_ONLY, SecurityLevel.SEALED];
    const materials = await this.queryByEvent(eventId);
    let changed = 0;
    for (const material of materials) {
      if (allowed.includes(material.level)) {
        continue;
      }
      const values: relationalStore.ValuesBucket = {
        [MATERIAL_COLS.LEVEL]: level
      };
      const predicates = new relationalStore.RdbPredicates(DB_TABLES.EXPERIENCE_MATERIAL);
      predicates.equalTo(MATERIAL_COLS.ID, material.id);
      changed += await this.store.update(values, predicates);
    }
    return changed;
  }

  /** Removes every material of one event, used when an edit rewrites them from the draft. */
  async deleteByEvent(eventId: string): Promise<number> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.EXPERIENCE_MATERIAL);
    predicates.equalTo(MATERIAL_COLS.EVENT_ID, eventId);
    return this.store.delete(predicates);
  }

  /** Marks a material deleted; the row stays so history can say "source deleted". */
  async markDeleted(id: string): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [MATERIAL_COLS.DELETED]: 1
    };
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.EXPERIENCE_MATERIAL);
    predicates.equalTo(MATERIAL_COLS.ID, id);
    return this.store.update(values, predicates);
  }

  /** Marks every material of one event deleted, used when the note itself is deleted. */
  async markDeletedByEvent(eventId: string): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [MATERIAL_COLS.DELETED]: 1
    };
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.EXPERIENCE_MATERIAL);
    predicates.equalTo(MATERIAL_COLS.EVENT_ID, eventId);
    return this.store.update(values, predicates);
  }

  /**
   * Records why an existing action was taken. The action text and its timestamp stay untouched,
   * so the gap between doing and explaining remains readable.
   */
  async setReason(id: string, text: string, at: number): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [MATERIAL_COLS.REASON_TEXT]: text,
      [MATERIAL_COLS.REASON_ADDED_AT]: text.trim().length === 0 ? 0 : at
    };
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.EXPERIENCE_MATERIAL);
    predicates.equalTo(MATERIAL_COLS.ID, id)
      .and()
      .equalTo(MATERIAL_COLS.KIND, 'existing_action');
    return this.store.update(values, predicates);
  }

  private mapRow(resultSet: relationalStore.ResultSet): ExperienceMaterial {
    // Rows written before the column existed read back as unmarked.
    const interactionIndex = resultSet.getColumnIndex(MATERIAL_COLS.INTERACTION_SOURCE);
    const groupIndex = resultSet.getColumnIndex(MATERIAL_COLS.SCENE_GROUP);
    const unproductiveIndex = resultSet.getColumnIndex(MATERIAL_COLS.UNPRODUCTIVE);
    const reasonIndex = resultSet.getColumnIndex(MATERIAL_COLS.REASON_TEXT);
    const reasonAtIndex = resultSet.getColumnIndex(MATERIAL_COLS.REASON_ADDED_AT);
    return {
      id: resultSet.getString(resultSet.getColumnIndex(MATERIAL_COLS.ID)),
      eventId: resultSet.getString(resultSet.getColumnIndex(MATERIAL_COLS.EVENT_ID)),
      kind: resultSet.getString(resultSet.getColumnIndex(MATERIAL_COLS.KIND)) as ExperienceMaterial['kind'],
      form: resultSet.getString(resultSet.getColumnIndex(MATERIAL_COLS.FORM)) as ExperienceMaterial['form'],
      text: resultSet.getString(resultSet.getColumnIndex(MATERIAL_COLS.TEXT)),
      observedAt: resultSet.getLong(resultSet.getColumnIndex(MATERIAL_COLS.OBSERVED_AT)),
      source: resultSet.getString(resultSet.getColumnIndex(MATERIAL_COLS.SOURCE)) as ExperienceMaterial['source'],
      sourceStance: resultSet.getString(resultSet.getColumnIndex(MATERIAL_COLS.SOURCE_STANCE)) as ExperienceMaterial['sourceStance'],
      interactionSource: interactionIndex < 0 ? '' : readInteractionSource(resultSet.getString(interactionIndex)),
      claimEvidence: resultSet.getString(resultSet.getColumnIndex(MATERIAL_COLS.CLAIM_EVIDENCE)),
      sceneGroup: groupIndex < 0 ? '' : resultSet.getString(groupIndex),
      unproductive: unproductiveIndex < 0 ? false : resultSet.getLong(unproductiveIndex) === 1,
      reasonText: reasonIndex < 0 ? '' : resultSet.getString(reasonIndex),
      reasonAddedAt: reasonAtIndex < 0 ? 0 : resultSet.getLong(reasonAtIndex),
      level: resultSet.getString(resultSet.getColumnIndex(MATERIAL_COLS.LEVEL)) as SecurityLevel,
      revisionOf: resultSet.getString(resultSet.getColumnIndex(MATERIAL_COLS.REVISION_OF)),
      deleted: resultSet.getLong(resultSet.getColumnIndex(MATERIAL_COLS.DELETED)) === 1,
      createdAt: resultSet.getLong(resultSet.getColumnIndex(MATERIAL_COLS.CREATED_AT))
    };
  }
}

/** Accepted interpersonal sources; anything else reads back as unmarked. */
function readInteractionSource(raw: string): InteractionSource {
  if (raw === 'observed' || raw === 'stated' || raw === 'shared_activity' || raw === 'inferred') {
    return raw as InteractionSource;
  }
  return '';
}
