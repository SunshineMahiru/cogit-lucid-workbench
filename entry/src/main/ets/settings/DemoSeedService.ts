import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { DbHelper } from '../db/DbHelper';
import { EventDao } from '../db/dao/EventDao';
import { ExperienceMaterialDao } from '../db/dao/ExperienceMaterialDao';
import { GateDao } from '../db/dao/GateDao';
import { CostNoteDao } from '../db/dao/CostNoteDao';
import { OtherDao } from '../db/dao/OtherDao';
import { PredictionDao } from '../db/dao/PredictionDao';
import { ReviewResultDao } from '../db/dao/ReviewResultDao';
import { StatusRecordDao } from '../db/dao/StatusRecordDao';
import { ShapeStore } from './ShapeStore';
import { ProfileStore } from '../profile/ProfileStore';
import { YearSentenceService } from '../note/YearSentenceService';
import {
  DEMO_SEED_ROW_COUNT,
  DEMO_SHAPE_SENTENCE_IDS,
  DEMO_SHAPE_WORD_KEYS,
  DEMO_YEAR,
  DEMO_YEAR_SENTENCE,
  DemoSeedPlan,
  demoCostNotes,
  demoDueGate,
  demoInscriptions,
  demoOther,
  demoOtherInference,
  demoOtherRecognition,
  demoOtherReply,
  demoOtherVoices,
  demoReview,
  demoSecondWaitingGate,
  demoSeedEvent,
  demoSeedMaterial,
  demoSeedPlan,
  demoSeedPredictions,
  demoStatusRecords,
  demoTimelineEvents,
  demoTimelineMaterials,
  demoWaitingGate
} from './DemoSeed';

export { DEMO_SEED_EVENT_ID, DEMO_SEED_MATERIAL_ID, DEMO_SEED_ROW_COUNT, DEMO_SEED_SCENE_TEXT, demoSeedPlan } from './DemoSeed';

/** What one demo load wrote, and why it stopped when it did. */
export interface DemoSeedReport {
  inserted: number;
  failure: string;
}

/** Loads the synthetic demo library once; existing records are never touched. */
export class DemoSeedService {
  private store: relationalStore.RdbStore;
  private events: EventDao;
  private materials: ExperienceMaterialDao;
  private predictions: PredictionDao;
  private others: OtherDao;
  private gates: GateDao;
  private statuses: StatusRecordDao;
  private reviews: ReviewResultDao;
  private costs: CostNoteDao;

  private constructor(store: relationalStore.RdbStore) {
    this.store = store;
    this.events = new EventDao(store);
    this.materials = new ExperienceMaterialDao(store);
    this.predictions = new PredictionDao(store);
    this.others = new OtherDao(store);
    this.gates = new GateDao(store);
    this.statuses = new StatusRecordDao(store);
    this.reviews = new ReviewResultDao(store);
    this.costs = new CostNoteDao(store);
  }

  static async open(context: common.Context): Promise<DemoSeedService> {
    return new DemoSeedService(await DbHelper.init(context));
  }

  /**
   * Writes the synthetic scene, the two claim versions and the twelve settled claims when the
   * related tables hold no rows. Returns the inserted count, or zero when records already exist.
   */
  async seedDemoSamples(): Promise<number> {
    const plan: DemoSeedPlan = demoSeedPlan(await this.existingSeedRows());
    if (plan.insert === 0) {
      return 0;
    }
    this.store.beginTransaction();
    try {
      await this.events.insert(demoSeedEvent());
      await this.materials.insert(demoSeedMaterial());
      for (const prediction of demoSeedPredictions()) {
        await this.predictions.insert(prediction);
      }
      this.store.commit();
    } catch (error) {
      this.store.rollBack();
      throw error;
    }
    return DEMO_SEED_ROW_COUNT;
  }

  /** How many traces the library holds, deleted rows included; the entry stays disabled above zero. */
  async traceCount(): Promise<number> {
    return (await this.events.queryAllIncludingDeleted()).length;
  }

  /**
   * Writes the whole demo package one row at a time. A failure keeps what was already written
   * and reports the reason, so the next call resumes without duplicating rows.
   */
  async seedDemoPackage(context: common.Context): Promise<DemoSeedReport> {
    if (await this.foreignTraceCount() > 0) {
      return { inserted: 0, failure: '库里已有记录，载入会混入真实记录。' };
    }
    let inserted = 0;
    try {
      inserted += await this.writeEvents();
      inserted += await this.writeMaterials();
      inserted += await this.writePredictions();
      inserted += await this.writeOther();
      inserted += await this.writeGates();
      inserted += await this.writeStatus();
      inserted += await this.writeCosts();
      inserted += await this.writeReview();
      await this.writeShapeSentences(context);
      await this.writeShapeWords(context);
      await this.writeYearSentence(context);
      await this.writeProfile(context);
    } catch (error) {
      const failure = error as Error;
      return {
        inserted: inserted,
        failure: `已写入 ${inserted} 条，${failure.message ?? '写入中断'}。已写入的不会重复，可以重试。`
      };
    }
    return { inserted: inserted, failure: '' };
  }

  /** Any trace or judgment means the library already has data, so the first-run seed stays out. */
  private async existingSeedRows(): Promise<number> {
    const events = await this.events.queryAllIncludingDeleted();
    if (events.length > 0) {
      return events.length;
    }
    return (await this.predictions.queryAll()).length;
  }

  /** Traces that did not come from this package; a partial demo load leaves none of these. */
  private async foreignTraceCount(): Promise<number> {
    const demoIds: Set<string> = new Set<string>();
    for (const event of demoTimelineEvents()) {
      demoIds.add(event.id);
    }
    let foreign = 0;
    for (const event of await this.events.queryAllIncludingDeleted()) {
      if (!demoIds.has(event.id)) {
        foreign += 1;
      }
    }
    return foreign;
  }

  private async writeEvents(): Promise<number> {
    const existing: Set<string> = new Set<string>();
    for (const event of await this.events.queryAllIncludingDeleted()) {
      existing.add(event.id);
    }
    let written = 0;
    for (const event of demoTimelineEvents()) {
      if (!existing.has(event.id)) {
        await this.events.insert(event);
        written += 1;
      }
    }
    return written;
  }

  private async writeMaterials(): Promise<number> {
    const existing: Set<string> = new Set<string>();
    for (const material of await this.materials.queryAllVisible()) {
      existing.add(material.id);
    }
    let written = 0;
    for (const material of demoTimelineMaterials()) {
      if (!existing.has(material.id)) {
        await this.materials.insert(material);
        written += 1;
      }
    }
    return written;
  }

  private async writePredictions(): Promise<number> {
    const existing: Set<string> = new Set<string>();
    for (const prediction of await this.predictions.queryAll()) {
      existing.add(prediction.id);
    }
    let written = 0;
    for (const prediction of demoSeedPredictions()) {
      if (!existing.has(prediction.id)) {
        await this.predictions.insert(prediction);
        written += 1;
      }
    }
    return written;
  }

  private async writeOther(): Promise<number> {
    let written = 0;
    if (!await this.others.exists(demoOther().id)) {
      await this.others.insert(demoOther());
      written += 1;
    }
    const voices: Set<string> = new Set<string>();
    for (const voice of await this.others.voicesFor(demoOther().id)) {
      voices.add(voice.id);
    }
    for (const voice of demoOtherVoices()) {
      if (!voices.has(voice.id)) {
        await this.others.insertVoice(voice);
        written += 1;
      }
    }
    const inferences: Set<string> = new Set<string>();
    for (const inference of await this.others.inferencesFor(demoOther().id)) {
      inferences.add(inference.id);
    }
    if (!inferences.has(demoOtherInference().id)) {
      await this.others.insertInference(demoOtherInference());
      written += 1;
    }
    if (await this.others.replyFor(demoOtherInference().id) === null) {
      await this.others.insertReply(demoOtherReply());
      written += 1;
    }
    const recognitions: Set<string> = new Set<string>();
    for (const check of await this.others.recognitionsFor(demoOther().id)) {
      recognitions.add(check.id);
    }
    if (!recognitions.has(demoOtherRecognition().id)) {
      await this.others.insertRecognition(demoOtherRecognition());
      written += 1;
    }
    return written;
  }

  private async writeGates(): Promise<number> {
    let written = 0;
    const gates: Set<string> = new Set<string>();
    for (const gate of await this.gates.queryAll()) {
      gates.add(gate.id);
    }
    if (!gates.has(demoWaitingGate().id)) {
      await this.gates.insert(demoWaitingGate());
      written += 1;
    }
    if (!gates.has(demoSecondWaitingGate().id)) {
      await this.gates.insert(demoSecondWaitingGate());
      written += 1;
    }
    if (!gates.has(demoDueGate().id)) {
      await this.gates.insert(demoDueGate());
      written += 1;
    }
    const letters: Set<string> = new Set<string>();
    for (const letter of await this.gates.allInscriptions()) {
      letters.add(letter.id);
    }
    for (const letter of demoInscriptions()) {
      if (!letters.has(letter.id)) {
        await this.gates.insertInscription(letter);
        written += 1;
      }
    }
    return written;
  }

  private async writeStatus(): Promise<number> {
    const existing: Set<string> = new Set<string>();
    for (const record of await this.statuses.queryAll()) {
      existing.add(record.id);
    }
    let written = 0;
    for (const record of demoStatusRecords()) {
      if (!existing.has(record.id)) {
        await this.statuses.insert(record);
        written += 1;
      }
    }
    return written;
  }

  private async writeReview(): Promise<number> {
    if (await this.reviews.queryById(demoReview().id) !== null) {
      return 0;
    }
    await this.reviews.insert(demoReview());
    return 1;
  }

  /** Six cost rows inside the current week; the dimension totals read as the sheet's card. */
  private async writeCosts(): Promise<number> {
    const existing: Set<string> = new Set<string>();
    for (const note of await this.costs.queryAll()) {
      existing.add(note.id);
    }
    let written = 0;
    for (const note of demoCostNotes(Date.now())) {
      if (!existing.has(note.id)) {
        await this.costs.insert(note);
        written += 1;
      }
    }
    return written;
  }

  /** The year's one sentence; an author's own sentence is never replaced. */
  private async writeYearSentence(context: common.Context): Promise<void> {
    const service = await YearSentenceService.open(context);
    if ((await service.load(DEMO_YEAR)).length === 0) {
      await service.save(DEMO_YEAR, DEMO_YEAR_SENTENCE);
    }
  }

  /** The figure starts with three lines; an author's own picks are never replaced. */
  private async writeShapeSentences(context: common.Context): Promise<void> {
    const store = await ShapeStore.open(context);
    if ((await store.loadSentences()).length === 0) {
      await store.saveSentences(DEMO_SHAPE_SENTENCE_IDS);
    }
  }

  /** Word slots start from three default concepts, so the lower edge is not empty on first read. */
  private async writeShapeWords(context: common.Context): Promise<void> {
    const store = await ShapeStore.open(context);
    if ((await store.loadWords()) === null) {
      await store.saveWords(DEMO_SHAPE_WORD_KEYS);
    }
  }

  /** A synthetic name fills the identity card only when the author has not named themselves. */
  private async writeProfile(context: common.Context): Promise<void> {
    const store = await ProfileStore.open(context);
    const current = await store.load();
    if (current.nickname.length > 0) {
      return;
    }
    await store.save({
      nickname: '拾光',
      signature: current.signature,
      title: current.title,
      avatarPath: ''
    });
  }
}
