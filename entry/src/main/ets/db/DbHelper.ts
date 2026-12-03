import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { DB_CONFIG, DB_VERSION, PLAIN_DB_CONFIG } from './DbConfig';
import { DB_TABLES } from './DbConstants';
import { TABLE_CREATE_SQLS } from './schemas';
import {
  LegacyPredictionRow,
  planLegacyPredictionMerges
} from '../prediction/PredictionLegacyMigration';
import { backfillReviewMaterials } from '../review/ReviewMaterialBackfill';
import { migrateRelationsToOthers } from '../other/OtherMigration';
import { backfillClaims } from '../claim/ClaimBackfill';
import { migratePlanContraction } from '../plan/PlanContractionMigration';

const META_ENCRYPTED = '/.db-encrypted';
const META_ATTEMPTED = '/.db-encryption-attempted';
const DOMAIN = 0x0000;
const TAG = 'CogitLucidDb';

/** Columns the read paths rely on; each entry is "table.column". */
const REQUIRED_COLUMNS: string[] = [
  'event.revision_of',
  'event.version',
  'decision.done',
  'decision.known_conditions',
  'experience_material.interaction_source',
  'evidence_item.zone',
  'review_material.kind_snapshot'
];

let schemaIssues: string[] = [];

/** Columns that migrations failed to add, empty once the schema is complete. */
export function getSchemaIssues(): string[] {
  return schemaIssues.slice();
}

async function tableHasColumn(store: relationalStore.RdbStore, table: string,
  column: string): Promise<boolean> {
  try {
    const resultSet = await store.querySql(`SELECT * FROM ${table} LIMIT 0`);
    try {
      return resultSet.getColumnIndex(column) >= 0;
    } finally {
      resultSet.close();
    }
  } catch (error) {
    return false;
  }
}

async function collectSchemaIssues(store: relationalStore.RdbStore): Promise<string[]> {
  const missing: string[] = [];
  for (const entry of REQUIRED_COLUMNS) {
    const separator = entry.indexOf('.');
    const table = entry.substring(0, separator);
    const column = entry.substring(separator + 1);
    if (!(await tableHasColumn(store, table, column))) {
      missing.push(entry);
    }
  }
  return missing;
}

/** Opens and caches the relational store instance. */
export class DbHelper {
  private static store: relationalStore.RdbStore | null = null;
  private static storePromise: Promise<relationalStore.RdbStore> | null = null;
  private static schemaPromise: Promise<relationalStore.RdbStore> | null = null;
  private static plaintextFallback: boolean = false;

  /** True when the store stayed unencrypted because both rekey attempts failed. */
  static usesPlaintextFallback(): boolean {
    return DbHelper.plaintextFallback;
  }

  static async getStore(context: common.Context): Promise<relationalStore.RdbStore> {
    if (DbHelper.store !== null) {
      return DbHelper.store;
    }
    if (DbHelper.storePromise === null) {
      DbHelper.storePromise = DbHelper.openStore(context).then(
        async (store: relationalStore.RdbStore) => {
          await DbHelper.ensureEncrypted(store, context);
          DbHelper.store = store;
          return store;
        }).catch((error: Error) => {
        DbHelper.storePromise = null;
        throw error;
      });
    }
    return DbHelper.storePromise;
  }

  /** Encrypts a database created before this version, once per device. */
  private static async ensureEncrypted(store: relationalStore.RdbStore, context: common.Context): Promise<void> {
    const encryptedMarker = `${context.filesDir}${META_ENCRYPTED}`;
    const attemptedMarker = `${context.filesDir}${META_ATTEMPTED}`;
    if (fileIo.accessSync(encryptedMarker)) {
      return;
    }
    if (fileIo.accessSync(attemptedMarker)) {
      DbHelper.plaintextFallback = true;
      return;
    }
    try {
      await store.rekey();
      DbHelper.writeMarker(encryptedMarker);
    } catch (error) {
      try {
        await store.rekeyEx({ encryptionKey: new Uint8Array(0) });
        DbHelper.writeMarker(encryptedMarker);
      } catch (exError) {
        // The store stays usable but unencrypted; the home page surfaces this state.
        DbHelper.plaintextFallback = true;
        DbHelper.writeMarker(attemptedMarker);
      }
    }
  }

  /** Clears the failure marker so the next launch retries encryption once. */
  static clearEncryptionFailure(context: common.Context): boolean {
    const attemptedMarker = `${context.filesDir}${META_ATTEMPTED}`;
    if (!fileIo.accessSync(attemptedMarker)) {
      return false;
    }
    try {
      fileIo.unlinkSync(attemptedMarker);
      return true;
    } catch (error) {
      return false;
    }
  }

  private static writeMarker(path: string): void {
    try {
      const file = fileIo.openSync(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY);
      fileIo.closeSync(file);
    } catch (error) {
    }
  }


  /**
   * Adds the model-card columns, then makes confidence nullable so "cannot quantify" can be
   * stored as NULL. Older installs carry `confidence INTEGER NOT NULL`, which SQLite cannot relax
   * in place, so the table is rebuilt once and the guard below keeps later launches cheap.
   */
  private static async ensurePredictionOutcomeColumns(store: relationalStore.RdbStore): Promise<void> {
    const addedColumns: string[] = [
      `ALTER TABLE prediction ADD COLUMN outcome TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE prediction ADD COLUMN scope TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE prediction ADD COLUMN falsification TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE prediction ADD COLUMN unknowns TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE prediction ADD COLUMN revision_reason TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE prediction ADD COLUMN invalidated TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE prediction ADD COLUMN preserved TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE prediction ADD COLUMN repositioned TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE prediction ADD COLUMN evidence_level TEXT NOT NULL DEFAULT ''`
    ];
    for (const sql of addedColumns) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    if (!(await DbHelper.confidenceIsNotNull(store))) {
      return;
    }
    const columns = `id, target, judgment, confidence, reason, settlement_date, status, actual_result,
      hit, version, root_id, level, outcome, scope, falsification, unknowns, revision_reason,
      invalidated, preserved, repositioned, evidence_level, created_at`;
    try {
      await store.executeSql(`CREATE TABLE prediction_rebuild (
        id TEXT PRIMARY KEY,
        target TEXT NOT NULL,
        judgment TEXT NOT NULL,
        confidence INTEGER,
        reason TEXT NOT NULL,
        settlement_date TEXT NOT NULL,
        status TEXT NOT NULL,
        actual_result TEXT NOT NULL,
        hit INTEGER,
        version INTEGER NOT NULL,
        root_id TEXT NOT NULL DEFAULT '',
        level TEXT NOT NULL DEFAULT 'local_only',
        outcome TEXT NOT NULL DEFAULT '',
        scope TEXT NOT NULL DEFAULT '',
        falsification TEXT NOT NULL DEFAULT '',
        unknowns TEXT NOT NULL DEFAULT '',
        revision_reason TEXT NOT NULL DEFAULT '',
        invalidated TEXT NOT NULL DEFAULT '',
        preserved TEXT NOT NULL DEFAULT '',
        repositioned TEXT NOT NULL DEFAULT '',
        evidence_level TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL
      )`);
      await store.executeSql(`INSERT INTO prediction_rebuild (${columns}) SELECT ${columns} FROM prediction`);
      await store.executeSql(`DROP TABLE prediction`);
      await store.executeSql(`ALTER TABLE prediction_rebuild RENAME TO prediction`);
      await store.executeSql(`CREATE INDEX IF NOT EXISTS idx_prediction_status_date ON prediction(status, settlement_date)`);
    } catch (error) {
      hilog.warn(DOMAIN, TAG, 'prediction rebuild skipped: %{public}s', (error as Error).message);
    }
  }

  /** True while the live table still declares confidence as NOT NULL. */
  private static async confidenceIsNotNull(store: relationalStore.RdbStore): Promise<boolean> {
    let notNull = false;
    try {
      const set = await store.querySql(`PRAGMA table_info(${DB_TABLES.PREDICTION})`);
      try {
        const nameIndex = set.getColumnIndex('name');
        const notNullIndex = set.getColumnIndex('notnull');
        while (set.goToNextRow()) {
          if (set.getString(nameIndex) === 'confidence' && set.getLong(notNullIndex) === 1) {
            notNull = true;
          }
        }
      } finally {
        set.close();
      }
    } catch (error) {
      return false;
    }
    return notNull;
  }

  /**
   * Turns every pre-existing note into one unclassified material so the review flow can cite
   * material kinds. The NOT IN guard makes it safe to run on every launch; old text is copied
   * verbatim and never re-classified by code.
   */
  private static async backfillMaterials(store: relationalStore.RdbStore): Promise<void> {
    const sql = `INSERT INTO ${DB_TABLES.EXPERIENCE_MATERIAL}
      (id, event_id, kind, form, text, observed_at, source, source_stance, level, revision_of, deleted, created_at)
      SELECT 'mt-' || id, id, 'unclassified', '', content, timestamp, 'direct', '',
        level, '', 0, timestamp
      FROM ${DB_TABLES.EVENT}
      WHERE id NOT IN (SELECT event_id FROM ${DB_TABLES.EXPERIENCE_MATERIAL})`;
    try {
      await store.executeSql(sql);
    } catch (error) {
      hilog.warn(DOMAIN, TAG, 'material backfill skipped: %{public}s', (error as Error).message);
    }
    try {
      const countSet = await store.querySql(`SELECT COUNT(*) AS total FROM ${DB_TABLES.EXPERIENCE_MATERIAL}`);
      try {
        if (countSet.goToFirstRow()) {
          hilog.info(DOMAIN, TAG, 'materials ready: %{public}d', countSet.getLong(countSet.getColumnIndex('total')));
        }
      } finally {
        countSet.close();
      }
    } catch (error) {
    }
  }

  private static async mergeLegacyPredictionRoots(store: relationalStore.RdbStore): Promise<void> {
    const resultSet = await store.querySql(
      `SELECT id, target, version, root_id, created_at FROM prediction`);
    const rows: LegacyPredictionRow[] = [];
    try {
      while (resultSet.goToNextRow()) {
        rows.push({
          id: resultSet.getString(resultSet.getColumnIndex('id')),
          target: resultSet.getString(resultSet.getColumnIndex('target')),
          version: resultSet.getLong(resultSet.getColumnIndex('version')),
          rootId: resultSet.getString(resultSet.getColumnIndex('root_id')),
          createdAt: resultSet.getLong(resultSet.getColumnIndex('created_at'))
        });
      }
    } finally {
      resultSet.close();
    }
    for (const plan of planLegacyPredictionMerges(rows)) {
      const placeholders = plan.ids.map(() => '?').join(', ');
      try {
        await store.executeSql(
          `UPDATE prediction SET root_id = ? WHERE id IN (${placeholders})`,
          [plan.rootId, ...plan.ids]);
      } catch (error) {
      }
    }
  }

  /** Opens the encrypted store; a failure is reported instead of writing plaintext. */
  private static async openStore(context: common.Context): Promise<relationalStore.RdbStore> {
    try {
      return await relationalStore.getRdbStore(context, DB_CONFIG);
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'encrypted open failed: %{private}s', (error as Error).message);
      try {
        await DbHelper.rekeyPlainStore(context);
        return await relationalStore.getRdbStore(context, DB_CONFIG);
      } catch (migrationError) {
        hilog.error(DOMAIN, TAG, 'rekey migration failed: %{private}s', (migrationError as Error).message);
        throw migrationError;
      }
    }
  }

  /** Opens the legacy plaintext database, asks the system to encrypt it, then closes it. */
  private static async rekeyPlainStore(context: common.Context): Promise<void> {
    const plain = await relationalStore.getRdbStore(context, PLAIN_DB_CONFIG);
    try {
      await plain.rekey();
    } finally {
      await plain.close();
    }
  }

  /** Opens the store once, applies the schema version and executes all migrations. */
  static async init(context: common.Context): Promise<relationalStore.RdbStore> {
    if (DbHelper.schemaPromise === null) {
      DbHelper.schemaPromise = DbHelper.setup(context).catch((error: Error) => {
        DbHelper.schemaPromise = null;
        throw error;
      });
    }
    return DbHelper.schemaPromise;
  }

  private static async setup(context: common.Context): Promise<relationalStore.RdbStore> {
    const store = await DbHelper.getStore(context);
    store.version = DB_VERSION;
    for (const sql of TABLE_CREATE_SQLS) {
      await store.executeSql(sql);
    }
    // Older installs used the reserved word "order"; the rename fails harmlessly once applied.
    try {
      await store.executeSql(`ALTER TABLE anchor RENAME COLUMN "order" TO sort_order`);
    } catch (error) {
    }
    // "action" is also reserved; a failure here means the column was already renamed.
    try {
      await store.executeSql(`ALTER TABLE review_result RENAME COLUMN action TO next_action`);
    } catch (error) {
    }
    // Older installs predate security levels on four record types; adding an existing column fails
    // and is ignored, which keeps this block safe to run on every launch.
    const levelMigrations: string[] = [
      `ALTER TABLE prediction ADD COLUMN level TEXT NOT NULL DEFAULT 'local_only'`,
      `ALTER TABLE anchor ADD COLUMN level TEXT NOT NULL DEFAULT 'local_only'`,
      `ALTER TABLE status_record ADD COLUMN level TEXT NOT NULL DEFAULT 'local_only'`,
      `ALTER TABLE review_result ADD COLUMN level TEXT NOT NULL DEFAULT 'local_only'`
    ];
    for (const sql of levelMigrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    // Plan context columns arrived later; duplicate-column errors are expected on new installs.
    const planContextMigrations: string[] = [
      `ALTER TABLE review_result ADD COLUMN plan_id TEXT`,
      `ALTER TABLE review_result ADD COLUMN plan_node_id TEXT`,
      `ALTER TABLE plan ADD COLUMN target_date TEXT`
    ];
    for (const sql of planContextMigrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    // Prediction revisions need a stable root so the latest version can be resolved; both the
    // column and the backfill are skipped when they already ran.
    try {
      await store.executeSql(`ALTER TABLE prediction ADD COLUMN root_id TEXT NOT NULL DEFAULT ''`);
    } catch (error) {
    }
    try {
      await store.executeSql(`UPDATE prediction SET root_id = id WHERE root_id = ''`);
    } catch (error) {
    }
    await DbHelper.mergeLegacyPredictionRoots(store);
    await DbHelper.backfillMaterials(store);
    await DbHelper.ensurePredictionOutcomeColumns(store);
    // Soft-delete flags follow the same idempotent pattern as the columns above.
    const deleteMigrations: string[] = [
      `ALTER TABLE relation ADD COLUMN deleted INTEGER NOT NULL DEFAULT 0`,
      `ALTER TABLE status_record ADD COLUMN deleted INTEGER NOT NULL DEFAULT 0`,
      `ALTER TABLE event ADD COLUMN deleted INTEGER NOT NULL DEFAULT 0`,
      `ALTER TABLE review_result ADD COLUMN payload TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE plan ADD COLUMN pause_reason TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE plan ADD COLUMN resume_at TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE plan_item ADD COLUMN disposition TEXT NOT NULL DEFAULT 'pending'`,
      `ALTER TABLE plan_item ADD COLUMN discard_reason TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE anchor ADD COLUMN root_id TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE anchor ADD COLUMN version INTEGER NOT NULL DEFAULT 1`,
      `ALTER TABLE anchor ADD COLUMN status TEXT NOT NULL DEFAULT 'active'`,
      `ALTER TABLE anchor ADD COLUMN context TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE anchor ADD COLUMN revision_reason TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE anchor ADD COLUMN synthetic INTEGER NOT NULL DEFAULT 0`
    ];
    for (const sql of deleteMigrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    // DB 22: the method-track columns. Determinate negation gains its missing-source and
    // extra-explanatory-power fields; joint practice gains a participation mode; plans gain
    // beneficiary and cost bearer; public-claim materials gain an evidence slot.
    const methodMigrations: string[] = [
      `ALTER TABLE prediction ADD COLUMN missing TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE prediction ADD COLUMN explanatory_gain TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE decision_record ADD COLUMN participation_mode TEXT`,
      `ALTER TABLE plan ADD COLUMN beneficiary TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE plan ADD COLUMN cost_bearer TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE experience_material ADD COLUMN claim_evidence TEXT NOT NULL DEFAULT ''`
    ];
    for (const sql of methodMigrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    // Event revisions arrived later; rows written before keep an empty origin and version 1.
    const eventRevisionMigrations: string[] = [
      `ALTER TABLE event ADD COLUMN revision_of TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE event ADD COLUMN version INTEGER NOT NULL DEFAULT 1`
    ];
    for (const sql of eventRevisionMigrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    // Note depth arrived later; rows written before read back as normal.
    try {
      await store.executeSql(`ALTER TABLE event ADD COLUMN depth TEXT NOT NULL DEFAULT 'normal'`);
    } catch (error) {
    }
    // Decision follow-up fields arrived later; older rows read back as empty text.
    const decisionTextMigrations: string[] = [
      `ALTER TABLE decision ADD COLUMN done TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE decision ADD COLUMN known_conditions TEXT NOT NULL DEFAULT ''`
    ];
    for (const sql of decisionTextMigrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    // Interpersonal material source arrived later; older rows read back as unmarked.
    try {
      await store.executeSql(
        `ALTER TABLE experience_material ADD COLUMN interaction_source TEXT NOT NULL DEFAULT ''`);
    } catch (error) {
    }
    // Body evidence columns arrived with the status rework; older rows keep empty values.
    const statusEvidenceMigrations: string[] = [
      `ALTER TABLE status_record ADD COLUMN body_signals TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE status_record ADD COLUMN function_state TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE status_record ADD COLUMN emotion TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE status_record ADD COLUMN environment TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE status_record ADD COLUMN capacity TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE status_record ADD COLUMN function_gain TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE status_record ADD COLUMN cost_paid TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE status_record ADD COLUMN unknown_readings TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE status_record ADD COLUMN corrected_at INTEGER NOT NULL DEFAULT 0`,
      `ALTER TABLE status_record ADD COLUMN revisions TEXT NOT NULL DEFAULT ''`
    ];
    for (const sql of statusEvidenceMigrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    // The other person's correction arrived with the relation rework.
    const relationCorrectionMigrations: string[] = [
      `ALTER TABLE relation ADD COLUMN correction TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE relation ADD COLUMN correction_at INTEGER NOT NULL DEFAULT 0`
    ];
    for (const sql of relationCorrectionMigrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    // Evidence gained a review zone; older rows read back as unassigned.
    const evidenceZoneMigrations: string[] = [
      `ALTER TABLE evidence_item ADD COLUMN zone INTEGER NOT NULL DEFAULT 0`
    ];
    for (const sql of evidenceZoneMigrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    // Cited materials gained a kind snapshot; rows written earlier read back as unclassified.
    const reviewMaterialKindMigrations: string[] = [
      `ALTER TABLE review_material ADD COLUMN kind_snapshot TEXT NOT NULL DEFAULT ''`
    ];
    for (const sql of reviewMaterialKindMigrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    // Cost dimensions changed to meaning, body, relationship, time and public life.
    const costDimensionMigrations: string[] = [
      `UPDATE cost_note SET dimension = 'other' WHERE dimension IN ('attention', 'money')`
    ];
    for (const sql of costDimensionMigrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    // Plans gained a depth and a per-session time budget.
    const planDepthMigrations: string[] = [
      `ALTER TABLE plan ADD COLUMN depth TEXT NOT NULL DEFAULT 'normal'`,
      `ALTER TABLE plan ADD COLUMN time_budget INTEGER NOT NULL DEFAULT 0`
    ];
    for (const sql of planDepthMigrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    // Anchors gained a creation time for the version history.
    const anchorCreatedMigrations: string[] = [
      `ALTER TABLE anchor ADD COLUMN created_at INTEGER NOT NULL DEFAULT 0`
    ];
    for (const sql of anchorCreatedMigrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    // Plans gained a completion standard and an affected-object field.
    const planGoalMigrations: string[] = [
      `ALTER TABLE plan ADD COLUMN done_standard TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE plan ADD COLUMN impact TEXT NOT NULL DEFAULT ''`
    ];
    for (const sql of planGoalMigrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    // DB 21: the audit keeps how many checked items were removed; decisions keep the session
    // depth and time budget. Nullable decision columns let old rows fall back to the payload.
    const db21Migrations: string[] = [
      `ALTER TABLE request_audit ADD COLUMN removed_count INTEGER NOT NULL DEFAULT 0`,
      `ALTER TABLE decision_record ADD COLUMN depth TEXT`,
      `ALTER TABLE decision_record ADD COLUMN time_budget INTEGER`
    ];
    for (const sql of db21Migrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    // DB 23: a prediction is read as a claim, so it carries the reach it asserts and the
    // reason its evidence cannot carry more. Old rows keep the author's own model as reach.
    const db23Migrations: string[] = [
      `ALTER TABLE prediction ADD COLUMN claim_scope TEXT NOT NULL DEFAULT 'my_model'`,
      `ALTER TABLE prediction ADD COLUMN downgrade_reason TEXT NOT NULL DEFAULT ''`
    ];
    for (const sql of db23Migrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    // DB 24: materials of one scene share a group so the felt and factual tracks can sit
    // side by side; a stretch the author marks as needing no output is kept as such.
    const db24Migrations: string[] = [
      `ALTER TABLE experience_material ADD COLUMN scene_group TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE experience_material ADD COLUMN unproductive INTEGER NOT NULL DEFAULT 0`
    ];
    for (const sql of db24Migrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    // DB 28: a cost carries a magnitude, who bore it and whether it can be undone; the body
    // record carries two self-ratings so function and pleasure can be compared over time.
    // Nullable columns keep "not rated" distinct from zero.
    const db28Migrations: string[] = [
      `ALTER TABLE cost_note ADD COLUMN magnitude INTEGER`,
      `ALTER TABLE cost_note ADD COLUMN bearer TEXT NOT NULL DEFAULT 'unclear'`,
      `ALTER TABLE cost_note ADD COLUMN reversibility TEXT NOT NULL DEFAULT 'recoverable'`,
      `ALTER TABLE status_record ADD COLUMN function_score INTEGER`,
      `ALTER TABLE status_record ADD COLUMN pleasure_score INTEGER`
    ];
    for (const sql of db28Migrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    // DB 33: a judgment and a gate question can name the model version they test, so a
    // settlement, an answer or a conclusion reached in time can reach that model.
    const db33Migrations: string[] = [
      `ALTER TABLE prediction ADD COLUMN model_id TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE gate ADD COLUMN model_id TEXT NOT NULL DEFAULT ''`
    ];
    for (const sql of db33Migrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    // DB 34: evidence carries the genre of the material it cites, so writing something
    // vividly no longer slides into a universal claim. Old rows override nothing.
    try {
      await store.executeSql(`ALTER TABLE evidence_item ADD COLUMN form TEXT NOT NULL DEFAULT ''`);
    } catch (error) {
    }
    // DB 36: a cost can belong to a joint practice instead of a review, so both sides'
    // costs reach the same ledger and the bearer flow counts them.
    try {
      await store.executeSql(`ALTER TABLE cost_note ADD COLUMN joint_id TEXT NOT NULL DEFAULT ''`);
    } catch (error) {
    }
    // DB 40: a judgment is settled by when the event resolved, not by when the author
    // learned it. Old rows read as the date the claim itself names.
    try {
      await store.executeSql(`ALTER TABLE prediction ADD COLUMN occurred_at TEXT NOT NULL DEFAULT ''`);
    } catch (error) {
    }
    // DB 41: an act names who it serves, so an abstract goal comes back to a concrete
    // person. Old rows read as unnamed and the check asks for it on the next save.
    try {
      await store.executeSql(`ALTER TABLE act ADD COLUMN beneficiary TEXT NOT NULL DEFAULT ''`);
    } catch (error) {
    }
    // DB 43: type language is marked as a lead about oneself; it never raises a cap and
    // never stands in for a concrete person.
    try {
      await store.executeSql(`ALTER TABLE prediction ADD COLUMN type_label TEXT NOT NULL DEFAULT ''`);
    } catch (error) {
    }
    // DB 46: a letter can answer an early record instead of another letter, so rereading
    // and writing back become one line the author can walk in both directions.
    const db46Migrations: string[] = [
      `ALTER TABLE inscription ADD COLUMN record_type TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE inscription ADD COLUMN record_id TEXT NOT NULL DEFAULT ''`
    ];
    for (const sql of db46Migrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    // DB 47: the seal carries a decorative mark shape; it changes no rule and no meaning.
    try {
      await store.executeSql(`ALTER TABLE inscription ADD COLUMN seal_shape TEXT NOT NULL DEFAULT 'round'`);
    } catch (error) {
    }
    // DB 48: an existing action may carry its reason later; the two timestamps stay apart.
    const db48Migrations: string[] = [
      `ALTER TABLE experience_material ADD COLUMN reason_text TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE experience_material ADD COLUMN reason_added_at INTEGER NOT NULL DEFAULT 0`
    ];
    for (const sql of db48Migrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    // DB 49: the post-run meta check is timed, and the run records what the save rule demanded.
    const db49Migrations: string[] = [
      `ALTER TABLE run ADD COLUMN meta_seconds INTEGER NOT NULL DEFAULT 0`,
      `ALTER TABLE run ADD COLUMN meta_answers TEXT NOT NULL DEFAULT '[]'`,
      `ALTER TABLE run ADD COLUMN meta_skipped INTEGER NOT NULL DEFAULT 0`,
      `ALTER TABLE run ADD COLUMN decided_recorded INTEGER NOT NULL DEFAULT 0`,
      `ALTER TABLE run ADD COLUMN joint_recorded INTEGER NOT NULL DEFAULT 0`
    ];
    for (const sql of db49Migrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    // Existing sealed relations may predate snapshot clamping; clear their cited text once.
    try {
      await store.executeSql(
        `UPDATE review_material SET level_snapshot = 'sealed', text_snapshot = '' ` +
        `WHERE material_id IN (SELECT 'relation:' || id FROM relation WHERE level = 'sealed')`);
    } catch (error) {
    }
    // Reviews saved before the snapshot table keep their cited ids only in the payload; the
    // backfill copies them once, and a failure leaves the read path to resolve live materials.
    try {
      await backfillReviewMaterials(store);
    } catch (error) {
      hilog.warn(DOMAIN, TAG, 'review material backfill skipped: %{public}s', (error as Error).message);
    }
    // DB 31: the old relation rows are projected once onto the separated other-person
    // tables; the relation table itself stays untouched as history.
    try {
      await migrateRelationsToOthers(store);
    } catch (error) {
      hilog.warn(DOMAIN, TAG, 'other migration skipped: %{public}s', (error as Error).message);
    }
    // DB 50: every prediction becomes a claim with its reach and its falsifier; the prediction
    // table stays untouched as the settlement log. A failure leaves the review path unaffected.
    try {
      await backfillClaims(store);
    } catch (error) {
      hilog.warn(DOMAIN, TAG, 'claim backfill skipped: %{public}s', (error as Error).message);
    }
    // DB 51: plan layers contract into acts and directions; source ids keep a second launch from
    // adding rows, and the old tables stay untouched.
    const db51Migrations: string[] = [
      `ALTER TABLE act ADD COLUMN source_plan_item_id TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE run ADD COLUMN source_plan_node_id TEXT NOT NULL DEFAULT ''`,
      `ALTER TABLE direction ADD COLUMN source_plan_id TEXT NOT NULL DEFAULT ''`
    ];
    for (const sql of db51Migrations) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    try {
      await migratePlanContraction(store);
    } catch (error) {
      hilog.warn(DOMAIN, TAG, 'plan contraction skipped: %{public}s', (error as Error).message);
    }
    const indexSqls: string[] = [
      `CREATE INDEX IF NOT EXISTS idx_event_timestamp ON event(timestamp)`,
      `CREATE INDEX IF NOT EXISTS idx_event_level ON event(level)`,
      `CREATE INDEX IF NOT EXISTS idx_prediction_status_date ON prediction(status, settlement_date)`,
      `CREATE INDEX IF NOT EXISTS idx_prediction_root ON prediction(root_id)`,
      `CREATE INDEX IF NOT EXISTS idx_status_record_date ON status_record(date)`,
      `CREATE INDEX IF NOT EXISTS idx_review_result_created ON review_result(created_at)`,
      `CREATE INDEX IF NOT EXISTS idx_material_observed ON experience_material(observed_at)`,
      `CREATE INDEX IF NOT EXISTS idx_plan_status ON plan(status, is_primary)`,
      `CREATE INDEX IF NOT EXISTS idx_plan_node_plan ON plan_node(plan_id, week_index)`,
      `CREATE INDEX IF NOT EXISTS idx_plan_item_node ON plan_item(node_id, sort_order)`,
      `CREATE INDEX IF NOT EXISTS idx_plan_link_node ON plan_link(node_id, module)`,
      `CREATE INDEX IF NOT EXISTS idx_review_material_material ON review_material(material_id)`,
      `CREATE INDEX IF NOT EXISTS idx_other_voice_other ON other_voice(other_id)`,
      `CREATE INDEX IF NOT EXISTS idx_my_inference_other ON my_inference(other_id)`,
      `CREATE INDEX IF NOT EXISTS idx_other_reply_inference ON other_reply(inference_id)`,
      `CREATE INDEX IF NOT EXISTS idx_claims_model ON claims(model_id)`,
      `CREATE INDEX IF NOT EXISTS idx_claims_origin ON claims(origin_id)`,
      `CREATE INDEX IF NOT EXISTS idx_claim_evidence_claim ON claim_evidence(claim_id)`,
      `CREATE INDEX IF NOT EXISTS idx_direction_source ON direction(source_plan_id)`,
      `CREATE INDEX IF NOT EXISTS idx_act_source_plan_item ON act(source_plan_item_id)`,
      `CREATE INDEX IF NOT EXISTS idx_run_source_plan_node ON run(source_plan_node_id)`
    ];
    for (const sql of indexSqls) {
      try {
        await store.executeSql(sql);
      } catch (error) {
      }
    }
    schemaIssues = await collectSchemaIssues(store);
    if (schemaIssues.length > 0) {
      hilog.warn(DOMAIN, TAG, 'schema not ready: %{public}s', schemaIssues.join(', '));
    }
    return store;
  }
}
