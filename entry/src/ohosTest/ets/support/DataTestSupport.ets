import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import { DbHelper } from '../../../main/ets/db/DbHelper';
import { DB_TABLES_CHILD_FIRST } from '../../../main/ets/db/DbConstants';

let storePromise: Promise<relationalStore.RdbStore> | null = null;

export async function testContext(): Promise<common.Context> {
  const ability = await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility();
  return ability.context;
}

export function testStore(): Promise<relationalStore.RdbStore> {
  if (storePromise === null) {
    storePromise = testContext().then((context: common.Context) => DbHelper.init(context));
  }
  return storePromise;
}

export async function resetData(): Promise<void> {
  const store = await testStore();
  for (const table of DB_TABLES_CHILD_FIRST) {
    await store.executeSql(`DELETE FROM ${table}`);
  }
}

export async function rows(table: string): Promise<relationalStore.ValuesBucket[]> {
  const store = await testStore();
  const resultSet = await store.querySql(`SELECT * FROM ${table}`);
  try {
    const result: relationalStore.ValuesBucket[] = [];
    while (resultSet.goToNextRow()) {
      result.push(resultSet.getRow());
    }
    return result;
  } finally {
    resultSet.close();
  }
}

export async function count(table: string): Promise<number> {
  return (await rows(table)).length;
}

export async function lastRow(table: string): Promise<relationalStore.ValuesBucket> {
  const result = await rows(table);
  return result[result.length - 1];
}

/** Writes one raw row, for fixtures that predate the service under test. */
export async function insertRow(table: string, values: relationalStore.ValuesBucket): Promise<number> {
  const store = await testStore();
  return store.insert(table, values);
}
/** Overrides the columns of one row by id, for fixtures that store damaged values directly. */
export async function updateRow(table: string, values: relationalStore.ValuesBucket,
  id: string): Promise<number> {
  const store = await testStore();
  const predicates = new relationalStore.RdbPredicates(table);
  predicates.equalTo('id', id);
  return store.update(values, predicates);
}
