import { common } from '@kit.AbilityKit';
import { DbHelper } from '../db/DbHelper';
import { ExperienceMaterialDao } from '../db/dao/ExperienceMaterialDao';

/** Writes the reason behind an existing action without touching the action itself. */
export class ActionReasonService {
  private materials: ExperienceMaterialDao;

  private constructor(materials: ExperienceMaterialDao) {
    this.materials = materials;
  }

  static async open(context: common.Context): Promise<ActionReasonService> {
    const store = await DbHelper.init(context);
    return new ActionReasonService(new ExperienceMaterialDao(store));
  }

  /** Empty text clears the reason and its timestamp; the action stays as it was written. */
  async write(materialId: string, text: string, now: number = Date.now()): Promise<boolean> {
    if (materialId.length === 0) {
      return false;
    }
    const changed = await this.materials.setReason(materialId, text.trim(), now);
    return changed > 0;
  }
}