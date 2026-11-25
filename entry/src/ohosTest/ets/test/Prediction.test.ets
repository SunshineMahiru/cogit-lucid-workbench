import { beforeAll, beforeEach, describe, expect, it } from '@ohos/hypium';
import { PredictionService } from '../../../main/ets/prediction/PredictionService';
import { resetData, rows, testContext } from '../support/DataTestSupport';

export default function predictionTest() {
  describe('PredictionData', () => {
    let service: PredictionService;
    beforeAll(async () => {
      service = await PredictionService.open(await testContext());
    });
    beforeEach(async () => {
      await resetData();
    });

    it('无期限预测须写事件发生日才能结算', 0, async () => {
      const created = await service.create({
        target: '无期限预测',
        judgment: '会成立',
        confidence: 60,
        reason: '',
        settlementDate: '',
        falsification: '出现反例就不成立'
      });
      const now = new Date(2026, 9, 27, 12, 0).getTime();
      let missingDateRejected = false;
      try {
        await service.settle(created.id, '实际发生', 'hold', '', now);
      } catch (error) {
        missingDateRejected = true;
      }
      expect(missingDateRejected).assertTrue();
      const settled = await service.settle(created.id, '实际发生', 'hold', '', now, '2026-10-20');
      expect(settled !== null).assertTrue();
      if (settled !== null) {
        expect(settled.settlementDate).assertEqual('2026-10-20');
      }
      const row = (await rows('prediction')).find((item) => item.id === created.id);
      expect(row !== undefined).assertTrue();
      if (row !== undefined) {
        expect(row.occurred_at).assertEqual('2026-10-20');
      }
      const later = await service.create({
        target: '未来事件',
        judgment: '会成立',
        confidence: 60,
        reason: '',
        settlementDate: '',
        falsification: '出现反例就不成立'
      });
      let futureDateRejected = false;
      try {
        await service.settle(later.id, '提前写', 'hold', '', now, '2026-11-30');
      } catch (error) {
        futureDateRejected = true;
      }
      expect(futureDateRejected).assertTrue();
    });

    it('事件早于到期日落定可以提前结算', 0, async () => {
      const now = new Date(2026, 9, 27, 12, 0).getTime();
      const created = await service.create({
        target: '本周作息',
        judgment: '本周日均睡眠达到 7 小时',
        confidence: 70,
        reason: '',
        falsification: '若日均睡眠低于 6 小时',
        settlementDate: '2026-11-30'
      }, now);
      const settled = await service.settle(created.id, '第三天就跌破', 'fail', '', now, '2026-10-22');
      expect(settled !== null).assertTrue();
      if (settled !== null) {
        expect(settled.settlementDate).assertEqual('2026-11-30');
      }
      const row = (await rows('prediction')).find((item) => item.id === created.id);
      expect(row !== undefined).assertTrue();
      if (row !== undefined) {
        expect(row.occurred_at).assertEqual('2026-10-22');
        expect(row.outcome).assertEqual('fail');
      }
    });
  });
}