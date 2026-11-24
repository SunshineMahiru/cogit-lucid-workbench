import { beforeAll, beforeEach, describe, expect, it } from '@ohos/hypium';
import { DEMO_SEED_ROW_COUNT, demoSeedPlan } from '../../../main/ets/settings/DemoSeed';
import { DemoSeedService } from '../../../main/ets/settings/DemoSeedService';
import { QuickNoteService } from '../../../main/ets/note/QuickNoteService';
import { createFreeformNoteDraft } from '../../../main/ets/note/NoteDraftFactory';
import { count, resetData, testContext } from '../support/DataTestSupport';

async function seededRows(): Promise<number> {
  return (await count('event')) + (await count('experience_material')) + (await count('prediction'));
}

export default function demoSeedTest() {
  describe('DemoSeedData', () => {
    let service: DemoSeedService;
    beforeAll(async () => {
      service = await DemoSeedService.open(await testContext());
    });
    beforeEach(async () => {
      await resetData();
    });

    it('合成样本幂等载入', 0, async () => {
      const plan = demoSeedPlan(0);
      expect(DEMO_SEED_ROW_COUNT).assertEqual(16);
      expect(plan.insert).assertEqual(DEMO_SEED_ROW_COUNT);
      expect(await service.seedDemoSamples()).assertEqual(plan.insert);
      expect(await seededRows()).assertEqual(plan.insert);
      expect(await count('event')).assertEqual(1);
      expect(await count('experience_material')).assertEqual(1);
      expect(await count('prediction')).assertEqual(14);
      expect(await service.seedDemoSamples()).assertEqual(0);
      expect(await seededRows()).assertEqual(plan.insert);

      await resetData();
      const notes = await QuickNoteService.open(await testContext());
      const draft = createFreeformNoteDraft();
      draft.content = '已有的一条记录';
      await notes.save(draft);
      const before = await seededRows();
      expect(await service.seedDemoSamples()).assertEqual(0);
      expect(await seededRows()).assertEqual(before);
    });
  });
}