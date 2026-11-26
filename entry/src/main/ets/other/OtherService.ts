import { common } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';
import { DbHelper } from '../db/DbHelper';
import { OtherDao } from '../db/dao/OtherDao';
import { PredictionDao } from '../db/dao/PredictionDao';
import { CostNoteDao } from '../db/dao/CostNoteDao';
import { CostNote } from '../model/CostNote';
import { ModelService } from '../claim/ModelService';
import { replyVeto } from '../analysis/model/Veto';
import {
  InferenceZone,
  MyInference,
  Other,
  OtherReply,
  OtherVoice,
  RecognitionCheck,
  createInference,
  createOther,
  createRecognition,
  createReply,
  createVoice
} from '../model/Other';
import { CitationScope } from '../model/Relation';
import { JointPractice, createJointPractice } from '../model/JointPractice';
import { checkJointPractice, jointEvidence } from '../analysis/other/JointPractice';
import { StrengthEvidence } from '../analysis/evidence/StrengthMatrix';
import { TrustLevel } from '../model/TrustLevel';
import {
  OtherVerdict,
  checkDisclosureChange,
  checkInference,
  checkVoiceScope
} from '../analysis/other/InferenceBoundary';
import { RecognitionEffect, ReplyComparison, compareReply, recognitionEffect } from '../analysis/other/Recognition';

/** The other person as a subject: their words, the author's account, and their answer. */
export class OtherService {
  private store: relationalStore.RdbStore;
  private others: OtherDao;
  private predictions: PredictionDao;
  private costs: CostNoteDao;

  private constructor(store: relationalStore.RdbStore, others: OtherDao, predictions: PredictionDao,
    costs: CostNoteDao) {
    this.store = store;
    this.others = others;
    this.predictions = predictions;
    this.costs = costs;
  }

  static async open(context: common.Context): Promise<OtherService> {
    const store = await DbHelper.init(context);
    return new OtherService(store, new OtherDao(store), new PredictionDao(store),
      new CostNoteDao(store));
  }

  async create(alias: string, now: number = Date.now()): Promise<Other> {
    const other = createOther(alias, now);
    await this.others.insert(other);
    return other;
  }

  async list(): Promise<Other[]> {
    return this.others.queryAll();
  }

  async save(other: Other): Promise<void> {
    await this.others.update(other);
  }

  /** Disclosure describes reach only; widening it needs a checked event from their side. */
  async changeDisclosure(other: Other, next: TrustLevel, evidenceLinkId: string): Promise<OtherVerdict> {
    const verdict = checkDisclosureChange(other.disclosure, next, evidenceLinkId);
    if (!verdict.accepted) {
      return verdict;
    }
    other.disclosure = next;
    await this.others.update(other);
    return verdict;
  }

  async voices(otherId: string): Promise<OtherVoice[]> {
    return this.others.voicesFor(otherId);
  }

  async addVoice(otherId: string, text: string, quoteScope: CitationScope, allowContext: boolean,
    now: number = Date.now()): Promise<OtherVerdict> {
    if (text.trim().length === 0) {
      return { accepted: false, reason: '先写下对方自己说过的话。' };
    }
    const verdict = checkVoiceScope(quoteScope, allowContext);
    if (!verdict.accepted) {
      return verdict;
    }
    const voice = createVoice(otherId, text, now);
    voice.quoteScope = quoteScope;
    voice.allowContext = allowContext;
    await this.others.insertVoice(voice);
    return verdict;
  }

  async inferences(otherId: string): Promise<MyInference[]> {
    return this.others.inferencesFor(otherId);
  }

  /** The zone must be named and open, so an unmarked account cannot slip past a ban. */
  async addInference(other: Other, zone: InferenceZone | '', text: string,
    now: number = Date.now()): Promise<OtherVerdict> {
    const verdict = checkInference(other, zone, text);
    if (!verdict.accepted) {
      return verdict;
    }
    await this.others.insertInference(createInference(other.id, text, zone, now));
    return verdict;
  }

  async markAwaiting(inference: MyInference, awaiting: boolean): Promise<void> {
    inference.awaitingReply = awaiting;
    await this.others.updateInferenceState(inference);
  }

  /** Recording the answer links both sides and clears the waiting flag. */
  async answer(inference: MyInference, text: string, now: number = Date.now()): Promise<OtherVerdict> {
    if (text.trim().length === 0) {
      return { accepted: false, reason: '先写下对方回应了什么。' };
    }
    const reply: OtherReply = createReply(inference.id, text, now);
    await this.others.insertReply(reply);
    inference.replyId = reply.id;
    inference.awaitingReply = false;
    await this.others.updateInferenceState(inference);
    const modelId = await this.modelOf(inference.claimId);
    const veto = replyVeto(modelId, reply.text);
    if (veto.raises) {
      const models = ModelService.fromStore(this.store);
      await models.challenge(modelId, 'other_reply', reply.id, veto.reason, now);
    }
    return { accepted: true, reason: '' };
  }

  /**
   * The account names the claim it belongs to; a claim from the prediction log carries
   * the model it was made under. An unlinked account reaches no model.
   */
  private async modelOf(claimId: string): Promise<string> {
    if (claimId.trim().length === 0) {
      return '';
    }
    const prediction = await this.predictions.queryById(claimId);
    return prediction === null ? '' : (prediction.modelId ?? '');
  }

  /** The answer a timeline row carries; null until the other side answered. */
  async reply(inferenceId: string): Promise<OtherReply | null> {
    return this.others.replyFor(inferenceId);
  }

  async comparison(inference: MyInference): Promise<ReplyComparison> {
    return compareReply(inference, await this.others.replyFor(inference.id));
  }

  async recognize(inferenceId: string, consistent: boolean | null, restatement: string,
    costBefore: number | null, costAfter: number | null,
    now: number = Date.now()): Promise<RecognitionCheck> {
    const check = createRecognition(inferenceId, now);
    check.consistent = consistent;
    check.restatement = restatement.trim();
    check.costBefore = costBefore;
    check.costAfter = costAfter;
    await this.others.insertRecognition(check);
    return check;
  }

  async recognitionEffect(otherId: string): Promise<RecognitionEffect> {
    return recognitionEffect(await this.others.recognitionsFor(otherId));
  }

  /** Look-back days the author set themselves; arriving lists a line, never a notification. */
  async dueLookBacks(now: number = Date.now()): Promise<Other[]> {
    const all = await this.others.queryAll();
    return all.filter((item: Other): boolean => item.lookBackAt > 0 && now >= item.lookBackAt);
  }

  async awaitingReplyCount(): Promise<number> {
    return this.others.countAwaitingReply();
  }

  async startJoint(otherId: string, task: string, now: number = Date.now()): Promise<JointPractice> {
    const practice = createJointPractice(otherId, task, now);
    await this.others.insertJoint(practice);
    return practice;
  }

  /** The participation mode must come from the other side before this can be saved. */
  async saveJoint(practice: JointPractice): Promise<OtherVerdict> {
    const verdict = checkJointPractice(practice);
    if (!verdict.accepted) {
      return verdict;
    }
    await this.others.updateJoint(practice);
    await this.syncJointCosts(practice);
    return verdict;
  }

  /**
   * Both sides' costs enter the same ledger under fixed ids, so saving twice replaces
   * rather than doubles them. Clearing a side's text removes its row: an empty cost is
   * not a zero cost.
   */
  private async syncJointCosts(practice: JointPractice): Promise<void> {
    const sides: string[] = ['me', 'other'];
    const texts: string[] = [practice.myCost, practice.otherCost];
    for (let index = 0; index < sides.length; index += 1) {
      const id = `cn_joint_${practice.id}_${sides[index]}`;
      const text = texts[index].trim();
      if (text.length === 0) {
        await this.costs.deleteById(id);
        continue;
      }
      const note: CostNote = {
        id: id,
        reviewId: '',
        jointId: practice.id,
        dimension: 'relationship',
        text: text,
        bearable: true,
        magnitude: null,
        bearer: sides[index],
        createdAt: practice.createdAt
      };
      await this.costs.upsert(note);
    }
  }

  async joints(otherId: string): Promise<JointPractice[]> {
    return this.others.jointsFor(otherId);
  }

  /** Recorded outcomes of doing things together, as evidence for the strength gate. */
  async jointEvidence(otherId: string): Promise<StrengthEvidence[]> {
    const rows = await this.others.jointsFor(otherId);
    const evidence: StrengthEvidence[] = [];
    for (const row of rows) {
      const item = jointEvidence(row);
      if (item !== null) {
        evidence.push(item);
      }
    }
    return evidence;
  }
}