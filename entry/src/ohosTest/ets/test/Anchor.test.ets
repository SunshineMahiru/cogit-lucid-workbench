import { beforeEach, describe, expect, it } from '@ohos/hypium';
import { AnchorService } from '../../../main/ets/anchor/AnchorService';
import { AnchorDao } from '../../../main/ets/db/dao/AnchorDao';
import { PlanService } from '../../../main/ets/plan/PlanService';
import { SecurityLevel } from '../../../main/ets/model/SecurityLevel';
import { resetData, testContext, testStore } from '../support/DataTestSupport';

export default function anchorTest() {
  describe('AnchorData', () => {
    beforeEach(async () => {
      await resetData();
    });

    it('锚点示例数据只载入一次', 0, async () => {
      const anchorService = await AnchorService.open(await testContext());
      expect(await anchorService.list()).assertDeepEquals([]);
      expect(await anchorService.seedDemoAnchors()).assertEqual(2);
      const anchors = await anchorService.list();
      expect(anchors.length).assertEqual(2);
      expect(anchors[0].order).assertEqual(1);
      expect(anchors[1].order).assertEqual(2);
      expect(await anchorService.seedDemoAnchors()).assertEqual(0);
      expect((await anchorService.list()).length).assertEqual(2);
    });

    it('暂停让出主目标，恢复时收回', 0, async () => {
      const planService = await PlanService.open(await testContext());
      const first = await planService.createPlan('甲目标', '2026-11-02');
      const second = await planService.createPlan('乙目标', '2026-11-02');
      await planService.setPrimary(first.id);
      await planService.pausePlan(first.id, '这周先停');

      const paused = await planService.listPlans();
      const primaryAfterPause = paused.find((plan) => plan.isPrimary);
      expect(primaryAfterPause !== undefined).assertTrue();
      if (primaryAfterPause === undefined) {
        return;
      }
      expect(primaryAfterPause.id).assertEqual(second.id);

      await planService.resumePlan(first.id);
      const resumed = await planService.listPlans();
      const primaryAfterResume = resumed.find((plan) => plan.isPrimary);
      expect(primaryAfterResume !== undefined).assertTrue();
      if (primaryAfterResume === undefined) {
        return;
      }
      expect(primaryAfterResume.id).assertEqual(first.id);
    });

    it('锚点修订生成新版本并停用旧版', 0, async () => {
      const anchorService = await AnchorService.open(await testContext());
      await anchorService.seedDemoAnchors();
      const before = await anchorService.list();
      const first = before[0];

      const revised = await anchorService.revise(first.id, '改过的句子', '适用于工作', '换了说法');
      expect(revised.version).assertEqual(2);

      const active = await anchorService.list();
      expect(active.some((anchor) => anchor.id === first.id)).assertFalse();
      expect(active.some((anchor) => anchor.id === revised.id)).assertTrue();

      const versions = await anchorService.versions(revised.id);
      expect(versions.length).assertEqual(2);
      expect(versions[0].status).assertEqual('retired');
      expect(versions[1].status).assertEqual('active');

      let rejected = false;
      try {
        await anchorService.revise(revised.id, '再改一次', '', '');
      } catch (error) {
        rejected = true;
      }
      expect(rejected).assertTrue();
    });

    it('自写锚点拒绝空串并按顺序追加', 0, async () => {
      const anchorService = await AnchorService.open(await testContext());
      let rejected = false;
      try {
        await anchorService.create('   ');
      } catch (error) {
        rejected = true;
      }
      expect(rejected).assertTrue();
      const first = await anchorService.create('先做重要的事');
      const second = await anchorService.create('核对证据');
      expect(first.order).assertEqual(0);
      expect(second.order).assertEqual(1);
      expect(first.source).assertEqual('自写');
    });

    it('锚点创建时间写入与读取', 0, async () => {
      const dao = new AnchorDao(await testStore());
      await dao.insert({
        id: 'an_time',
        text: '先记录再解释',
        source: '自定',
        order: 1,
        level: SecurityLevel.LOCAL_ONLY,
        rootId: 'an_time',
        version: 1,
        status: 'active',
        context: '',
        revisionReason: '',
        synthetic: false,
        createdAt: 1000
      });
      const anchorRows = await dao.queryAll();
      expect(anchorRows.length).assertEqual(1);
      expect(anchorRows[0].createdAt).assertEqual(1000);
    });
  });
}
