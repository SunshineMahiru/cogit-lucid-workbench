import { beforeAll, beforeEach, describe, expect, it } from '@ohos/hypium';
import { ReviewService } from '../../../main/ets/review/ReviewService';
import { ReviewPeriod } from '../../../main/ets/model/ReviewPeriod';
import { ReviewResultDao } from '../../../main/ets/db/dao/ReviewResultDao';
import { insertRow, resetData, testContext, testStore } from '../support/DataTestSupport';

export default function reviewTest() {
  describe('ReviewData', () => {
    let service: ReviewService;
    beforeAll(async () => {
      service = await ReviewService.open(await testContext());
    });
    beforeEach(async () => {
      await resetData();
    });

    it('引用已删除状态时快照标记缺失', 0, async () => {
      await insertRow('status_record', {
        id: 'st_gone',
        date: '2026-11-14',
        sleep_hours: 6,
        exercise_count: 0,
        alert_count: 1,
        note: '',
        body_signals: '',
        function_state: '',
        emotion: '',
        environment: '',
        capacity: '',
        function_gain: '',
        cost_paid: '',
        unknown_readings: '',
        corrected_at: 0,
        revisions: '',
        level: 'local_only',
        deleted: 1
      });
      const reviewId = await service.save(ReviewPeriod.WEEK, {
        facts: '',
        interpretation: '',
        contradiction: '',
        action: '',
        payload: {
          scene: '现场',
          model: '',
          relation: '',
          evidence: '',
          cost: '',
          revision: '',
          materialIds: ['status:st_gone']
        },
        materialIds: ['status:st_gone'],
        anchorIds: []
      }, '11-16 ~ 11-22');
      const snapshots = await service.materials(reviewId);
      expect(snapshots.length).assertEqual(1);
      expect(snapshots[0].snapshotMissing).assertTrue();
      expect(snapshots[0].textSnapshot).assertEqual('');
    });

    it('复盘保存锚点选择理由', 0, async () => {
      const reviewId = await service.save(ReviewPeriod.WEEK, {
        facts: '',
        interpretation: '',
        contradiction: '',
        action: '',
        payload: {
          scene: '现场',
          model: '',
          relation: '',
          evidence: '',
          cost: '',
          revision: '',
          anchorCitations: [{ anchorId: 'an_1', reason: '这条锚点对应本周的睡眠记录' }]
        },
        anchorIds: ['an_1']
      }, '11-16 ~ 11-22');
      const row = await new ReviewResultDao(await testStore()).queryById(reviewId);
      expect(row !== null).assertTrue();
      if (row === null) {
        return;
      }
      expect(row.payload !== undefined).assertTrue();
      if (row.payload === undefined) {
        return;
      }
      const citations = row.payload.anchorCitations ?? [];
      expect(citations.length).assertEqual(1);
      expect(citations[0].reason).assertEqual('这条锚点对应本周的睡眠记录');
    });
  });
}