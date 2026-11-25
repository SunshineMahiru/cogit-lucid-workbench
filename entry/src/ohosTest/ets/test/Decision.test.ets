import { beforeEach, describe, expect, it } from '@ohos/hypium';
import { ReviewService } from '../../../main/ets/review/ReviewService';
import { DecisionRecordDao } from '../../../main/ets/db/dao/DecisionRecordDao';
import { DecisionRecordType } from '../../../main/ets/model/DecisionRecord';
import { SecurityLevel } from '../../../main/ets/model/SecurityLevel';
import { insertRow, lastRow, resetData, testContext, testStore } from '../support/DataTestSupport';

export default function decisionTest() {
  describe('DecisionData', () => {
    beforeEach(async () => {
      await resetData();
    });

    it('最近决定按时间倒序并截断', 0, async () => {
      await insertRow('decision', {
        id: 'dc_old', title: '旧决定', background: '', options: '[]', choice: '旧选择',
        expected_outcome: '', timestamp: 1000, related_event_ids: '[]',
        related_relation_ids: '[]', level: 'local_only', reviewed: 0
      });
      await insertRow('decision', {
        id: 'dc_new', title: '新决定', background: '', options: '[]', choice: '新选择',
        expected_outcome: '', timestamp: 3000, related_event_ids: '[]',
        related_relation_ids: '[]', level: 'local_only', reviewed: 0
      });
      await insertRow('decision', {
        id: 'dc_mid', title: '中决定', background: '', options: '[]', choice: '中选择',
        expected_outcome: '', timestamp: 2000, related_event_ids: '[]',
        related_relation_ids: '[]', level: 'local_only', reviewed: 0
      });
      const reviewService = await ReviewService.open(await testContext());
      const recent = await reviewService.recentDecisions(2);
      expect(recent.map((item) => item.id)).assertDeepEquals(['dc_new', 'dc_mid']);
      expect(recent.map((item) => item.title)).assertDeepEquals(['新决定', '中决定']);
      expect(recent.map((item) => item.choice)).assertDeepEquals(['新选择', '中选择']);
    });

    it('决定记录写入全部字段', 0, async () => {
      const dao = new DecisionRecordDao(await testStore());
      const rowId = await dao.insert({
        id: 'dr_1',
        reviewId: 'rv_1',
        type: 'joint',
        reason: '一起调整作息',
        action: '每周同步一次',
        commitment: '不临时改约定',
        relationId: 'rl_1',
        planItemId: 'pi_1',
        outcome: '第一周按约完成',
        reviewAt: '2026-11-20',
        level: SecurityLevel.LOCAL_ONLY,
        createdAt: 1000
      });
      expect(rowId).assertEqual(1);
      const stored = await lastRow('decision_record');
      expect(stored.review_id).assertEqual('rv_1');
      expect(stored.type).assertEqual('joint');
      expect(stored.reason).assertEqual('一起调整作息');
      expect(stored.action).assertEqual('每周同步一次');
      expect(stored.commitment).assertEqual('不临时改约定');
      expect(stored.relation_id).assertEqual('rl_1');
      expect(stored.plan_item_id).assertEqual('pi_1');
      expect(stored.outcome).assertEqual('第一周按约完成');
      expect(stored.review_at).assertEqual('2026-11-20');
      expect(stored.level).assertEqual('local_only');
      expect(stored.created_at).assertEqual(1000);
    });

    it('决定记录按复盘读取并可按复盘清理', 0, async () => {
      const dao = new DecisionRecordDao(await testStore());
      await dao.insert({
        id: 'dr_1', reviewId: 'rv_1', type: 'continue', reason: '继续',
        level: SecurityLevel.LOCAL_ONLY, createdAt: 2000
      });
      await dao.insert({
        id: 'dr_2', reviewId: 'rv_2', type: 'pause', reason: '先停', action: '',
        level: SecurityLevel.LOCAL_ONLY, createdAt: 1000
      });
      await dao.insert({
        id: 'dr_3', reviewId: 'rv_1', type: 'exit', reason: '退出', action: '收回时间',
        level: SecurityLevel.LOCAL_ONLY, createdAt: 3000
      });

      const stored = await dao.queryByReview('rv_1');
      expect(stored.map((row) => row.id)).assertDeepEquals(['dr_1', 'dr_3']);
      expect(stored[0].action).assertEqual('');
      expect(stored[1].action).assertEqual('收回时间');
      expect(stored[1].level).assertEqual('local_only');

      expect(await dao.deleteByReview('rv_1')).assertEqual(2);
      expect((await dao.queryByReview('rv_1')).map((row) => row.id)).assertDeepEquals([]);
      expect((await dao.queryByReview('rv_2')).map((row) => row.id)).assertDeepEquals(['dr_2']);
    });

    it('待回看决定排除未到期、无日期与封存记录', 0, async () => {
      await insertRow('review_result', {
        id: 'rv_open', period: 'week', range_label: '', facts: '', interpretation: '',
        contradiction: '', next_action: '', anchor_ids: '[]', level: 'local_only',
        payload: '', created_at: 0
      });
      await insertRow('review_result', {
        id: 'rv_sealed', period: 'week', range_label: '', facts: '', interpretation: '',
        contradiction: '', next_action: '', anchor_ids: '[]', level: 'sealed',
        payload: '', created_at: 0
      });
      const dao = new DecisionRecordDao(await testStore());
      const add = (id: string, reviewId: string, type: DecisionRecordType, reviewAt: string,
        level: SecurityLevel, createdAt: number, relationId: string = ''): Promise<number> => {
        return dao.insert({
          id: id, reviewId: reviewId, type: type, reason: '原因', action: '',
          relationId: relationId, reviewAt: reviewAt, level: level, createdAt: createdAt
        });
      };
      await add('dr_due', 'rv_open', 'continue', '2026-11-15', SecurityLevel.LOCAL_ONLY, 1);
      await add('dr_today', 'rv_open', 'switch', '2026-11-16', SecurityLevel.LOCAL_ONLY, 2);
      await add('dr_future', 'rv_open', 'pause', '2026-11-17', SecurityLevel.LOCAL_ONLY, 3);
      await add('dr_none', 'rv_open', 'discard', '', SecurityLevel.LOCAL_ONLY, 4);
      await add('dr_sealed', 'rv_open', 'exit', '2026-11-10', SecurityLevel.SEALED, 5);
      await add('dr_sealed_review', 'rv_sealed', 'joint', '2026-11-10',
        SecurityLevel.LOCAL_ONLY, 6, 'rl_1');
      await add('dr_no_review', 'rv_missing', 'continue', '2026-11-10', SecurityLevel.LOCAL_ONLY, 7);

      expect(await dao.countPending('2026-11-16')).assertEqual(2);
    });

    it('候选决定排除封存记录', 0, async () => {
      await insertRow('decision', {
        id: 'dc_open', title: '开放', background: '', options: '[]', choice: '继续',
        expected_outcome: '', timestamp: 3000, related_event_ids: '[]',
        related_relation_ids: '[]', level: 'local_only', reviewed: 0
      });
      await insertRow('decision', {
        id: 'dc_sealed', title: '封存', background: '', options: '[]', choice: '隐藏',
        expected_outcome: '', timestamp: 4000, related_event_ids: '[]',
        related_relation_ids: '[]', level: 'sealed', reviewed: 0
      });
      await insertRow('decision', {
        id: 'dc_old', title: '旧', background: '', options: '[]', choice: '停下',
        expected_outcome: '', timestamp: 1000, related_event_ids: '[]',
        related_relation_ids: '[]', level: 'analyzable', reviewed: 0
      });
      const reviewService = await ReviewService.open(await testContext());
      const items = await reviewService.recentDecisions(20);
      expect(items.map((item) => item.id)).assertDeepEquals(['dc_open', 'dc_old']);
      const capped = await reviewService.recentDecisions(1);
      expect(capped.map((item) => item.id)).assertDeepEquals(['dc_open']);
    });
  });
}
