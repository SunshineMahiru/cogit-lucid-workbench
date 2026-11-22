import { relationalStore } from '@kit.ArkData';
import { PromptAsk } from '../../analysis/meta/Internalization';
import { DB_TABLES, PROMPT_ASK_COLS } from '../DbConstants';

/** Every question the app showed; the record is about the app, not about the person. */
export class PromptAskDao {
  private store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async record(promptKey: string, now: number): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [PROMPT_ASK_COLS.ID]: `pa_${now}_${promptKey}`,
      [PROMPT_ASK_COLS.PROMPT_KEY]: promptKey,
      [PROMPT_ASK_COLS.SHOWN_AT]: now
    };
    return this.store.insert(DB_TABLES.PROMPT_ASK, values);
  }

  async querySince(since: number): Promise<PromptAsk[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.PROMPT_ASK);
    predicates.greaterThanOrEqualTo(PROMPT_ASK_COLS.SHOWN_AT, since);
    predicates.orderByAsc(PROMPT_ASK_COLS.SHOWN_AT);
    const resultSet = await this.store.query(predicates);
    const rows: PromptAsk[] = [];
    while (resultSet.goToNextRow()) {
      const keyIndex = resultSet.getColumnIndex(PROMPT_ASK_COLS.PROMPT_KEY);
      const atIndex = resultSet.getColumnIndex(PROMPT_ASK_COLS.SHOWN_AT);
      rows.push({
        promptKey: keyIndex < 0 ? '' : resultSet.getString(keyIndex),
        shownAt: atIndex < 0 ? 0 : resultSet.getLong(atIndex)
      });
    }
    resultSet.close();
    return rows;
  }
}