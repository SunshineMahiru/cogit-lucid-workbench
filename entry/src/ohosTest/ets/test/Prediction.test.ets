import { beforeAll, beforeEach, describe, expect, it } from '@ohos/hypium';
import { PredictionService } from '../../../main/ets/prediction/PredictionService';
import { PredictionOutcome } from '../../../main/ets/model/PredictionOutcome';
import { HomeDataService } from '../../../main/ets/data/HomeDataService';
import { QuickNoteService } from '../../../main/ets/note/QuickNoteService';
import { createFreeformNoteDraft, createNoteDraft } from '../../../main/ets/note/NoteDraftFactory';
import { NoteDraft } from '../../../main/ets/note/NoteDraft';
import { NoteFieldKey } from '../../../main/ets/note/NoteFieldKey';
import { NoteTemplateId } from '../../../main/ets/note/NoteTemplateId';
import { ReviewService } from '../../../main/ets/review/ReviewService';
import { ReviewPeriod } from '../../../main/ets/model/ReviewPeriod';
import { lastRow, resetData, rows, testContext } from '../support/DataTestSupport';

function fill(draft: NoteDraft, key: NoteFieldKey, value: string): void {
  for (const entry of draft.entries) {
    if (entry.key === key) {
      entry.value = value;
    }
  }
}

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

    it('首页待修订预测包含未成立与三类非二值', 0, async () => {
      const now = new Date(2026, 9, 27, 12, 0).getTime();
      const predictionService = await PredictionService.open(await testContext());
      const outcomes: PredictionOutcome[] = ['hold', 'fail', 'partial', 'insufficient', 'undecidable'];
      for (let index = 0; index < outcomes.length; index += 1) {
        const created = await predictionService.create({
          target: `待修订 ${index}`,
          judgment: '达成',
          confidence: 60,
          reason: '',
          falsification: '若未达成',
          settlementDate: '2026-10-27'
        }, now);
        await predictionService.settle(created.id, '结果', outcomes[index], '', now);
      }
      const home = await HomeDataService.open(await testContext());
      const summary = await home.loadSummary();
      expect(summary.revisionPredictions).assertEqual(4);
      expect(summary.settledPredictions).assertEqual(5);
    });

    it('预测示例数据载入一次并生成统计', 0, async () => {
      const predictionService = await PredictionService.open(await testContext());
      expect((await predictionService.stats()).settled).assertEqual(0);
      expect(await predictionService.seedDemoPredictions()).assertEqual(10);
      const stats = await predictionService.stats();
      expect(stats.settled).assertEqual(8);
      expect(stats.hits).assertEqual(5);
      expect(stats.misses).assertEqual(3);
      expect(stats.hitRate).assertEqual(63);
      expect(stats.months.length).assertEqual(3);
      expect(stats.months[0].month).assertEqual('2026-08');
      expect(await predictionService.seedDemoPredictions()).assertEqual(0);
    });

    it('预测创建后落盘且只能结算一次', 0, async () => {
      const predictionService = await PredictionService.open(await testContext());
      const now = new Date(2026, 9, 27, 12, 0).getTime();
      const created = await predictionService.create({
        target: '本周作息',
        judgment: '本周日均睡眠达到 7 小时',
        confidence: 70,
        reason: '已调整晚间安排',
        falsification: '若日均睡眠低于 6 小时',
        settlementDate: '2026-10-27'
      }, now);
      expect(created.status).assertEqual('pending');
      expect(created.hit).assertNull();
      expect(created.version).assertEqual(1);

      const future = await predictionService.create({
        target: '下月作息',
        judgment: '下月日均睡眠达到 7 小时',
        confidence: 60,
        reason: '',
        falsification: '若日均睡眠低于 6 小时',
        settlementDate: '2026-11-03'
      }, now);
      let futureRejected = false;
      try {
        await predictionService.settle(future.id, '提前结算', 'hold', '', now);
      } catch (error) {
        futureRejected = true;
      }
      expect(futureRejected).assertTrue();

      let emptyRejected = false;
      try {
        await predictionService.create({
          target: ' ',
          judgment: '',
          confidence: 0,
          reason: '',
          falsification: '',
          settlementDate: '2026-10-01'
        }, now);
      } catch (error) {
        emptyRejected = true;
      }
      expect(emptyRejected).assertTrue();

      let noFalsificationRejected = false;
      try {
        await predictionService.create({
          target: '没有失效条件',
          judgment: '下周达成',
          confidence: 50,
          reason: '',
          settlementDate: '2026-11-03'
        }, now);
      } catch (error) {
        noFalsificationRejected = true;
      }
      expect(noFalsificationRejected).assertTrue();

      const settled = await predictionService.settle(created.id, '达成六天', 'hold');
      expect(settled !== null).assertTrue();
      if (settled === null) {
        return;
      }
      expect(settled.status).assertEqual('settled');
      expect(settled.hit).assertTrue();

      const stats = await predictionService.stats();
      expect(stats.settled).assertEqual(1);
      expect(stats.hitRate).assertEqual(100);
      expect(stats.excluded).assertEqual(0);

      let secondSettleRejected = false;
      try {
        await predictionService.settle(created.id, '再次结算', 'fail');
      } catch (error) {
        secondSettleRejected = true;
      }
      expect(secondSettleRejected).assertTrue();
    });

    it('统计分母只收二值结算，非二值单列', 0, async () => {
      const now = new Date(2026, 9, 27, 12, 0).getTime();
      const predictionService = await PredictionService.open(await testContext());
      const outcomes: PredictionOutcome[] = ['hold', 'fail', 'partial', 'insufficient', 'undecidable'];
      for (let index = 0; index < outcomes.length; index += 1) {
        const created = await predictionService.create({
          target: `结算分母 ${index}`,
          judgment: '达成',
          confidence: 60,
          reason: '',
          falsification: '若未达成',
          settlementDate: '2026-10-27'
        }, now);
        await predictionService.settle(created.id, '结果', outcomes[index], '', now);
      }
      const stats = await predictionService.stats();
      expect(stats.settled).assertEqual(5);
      expect(stats.hits).assertEqual(1);
      expect(stats.misses).assertEqual(1);
      expect(stats.hitRate).assertEqual(50);
      expect(stats.outcomes.partial).assertEqual(1);
      expect(stats.excluded).assertEqual(0);
    });

    it('修订预测递增版本并继承 rootId', 0, async () => {
      const predictionService = await PredictionService.open(await testContext());
      const now = new Date(2026, 9, 27, 12, 0).getTime();
      const created = await predictionService.create({
        target: '本周作息',
        judgment: '本周日均睡眠达到 7 小时',
        confidence: 70,
        reason: '初版',
        falsification: '若日均睡眠低于 6 小时',
        settlementDate: '2026-11-03'
      }, now);

      const revised = await predictionService.revise(created.id, {
        target: '本周作息',
        judgment: '本周日均睡眠达到 7 小时',
        confidence: 80,
        reason: '补充理由',
        falsification: '若日均睡眠低于 6 小时',
        settlementDate: '2026-11-03',
        revisionReason: '初版把原因归到睡眠',
        invalidated: '睡眠决定状态',
        preserved: '临时改期确实影响节奏',
        repositioned: '放到关系条件里看'
      }, now + 1000);
      expect(revised.version).assertEqual(2);
      expect((await lastRow('prediction')).root_id).assertEqual(created.id);
      expect(revised.confidence).assertEqual(80);
      expect(revised.reason).assertEqual('补充理由');
      expect(revised.revisionReason).assertEqual('初版把原因归到睡眠');
      expect(revised.preserved).assertEqual('临时改期确实影响节奏');

      const again = await predictionService.revise(revised.id, {
        target: '本周作息',
        judgment: '本周日均睡眠达到 7 小时',
        confidence: 90,
        reason: '',
        falsification: '若日均睡眠低于 6 小时',
        settlementDate: '2026-11-03',
        revisionReason: '置信度再抬高'
      }, now + 2000);
      expect(again.version).assertEqual(3);
      expect(again.termOnly).assertTrue();
      expect(again.status).assertEqual('pending');
      expect(again.actualResult).assertEqual('');
      expect((await lastRow('prediction')).root_id).assertEqual(created.id);

      const versions = await predictionService.versions(created.id);
      expect(versions.length).assertEqual(3);
      expect(versions[0].version).assertEqual(1);
      expect(versions[2].version).assertEqual(3);

      let revisionRejected = false;
      try {
        await predictionService.revise(created.id, {
          target: '本周作息',
          judgment: '本周日均睡眠达到 7 小时',
          confidence: 90,
          reason: '',
          settlementDate: '2026-11-03'
        }, now + 3000);
      } catch (error) {
        revisionRejected = true;
      }
      expect(revisionRejected).assertTrue();
    });

    it('填齐保留项与新增解释力的修订不计为仅术语增加', 0, async () => {
      const predictionService = await PredictionService.open(await testContext());
      const now = new Date(2026, 9, 27, 12, 0).getTime();
      const created = await predictionService.create({
        target: '本周作息',
        judgment: '本周日均睡眠达到 7 小时',
        confidence: 70,
        reason: '初版',
        falsification: '若日均睡眠低于 6 小时',
        settlementDate: '2026-11-03'
      }, now);

      const revised = await predictionService.revise(created.id, {
        target: '本周作息',
        judgment: '本周日均睡眠达到 7 小时，且起床时间稳定',
        confidence: 75,
        reason: '补充理由',
        falsification: '若日均睡眠低于 6 小时，或起床时间波动超过一小时',
        settlementDate: '2026-11-03',
        revisionReason: '初版漏掉起床时间这个变量',
        invalidated: '只看睡眠时长就够',
        preserved: '睡眠时长仍然影响状态',
        repositioned: '把起床时间放进同一判断',
        missing: '起床时间的稳定性',
        explanatoryGain: '能解释睡眠够但状态仍差的日子'
      }, now + 1000);
      expect(revised.termOnly).assertFalse();
      expect(revised.preserved).assertEqual('睡眠时长仍然影响状态');
      expect(revised.explanatoryGain).assertEqual('能解释睡眠够但状态仍差的日子');
    });

    it('旧版本结果不可被新版本改写', 0, async () => {
      const predictionService = await PredictionService.open(await testContext());
      const now = new Date(2026, 9, 27, 12, 0).getTime();
      const created = await predictionService.create({
        target: '本周作息',
        judgment: '本周日均睡眠达到 7 小时',
        confidence: 65,
        reason: '初版',
        falsification: '若日均睡眠低于 6 小时',
        settlementDate: '2026-10-27'
      }, now);
      const settled = await predictionService.settle(created.id, '日均 7.2 小时', 'hold', 'self', now);
      expect(settled !== null).assertTrue();
      const before = (await predictionService.versions(created.id))[0];

      await predictionService.revise(created.id, {
        target: '本周作息',
        judgment: '本周日均睡眠达到 7 小时，且起床时间稳定',
        confidence: 80,
        reason: '结算后重写判断',
        falsification: '若日均睡眠低于 6 小时，或起床时间波动超过一小时',
        settlementDate: '2026-11-03',
        revisionReason: '结算结果推翻了原判断',
        preserved: '睡眠时长仍然影响状态',
        explanatoryGain: '能解释睡眠够但状态仍差的日子'
      }, now + 1000);

      const after = (await predictionService.versions(created.id))[0];
      expect(after.version).assertEqual(1);
      expect(after.judgment).assertEqual(before.judgment);
      expect(after.confidence).assertEqual(before.confidence);
      expect(after.actualResult).assertEqual(before.actualResult);
      expect(after.hit).assertEqual(before.hit);
      expect(after.judgment).assertEqual('本周日均睡眠达到 7 小时');
      expect(after.confidence).assertEqual(65);
      expect(after.actualResult).assertEqual('日均 7.2 小时');
      expect(after.hit).assertTrue();
    });

    it('复盘窗口统计非空样本的计数与命中率', 0, async () => {
      const now = new Date(2026, 9, 27, 12, 0).getTime();
      const inWindow = new Date(2026, 9, 26, 9, 0).getTime();

      const noteService = await QuickNoteService.open(await testContext());
      const free = createFreeformNoteDraft();
      free.content = '窗口内速记';
      free.timestamp = inWindow;
      await noteService.save(free);

      const decisionDraft = createNoteDraft(NoteTemplateId.DECISION);
      fill(decisionDraft, NoteFieldKey.BACKGROUND, '窗口内决策');
      decisionDraft.timestamp = inWindow + 1000;
      await noteService.save(decisionDraft);

      const predictionService = await PredictionService.open(await testContext());
      const hit = await predictionService.create({
        target: '作息 A',
        judgment: '达成',
        confidence: 70,
        reason: '',
        falsification: '若未达成',
        settlementDate: '2026-10-27'
      }, now);
      await predictionService.settle(hit.id, '达成', 'hold', '', now);
      const miss = await predictionService.create({
        target: '作息 B',
        judgment: '达成',
        confidence: 60,
        reason: '',
        falsification: '若未达成',
        settlementDate: '2026-10-27'
      }, now);
      await predictionService.settle(miss.id, '未达成', 'fail', '', now);
      await predictionService.create({
        target: '下月作息',
        judgment: '达成',
        confidence: 60,
        reason: '',
        falsification: '若未达成',
        settlementDate: '2026-11-10'
      }, now);

      const reviewService = await ReviewService.open(await testContext());
      const stats = await reviewService.loadStatsFor(ReviewPeriod.WEEK, now);
      expect(stats.noteCount).assertEqual(2);
      expect(stats.decisionCount).assertEqual(1);
      expect(stats.pendingPredictions).assertEqual(1);
      expect(stats.settledPredictions).assertEqual(2);
      expect(stats.hitRate).assertEqual(50);
      expect(stats.anchorCount).assertEqual(0);

      const partial = await predictionService.create({
        target: '作息 C',
        judgment: '达成',
        confidence: 50,
        reason: '',
        falsification: '若未达成',
        settlementDate: '2026-10-27'
      }, now);
      await predictionService.settle(partial.id, '部分达成', 'partial', '', now);
      const afterPartial = await reviewService.loadStatsFor(ReviewPeriod.WEEK, now);
      expect(afterPartial.settledPredictions).assertEqual(3);
      expect(afterPartial.hitRate).assertEqual(50);
    });
  });
}