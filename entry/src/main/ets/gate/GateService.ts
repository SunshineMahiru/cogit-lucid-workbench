import { common } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';
import { DbHelper } from '../db/DbHelper';
import { GateDao } from '../db/dao/GateDao';
import { StatusRecordDao } from '../db/dao/StatusRecordDao';
import { ExperienceMaterialDao } from '../db/dao/ExperienceMaterialDao';
import { ExperienceMaterial } from '../model/ExperienceMaterial';
import { Gate, Inscription, createGate, createInscription } from '../model/Gate';
import { Reread, RereadTarget, createReread } from '../model/Reread';
import { SecurityLevel } from '../model/SecurityLevel';
import {
  GateState,
  GateVerdict,
  checkConclusion,
  checkWaitChange,
  dueInscriptions,
  gateState
} from '../analysis/time/TimeGate';
import { DriftTimeline, driftTimeline } from '../analysis/time/Drift';
import { ModelService } from '../claim/ModelService';
import { gateVeto } from '../analysis/model/Veto';

/** Gates, the letters written while waiting, and the drift shown by rereading. */
export class GateService {
  private store: relationalStore.RdbStore;
  private gates: GateDao;
  private status: StatusRecordDao;
  private materials: ExperienceMaterialDao;

  private constructor(store: relationalStore.RdbStore, gates: GateDao, status: StatusRecordDao,
    materials: ExperienceMaterialDao) {
    this.store = store;
    this.gates = gates;
    this.status = status;
    this.materials = materials;
  }

  static async open(context: common.Context): Promise<GateService> {
    const store = await DbHelper.init(context);
    return new GateService(store, new GateDao(store), new StatusRecordDao(store),
      new ExperienceMaterialDao(store));
  }

  async ask(question: string, waitDays: number, now: number = Date.now()): Promise<Gate> {
    const gate = createGate(question, now, waitDays);
    await this.gates.insert(gate);
    return gate;
  }

  async list(): Promise<Gate[]> {
    return this.gates.queryAll();
  }

  /** The wait is reported with what actually accumulated, read from scenes and body days. */
  async state(gate: Gate, now: number = Date.now()): Promise<GateState> {
    const scenes = await this.gates.countScenesSince(gate.askedAt);
    const days = await this.status.queryAll();
    let bodyDays = 0;
    for (const item of days) {
      if (item.deleted === true || item.level === SecurityLevel.SEALED) {
        continue;
      }
      if (Date.parse(`${item.date}T00:00:00`) >= gate.askedAt) {
        bodyDays += 1;
      }
    }
    return gateState(gate, now, scenes, bodyDays);
  }

  /**
   * Writes the answer. The refusal comes from the same rule the page shows, and the update
   * itself matches no row before the waiting moment, so the gate holds either way.
   */
  async conclude(gate: Gate, text: string, now: number = Date.now()): Promise<GateVerdict> {
    const verdict = checkConclusion(gate, text, now);
    if (!verdict.accepted) {
      return verdict;
    }
    // The caller's gate stays untouched until the write is confirmed, so a refused
    // attempt never leaves it looking answered in memory.
    const next: Gate = {
      id: gate.id,
      question: gate.question,
      askedAt: gate.askedAt,
      earliestConclusionAt: gate.earliestConclusionAt,
      conclusion: text.trim(),
      concludedAt: now,
      modelId: gate.modelId,
      status: 'answered',
      level: gate.level
    };
    const changed = await this.gates.answer(next, now);
    if (changed === 0) {
      return { accepted: false, reason: '这扇门还没有到可结论时间。' };
    }
    gate.conclusion = next.conclusion;
    gate.concludedAt = next.concludedAt;
    gate.status = next.status;
    const veto = gateVeto(next.modelId, next.conclusion);
    if (veto.raises) {
      const models = ModelService.fromStore(this.store);
      await models.challenge(next.modelId, 'gate', next.id, veto.reason, now);
    }
    return { accepted: true, reason: '' };
  }

  /** Names the model this question tests; the waiting moment stays as asked. */
  async linkModel(gateId: string, modelId: string): Promise<void> {
    await this.gates.setModel(gateId, modelId);
  }

  async extendWait(gate: Gate, extraDays: number): Promise<GateVerdict> {
    const proposed = gate.earliestConclusionAt + Math.round(extraDays) * 86400000;
    const verdict = checkWaitChange(gate, proposed);
    if (!verdict.accepted) {
      return verdict;
    }
    const changed = await this.gates.extendWait(gate.id, proposed);
    if (changed === 0) {
      return { accepted: false, reason: '等待只能延长，不能缩短。' };
    }
    gate.earliestConclusionAt = proposed;
    return { accepted: true, reason: '' };
  }

  async inscribe(gateId: string, title: string, text: string, unlockAt: number,
    now: number = Date.now()): Promise<Inscription> {
    const item = createInscription(gateId, title, text, now, unlockAt);
    await this.gates.insertInscription(item);
    return item;
  }

  /** Returns false when the letter is already sealed and therefore stays as written. */
  async editDraft(item: Inscription): Promise<boolean> {
    return (await this.gates.updateDraft(item)) > 0;
  }

  async seal(id: string, now: number = Date.now(), shape: string = 'round'): Promise<boolean> {
    return (await this.gates.seal(id, now, shape)) > 0;
  }

  async inscriptions(gateId: string): Promise<Inscription[]> {
    return this.gates.inscriptionsFor(gateId);
  }

  /** Every letter across gates, so the limit card can state how many were written. */
  async allInscriptions(): Promise<Inscription[]> {
    return this.gates.allInscriptions();
  }

  /** Letters whose day arrived and that have no reply yet; nothing is pushed to the author. */
  async dueLetters(now: number = Date.now()): Promise<Inscription[]> {
    return dueInscriptions(await this.gates.allInscriptions(), now);
  }

  async reply(original: Inscription, title: string, text: string, unlockAt: number,
    now: number = Date.now()): Promise<Inscription> {
    const item = createInscription(original.gateId, title, text, now, unlockAt);
    item.replyTo = original.id;
    await this.gates.insertInscription(item);
    return item;
  }

  /**
   * A letter written back to an early record. It is an inscription like any other: it
   * gets its own unlock day, and the record it answers is never rewritten.
   */
  async letterToRecord(recordType: string, recordId: string, title: string, text: string,
    unlockAt: number, now: number = Date.now()): Promise<Inscription> {
    const item = createInscription('', title, text, now, unlockAt);
    item.recordType = recordType;
    item.recordId = recordId;
    await this.gates.insertInscription(item);
    return item;
  }

  async lettersForRecord(recordType: string, recordId: string): Promise<Inscription[]> {
    return this.gates.lettersForRecord(recordType, recordId);
  }

  async reread(targetType: RereadTarget, targetId: string, thenUnderstanding: string,
    nowUnderstanding: string, now: number = Date.now()): Promise<Reread> {
    const item = createReread(targetType, targetId, now);
    item.thenUnderstanding = thenUnderstanding.trim();
    item.nowUnderstanding = nowUnderstanding.trim();
    await this.gates.insertReread(item);
    return item;
  }

  async drift(targetType: RereadTarget, targetId: string,
    now: number = Date.now()): Promise<DriftTimeline> {
    return driftTimeline(await this.gates.rereadsFor(targetType, targetId), now);
  }

  /** Early scenes offered as reread targets; sealed and deleted rows never appear. */
  async sceneTargets(limit: number): Promise<ExperienceMaterial[]> {
    const rows = await this.materials.queryRecentVisible(limit);
    return rows.filter((item: ExperienceMaterial): boolean => item.kind === 'scene');
  }
}