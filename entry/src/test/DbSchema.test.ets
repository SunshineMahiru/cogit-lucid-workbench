import { describe, expect, it } from '@ohos/hypium';
import { DB_TABLES, DB_TABLES_CHILD_FIRST, LEVELED_TABLES } from '../main/ets/db/DbConstants';
import { TABLE_CREATE_SQLS } from '../main/ets/db/schemas';

export default function dbSchemaTest() {
  describe('DbSchema', () => {
    it('决定表在表清单与建表语句中齐全', 0, () => {
      expect(DB_TABLES.DECISION_RECORD).assertEqual('decision_record');
      expect(DB_TABLES_CHILD_FIRST.indexOf(DB_TABLES.DECISION_RECORD) >= 0).assertTrue();
      expect(DB_TABLES_CHILD_FIRST.indexOf(DB_TABLES.DECISION_RECORD) <
        DB_TABLES_CHILD_FIRST.indexOf(DB_TABLES.REVIEW_RESULT)).assertTrue();
      expect(LEVELED_TABLES.indexOf(DB_TABLES.DECISION_RECORD) >= 0).assertTrue();
      const marker = `CREATE TABLE IF NOT EXISTS ${DB_TABLES.DECISION_RECORD} (`;
      const createSql = TABLE_CREATE_SQLS.find((sql: string) => sql.indexOf(marker) >= 0);
      expect(createSql !== undefined).assertTrue();
      if (createSql !== undefined) {
        expect(createSql.indexOf('review_id') >= 0).assertTrue();
        expect(createSql.indexOf('review_at') >= 0).assertTrue();
      }
    });

    it('计划建表包含深度与预算列', 0, () => {
      const sql = TABLE_CREATE_SQLS.find((item: string) =>
        item.indexOf('CREATE TABLE IF NOT EXISTS plan (') >= 0);
      expect(sql !== undefined).assertTrue();
      if (sql !== undefined) {
        expect(sql.indexOf('depth') >= 0).assertTrue();
        expect(sql.indexOf('time_budget') >= 0).assertTrue();
        expect(sql.indexOf('done_standard') >= 0).assertTrue();
        expect(sql.indexOf('impact') >= 0).assertTrue();
      }
    });
  });
}
