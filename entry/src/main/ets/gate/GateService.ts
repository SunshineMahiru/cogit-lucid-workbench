import { common } from '@kit.AbilityKit';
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

/** Gates, the letters written while waiting, and the drift shown by rereading. */
export class GateService {
  private gates: GateDao;
  private status: StatusRecordDao;
  private materials: ExperienceMaterialDao;

  private constructor(gates: GateDao, status: StatusRecordDao, materials: ExperienceMaterialDao) {
    this.gates = gates;
    this.status = status;
    this.materials = materials;
  }

  static async open(context: common.Context): Promise<GateService> {
    const store = await DbHelper.init(context);
    return new GateService(new GateDao(store), new StatusRecordDao(store),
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
    const next = gate;
    next.conclusion = text.trim();
    next.concludedAt = now;
    next.status = 'answered';
    const changed = await this.gates.answer(next, now);
    if (changed === 0) {
      return { accepted: false, reason: '这扇门还没有到可结论时间。' };
    }
    return { accepted: true, reason: '' };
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

  async seal(id: string, now: number = Date.now()): Promise<boolean> {
    return (await this.gates.seal(id, now)) > 0;
  }

  async inscriptions(gateId: string): Promise<Inscription[]> {
    return this.gates.inscriptionsFor(gateId);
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