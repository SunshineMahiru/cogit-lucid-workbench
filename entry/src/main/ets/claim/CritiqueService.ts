import { common } from '@kit.AbilityKit';
import { DbHelper } from '../db/DbHelper';
import { CritiqueDao } from '../db/dao/CritiqueDao';
import { ExperienceMaterialDao } from '../db/dao/ExperienceMaterialDao';
import {
  Critique,
  CritiqueKind,
  CritiqueTarget,
  CritiqueToward,
  createCritique,
  criterionOf
} from '../model/Critique';
import { ExperienceMaterial, MaterialStance } from '../model/ExperienceMaterial';
import {
  CritiqueVerdict,
  SelfReviewRatio,
  StanceQuota,
  checkCritique,
  countsAsGrounds,
  selfReviewRatio,
  stanceQuota
} from '../analysis/model/Critique';

/** Critique as the entry: it may stay unfinished, but it never counts as grounds until it is. */
export class CritiqueService {
  private critiques: CritiqueDao;
  private materials: ExperienceMaterialDao;

  private constructor(critiques: CritiqueDao, materials: ExperienceMaterialDao) {
    this.critiques = critiques;
    this.materials = materials;
  }

  static async open(context: common.Context): Promise<CritiqueService> {
    const store = await DbHelper.init(context);
    return new CritiqueService(new CritiqueDao(store), new ExperienceMaterialDao(store));
  }

  async start(targetType: CritiqueTarget, targetId: string, kind: CritiqueKind,
    toward: CritiqueToward, now: number = Date.now()): Promise<Critique> {
    const critique = createCritique(targetType, targetId, kind, toward, now);
    await this.critiques.insert(critique);
    return critique;
  }

  /** An entry that only negates is still saved; it is marked unfinished, not rejected. */
  async save(critique: Critique): Promise<CritiqueVerdict> {
    await this.critiques.update(critique);
    return checkCritique(critique);
  }

  async listFor(targetType: CritiqueTarget, targetId: string): Promise<Critique[]> {
    return this.critiques.queryFor(targetType, targetId);
  }

  /** Only completed entries may be cited when a model is revised. */
  async groundsFor(targetType: CritiqueTarget, targetId: string): Promise<Critique[]> {
    const rows = await this.critiques.queryFor(targetType, targetId);
    return rows.filter((item: Critique): boolean => countsAsGrounds(item));
  }

  async selfReview(limit: number = 100): Promise<SelfReviewRatio> {
    return selfReviewRatio(await this.critiques.queryRecent(limit));
  }

  /** Reading stances inside a time window; unmarked readings stay unmarked. */
  async stanceQuota(now: number, windowDays: number = 30): Promise<StanceQuota> {
    const from = now - windowDays * 86400000;
    const rows = await this.materials.querySince(from);
    const stances: MaterialStance[] = rows
      .filter((item: ExperienceMaterial): boolean => item.source === 'reading')
      .map((item: ExperienceMaterial): MaterialStance => item.sourceStance);
    return stanceQuota(stances, 5, windowDays);
  }

  /** The testable form a prediction critique produces; empty until both sides are written. */
  criterionFor(critique: Critique): string {
    return criterionOf(critique);
  }
}