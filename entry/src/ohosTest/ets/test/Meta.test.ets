import { beforeAll, beforeEach, describe, expect, it } from '@ohos/hypium';
import { MetaMetricsService } from '../../../main/ets/settings/MetaMetricsService';
import { count, insertRow, resetData, testContext } from '../support/DataTestSupport';

/** Reads prompt_ask back as the repeated-prompt quantity on a real device or emulator. */
export default function metaTest() {
  describe('MetaMetrics', () => {
    let service: MetaMetricsService;

    beforeAll(async () => {
      service = await MetaMetricsService.open(await testContext());
    });

    beforeEach(async () => {
      await resetData();
    });

    it('repeatedPromptInWindowCountsOnce', 0, async () => {
      const now = Date.now();
      await insertRow('prompt_ask', { id: 'pa_probe_1', prompt_key: 'q_probe', shown_at: now - 2000 });
      await insertRow('prompt_ask', { id: 'pa_probe_2', prompt_key: 'q_probe', shown_at: now - 1000 });
      const metrics = await service.read(30, 30, now);
      expect(metrics.repeatedPrompts).assertEqual(1);

      const before = await count('prompt_ask');
      await service.recordAsk('q_probe', now);
      expect(await count('prompt_ask')).assertEqual(before + 1);
      expect((await service.read(30, 30, now)).repeatedPrompts).assertEqual(2);
    });

    it('blankPromptKeyWritesNoRow', 0, async () => {
      await service.recordAsk('');
      expect(await count('prompt_ask')).assertEqual(0);
    });
  });
}