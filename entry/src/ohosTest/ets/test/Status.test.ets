import { beforeEach, describe, expect, it } from '@ohos/hypium';
import { StatusService, StatusDraft, emptyStatusDraft } from '../../../main/ets/status/StatusService';
import { CostService } from '../../../main/ets/cost/CostService';
import { ReviewService } from '../../../main/ets/review/ReviewService';
import { ReviewPeriod } from '../../../main/ets/model/ReviewPeriod';
import { rangeFor } from '../../../main/ets/review/ReviewRange';
import { resetData, testContext } from '../support/DataTestSupport';

export default function statusTest() {
  describe('StatusData', () => {
    beforeEach(async () => {
      await resetData();
    });

    it('状态示例读数载入一次并汇总最近窗口', 0, async () => {
      const statusService = await StatusService.open(await testContext());
      expect((await statusService.overview()).latest).assertNull();
      expect(await statusService.seedDemoRecords()).assertEqual(7);
      const overview = await statusService.overview();
      expect(overview.latest !== null).assertTrue();
      if (overview.latest === null) {
        return;
      }
      expect(overview.latest.date).assertEqual('2026-10-27');
      expect(overview.summary.days).assertEqual(7);
      expect(overview.summary.averageSleep).assertEqual(6.7);
      expect(await statusService.seedDemoRecords()).assertEqual(0);
      expect((await statusService.history()).length).assertEqual(7);
    });

    it('身体两个自评两次点击写入，剪刀差因此有数据', 0, async () => {
      const statusService = await StatusService.open(await testContext());
      const day = (date: string, functionScore: number | null, pleasureScore: number | null): StatusDraft => {
        const draft = emptyStatusDraft(date);
        draft.sleepHours = 7;
        draft.functionScore = functionScore;
        draft.pleasureScore = pleasureScore;
        return draft;
      };
      await statusService.save(day('2026-11-20', 4, 2), 1000);
      await statusService.save(day('2026-11-21', 3, 1), 2000);
      await statusService.save(day('2026-11-22', null, null), 3000);
      const rated = await statusService.findRecord('2026-11-20');
      expect(rated !== null).assertTrue();
      if (rated === null) {
        return;
      }
      expect(rated.functionScore).assertEqual(4);
      expect(rated.pleasureScore).assertEqual(2);
      const unrated = await statusService.findRecord('2026-11-22');
      expect(unrated !== null).assertTrue();
      if (unrated === null) {
        return;
      }
      expect(unrated.functionScore === null || unrated.functionScore === undefined).assertTrue();
      expect(unrated.pleasureScore === null || unrated.pleasureScore === undefined).assertTrue();

      const costs = await CostService.open(await testContext());
      const report = await costs.report(14, 4000);
      expect(report.scissor.length).assertEqual(3);
      expect(report.scissor[0].functionScore).assertEqual(4);
      expect(report.scissor[1].functionScore).assertEqual(3.5);
      expect(report.scissor[1].pleasureScore).assertEqual(1.5);
      expect(report.scissor[2].functionSamples).assertEqual(2);
      expect(report.scissor[2].pleasureSamples).assertEqual(2);
      expect(report.scissor[2].functionScore).assertEqual(3.5);
      expect(report.gap > 0).assertTrue();
    });

    it('同日更正保留原读数并记住观察规则', 0, async () => {
      const statusService = await StatusService.open(await testContext());
      await statusService.save({
        date: '2026-10-28',
        sleepHours: 5,
        exerciseCount: 0,
        alertCount: 1,
        unknownReadings: '',
        note: '原记录',
        bodySignals: '头痛',
        functionState: '能读十分钟',
        emotion: '',
        environment: '',
        capacity: 'limited',
        functionGain: '',
        costPaid: '',
        functionScore: null,
        pleasureScore: null
      }, 1000);
      const first = await statusService.find('2026-10-28');
      expect(first !== null).assertTrue();
      if (first === null) {
        return;
      }
      expect(first.revisions.length).assertEqual(0);
      expect(first.bodySignals).assertEqual('头痛');
      expect(first.capacity).assertEqual('limited');

      await statusService.save({
        date: '2026-10-28',
        sleepHours: 7,
        exerciseCount: 1,
        alertCount: 0,
        unknownReadings: '',
        note: '改过',
        bodySignals: '头痛',
        functionState: '能读十分钟',
        emotion: '',
        environment: '',
        capacity: 'bearable',
        functionGain: '',
        costPaid: '',
        functionScore: null,
        pleasureScore: null
      }, 2000);
      const second = await statusService.find('2026-10-28');
      expect(second !== null).assertTrue();
      if (second === null) {
        return;
      }
      expect(second.correctedAt).assertEqual(2000);
      expect(second.revisions.length).assertEqual(1);
      expect(second.revisions[0].sleepHours).assertEqual(5);
      expect(second.revisions[0].capacity).assertEqual('limited');
      expect(second.sleepHours).assertEqual(7);

      await statusService.saveObservationRule({ sleepMinHours: 8, alertWarnCount: 3, hintsEnabled: false });
      const reopened = await StatusService.open(await testContext());
      expect(reopened.observationRule().sleepMinHours).assertEqual(8);
      expect(reopened.observationRule().hintsEnabled).assertFalse();
      const reopenedDay = await reopened.find('2026-10-28');
      expect(reopenedDay !== null).assertTrue();
      if (reopenedDay === null) {
        return;
      }
      expect(reopenedDay.flags.length).assertEqual(0);
    });

    it('周统计支持指定周锚点', 0, async () => {
      const reviewService = await ReviewService.open(await testContext());
      const now = new Date(2026, 9, 27, 12, 0).getTime();
      const stats = await reviewService.loadStatsFor(ReviewPeriod.WEEK, now);
      expect(stats.rangeLabel).assertEqual(rangeFor(ReviewPeriod.WEEK, now).label);
      expect(stats.noteCount).assertEqual(0);
    });
  });
}
