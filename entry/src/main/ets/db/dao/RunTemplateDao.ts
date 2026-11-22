import { relationalStore } from '@kit.ArkData';
import { RunTemplate, toRunEntry } from '../../model/RunTemplate';
import { RunBreadth, RunDepth, RunPrecision, Situation } from '../../model/Run';
import { SecurityLevel } from '../../model/SecurityLevel';
import { DB_TABLES, RUN_TEMPLATE_COLS } from '../DbConstants';

/** The author's own arrangements; nothing here counts how often one was opened. */
export class RunTemplateDao {
  private store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async insert(template: RunTemplate): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [RUN_TEMPLATE_COLS.ID]: template.id,
      [RUN_TEMPLATE_COLS.CREATED_AT]: template.createdAt
    };
    this.writeFields(values, template);
    return this.store.insert(DB_TABLES.RUN_TEMPLATE, values);
  }

  async update(template: RunTemplate): Promise<number> {
    const values: relationalStore.ValuesBucket = {};
    this.writeFields(values, template);
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.RUN_TEMPLATE);
    predicates.equalTo(RUN_TEMPLATE_COLS.ID, template.id);
    return this.store.update(values, predicates);
  }

  async remove(id: string): Promise<number> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.RUN_TEMPLATE);
    predicates.equalTo(RUN_TEMPLATE_COLS.ID, id);
    return this.store.delete(predicates);
  }

  async queryAll(): Promise<RunTemplate[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.RUN_TEMPLATE);
    predicates.notEqualTo(RUN_TEMPLATE_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByAsc(RUN_TEMPLATE_COLS.SORT_ORDER);
    const resultSet = await this.store.query(predicates);
    const rows: RunTemplate[] = [];
    while (resultSet.goToNextRow()) {
      rows.push({
        id: RunTemplateDao.text(resultSet, RUN_TEMPLATE_COLS.ID),
        name: RunTemplateDao.text(resultSet, RUN_TEMPLATE_COLS.NAME),
        entry: toRunEntry(RunTemplateDao.text(resultSet, RUN_TEMPLATE_COLS.ENTRY)),
        steps: RunTemplateDao.steps(resultSet),
        situation: RunTemplateDao.text(resultSet, RUN_TEMPLATE_COLS.SITUATION) as Situation,
        depth: RunTemplateDao.text(resultSet, RUN_TEMPLATE_COLS.DEPTH) as RunDepth,
        breadth: RunTemplateDao.text(resultSet, RUN_TEMPLATE_COLS.BREADTH) as RunBreadth,
        precision: RunTemplateDao.text(resultSet, RUN_TEMPLATE_COLS.PRECISION) as RunPrecision,
        budgetSeconds: RunTemplateDao.long(resultSet, RUN_TEMPLATE_COLS.BUDGET_SECONDS),
        showTimer: RunTemplateDao.long(resultSet, RUN_TEMPLATE_COLS.SHOW_TIMER) === 1,
        sortOrder: RunTemplateDao.long(resultSet, RUN_TEMPLATE_COLS.SORT_ORDER),
        level: RunTemplateDao.text(resultSet, RUN_TEMPLATE_COLS.LEVEL) as SecurityLevel,
        createdAt: RunTemplateDao.long(resultSet, RUN_TEMPLATE_COLS.CREATED_AT)
      });
    }
    resultSet.close();
    return rows;
  }

  private writeFields(values: relationalStore.ValuesBucket, template: RunTemplate): void {
    values[RUN_TEMPLATE_COLS.NAME] = template.name;
    values[RUN_TEMPLATE_COLS.ENTRY] = template.entry;
    values[RUN_TEMPLATE_COLS.STEPS] = template.steps.join(',');
    values[RUN_TEMPLATE_COLS.SITUATION] = template.situation;
    values[RUN_TEMPLATE_COLS.DEPTH] = template.depth;
    values[RUN_TEMPLATE_COLS.BREADTH] = template.breadth;
    values[RUN_TEMPLATE_COLS.PRECISION] = template.precision;
    values[RUN_TEMPLATE_COLS.BUDGET_SECONDS] = template.budgetSeconds;
    values[RUN_TEMPLATE_COLS.SHOW_TIMER] = template.showTimer ? 1 : 0;
    values[RUN_TEMPLATE_COLS.SORT_ORDER] = template.sortOrder;
    values[RUN_TEMPLATE_COLS.LEVEL] = template.level;
  }

  private static steps(resultSet: relationalStore.ResultSet): number[] {
    const raw = RunTemplateDao.text(resultSet, RUN_TEMPLATE_COLS.STEPS);
    const result: number[] = [];
    for (const part of raw.split(',')) {
      const value = Number(part.trim());
      if (part.trim().length > 0 && !Number.isNaN(value)) {
        result.push(Math.round(value));
      }
    }
    return result;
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