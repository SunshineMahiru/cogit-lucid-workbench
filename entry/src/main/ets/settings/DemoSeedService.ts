import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { DbHelper } from '../db/DbHelper';
import { EventDao } from '../db/dao/EventDao';
import { ExperienceMaterialDao } from '../db/dao/ExperienceMaterialDao';
import { PredictionDao } from '../db/dao/PredictionDao';
import {
  DEMO_SEED_ROW_COUNT,
  DemoSeedPlan,
  demoSeedEvent,
  demoSeedMaterial,
  demoSeedPlan,
  demoSeedPredictions
} from './DemoSeed';

export { DEMO_SEED_EVENT_ID, DEMO_SEED_MATERIAL_ID, DEMO_SEED_ROW_COUNT, DEMO_SEED_SCENE_TEXT, demoSeedPlan } from './DemoSeed';

/** Loads the synthetic first-run sample once per library; existing records are never touched. */
export class DemoSeedService {
  private store: relationalStore.RdbStore;
  private events: EventDao;
  private materials: ExperienceMaterialDao;
  private predictions: PredictionDao;

  private constructor(store: relationalStore.RdbStore) {
    this.store = store;
    this.events = new EventDao(store);
    this.materials = new ExperienceMaterialDao(store);
    this.predictions = new PredictionDao(store);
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

  /** Any trace or judgment means the library already has data, so the seed stays out. */
  private async existingSeedRows(): Promise<number> {
    const events = await this.events.queryAllIncludingDeleted();
    if (events.length > 0) {
      return events.length;
    }
    return (await this.predictions.queryAll()).length;
  }
}