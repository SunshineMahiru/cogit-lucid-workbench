import { beforeEach, describe, expect, it } from '@ohos/hypium';
import { RelationService } from '../../../main/ets/relation/RelationService';
import { PlanService } from '../../../main/ets/plan/PlanService';
import { QuickNoteService } from '../../../main/ets/note/QuickNoteService';
import { createFreeformNoteDraft } from '../../../main/ets/note/NoteDraftFactory';
import { ReviewService } from '../../../main/ets/review/ReviewService';
import { ReviewPeriod } from '../../../main/ets/model/ReviewPeriod';
import { ReviewMaterialDao } from '../../../main/ets/db/dao/ReviewMaterialDao';
import { OtherService } from '../../../main/ets/other/OtherService';
import { migrateRelationsToOthers } from '../../../main/ets/other/OtherMigration';
import { CostService } from '../../../main/ets/cost/CostService';
import { ModelService } from '../../../main/ets/claim/ModelService';
import { PlanLinkModule } from '../../../main/ets/model/PlanLinkModule';
import { SecurityLevel } from '../../../main/ets/model/SecurityLevel';
import { count, insertRow, resetData, rows, testContext, testStore, updateRow } from '../support/DataTestSupport';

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
      await planService.replaceLinksByTarget(PlanLinkModule.NOTE, 'ev_1', [{
        id: 'lk_a', planId: plan.id, nodeId: node.id, module: PlanLinkModule.NOTE,
        targetId: 'ev_1', label: '一条速记', createdAt: 1
      }]);
      expect((await rows('plan_link')).length).assertEqual(1);
      await planService.replaceLinksByTarget(PlanLinkModule.NOTE, 'ev_1', [{
        id: 'lk_b', planId: plan.id, nodeId: node.id, module: PlanLinkModule.NOTE,
        targetId: 'ev_1', label: '一条速记', createdAt: 2
      }]);
      expect((await rows('plan_link')).length).assertEqual(1);
      expect((await rows('plan_link'))[0].id).assertEqual('lk_b');
      const links = await planService.listLinksByTarget(PlanLinkModule.NOTE, 'ev_1');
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
        detail.forbidAnalysis, SecurityLevel.SEALED, detail.notes, detail.correction);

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

    it('旧关系按来源确定分流，第二次运行不重复', 0, async () => {
      await insertRow('relation', {
        id: 'rel_old',
        name: '例：一位旧联系人',
        trust_level: 'sincere',
        interaction_log: '[{"timestamp":100,"content":"例：对方说过的话","source":"stated","citation":"quote","allowContext":true},' +
          '{"timestamp":200,"content":"例：我的观察","source":"observation"},' +
          '{"timestamp":300,"content":"例：共同做过的事","source":"joint"},' +
          '{"timestamp":400,"content":"例：不出本机的一句","source":"stated","citation":"hidden","allowContext":true}]',
        raw_material_test: 0,
        forbid_analysis: 1,
        level: 'local_only',
        deleted: 0,
        correction: '例：对方的纠正',
        correction_at: 500,
        notes: ''
      });
      expect(await migrateRelationsToOthers(await testStore())).assertEqual(1);
      const others = await rows('other');
      expect(others.length).assertEqual(1);
      expect(others[0].id).assertEqual('other_rel_old');
      expect(others[0].disclosure).assertEqual('sincere');
      expect(others[0].no_inference_zones).assertEqual('motive,personality,course,health,family');
      const voices = await rows('other_voice');
      const inferences = await rows('my_inference');
      expect(voices.length).assertEqual(3);
      expect(inferences.length).assertEqual(2);
      expect(inferences.map((row) => row.origin)).assertDeepEquals(['observation', 'joint']);
      expect(inferences.map((row) => row.zone)).assertDeepEquals(['', '']);
      const hidden = voices.find((row) => row.id === 'voice_rel_old_3');
      expect(hidden !== undefined).assertTrue();
      if (hidden === undefined) {
        return;
      }
      expect(hidden.allow_context).assertEqual(0);
      const quoted = voices.find((row) => row.id === 'voice_rel_old_0');
      expect(quoted !== undefined).assertTrue();
      if (quoted === undefined) {
        return;
      }
      expect(quoted.allow_context).assertEqual(1);
      expect(voices.some((row) => row.id === 'voice_rel_old_correction')).assertTrue();
      expect((await rows('relation')).length).assertEqual(1);
      expect(await migrateRelationsToOthers(await testStore())).assertEqual(0);
      expect((await rows('other_voice')).length).assertEqual(3);
      expect((await rows('my_inference')).length).assertEqual(2);
    });

    it('回看日到期只列出，不推送', 0, async () => {
      const service = await OtherService.open(await testContext());
      const other = await service.create('例：一位同事', 1000);
      other.lookBackAt = 5000;
      await service.save(other);
      expect((await service.dueLookBacks(4000)).length).assertEqual(0);
      expect((await service.dueLookBacks(5000)).length).assertEqual(1);
      const untouched = await service.create('例：未设回看日', 2000);
      expect(untouched.lookBackAt).assertEqual(0);
      expect((await service.dueLookBacks(99999)).length).assertEqual(1);
    });

    it('待回应计数排除封存行', 0, async () => {
      const service = await OtherService.open(await testContext());
      const other = await service.create('例：一位同事', 1000);
      await service.addInference(other, 'course', '例：第一条', 1100);
      await service.addInference(other, 'course', '例：第二条', 1200);
      const inferences = await service.inferences(other.id);
      await service.markAwaiting(inferences[0], true);
      await service.markAwaiting(inferences[1], true);
      expect(await service.awaitingReplyCount()).assertEqual(2);
      await service.answer(inferences[0], '例：对方的回应', 1300);
      expect(await service.awaitingReplyCount()).assertEqual(1);
      await updateRow('my_inference', { level: 'sealed' }, inferences[1].id);
      expect(await service.awaitingReplyCount()).assertEqual(0);
    });

    it('共同实践存盘，参与方式来源未标注不能保存', 0, async () => {
      const service = await OtherService.open(await testContext());
      const person = await service.create('例：一位同事', 1000);
      const practice = await service.startJoint(person.id, '例：一起做一件事', 1100);
      practice.participationMode = '例：对方可接受的方式';
      practice.myInput = '例：我投入的部分';
      const noSource = await service.saveJoint(practice);
      expect(noSource.accepted).assertFalse();
      expect((await rows('joint_practice'))[0].mode_source).assertEqual('');
      practice.modeSource = 'jointly_agreed';
      practice.outcome = '例：实际结果';
      expect((await service.saveJoint(practice)).accepted).assertTrue();
      const stored = (await service.joints(person.id))[0];
      expect(stored.modeSource).assertEqual('jointly_agreed');
      expect(stored.otherInput).assertEqual('');
      const evidence = await service.jointEvidence(person.id);
      expect(evidence.length).assertEqual(1);
      expect(evidence[0].source).assertEqual('other');
      const second = await service.startJoint(person.id, '例：另一件事', 1200);
      second.participationMode = '例：方式';
      second.modeSource = 'stated';
      second.myInput = '例：投入';
      await service.saveJoint(second);
      expect((await service.jointEvidence(person.id)).length).assertEqual(1);
    });

    it('共同实践双方代价进同一个账本，重复保存不翻倍', 0, async () => {
      const service = await OtherService.open(await testContext());
      const person = await service.create('例：一位同事', 1000);
      const practice = await service.startJoint(person.id, '例：一起做一件事', 1100);
      practice.participationMode = '例：方式';
      practice.modeSource = 'stated';
      practice.myInput = '例：投入';
      practice.myCost = '例：我付出的代价';
      practice.otherCost = '例：对方付出的代价';
      await service.saveJoint(practice);
      const costRows = await rows('cost_note');
      expect(costRows.length).assertEqual(2);
      expect(costRows.map((row) => row.bearer).sort()).assertDeepEquals(['me', 'other']);
      expect(costRows[0].joint_id).assertEqual(practice.id);
      expect(costRows[0].review_id).assertEqual('');
      expect(costRows[0].dimension).assertEqual('relationship');
      expect(costRows[0].magnitude).assertNull();

      practice.myCost = '例：改写后的代价';
      await service.saveJoint(practice);
      expect((await rows('cost_note')).length).assertEqual(2);
      const mine = (await rows('cost_note')).find((row) => row.bearer === 'me');
      expect(mine !== undefined).assertTrue();
      if (mine === undefined) {
        return;
      }
      expect(mine.text).assertEqual('例：改写后的代价');

      practice.otherCost = '';
      await service.saveJoint(practice);
      expect((await rows('cost_note')).length).assertEqual(1);

      const costs = await CostService.open(await testContext());
      const report = await costs.report();
      expect(report.flow.value.me).assertEqual(1);
      expect(report.flow.value.other).assertEqual(0);
    });

    it('关系抽象须并置两条现场，取用后成草稿修订', 0, async () => {
      const service = await ModelService.open(await testContext());
      const model = await service.create('例：一个可失效的假设', 1000);
      const one = await service.addAbstraction(['s1'], '例：重复出现的关系', model.id, 1100);
      expect(one.accepted).assertFalse();
      expect(one.reason.includes('至少并置两条')).assertTrue();
      const same = await service.addAbstraction(['s1', 's1'], '例：关系', model.id, 1100);
      expect(same.accepted).assertFalse();
      const noText = await service.addAbstraction(['s1', 's2'], '  ', model.id, 1100);
      expect(noText.accepted).assertFalse();
      expect(noText.reason.includes('应用不替你抽取')).assertTrue();
      const noModel = await service.addAbstraction(['s1', 's2'], '例：关系', '', 1100);
      expect(noModel.accepted).assertFalse();
      expect((await service.addAbstraction(['s1', 's2'], '例：重复出现的关系', model.id, 1200)).accepted)
        .assertTrue();
      const candidates = await service.abstractionsFor(model.id);
      expect(candidates.length).assertEqual(1);
      expect(candidates[0].status).assertEqual('candidate');
      expect(candidates[0].sceneIds).assertDeepEquals(['s1', 's2']);

      const revised = await service.promoteAbstraction(candidates[0].id, 1300);
      expect(revised !== null).assertTrue();
      if (revised === null) {
        return;
      }
      expect(revised.status).assertEqual('draft_revision');
      expect(revised.variables.length).assertEqual(1);
      expect(revised.variables[0].statement).assertEqual('例：重复出现的关系');
      const after = await service.abstractionsFor(model.id);
      expect(after[0].status).assertEqual('promoted');
      expect(after[0].promotedTo).assertEqual(revised.id);
      expect(await service.promoteAbstraction(candidates[0].id, 1400)).assertNull();
    });
  });
}