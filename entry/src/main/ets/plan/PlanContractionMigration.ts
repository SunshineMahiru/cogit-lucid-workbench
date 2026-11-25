import { relationalStore } from '@kit.ArkData';
import { DB_TABLES, DIRECTION_COLS } from '../db/DbConstants';
import { ActDao } from '../db/dao/ActDao';
import { RunDao } from '../db/dao/RunDao';
import { Plan } from '../model/Plan';
import { PlanItem } from '../model/PlanItem';
import { PlanNode } from '../model/PlanNode';
import { PlanNodeStatus, PlanStatus } from '../model/PlanStatus';
import { SecurityLevel } from '../model/SecurityLevel';
import { projectContraction } from './PlanContraction';

function readText(resultSet: relationalStore.ResultSet, column: string): string {
  const index = resultSet.getColumnIndex(column);
  return index < 0 ? '' : resultSet.getString(index);
}

function readLong(resultSet: relationalStore.ResultSet, column: string): number {
  const index = resultSet.getColumnIndex(column);
  return index < 0 ? 0 : resultSet.getLong(index);
}

function securityLevel(value: string): SecurityLevel {
  if (value === SecurityLevel.ANALYZABLE) {
    return SecurityLevel.ANALYZABLE;
  }
  if (value === SecurityLevel.SEALED) {
    return SecurityLevel.SEALED;
  }
  return SecurityLevel.LOCAL_ONLY;
}

async function collect<T>(store: relationalStore.RdbStore, sql: string,
  build: (row: relationalStore.ResultSet) => T): Promise<T[]> {
  const resultSet = await store.querySql(sql);
  try {
    const rows: T[] = [];
    while (resultSet.goToNextRow()) {
      rows.push(build(resultSet));
    }
    return rows;
  } finally {
    resultSet.close();
  }
}

function readPlans(store: relationalStore.RdbStore): Promise<Plan[]> {
  return collect(store,
    `SELECT id, title, goal, start_date, status, is_primary, level, created_at FROM ${DB_TABLES.PLAN}`,
    (row: relationalStore.ResultSet) => {
      return {
        id: readText(row, 'id'), title: readText(row, 'title'), goal: readText(row, 'goal'),
        startDate: readText(row, 'start_date'), status: readText(row, 'status') as PlanStatus,
        isPrimary: readLong(row, 'is_primary') === 1, level: securityLevel(readText(row, 'level')),
        createdAt: readLong(row, 'created_at')
      };
    });
}

function readNodes(store: relationalStore.RdbStore): Promise<PlanNode[]> {
  return collect(store,
    `SELECT id, plan_id, week_index, start_date, end_date, status, review_id FROM ${DB_TABLES.PLAN_NODE}`,
    (row: relationalStore.ResultSet) => {
      return {
        id: readText(row, 'id'), planId: readText(row, 'plan_id'), weekIndex: readLong(row, 'week_index'),
        startDate: readText(row, 'start_date'), endDate: readText(row, 'end_date'),
        status: readText(row, 'status') as PlanNodeStatus
      };
    });
}

function readItems(store: relationalStore.RdbStore): Promise<PlanItem[]> {
  return collect(store, `SELECT id, node_id, text, level FROM ${DB_TABLES.PLAN_ITEM}`,
    (row: relationalStore.ResultSet) => {
      return {
        id: readText(row, 'id'), nodeId: readText(row, 'node_id'), text: readText(row, 'text'),
        done: false, sortOrder: 0, level: securityLevel(readText(row, 'level'))
      };
    });
}

function readDirectionSources(store: relationalStore.RdbStore): Promise<string[]> {
  return collect(store,
    `SELECT ${DIRECTION_COLS.SOURCE_PLAN_ID} AS source FROM ${DB_TABLES.DIRECTION} ` +
    `WHERE ${DIRECTION_COLS.SOURCE_PLAN_ID} <> ''`,
    (row: relationalStore.ResultSet) => readText(row, 'source'));
}

/** Projects old plan rows once; source ids keep a second launch from adding anything. */
export async function migratePlanContraction(store: relationalStore.RdbStore): Promise<void> {
  const actDao = new ActDao(store);
  const runDao = new RunDao(store);
  const output = projectContraction({
    plans: await readPlans(store), nodes: await readNodes(store), items: await readItems(store),
    existing: {
      acts: await actDao.sourceIds(), runs: await runDao.sourceIds(),
      directions: await readDirectionSources(store)
    }
  });
  for (const act of output.acts) {
    await actDao.insert(act);
  }
  for (const run of output.runs) {
    await runDao.insert(run);
  }
  for (const direction of output.directions) {
    const values: relationalStore.ValuesBucket = {
      [DIRECTION_COLS.ID]: direction.id, [DIRECTION_COLS.TEXT]: direction.text,
      [DIRECTION_COLS.GOAL]: direction.goal, [DIRECTION_COLS.ANCHOR_ID]: direction.anchorId,
      [DIRECTION_COLS.SOURCE_PLAN_ID]: direction.sourcePlanId,
      [DIRECTION_COLS.LEVEL]: direction.level, [DIRECTION_COLS.CREATED_AT]: direction.createdAt
    };
    await store.insert(DB_TABLES.DIRECTION, values);
  }
}