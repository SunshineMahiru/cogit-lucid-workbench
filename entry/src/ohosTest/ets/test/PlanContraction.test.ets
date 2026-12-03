import { describe, expect, it } from '@ohos/hypium';
import { relationalStore } from '@kit.ArkData';
import { TABLE_CREATE_SQLS } from '../../../main/ets/db/schemas';
import { DB_VERSION } from '../../../main/ets/db/DbConfig';
import { DB_TABLES } from '../../../main/ets/db/DbConstants';
import { migratePlanContraction } from '../../../main/ets/plan/PlanContractionMigration';
import { testContext } from '../support/DataTestSupport';

const DB51 = [
  `ALTER TABLE act ADD COLUMN source_plan_item_id TEXT NOT NULL DEFAULT ''`,
  `ALTER TABLE run ADD COLUMN source_plan_node_id TEXT NOT NULL DEFAULT ''`,
  `ALTER TABLE direction ADD COLUMN source_plan_id TEXT NOT NULL DEFAULT ''`,
  `ALTER TABLE act ADD COLUMN beneficiary TEXT NOT NULL DEFAULT ''`,
  `ALTER TABLE run ADD COLUMN meta_seconds INTEGER NOT NULL DEFAULT 0`,
  `ALTER TABLE run ADD COLUMN meta_answers TEXT NOT NULL DEFAULT '[]'`,
  `ALTER TABLE run ADD COLUMN meta_skipped INTEGER NOT NULL DEFAULT 0`,
  `ALTER TABLE run ADD COLUMN decided_recorded INTEGER NOT NULL DEFAULT 0`,
  `ALTER TABLE run ADD COLUMN joint_recorded INTEGER NOT NULL DEFAULT 0`
];

async function probe(name: string): Promise<relationalStore.RdbStore> {
  const context = await testContext();
  const unique = `${name.replace('.db', '')}-${Date.now()}.db`;
  try { await relationalStore.deleteRdbStore(context, unique); } catch (error) { }
  const store = await relationalStore.getRdbStore(context, {
    name: unique, securityLevel: relationalStore.SecurityLevel.S1
  });
  for (const sql of TABLE_CREATE_SQLS) { await store.executeSql(sql); }
  for (const sql of DB51) { try { await store.executeSql(sql); } catch (error) { } }
  store.version = DB_VERSION;
  return store;
}

async function count(store: relationalStore.RdbStore, table: string): Promise<number> {
  const rows = await store.querySql(`SELECT COUNT(*) AS total FROM ${table}`);
  try {
    return rows.goToFirstRow() ? rows.getLong(rows.getColumnIndex('total')) : 0;
  } finally {
    rows.close();
  }
}

async function projected(store: relationalStore.RdbStore): Promise<string> {
  return `${await count(store, DB_TABLES.ACT)},${await count(store, DB_TABLES.RUN)},` +
    `${await count(store, DB_TABLES.DIRECTION)}`;
}

async function upgradeTwice(store: relationalStore.RdbStore): Promise<void> {
  await migratePlanContraction(store);
  const before = await projected(store);
  await migratePlanContraction(store);
  expect(await projected(store)).assertEqual(before);
  expect(store.version).assertEqual(DB_VERSION);
}

export default function planContractionTest() {
  describe('PlanContraction', () => {
    it('threeLegacyShapesUpgradeTwice', 0, async () => {
      const empty = await probe('cogit_plan_empty_probe.db');
      const columns = await empty.querySql('SELECT * FROM direction LIMIT 0');
      expect(columns.getColumnIndex('source_plan_id') >= 0).assertTrue();
      columns.close();
      await upgradeTwice(empty);
      expect(await projected(empty)).assertEqual('0,0,0');
      const reviewOnly = await probe('cogit_plan_review_probe.db');
      await reviewOnly.insert(DB_TABLES.REVIEW_RESULT, {
        id: 'rv_probe', period: 'week', range_label: '', facts: '', interpretation: '',
        contradiction: '', next_action: '', anchor_ids: '', created_at: 1
      });
      await upgradeTwice(reviewOnly);
      expect(await projected(reviewOnly)).assertEqual('0,0,0');
      expect(await count(reviewOnly, DB_TABLES.REVIEW_RESULT)).assertEqual(1);
      const full = await probe('cogit_plan_full_probe.db');
      for (let i = 0; i < 3; i += 1) {
        await full.insert(DB_TABLES.PLAN, {
          id: `pl_probe_${i}`, title: `旧计划${i}`, goal: '', start_date: '2026-11-02',
          status: 'active', is_primary: 0, level: 'local_only', created_at: 1
        });
      }
      for (let i = 0; i < 12; i += 1) {
        await full.insert(DB_TABLES.PLAN_NODE, {
          id: `pn_probe_${i}`, plan_id: `pl_probe_${i % 3}`, week_index: i,
          start_date: '2026-11-02', end_date: '2026-11-08', status: 'open'
        });
      }
      for (let i = 0; i < 40; i += 1) {
        await full.insert(DB_TABLES.PLAN_ITEM, {
          id: `pi_probe_${i}`, node_id: `pn_probe_${i % 12}`, text: `旧清单${i}`,
          done: i % 2, sort_order: i, level: 'local_only'
        });
      }
      await upgradeTwice(full);
      expect(await projected(full)).assertEqual('40,12,3');
      expect(await count(full, DB_TABLES.PLAN)).assertEqual(3);
      expect(await count(full, DB_TABLES.PLAN_NODE)).assertEqual(12);
      expect(await count(full, DB_TABLES.PLAN_ITEM)).assertEqual(40);
    });
  });
}