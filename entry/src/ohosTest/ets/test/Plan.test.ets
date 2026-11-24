import { beforeEach, describe, expect, it } from '@ohos/hypium';
import { PlanDao } from '../../../main/ets/db/dao/PlanDao';
import { createPlan } from '../../../main/ets/plan/PlanFactory';
import { resetData, testStore } from '../support/DataTestSupport';

export default function planTest() {
  describe('PlanData', () => {
    beforeEach(async () => {
      await resetData();
    });
    it('计划保存与读取深度预算', 0, async () => {
      const dao = new PlanDao(await testStore());
      const plan = createPlan('测试计划', '2026-11-16', '', 'deep', 45);
      plan.goal = '目标';
      await dao.insertPlan(plan);
      const found = await dao.findPlan(plan.id);
      expect(found !== null).assertTrue();
      expect(found?.depth).assertEqual('deep');
      expect(found?.timeBudget).assertEqual(45);
    });
  });
}
