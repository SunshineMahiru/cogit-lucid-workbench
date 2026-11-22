import { relationalStore } from '@kit.ArkData';
import {
  MyInference,
  Other,
  OtherReply,
  OtherVoice,
  RecognitionCheck,
  InferenceZone,
  toInferenceZone
} from '../../model/Other';
import { CitationScope } from '../../model/Relation';
import { JointPractice, toModeSource } from '../../model/JointPractice';
import { SecurityLevel } from '../../model/SecurityLevel';
import { TrustLevel } from '../../model/TrustLevel';
import {
  DB_TABLES,
  JOINT_COLS,
  MY_INFERENCE_COLS,
  OTHER_COLS,
  OTHER_REPLY_COLS,
  OTHER_VOICE_COLS,
  RECOGNITION_COLS
} from '../DbConstants';

function parseZones(raw: string): InferenceZone[] {
  const zones: InferenceZone[] = [];
  for (const part of raw.split(',')) {
    const zone = toInferenceZone(part.trim());
    if (zone !== '' && !zones.includes(zone)) {
      zones.push(zone);
    }
  }
  return zones;
}

/**
 * The other person's own words, the author's account and the answer live in separate
 * tables, so no read path can return an account as something the other person said.
 */
export class OtherDao {
  private store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async insert(other: Other): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [OTHER_COLS.ID]: other.id,
      [OTHER_COLS.ALIAS]: other.alias,
      [OTHER_COLS.DISCLOSURE]: other.disclosure,
      [OTHER_COLS.NO_INFERENCE_ZONES]: other.noInferenceZones.join(','),
      [OTHER_COLS.LOOK_BACK_AT]: other.lookBackAt,
      [OTHER_COLS.LEVEL]: other.level
    };
    return this.store.insert(DB_TABLES.OTHER, values);
  }

  async update(other: Other): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [OTHER_COLS.ALIAS]: other.alias,
      [OTHER_COLS.DISCLOSURE]: other.disclosure,
      [OTHER_COLS.NO_INFERENCE_ZONES]: other.noInferenceZones.join(','),
      [OTHER_COLS.LOOK_BACK_AT]: other.lookBackAt,
      [OTHER_COLS.LEVEL]: other.level
    };
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.OTHER);
    predicates.equalTo(OTHER_COLS.ID, other.id);
    return this.store.update(values, predicates);
  }

  async queryAll(): Promise<Other[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.OTHER);
    predicates.notEqualTo(OTHER_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByAsc(OTHER_COLS.ALIAS);
    const resultSet = await this.store.query(predicates);
    const rows: Other[] = [];
    while (resultSet.goToNextRow()) {
      rows.push({
        id: OtherDao.text(resultSet, OTHER_COLS.ID),
        alias: OtherDao.text(resultSet, OTHER_COLS.ALIAS),
        disclosure: OtherDao.text(resultSet, OTHER_COLS.DISCLOSURE) as TrustLevel,
        noInferenceZones: parseZones(OtherDao.text(resultSet, OTHER_COLS.NO_INFERENCE_ZONES)),
        lookBackAt: OtherDao.long(resultSet, OTHER_COLS.LOOK_BACK_AT),
        level: OtherDao.text(resultSet, OTHER_COLS.LEVEL) as SecurityLevel
      });
    }
    resultSet.close();
    return rows;
  }

  async exists(id: string): Promise<boolean> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.OTHER);
    predicates.equalTo(OTHER_COLS.ID, id);
    const resultSet = await this.store.query(predicates);
    const found = resultSet.goToNextRow();
    resultSet.close();
    return found;
  }

  async insertVoice(voice: OtherVoice): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [OTHER_VOICE_COLS.ID]: voice.id,
      [OTHER_VOICE_COLS.OTHER_ID]: voice.otherId,
      [OTHER_VOICE_COLS.TEXT]: voice.text,
      [OTHER_VOICE_COLS.SAID_AT]: voice.saidAt,
      [OTHER_VOICE_COLS.QUOTE_SCOPE]: voice.quoteScope,
      [OTHER_VOICE_COLS.ALLOW_CONTEXT]: voice.allowContext ? 1 : 0,
      [OTHER_VOICE_COLS.LEVEL]: voice.level
    };
    return this.store.insert(DB_TABLES.OTHER_VOICE, values);
  }

  async voicesFor(otherId: string): Promise<OtherVoice[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.OTHER_VOICE);
    predicates.equalTo(OTHER_VOICE_COLS.OTHER_ID, otherId);
    predicates.notEqualTo(OTHER_VOICE_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByDesc(OTHER_VOICE_COLS.SAID_AT);
    const resultSet = await this.store.query(predicates);
    const rows: OtherVoice[] = [];
    while (resultSet.goToNextRow()) {
      rows.push({
        id: OtherDao.text(resultSet, OTHER_VOICE_COLS.ID),
        otherId: OtherDao.text(resultSet, OTHER_VOICE_COLS.OTHER_ID),
        text: OtherDao.text(resultSet, OTHER_VOICE_COLS.TEXT),
        saidAt: OtherDao.long(resultSet, OTHER_VOICE_COLS.SAID_AT),
        quoteScope: OtherDao.text(resultSet, OTHER_VOICE_COLS.QUOTE_SCOPE) as CitationScope,
        allowContext: OtherDao.long(resultSet, OTHER_VOICE_COLS.ALLOW_CONTEXT) === 1,
        level: OtherDao.text(resultSet, OTHER_VOICE_COLS.LEVEL) as SecurityLevel
      });
    }
    resultSet.close();
    return rows;
  }

  async insertInference(inference: MyInference): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [MY_INFERENCE_COLS.ID]: inference.id,
      [MY_INFERENCE_COLS.OTHER_ID]: inference.otherId,
      [MY_INFERENCE_COLS.TEXT]: inference.text,
      [MY_INFERENCE_COLS.ZONE]: inference.zone,
      [MY_INFERENCE_COLS.CLAIM_ID]: inference.claimId,
      [MY_INFERENCE_COLS.AWAITING_REPLY]: inference.awaitingReply ? 1 : 0,
      [MY_INFERENCE_COLS.REPLY_ID]: inference.replyId,
      [MY_INFERENCE_COLS.ORIGIN]: inference.origin,
      [MY_INFERENCE_COLS.CREATED_AT]: inference.createdAt,
      [MY_INFERENCE_COLS.LEVEL]: inference.level
    };
    return this.store.insert(DB_TABLES.MY_INFERENCE, values);
  }

  /** Reply state and claim link only; the account text and its zone stay as written. */
  async updateInferenceState(inference: MyInference): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [MY_INFERENCE_COLS.CLAIM_ID]: inference.claimId,
      [MY_INFERENCE_COLS.AWAITING_REPLY]: inference.awaitingReply ? 1 : 0,
      [MY_INFERENCE_COLS.REPLY_ID]: inference.replyId
    };
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.MY_INFERENCE);
    predicates.equalTo(MY_INFERENCE_COLS.ID, inference.id);
    return this.store.update(values, predicates);
  }

  async inferencesFor(otherId: string): Promise<MyInference[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.MY_INFERENCE);
    predicates.equalTo(MY_INFERENCE_COLS.OTHER_ID, otherId);
    predicates.notEqualTo(MY_INFERENCE_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByDesc(MY_INFERENCE_COLS.CREATED_AT);
    const resultSet = await this.store.query(predicates);
    const rows: MyInference[] = [];
    while (resultSet.goToNextRow()) {
      rows.push({
        id: OtherDao.text(resultSet, MY_INFERENCE_COLS.ID),
        otherId: OtherDao.text(resultSet, MY_INFERENCE_COLS.OTHER_ID),
        text: OtherDao.text(resultSet, MY_INFERENCE_COLS.TEXT),
        zone: toInferenceZone(OtherDao.text(resultSet, MY_INFERENCE_COLS.ZONE)),
        claimId: OtherDao.text(resultSet, MY_INFERENCE_COLS.CLAIM_ID),
        awaitingReply: OtherDao.long(resultSet, MY_INFERENCE_COLS.AWAITING_REPLY) === 1,
        replyId: OtherDao.text(resultSet, MY_INFERENCE_COLS.REPLY_ID),
        origin: OtherDao.text(resultSet, MY_INFERENCE_COLS.ORIGIN),
        createdAt: OtherDao.long(resultSet, MY_INFERENCE_COLS.CREATED_AT),
        level: OtherDao.text(resultSet, MY_INFERENCE_COLS.LEVEL) as SecurityLevel
      });
    }
    resultSet.close();
    return rows;
  }

  /** Accounts still waiting for an answer; sealed rows never count. */
  async countAwaitingReply(): Promise<number> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.MY_INFERENCE);
    predicates.equalTo(MY_INFERENCE_COLS.AWAITING_REPLY, 1);
    predicates.notEqualTo(MY_INFERENCE_COLS.LEVEL, SecurityLevel.SEALED);
    const resultSet = await this.store.query(predicates);
    let count = 0;
    while (resultSet.goToNextRow()) {
      count += 1;
    }
    resultSet.close();
    return count;
  }

  async insertReply(reply: OtherReply): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [OTHER_REPLY_COLS.ID]: reply.id,
      [OTHER_REPLY_COLS.INFERENCE_ID]: reply.inferenceId,
      [OTHER_REPLY_COLS.TEXT]: reply.text,
      [OTHER_REPLY_COLS.REPLIED_AT]: reply.repliedAt,
      [OTHER_REPLY_COLS.LEVEL]: reply.level
    };
    return this.store.insert(DB_TABLES.OTHER_REPLY, values);
  }

  async replyFor(inferenceId: string): Promise<OtherReply | null> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.OTHER_REPLY);
    predicates.equalTo(OTHER_REPLY_COLS.INFERENCE_ID, inferenceId);
    predicates.notEqualTo(OTHER_REPLY_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByDesc(OTHER_REPLY_COLS.REPLIED_AT);
    const resultSet = await this.store.query(predicates);
    let reply: OtherReply | null = null;
    if (resultSet.goToNextRow()) {
      reply = {
        id: OtherDao.text(resultSet, OTHER_REPLY_COLS.ID),
        inferenceId: OtherDao.text(resultSet, OTHER_REPLY_COLS.INFERENCE_ID),
        text: OtherDao.text(resultSet, OTHER_REPLY_COLS.TEXT),
        repliedAt: OtherDao.long(resultSet, OTHER_REPLY_COLS.REPLIED_AT),
        level: OtherDao.text(resultSet, OTHER_REPLY_COLS.LEVEL) as SecurityLevel
      };
    }
    resultSet.close();
    return reply;
  }

  async insertRecognition(check: RecognitionCheck): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [RECOGNITION_COLS.ID]: check.id,
      [RECOGNITION_COLS.INFERENCE_ID]: check.inferenceId,
      [RECOGNITION_COLS.CONSISTENT]: check.consistent === null ? null : (check.consistent ? 1 : 0),
      [RECOGNITION_COLS.RESTATEMENT]: check.restatement,
      [RECOGNITION_COLS.COST_BEFORE]: check.costBefore,
      [RECOGNITION_COLS.COST_AFTER]: check.costAfter,
      [RECOGNITION_COLS.CREATED_AT]: check.createdAt
    };
    return this.store.insert(DB_TABLES.RECOGNITION_CHECK, values);
  }

  async insertJoint(practice: JointPractice): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [JOINT_COLS.ID]: practice.id,
      [JOINT_COLS.OTHER_ID]: practice.otherId,
      [JOINT_COLS.TASK]: practice.task,
      [JOINT_COLS.CREATED_AT]: practice.createdAt,
      [JOINT_COLS.LEVEL]: practice.level
    };
    this.writeJointFields(values, practice);
    return this.store.insert(DB_TABLES.JOINT_PRACTICE, values);
  }

  async updateJoint(practice: JointPractice): Promise<number> {
    const values: relationalStore.ValuesBucket = {};
    this.writeJointFields(values, practice);
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.JOINT_PRACTICE);
    predicates.equalTo(JOINT_COLS.ID, practice.id);
    return this.store.update(values, predicates);
  }

  async jointsFor(otherId: string): Promise<JointPractice[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.JOINT_PRACTICE);
    predicates.equalTo(JOINT_COLS.OTHER_ID, otherId);
    predicates.notEqualTo(JOINT_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByDesc(JOINT_COLS.CREATED_AT);
    const resultSet = await this.store.query(predicates);
    const rows: JointPractice[] = [];
    while (resultSet.goToNextRow()) {
      rows.push({
        id: OtherDao.text(resultSet, JOINT_COLS.ID),
        otherId: OtherDao.text(resultSet, JOINT_COLS.OTHER_ID),
        task: OtherDao.text(resultSet, JOINT_COLS.TASK),
        participationMode: OtherDao.text(resultSet, JOINT_COLS.PARTICIPATION_MODE),
        modeSource: toModeSource(OtherDao.text(resultSet, JOINT_COLS.MODE_SOURCE)),
        myInput: OtherDao.text(resultSet, JOINT_COLS.MY_INPUT),
        otherInput: OtherDao.text(resultSet, JOINT_COLS.OTHER_INPUT),
        outcome: OtherDao.text(resultSet, JOINT_COLS.OUTCOME),
        myCost: OtherDao.text(resultSet, JOINT_COLS.MY_COST),
        otherCost: OtherDao.text(resultSet, JOINT_COLS.OTHER_COST),
        reviewAt: OtherDao.long(resultSet, JOINT_COLS.REVIEW_AT),
        level: OtherDao.text(resultSet, JOINT_COLS.LEVEL) as SecurityLevel,
        createdAt: OtherDao.long(resultSet, JOINT_COLS.CREATED_AT)
      });
    }
    resultSet.close();
    return rows;
  }

  private writeJointFields(values: relationalStore.ValuesBucket, practice: JointPractice): void {
    values[JOINT_COLS.TASK] = practice.task;
    values[JOINT_COLS.PARTICIPATION_MODE] = practice.participationMode;
    values[JOINT_COLS.MODE_SOURCE] = practice.modeSource;
    values[JOINT_COLS.MY_INPUT] = practice.myInput;
    values[JOINT_COLS.OTHER_INPUT] = practice.otherInput;
    values[JOINT_COLS.OUTCOME] = practice.outcome;
    values[JOINT_COLS.MY_COST] = practice.myCost;
    values[JOINT_COLS.OTHER_COST] = practice.otherCost;
    values[JOINT_COLS.REVIEW_AT] = practice.reviewAt;
    values[JOINT_COLS.LEVEL] = practice.level;
  }

  async recognitionsFor(otherId: string): Promise<RecognitionCheck[]> {
    const ids = (await this.inferencesFor(otherId)).map((item: MyInference): string => item.id);
    const all = await this.allRecognitions();
    return all.filter((item: RecognitionCheck): boolean => ids.includes(item.inferenceId));
  }

  async allRecognitions(): Promise<RecognitionCheck[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.RECOGNITION_CHECK);
    predicates.orderByAsc(RECOGNITION_COLS.CREATED_AT);
    return this.readRecognitions(predicates);
  }

  private async readRecognitions(predicates: relationalStore.RdbPredicates): Promise<RecognitionCheck[]> {
    const resultSet = await this.store.query(predicates);
    const rows: RecognitionCheck[] = [];
    while (resultSet.goToNextRow()) {
      rows.push({
        id: OtherDao.text(resultSet, RECOGNITION_COLS.ID),
        inferenceId: OtherDao.text(resultSet, RECOGNITION_COLS.INFERENCE_ID),
        consistent: OtherDao.nullableFlag(resultSet, RECOGNITION_COLS.CONSISTENT),
        restatement: OtherDao.text(resultSet, RECOGNITION_COLS.RESTATEMENT),
        costBefore: OtherDao.nullableLong(resultSet, RECOGNITION_COLS.COST_BEFORE),
        costAfter: OtherDao.nullableLong(resultSet, RECOGNITION_COLS.COST_AFTER),
        createdAt: OtherDao.long(resultSet, RECOGNITION_COLS.CREATED_AT)
      });
    }
    resultSet.close();
    return rows;
  }

  private static nullableFlag(resultSet: relationalStore.ResultSet, column: string): boolean | null {
    const value = OtherDao.nullableLong(resultSet, column);
    return value === null ? null : value === 1;
  }

  private static nullableLong(resultSet: relationalStore.ResultSet, column: string): number | null {
    const index = resultSet.getColumnIndex(column);
    if (index < 0 || resultSet.isColumnNull(index)) {
      return null;
    }
    return resultSet.getLong(index);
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