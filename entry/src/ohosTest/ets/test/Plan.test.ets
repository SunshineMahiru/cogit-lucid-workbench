import { beforeEach, describe, expect, it } from '@ohos/hypium';
import { PlanDao } from '../../../main/ets/db/dao/PlanDao';
import { createPlan } from '../../../main/ets/plan/PlanFactory';
import { PlanService } from '../../../main/ets/plan/PlanService';
import { count, insertRow, resetData, testContext, testStore } from '../support/DataTestSupport';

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
      if (found === null) {
        return;
      }
      expect(found.depth).assertEqual('deep');
      expect(found.timeBudget).assertEqual(45);
    });

    it('目标与首周同事务创建，失败时不留下空目标', 0, async () => {
      const service = await PlanService.open(await testContext());
      await service.createPlan('本周计划', '2026-11-02');
      expect(await count('plan')).assertEqual(1);
      expect(await count('plan_node')).assertEqual(1);

      const store = await testStore();
      await store.executeSql(
        `CREATE TRIGGER mig_b11_fail_plan_node BEFORE INSERT ON plan_node ` +
        `BEGIN SELECT RAISE(ABORT, 'insert failed: plan_node'); END`);
      let failed = false;
      try {
        await service.createPlan('第二个目标', '2026-11-09');
      } catch (error) {
        failed = true;
      } finally {
        await store.executeSql('DROP TRIGGER IF EXISTS mig_b11_fail_plan_node');
      }
      expect(failed).assertTrue();
      expect(await count('plan')).assertEqual(1);
    });

    it('旧计划行读回普通与零预算', 0, async () => {
      await insertRow('plan', {
        id: 'pl_old',
        title: '旧计划',
        goal: '',
        project_id: '',
        start_date: '2026-11-16',
        target_date: '',
        status: 'active',
        is_primary: 0,
        level: 'local_only',
        pause_reason: '',
        resume_at: '',
        depth: '',
        time_budget: 0,
        created_at: 1
      });
      const dao = new PlanDao(await testStore());
      const old = await dao.findPlan('pl_old');
      expect(old !== null).assertTrue();
      if (old === null) {
        return;
      }
      expect(old.depth).assertEqual('normal');
      expect(old.timeBudget).assertEqual(0);
    });

    it('计划保存与读取完成标准与影响对象', 0, async () => {
      const dao = new PlanDao(await testStore());
      const plan = createPlan('目标', '2026-11-16');
      plan.goal = '推进计划模块';
      plan.doneStandard = '首页出现四项';
      plan.impact = '自己与同伴';
      await dao.insertPlan(plan);
      const found = await dao.findPlan(plan.id);
      expect(found !== null).assertTrue();
      if (found === null) {
        return;
      }
      expect(found.doneStandard).assertEqual('首页出现四项');
      expect(found.impact).assertEqual('自己与同伴');
    });

    it('旧计划缺少完成标准时读作空', 0, async () => {
      await insertRow('plan', {
        id: 'pl_old_goal',
        title: '旧目标',
        goal: '',
        project_id: '',
        start_date: '2026-11-16',
        target_date: '',
        status: 'active',
        is_primary: 0,
        level: 'local_only',
        pause_reason: '',
        resume_at: '',
        depth: 'normal',
        time_budget: 0,
        done_standard: '',
        impact: '',
        created_at: 1
      });
      const dao = new PlanDao(await testStore());
      const old = await dao.findPlan('pl_old_goal');
      expect(old !== null).assertTrue();
      if (old === null) {
        return;
      }
      expect(old.doneStandard).assertEqual('');
      expect(old.impact).assertEqual('');
    });

    it('计划更新保留完成标准与影响对象', 0, async () => {
      const dao = new PlanDao(await testStore());
      const plan = createPlan('目标', '2026-11-16');
      plan.doneStandard = '第一版标准';
      plan.impact = '第一版对象';
      await dao.insertPlan(plan);
      plan.doneStandard = '第二版标准';
      await dao.updatePlan(plan);
      const found = await dao.findPlan(plan.id);
      expect(found !== null).assertTrue();
      if (found === null) {
        return;
      }
      expect(found.doneStandard).assertEqual('第二版标准');
      expect(found.impact).assertEqual('第一版对象');
    });
  });
}
