import { beforeEach, describe, expect, it } from '@ohos/hypium';
import { ActService } from '../../../main/ets/act/ActService';
import { ActDao } from '../../../main/ets/db/dao/ActDao';
import { ActionReasonService } from '../../../main/ets/note/ActionReasonService';
import { insertRow, lastRow, resetData, rows, testContext, testStore } from '../support/DataTestSupport';

export default function actTest() {
  describe('ActData', () => {
    beforeEach(async () => {
      await resetData();
    });

    it('行动保存受底线五项与权重理由约束', 0, async () => {
      const service = await ActService.open(await testContext());
      const act = await service.create('relation', 1000);
      const refused = await service.save(act);
      expect(refused.accepted).assertFalse();
      expect(refused.missing.length).assertEqual(5);
      expect(((await lastRow('act')).bottom_lines as string).includes('unmarked')).assertTrue();
      for (const line of act.bottomLines) {
        line.verdict = 'pass';
      }
      act.weights.meaning = 4;
      const noReason = await service.save(act);
      expect(noReason.accepted).assertFalse();
      expect(noReason.reason.includes('这样分配的理由')).assertTrue();
      act.weightReason = '例：这次以意义为先';
      const noBeneficiary = await service.save(act);
      expect(noBeneficiary.accepted).assertFalse();
      expect(noBeneficiary.reason.includes('这件事服务谁')).assertTrue();
      act.beneficiary = '例：一位具体的人';
      expect((await service.save(act)).accepted).assertTrue();
      const stored = await service.find(act.id);
      expect(stored !== null).assertTrue();
      if (stored === null) {
        return;
      }
      expect(stored.weights.meaning).assertEqual(4);
      expect(stored.beneficiary).assertEqual('例：一位具体的人');
      expect(stored.bottomLines.length).assertEqual(5);
      expect(stored.bottomLines[0].verdict).assertEqual('pass');
    });

    it('实际后果与本人判定成对保存并进入分组', 0, async () => {
      const service = await ActService.open(await testContext());
      const first = await service.create('relation', 1000);
      const second = await service.create('relation', 2000);
      for (const act of [first, second]) {
        for (const line of act.bottomLines) {
          line.verdict = 'pass';
        }
        act.beneficiary = '例：一位具体的人';
      }
      first.posture = 'soft';
      second.posture = 'soft';
      await service.recordConsequence(first, '例：对方没有升级', 'better');
      await service.recordConsequence(second, '例：僵住了', 'worse');
      const report = await service.postureReport();
      expect(report.rows.length).assertEqual(1);
      expect(report.rows[0].samples).assertEqual(2);
      expect(report.rows[0].better).assertEqual(1);
      expect(report.rows[0].worse).assertEqual(1);
      const third = await service.create('relation', 3000);
      for (const line of third.bottomLines) {
        line.verdict = 'pass';
      }
      third.beneficiary = '例：一位具体的人';
      await service.save(third);
      expect((await service.postureReport()).excluded).assertEqual(1);
    });

    it('私人原文写入后不再改动，公共副本需四问', 0, async () => {
      const service = await ActService.open(await testContext());
      const act = await service.create('task', 1000);
      const copy = await service.startTranslation(act.id, '', '例：我的私人语言', 1100);
      copy.publicText = '例：公共语言';
      copy.privateText = '例：试图改写原文';
      copy.afterTranslation = '例：翻译之后我自己怎么看';
      await service.saveTranslation(copy);
      const stored = (await service.translations(act.id))[0];
      expect(stored.privateText).assertEqual('例：我的私人语言');
      expect(stored.publicText).assertEqual('例：公共语言');
      expect(stored.afterTranslation).assertEqual('例：翻译之后我自己怎么看');

      const blocked = await service.checkCopy(act.id, stored);
      expect(blocked.accepted).assertFalse();
      expect(blocked.missing.length).assertEqual(4);
      stored.measure.audience = '例：对象';
      stored.measure.angle = '例：角度';
      stored.measure.consequence = '例：后果';
      stored.measure.honesty = '例：两者能否同时保持';
      expect((await service.checkCopy(act.id, stored)).accepted).assertTrue();

      act.bottomLines[4].verdict = 'crossed';
      act.bottomLines[4].note = '例：越线说明';
      await service.save(act);
      const lawBlocked = await service.checkCopy(act.id, stored);
      expect(lawBlocked.accepted).assertFalse();
      expect(lawBlocked.reason.includes('不生成公共副本')).assertTrue();
    });

    it('尺度视图同一对覆盖写入，覆盖度分母来自真实现场', 0, async () => {
      const now = 40 * 86400000;
      const dao = new ActDao(await testStore());
      for (let i = 1; i <= 6; i += 1) {
        await insertRow('experience_material', {
          id: `s${i}`, event_id: 'ev1', kind: 'scene', text: '例：现场', observed_at: now,
          deleted: 0, level: 'local_only', created_at: 0
        });
      }
      const service = await ActService.open(await testContext());
      await service.saveScaleView('s1', 'individual', '例：个体', now);
      await service.saveScaleView('s1', 'group', '例：群体', now);
      await service.saveScaleView('s1', 'individual', '例：改写后的个体', now);
      const views = await service.scaleViews('s1');
      expect(views.length).assertEqual(2);
      const individual = views.find((row) => row.scale === 'individual');
      expect(individual !== undefined).assertTrue();
      if (individual !== undefined) {
        expect(individual.text).assertEqual('例：改写后的个体');
      }
      const coverage = await service.coverage(undefined, now);
      expect(coverage.scenes).assertEqual(6);
      expect(coverage.multiScaleScenes).assertEqual(1);
      expect(coverage.notice).assertEqual('同一段经验只在个体尺度上被看过。');
      expect((await dao.sceneIdsSince(now + 1)).length).assertEqual(0);
    });

    it('既有行动的理由后补，行动正文与时间不动', 0, async () => {
      await insertRow('experience_material', {
        id: 'act_1', event_id: 'ev1', kind: 'existing_action', text: '例：先摸了备用钥匙',
        observed_at: 1000, source: 'direct', source_stance: '',
        deleted: 0, level: 'local_only', created_at: 1000,
        reason_text: '', reason_added_at: 0
      });
      await insertRow('experience_material', {
        id: 'scene_1', event_id: 'ev1', kind: 'scene', text: '例：现场',
        observed_at: 1000, source: 'direct', source_stance: '',
        deleted: 0, level: 'local_only', created_at: 1000,
        reason_text: '', reason_added_at: 0
      });
      const service = await ActionReasonService.open(await testContext());
      expect(await service.write('', '例：理由')).assertFalse();
      expect(await service.write('scene_1', '例：理由', 5000)).assertFalse();
      expect(await service.write('act_1', '例：三条理由', 5000)).assertTrue();
      const row = (await rows('experience_material'))[0];
      expect(row.reason_text).assertEqual('例：三条理由');
      expect(row.reason_added_at).assertEqual(5000);
      expect(row.text).assertEqual('例：先摸了备用钥匙');
      expect(row.created_at).assertEqual(1000);
      expect(await service.write('act_1', '   ', 9000)).assertTrue();
      const cleared = (await rows('experience_material'))[0];
      expect(cleared.reason_text).assertEqual('');
      expect(cleared.reason_added_at).assertEqual(0);
    });
  });
}
