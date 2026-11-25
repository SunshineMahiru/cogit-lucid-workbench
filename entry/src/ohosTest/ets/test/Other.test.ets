import { beforeEach, describe, expect, it } from '@ohos/hypium';
import { RelationService } from '../../../main/ets/relation/RelationService';
import { PlanService } from '../../../main/ets/plan/PlanService';
import { QuickNoteService } from '../../../main/ets/note/QuickNoteService';
import { createFreeformNoteDraft } from '../../../main/ets/note/NoteDraftFactory';
import { ReviewService } from '../../../main/ets/review/ReviewService';
import { ReviewPeriod } from '../../../main/ets/model/ReviewPeriod';
import { ReviewMaterialDao } from '../../../main/ets/db/dao/ReviewMaterialDao';
import { OtherService } from '../../../main/ets/other/OtherService';
import { count, insertRow, resetData, rows, testContext, testStore } from '../support/DataTestSupport';

export default function otherTest() {
  describe('OtherData', () => {
    beforeEach(async () => {
      await resetData();
    });

    it('关系示例数据只载入一次并可查详情', 0, async () => {
      const relationService = await RelationService.open(await testContext());
      expect(await relationService.list(null)).assertDeepEquals([]);
      expect(await relationService.seedDemoRelations()).assertEqual(3);
      const items = await relationService.list(null);
      expect(items.length).assertEqual(3);
      expect(items[0].name).assertEqual('示例·甲');
      expect(items[0].pendingCorrections).assertEqual(1);
      const transparent = items.find((item) => item.trustLevel === 'transparent');
      expect(transparent !== undefined).assertTrue();
      if (transparent === undefined) {
        return;
      }
      expect(transparent.pendingCorrections).assertEqual(0);
      expect(await relationService.seedDemoRelations()).assertEqual(0);
      const detail = await relationService.find(transparent.id);
      expect(detail !== null).assertTrue();
      if (detail === null) {
        return;
      }
      expect(detail.interactionCount).assertEqual(1);
    });

    it('反向关联保存按记录整体替换，重复保存不产生重复行', 0, async () => {
      const planService = await PlanService.open(await testContext());
      const plan = await planService.createPlan('本周计划', '2026-11-02');
      const node = (await planService.listNodes(plan.id))[0];
      await planService.replaceLinksByTarget('note', 'ev_1', [{
        id: 'lk_a', planId: plan.id, nodeId: node.id, module: 'note',
        targetId: 'ev_1', label: '一条速记', createdAt: 1
      }]);
      expect((await rows('plan_link')).length).assertEqual(1);
      await planService.replaceLinksByTarget('note', 'ev_1', [{
        id: 'lk_b', planId: plan.id, nodeId: node.id, module: 'note',
        targetId: 'ev_1', label: '一条速记', createdAt: 2
      }]);
      expect((await rows('plan_link')).length).assertEqual(1);
      expect((await rows('plan_link'))[0].id).assertEqual('lk_b');
      const links = await planService.listLinksByTarget('note', 'ev_1');
      expect(links.length).assertEqual(1);
    });

    it('速记引用关系后可在关系详情反向看到', 0, async () => {
      const relationService = await RelationService.open(await testContext());
      await relationService.seedDemoRelations();
      const relations = await relationService.list(null);
      const relationId = relations[0].id;

      const noteService = await QuickNoteService.open(await testContext());
      const draft = createFreeformNoteDraft();
      draft.content = '和这位朋友聊了近期作息';
      draft.relatedRelationIds = [relationId];
      await noteService.save(draft);

      const detail = await relationService.find(relationId);
      expect(detail !== null).assertTrue();
      if (detail === null) {
        return;
      }
      expect(detail.linkedEvents.length).assertEqual(1);
      expect(detail.linkedEvents[0].includes('作息')).assertTrue();
    });

    it('关系封存后引用快照降级并清正文', 0, async () => {
      const relationService = await RelationService.open(await testContext());
      await relationService.seedDemoRelations();
      const relation = (await relationService.list(null))[0];
      const reviewService = await ReviewService.open(await testContext());
      const reviewId = await reviewService.save(ReviewPeriod.WEEK, {
        facts: '', interpretation: '', contradiction: '', action: '',
        payload: {
          scene: '引用了关系材料', model: '', relation: '', evidence: '', cost: '', revision: ''
        },
        materialIds: [`relation:${relation.id}`],
        anchorIds: []
      }, '11-16 ~ 11-22');
      const materialDao = new ReviewMaterialDao(await testStore());
      let snapshots = await materialDao.queryByReview(reviewId);
      expect(snapshots.length).assertEqual(1);
      expect(snapshots[0].levelSnapshot).assertEqual('local_only');
      expect(snapshots[0].textSnapshot.length > 0).assertTrue();

      const detail = await relationService.find(relation.id);
      expect(detail !== null).assertTrue();
      if (detail === null) {
        return;
      }
      await relationService.save(relation.id, detail.name, detail.trustLevel, false,
        detail.forbidAnalysis, 'sealed', detail.notes, detail.correction);

      snapshots = await materialDao.queryByReview(reviewId);
      expect(snapshots[0].levelSnapshot).assertEqual('sealed');
      expect(snapshots[0].textSnapshot).assertEqual('');
    });

    it('他者三表分离，我的记录不会读成对方说过', 0, async () => {
      const service = await OtherService.open(await testContext());
      const other = await service.create('例：一位同事', 1000);
      expect((await service.addVoice(other.id, '例：对方自己的说法', 'hidden', false, 1100)).accepted)
        .assertTrue();
      expect((await service.addInference(other, 'course', '例：我这一侧的推断', 1200)).accepted)
        .assertTrue();
      const voices = await service.voices(other.id);
      const inferences = await service.inferences(other.id);
      expect(voices.length).assertEqual(1);
      expect(inferences.length).assertEqual(1);
      expect(voices[0].text).assertEqual('例：对方自己的说法');
      expect(inferences[0].text).assertEqual('例：我这一侧的推断');
      expect(await count('other_voice')).assertEqual(1);
      expect(await count('my_inference')).assertEqual(1);
      const refused = await service.addVoice(other.id, '例：另一句', 'hidden', true, 1300);
      expect(refused.accepted).assertFalse();
      expect(await count('other_voice')).assertEqual(1);
    });

    it('分区禁推断在服务层生效，未标注不能保存', 0, async () => {
      const service = await OtherService.open(await testContext());
      const other = await service.create('例：一位同事', 1000);
      other.noInferenceZones = ['motive', 'health'];
      await service.save(other);
      const reloaded = (await service.list())[0];
      expect(reloaded.noInferenceZones).assertDeepEquals(['motive', 'health']);
      expect((await service.addInference(reloaded, 'motive', '例：一条推断', 1100)).accepted)
        .assertFalse();
      expect((await service.addInference(reloaded, '', '例：一条推断', 1100)).accepted)
        .assertFalse();
      expect((await service.addInference(reloaded, 'course', '例：一条推断', 1100)).accepted)
        .assertTrue();
      expect(await count('my_inference')).assertEqual(1);
    });

    it('回应链接两侧并清除等待', 0, async () => {
      const service = await OtherService.open(await testContext());
      const other = await service.create('例：一位同事', 1000);
      await service.addInference(other, 'course', '例：我这一侧的推断', 1100);
      const inference = (await service.inferences(other.id))[0];
      await service.markAwaiting(inference, true);
      const waiting = await service.comparison(inference);
      expect(waiting.comparable).assertFalse();
      expect(waiting.consequences.some((line) => line.includes('仍在等对方回应'))).assertTrue();
      expect((await service.answer(inference, '   ', 1200)).accepted).assertFalse();
      expect((await service.answer(inference, '例：对方的回应', 1200)).accepted).assertTrue();
      const answered = (await service.inferences(other.id))[0];
      expect(answered.awaitingReply).assertFalse();
      expect(answered.replyId.length > 0).assertTrue();
      const comparison = await service.comparison(answered);
      expect(comparison.comparable).assertTrue();
      expect(comparison.replyText).assertEqual('例：对方的回应');
      expect(comparison.inferenceText).assertEqual('例：我这一侧的推断');
    });

    it('承认检查按人累计，未评不计入', 0, async () => {
      const service = await OtherService.open(await testContext());
      const other = await service.create('例：一位同事', 1000);
      await service.addInference(other, 'course', '例：一次冲突', 1100);
      const inference = (await service.inferences(other.id))[0];
      await service.recognize(inference.id, true, '例：一句重述', 4, 2, 1200);
      await service.recognize(inference.id, true, '', 3, 1, 1300);
      await service.recognize(inference.id, null, '', null, null, 1400);
      const effect = await service.recognitionEffect(other.id);
      expect(effect.samples).assertEqual(2);
      expect(effect.excluded).assertEqual(1);
      expect(effect.meanDrop).assertEqual(2);
    });
  });
}