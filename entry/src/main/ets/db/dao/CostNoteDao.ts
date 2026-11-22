import { relationalStore } from '@kit.ArkData';
import { toCostDimension, CostNote } from '../../model/CostNote';
import { COST_COLS, DB_TABLES } from '../DbConstants';

/** Data access for the costs charged to a review. */
export class CostNoteDao {
  private store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  /** Inserts one cost, returns the row id. */
  async insert(note: CostNote): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [COST_COLS.ID]: note.id,
      [COST_COLS.REVIEW_ID]: note.reviewId,
      [COST_COLS.JOINT_ID]: note.jointId ?? '',
      [COST_COLS.DIMENSION]: note.dimension,
      [COST_COLS.TEXT]: note.text,
      [COST_COLS.BEARABLE]: note.bearable ? 1 : 0,
      [COST_COLS.MAGNITUDE]: note.magnitude ?? null,
      [COST_COLS.BEARER]: note.bearer ?? 'unclear',
      [COST_COLS.REVERSIBILITY]: note.reversibility ?? 'recoverable',
      [COST_COLS.CREATED_AT]: note.createdAt
    };
    return this.store.insert(DB_TABLES.COST_NOTE, values);
  }

  /** Returns every cost of one review, oldest first. */
  async queryByReview(reviewId: string): Promise<CostNote[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.COST_NOTE);
    predicates.equalTo(COST_COLS.REVIEW_ID, reviewId)
      .orderByAsc(COST_COLS.CREATED_AT);
    const resultSet = await this.store.query(predicates);
    try {
      const results: CostNote[] = [];
      while (resultSet.goToNextRow()) {
        results.push(this.mapRow(resultSet));
      }
      return results;
    } finally {
      resultSet.close();
    }
  }

  /** Returns every cost row, oldest first; used by the export path. */
  async queryAll(): Promise<CostNote[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.COST_NOTE);
    predicates.orderByAsc(COST_COLS.CREATED_AT);
    const resultSet = await this.store.query(predicates);
    try {
      const results: CostNote[] = [];
      while (resultSet.goToNextRow()) {
        results.push(this.mapRow(resultSet));
      }
      return results;
    } finally {
      resultSet.close();
    }
  }

  /** Removes every cost of one review, returns the deleted row count. */
  async deleteByReview(reviewId: string): Promise<number> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.COST_NOTE);
    predicates.equalTo(COST_COLS.REVIEW_ID, reviewId);
    return this.store.delete(predicates);
  }

  /** Writes one cost under a fixed id, replacing the previous text of that same cost. */
  async upsert(note: CostNote): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [COST_COLS.TEXT]: note.text,
      [COST_COLS.BEARER]: note.bearer ?? 'unclear',
      [COST_COLS.MAGNITUDE]: note.magnitude ?? null,
      [COST_COLS.REVERSIBILITY]: note.reversibility ?? 'recoverable'
    };
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.COST_NOTE);
    predicates.equalTo(COST_COLS.ID, note.id);
    const changed = await this.store.update(values, predicates);
    return changed > 0 ? changed : this.insert(note);
  }

  async deleteById(id: string): Promise<number> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.COST_NOTE);
    predicates.equalTo(COST_COLS.ID, id);
    return this.store.delete(predicates);
  }

  private static optionalText(resultSet: relationalStore.ResultSet, column: string): string {
    const index = resultSet.getColumnIndex(column);
    return index < 0 ? '' : resultSet.getString(index);
  }

  private mapRow(resultSet: relationalStore.ResultSet): CostNote {
    const magnitudeIndex = resultSet.getColumnIndex(COST_COLS.MAGNITUDE);
    const bearerIndex = resultSet.getColumnIndex(COST_COLS.BEARER);
    const reversibilityIndex = resultSet.getColumnIndex(COST_COLS.REVERSIBILITY);
    const rated = magnitudeIndex >= 0 && !resultSet.isColumnNull(magnitudeIndex);
    return {
      id: resultSet.getString(resultSet.getColumnIndex(COST_COLS.ID)),
      reviewId: resultSet.getString(resultSet.getColumnIndex(COST_COLS.REVIEW_ID)),
      jointId: CostNoteDao.optionalText(resultSet, COST_COLS.JOINT_ID),
      dimension: toCostDimension(resultSet.getString(resultSet.getColumnIndex(COST_COLS.DIMENSION))),
      text: resultSet.getString(resultSet.getColumnIndex(COST_COLS.TEXT)),
      bearable: resultSet.getLong(resultSet.getColumnIndex(COST_COLS.BEARABLE)) === 1,
      magnitude: rated ? resultSet.getLong(magnitudeIndex) : null,
      bearer: bearerIndex < 0 ? 'unclear' : resultSet.getString(bearerIndex),
      reversibility: reversibilityIndex < 0 ? 'recoverable' : resultSet.getString(reversibilityIndex),
      createdAt: resultSet.getLong(resultSet.getColumnIndex(COST_COLS.CREATED_AT))
    };
  }
}