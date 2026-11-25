import { beforeAll, beforeEach, describe, expect, it } from '@ohos/hypium';
import { PredictionService } from '../../../main/ets/prediction/PredictionService';
import { resetData, rows, testContext } from '../support/DataTestSupport';

export default function modelTest() {
  describe('ModelData', () => {
    let service: PredictionService;
    beforeAll(async () => {
      service = await PredictionService.open(await testContext());
    });
    beforeEach(async () => {
      await resetData();
    });

    it('类型标记单独保存，不改动判断其他字段', 0, async () => {
      const created = await service.create({
        target: '例：自我观察',
        judgment: '例：我在这类情境里会退缩',
        confidence: 50,
        reason: '',
        falsification: '若下次没有退缩则不成立',
        settlementDate: '2026-12-31'
      });
      await service.setTypeLabel(created.id, '例：四字母标签');
      const row = (await rows('prediction')).find((item) => item.id === created.id);
      expect(row !== undefined).assertTrue();
      if (row !== undefined) {
        expect(row.type_label).assertEqual('例：四字母标签');
        expect(row.judgment).assertEqual('例：我在这类情境里会退缩');
        expect(row.confidence).assertEqual(50);
      }
    });
  });
}