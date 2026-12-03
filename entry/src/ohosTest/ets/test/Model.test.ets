import { beforeAll, beforeEach, describe, expect, it } from '@ohos/hypium';
import { PredictionService } from '../../../main/ets/prediction/PredictionService';
import { PredictionDao } from '../../../main/ets/db/dao/PredictionDao';
import { createPrediction } from '../../../main/ets/model/factories';
import { ModelService } from '../../../main/ets/claim/ModelService';
import { OtherService } from '../../../main/ets/other/OtherService';
import { CritiqueService } from '../../../main/ets/claim/CritiqueService';
import { insertRow, resetData, rows, testContext, testStore, updateRow } from '../support/DataTestSupport';

export default function modelTest() {
  describe('ModelData', () => {
    let service: PredictionService;
    beforeAll(async () => {
      service = await PredictionService.open(await testContext());
    });
    beforeEach(async () => {
      await resetData();
    });

    it('类型标记单独保存，不改动判断其他字段', 0, async () => {
      const created = await service.create({
        target: '例：自我观察',
        judgment: '例：我在这类情境里会退缩',
        confidence: 50,
        reason: '',
        falsification: '若下次没有退缩则不成立',
        settlementDate: '2026-12-31'
      });
      await service.setTypeLabel(created.id, '例：四字母标签');
      const row = (await rows('prediction')).find((item) => item.id === created.id);
      expect(row !== undefined).assertTrue();
      if (row !== undefined) {
        expect(row.type_label).assertEqual('例：四字母标签');
        expect(row.judgment).assertEqual('例：我在这类情境里会退缩');
        expect(row.confidence).assertEqual(50);
      }
    });

    it('无失效条件的命题不能存为假设', 0, async () => {
      const predictionService = await PredictionService.open(await testContext());
      const now = new Date(2026, 9, 27, 12, 0).getTime();
      let rejected = false;
      try {
        await predictionService.create({
          target: '下周例会',
          judgment: '会推迟到周四',
          confidence: 60,
          reason: '',
          falsification: '',
          settlementDate: '2026-11-03'
        }, now);
      } catch (error) {
        rejected = true;
      }
      expect(rejected).assertTrue();

      const created = await predictionService.create({
        target: '下周例会',
        judgment: '会推迟到周四',
        confidence: 60,
        reason: '',
        falsification: '若按时在周二召开',
        settlementDate: '2026-11-03'
      }, now);
      expect(created.version).assertEqual(1);
      expect(created.falsification).assertEqual('若按时在周二召开');
    });

    it('否决把使用中的模型标为待修订，同一记录不重复', 0, async () => {
      const service = await ModelService.open(await testContext());
      const model = await service.create('例：一个可失效的假设', 1000);
      expect(model.status).assertEqual('active');
      const first = await service.challenge(model.id, 'settlement', 'pred_1', '例：判断未成立', 1100);
      expect(first !== null).assertTrue();
      if (first === null) {
        return;
      }
      const challenged = await service.find(model.id);
      expect(challenged !== null).assertTrue();
      if (challenged === null) {
        return;
      }
      expect(challenged.status).assertEqual('challenged');
      const again = await service.challenge(model.id, 'settlement', 'pred_1', '例：重复', 1200);
      expect(again !== null).assertTrue();
      if (again === null) {
        return;
      }
      expect(again.id).assertEqual(first.id);
      expect((await service.challengesFor(model.id)).length).assertEqual(1);
      await service.challenge(model.id, 'other_reply', 'reply_1', '例：对方回应', 1300);
      await service.challenge(model.id, 'gate', 'gate_1', '例：时间已到', 1400);
      const all = await service.challengesFor(model.id);
      expect(all.length).assertEqual(3);
      expect(all.map((row) => row.source)).assertDeepEquals(['settlement', 'other_reply', 'gate']);
      expect(await service.challenge('mv_missing', 'gate', 'g', '', 1500)).assertNull();
    });

    it('草稿与已停用版本不被否决翻转', 0, async () => {
      const service = await ModelService.open(await testContext());
      const model = await service.create('例：假设', 1000);
      const draft = await service.create('例：草稿', 1100);
      const revised = await service.revise(model.id, draft, 1200);
      expect(revised !== null).assertTrue();
      if (revised === null) {
        return;
      }
      expect(revised.status).assertEqual('draft_revision');
      await service.challenge(revised.id, 'settlement', 'pred_1', '例：说明', 1300);
      const stored = await service.find(revised.id);
      expect(stored !== null).assertTrue();
      if (stored === null) {
        return;
      }
      expect(stored.status).assertEqual('draft_revision');
      expect((await service.challengesFor(revised.id)).length).assertEqual(1);
    });

    it('结算未成立使关联模型进入待修订，证据不足不进入', 0, async () => {
      const models = await ModelService.open(await testContext());
      const model = await models.create('例：一个可失效的假设', 1000);
      const dao = new PredictionDao(await testStore());
      const now = new Date(2026, 9, 27, 12, 0).getTime();
      const miss = createPrediction();
      miss.id = 'pr_miss';
      miss.rootId = 'pr_miss';
      miss.judgment = '例：一条判断';
      miss.settlementDate = '2026-10-27';
      miss.modelId = model.id;
      miss.createdAt = now;
      await dao.insert(miss);
      const predictionService = await PredictionService.open(await testContext());
      await predictionService.settle('pr_miss', '例：实际结果', 'fail', '', now);
      const challenged = await models.find(model.id);
      expect(challenged !== null).assertTrue();
      if (challenged === null) {
        return;
      }
      expect(challenged.status).assertEqual('challenged');
      const challenges = await models.challengesFor(model.id);
      expect(challenges.length).assertEqual(1);
      expect(challenges[0].source).assertEqual('settlement');
      expect(challenges[0].targetId).assertEqual('pr_miss');

      const other = await models.create('例：另一个假设', 2000);
      const unknown = createPrediction();
      unknown.id = 'pr_unknown';
      unknown.rootId = 'pr_unknown';
      unknown.judgment = '例：另一条判断';
      unknown.settlementDate = '2026-10-27';
      unknown.modelId = other.id;
      unknown.createdAt = now;
      await dao.insert(unknown);
      await predictionService.settle('pr_unknown', '例：材料不够', 'insufficient', '', now);
      const stillActive = await models.find(other.id);
      expect(stillActive !== null).assertTrue();
      if (stillActive === null) {
        return;
      }
      expect(stillActive.status).assertEqual('active');
      expect((await models.challengesFor(other.id)).length).assertEqual(0);
    });

    it('对方回应经判断链接削弱旧模型', 0, async () => {
      const models = await ModelService.open(await testContext());
      const model = await models.create('例：关于对方的假设', 1000);
      const dao = new PredictionDao(await testStore());
      const claim = createPrediction();
      claim.id = 'pr_claim';
      claim.rootId = 'pr_claim';
      claim.judgment = '例：一条关于对方的判断';
      claim.modelId = model.id;
      claim.createdAt = 1000;
      await dao.insert(claim);

      const service = await OtherService.open(await testContext());
      const person = await service.create('例：一位同事', 1100);
      await service.addInference(person, 'course', '例：我这一侧的推断', 1200);
      const inference = (await service.inferences(person.id))[0];
      inference.claimId = 'pr_claim';
      await service.answer(inference, '例：对方的回应', 1300);
      const challenged = await models.find(model.id);
      expect(challenged !== null).assertTrue();
      if (challenged === null) {
        return;
      }
      expect(challenged.status).assertEqual('challenged');
      const challenges = await models.challengesFor(model.id);
      expect(challenges.length).assertEqual(1);
      expect(challenges[0].source).assertEqual('other_reply');

      const loose = await service.create('例：另一位', 1400);
      await service.addInference(loose, 'course', '例：无链接的推断', 1500);
      const looseInference = (await service.inferences(loose.id))[0];
      await service.answer(looseInference, '例：回应', 1600);
      expect((await models.challengesFor(model.id)).length).assertEqual(1);
    });

    it('未完成的批判可以保存但不进入修订依据', 0, async () => {
      const service = await CritiqueService.open(await testContext());
      const logic = await service.start('model', 'mv_1', 'logic', 'self', 1000);
      logic.text = '例：第二步不成立';
      const verdict = await service.save(logic);
      expect(verdict.accepted).assertTrue();
      expect((await service.listFor('model', 'mv_1')).length).assertEqual(1);
      expect((await service.groundsFor('model', 'mv_1')).length).assertEqual(0);
      logic.addedVariable = '例：补上的变量';
      await service.save(logic);
      expect((await service.groundsFor('model', 'mv_1')).length).assertEqual(1);

      const prediction = await service.start('claim', 'pr_1', 'prediction', 'external', 1100);
      prediction.ifTrue = '例：成立会看到的';
      const oneSided = await service.save(prediction);
      expect(oneSided.accepted).assertFalse();
      expect((await service.listFor('claim', 'pr_1')).length).assertEqual(1);
      prediction.ifFalse = '例：不成立会看到的';
      await service.save(prediction);
      expect(service.criterionFor(prediction).includes('不成立会看到')).assertTrue();

      const ratio = await service.selfReview();
      expect(ratio.total).assertEqual(2);
      expect(ratio.towardSelf).assertEqual(1);
      expect(ratio.ratio).assertEqual(0.5);
    });

    it('对立材料配额只数阅读材料', 0, async () => {
      for (let i = 0; i < 5; i += 1) {
        await insertRow('experience_material', {
          id: `rd_${i}`,
          event_id: 'ev1',
          kind: 'interpretation',
          text: '例：阅读',
          observed_at: 1000 + i,
          source: 'reading',
          source_stance: 'support',
          deleted: 0,
          level: 'local_only',
          created_at: 1000 + i
        });
      }
      await insertRow('experience_material', {
        id: 'sc_1',
        event_id: 'ev1',
        kind: 'scene',
        text: '例：现场',
        observed_at: 2000,
        source: 'direct',
        source_stance: 'support',
        deleted: 0,
        level: 'local_only',
        created_at: 2000
      });
      const service = await CritiqueService.open(await testContext());
      const NOW = 100000;
      const quota = await service.stanceQuota(NOW);
      expect(quota.readings).assertEqual(5);
      expect(quota.supporting).assertEqual(5);
      expect(quota.allSupporting).assertTrue();
      expect(quota.notice).assertEqual('近 30 天阅读材料全为支持立场，没有对立材料。');
      await updateRow('experience_material', { source_stance: 'challenge' }, 'rd_0');
      const mixed = await service.stanceQuota(NOW);
      expect(mixed.allSupporting).assertFalse();
      expect(mixed.challenging).assertEqual(1);
      const later = NOW + 31 * 86400000;
      const outside = await service.stanceQuota(later);
      expect(outside.readings).assertEqual(0);
      expect(outside.notice).assertEqual('');
      const wide = await service.stanceQuota(later, 60);
      expect(wide.readings).assertEqual(5);
    });

    it('未转换的强主张只作线索，转换后恢复上限', 0, async () => {
      const service = await PredictionService.open(await testContext());
      const now = new Date(2026, 9, 27, 12, 0).getTime();
      const created = await service.create({
        target: '例：关于对方的判断',
        judgment: '例：他一定会耗竭然后断联',
        confidence: 80,
        reason: '',
        falsification: '若三个月内仍正常往来则不成立',
        settlementDate: '2026-12-31'
      }, now);
      await insertRow('evidence_item', {
        id: 'ev_long',
        target_type: 'prediction',
        target_id: created.id,
        source_type: 'time',
        note: '例：长期观察起点',
        effect: 'supports',
        level: 'local_only',
        zone: 0,
        created_at: now
      });
      await insertRow('evidence_item', {
        id: 'ev_long2',
        target_type: 'prediction',
        target_id: created.id,
        source_type: 'time',
        note: '例：长期观察终点',
        effect: 'supports',
        level: 'local_only',
        zone: 0,
        created_at: now + 200 * 86400000
      });
      const before = await service.strength(created.id, 'other_inner', now + 200 * 86400000);
      expect(before !== null).assertTrue();
      if (before === null) {
        return;
      }
      expect(before.value.cap).assertEqual(1);
      expect(before.excludeReasons.some((line) => line.includes('还没有改写成可检验假设'))).assertTrue();

      const conversion = await service.startConversion(created.id, now);
      conversion.observedScope = '例：三条现场';
      conversion.alternative = '例：另一种解释';
      conversion.otherInput = 'not_provided';
      conversion.criterion = '例：若三个月内仍正常往来则不成立';
      conversion.dueAt = '2026-12-31';
      const partial = await service.saveConversion(conversion);
      expect(partial.accepted).assertFalse();
      const draft = await service.conversionFor(created.id);
      expect(draft !== null).assertTrue();
      if (draft === null) {
        return;
      }
      expect(draft.status).assertEqual('draft');
      conversion.reachConfirmed = true;
      expect((await service.saveConversion(conversion)).accepted).assertTrue();
      const converted = await service.conversionFor(created.id);
      expect(converted !== null).assertTrue();
      if (converted === null) {
        return;
      }
      expect(converted.status).assertEqual('converted');
      const after = await service.strength(created.id, 'other_inner', now + 200 * 86400000);
      expect(after !== null).assertTrue();
      if (after === null) {
        return;
      }
      expect(after.value.cap).assertEqual(2);
      const scene = await service.strength(created.id, 'scene_fact', now + 200 * 86400000);
      expect(scene !== null).assertTrue();
      if (scene === null) {
        return;
      }
      expect(scene.value.cap).assertEqual(2);
    });
  });
}