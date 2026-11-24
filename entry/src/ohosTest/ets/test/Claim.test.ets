import { beforeAll, beforeEach, describe, expect, it } from '@ohos/hypium';
import { ClaimService } from '../../../main/ets/claim/ClaimService';
import { ClaimDao } from '../../../main/ets/db/dao/ClaimDao';
import { ClaimEvidenceDao } from '../../../main/ets/db/dao/ClaimEvidenceDao';
import { EvidenceItemDao } from '../../../main/ets/db/dao/EvidenceItemDao';
import { PredictionDao } from '../../../main/ets/db/dao/PredictionDao';
import { Prediction } from '../../../main/ets/model/Prediction';
import { PredictionStatus } from '../../../main/ets/model/PredictionStatus';
import { SecurityLevel } from '../../../main/ets/model/SecurityLevel';
import { count, insertRow, resetData, testContext, testStore } from '../support/DataTestSupport';

function firstPrediction(): Prediction {
  return {
    id: 'pr_1',
    target: '周四的会面',
    judgment: '到周四前对方会回复',
    confidence: 70,
    reason: '过去两周都是当天回复',
    settlementDate: '2026-12-03',
    status: PredictionStatus.PENDING,
    actualResult: '',
    hit: null,
    version: 1,
    rootId: 'pr_1',
    claimScope: 'my_experience',
    downgradeReason: '只有两周记录',
    falsification: '周四当天仍未回复',
    level: SecurityLevel.LOCAL_ONLY,
    createdAt: 1000
  };
}

function revisionPrediction(): Prediction {
  return {
    id: 'pr_2',
    target: '周四的会面',
    judgment: '到周四前对方会回复，最长不超过一天',
    confidence: 70,
    reason: '过去两周都是当天回复',
    settlementDate: '2026-12-03',
    status: PredictionStatus.PENDING,
    actualResult: '',
    hit: null,
    version: 2,
    rootId: 'pr_1',
    claimScope: 'relation_course',
    downgradeReason: '只有两次回复记录',
    falsification: '周四过后满一天仍未回复',
    level: SecurityLevel.LOCAL_ONLY,
    createdAt: 1400
  };
}

function settledPrediction(): Prediction {
  return {
    id: 'pr_3',
    target: '下周的评审',
    judgment: '下周的评审会延期',
    confidence: 60,
    reason: '上次就延了三天',
    settlementDate: '2026-11-27',
    status: PredictionStatus.SETTLED,
    actualResult: '按期举行',
    hit: false,
    version: 1,
    rootId: 'pr_3',
    claimScope: 'scene_fact',
    downgradeReason: '',
    falsification: '按原定日期举行',
    level: SecurityLevel.LOCAL_ONLY,
    createdAt: 1200
  };
}

export default function claimTest() {
  describe('ClaimData', () => {
    let service: ClaimService;

    beforeAll(async () => {
      service = await ClaimService.open(await testContext());
    });

    beforeEach(async () => {
      await resetData();
    });

    it('判断写入读回字段一致', 0, async () => {
      const written = await service.createOrNull('他那样说是在推开我', 1000);
      expect(written === null).assertFalse();
      if (written === null) {
        return;
      }
      expect(await count('claims')).assertEqual(1);
      const read = await service.find(written.id);
      expect(read === null).assertFalse();
      if (read === null) {
        return;
      }
      expect(read.text).assertEqual('他那样说是在推开我');
      expect(read.scope).assertEqual('my_model');
      expect(read.downgradeReason).assertEqual('');
      expect(read.modelId).assertEqual('');
      expect(read.status).assertEqual('open');
      expect(read.level).assertEqual('local_only');
      expect(read.createdAt).assertEqual(1000);
      expect(read.probabilityValue).assertNull();
    });

    it('降级理由随判断一起读回', 0, async () => {
      const written = await service.createOrNull('他那样说是在推开我', 1000);
      expect(written === null).assertFalse();
      if (written === null) {
        return;
      }
      written.downgradeReason = '只有一次对话记录';
      written.scope = 'other_inner';
      written.modelId = 'mv_1';
      expect(await service.save(written)).assertEqual(1);
      const read = await service.find(written.id);
      expect(read === null).assertFalse();
      if (read === null) {
        return;
      }
      expect(read.downgradeReason).assertEqual('只有一次对话记录');
      expect(read.scope).assertEqual('other_inner');
      expect(read.modelId).assertEqual('mv_1');
    });

    it('判断按模型 id 查得到', 0, async () => {
      const first = await service.createOrNull('同一条模型下的第一个判断', 1000);
      const second = await service.createOrNull('同一条模型下的第二个判断', 1100);
      const other = await service.createOrNull('另一条模型下的判断', 1200);
      expect(first === null || second === null || other === null).assertFalse();
      if (first === null || second === null || other === null) {
        return;
      }
      first.modelId = 'mv_1';
      second.modelId = 'mv_1';
      other.modelId = 'mv_2';
      await service.save(first);
      await service.save(second);
      await service.save(other);
      expect((await service.listByModel('mv_1')).length).assertEqual(2);
      expect((await service.listByModel('mv_2')).length).assertEqual(1);
      expect((await service.listByModel('mv_missing')).length).assertEqual(0);
    });

    it('空库无判断可投影', 0, async () => {
      expect(await service.projectPredictions()).assertEqual(0);
      expect(await count('claims')).assertEqual(0);
      expect(await count('claim_evidence')).assertEqual(0);
    });

    it('只有旧四步复盘时不新增判断', 0, async () => {
      await insertRow('review_result', {
        id: 'rv_1',
        period: 'week',
        range_label: '2026-11-16 ~ 2026-11-22',
        facts: '现场',
        interpretation: '模型',
        contradiction: '矛盾',
        next_action: '',
        anchor_ids: '[]',
        level: 'local_only',
        payload: '',
        created_at: 1000
      });
      expect(await service.projectPredictions()).assertEqual(0);
      expect(await count('claims')).assertEqual(0);
    });

    it('旧预测按确定映射成为判断且重跑不重复', 0, async () => {
      const dao = new PredictionDao(await testStore());
      await dao.insert(firstPrediction());
      await dao.insert(revisionPrediction());
      await dao.insert(settledPrediction());
      const evidenceDao = new EvidenceItemDao(await testStore());
      await evidenceDao.insert({
        id: 'ev_1',
        targetType: 'prediction',
        targetId: 'pr_2',
        sourceType: 'practice',
        note: '上周的回复间隔是一天',
        effect: 'supports',
        level: SecurityLevel.LOCAL_ONLY,
        zone: 0,
        createdAt: 1500
      });
      await evidenceDao.insert({
        id: 'ev_old',
        targetType: 'prediction',
        targetId: 'pr_1',
        sourceType: 'book',
        note: '依恋理论的一段话',
        effect: 'unclear',
        level: SecurityLevel.LOCAL_ONLY,
        zone: 0,
        createdAt: 900
      });

      expect(await service.projectPredictions()).assertEqual(2);
      expect(await count('claims')).assertEqual(2);
      expect(await count('claim_evidence')).assertEqual(1);

      const claimDao = new ClaimDao(await testStore());
      const chain = await claimDao.queryByOrigin('pr_2');
      expect(chain === null).assertFalse();
      if (chain === null) {
        return;
      }
      expect(chain.text).assertEqual('到周四前对方会回复，最长不超过一天');
      expect(chain.scope).assertEqual('relation_course');
      expect(chain.downgradeReason).assertEqual('只有两次回复记录');
      expect(chain.testable).assertTrue();
      expect(chain.criterion).assertEqual('周四过后满一天仍未回复');
      expect(chain.status).assertEqual('open');
      expect(chain.version).assertEqual(2);
      expect(chain.dueAt).assertEqual('2026-12-03');

      const settled = await claimDao.queryByOrigin('pr_3');
      expect(settled === null).assertFalse();
      if (settled !== null) {
        expect(settled.status).assertEqual('settled');
        expect(settled.scope).assertEqual('scene_fact');
        expect(settled.testable).assertTrue();
      }

      expect((await new ClaimEvidenceDao(await testStore()).evidenceIdsFor(chain.id)).length)
        .assertEqual(1);

      const legacy = await dao.queryById('pr_3');
      expect(legacy === null).assertFalse();
      if (legacy !== null) {
        expect(legacy.status).assertEqual(PredictionStatus.SETTLED);
        expect(legacy.hit).assertFalse();
      }
      expect(await count('prediction')).assertEqual(3);

      expect(await service.projectPredictions()).assertEqual(0);
      expect(await count('claims')).assertEqual(2);
    });

    it('省察里写的判断材料按判断读回', 0, async () => {
      const written = await service.createOrNull('他这样做是因为不在乎我', 1000);
      expect(written === null).assertFalse();
      if (written === null) {
        return;
      }
      const evidenceDao = new EvidenceItemDao(await testStore());
      await evidenceDao.insert({
        id: 'ev_book_1',
        targetType: 'claim',
        targetId: written.id,
        sourceType: 'book',
        note: '一本书里的依恋理论',
        effect: 'supports',
        level: SecurityLevel.LOCAL_ONLY,
        zone: 0,
        createdAt: 1100
      });
      const rows = await service.evidenceFor(written.id);
      expect(rows.length).assertEqual(1);
      expect(rows[0].sourceType).assertEqual('book');
      expect(rows[0].targetId).assertEqual(written.id);
    });

    it('链接行与直写行合并读回且不重复', 0, async () => {
      const dao = new PredictionDao(await testStore());
      const base = firstPrediction();
      base.id = 'pr_9';
      base.rootId = 'pr_9';
      base.judgment = '例：会延期';
      base.createdAt = 800;
      await dao.insert(base);
      const evidenceDao = new EvidenceItemDao(await testStore());
      await evidenceDao.insert({
        id: 'ev_9',
        targetType: 'prediction',
        targetId: 'pr_9',
        sourceType: 'practice',
        note: '上次的记录',
        effect: 'supports',
        level: SecurityLevel.LOCAL_ONLY,
        zone: 0,
        createdAt: 850
      });
      expect(await service.projectPredictions()).assertEqual(1);
      const claimDao = new ClaimDao(await testStore());
      const projected = await claimDao.queryByOrigin('pr_9');
      expect(projected === null).assertFalse();
      if (projected === null) {
        return;
      }
      // One row through the link table, one written directly against the claim.
      await evidenceDao.insert({
        id: 'ev_direct',
        targetType: 'claim',
        targetId: projected.id,
        sourceType: 'book',
        note: '例：一段理论',
        effect: 'unclear',
        level: SecurityLevel.LOCAL_ONLY,
        zone: 0,
        createdAt: 1300
      });
      const rows = await service.evidenceFor(projected.id);
      expect(rows.length).assertEqual(2);
      expect(rows[0].id).assertEqual('ev_9');
      expect(rows[1].id).assertEqual('ev_direct');
      // The link row keeps its prediction target; the merge reads both kinds.
      await service.attachEvidence(projected.id, 'ev_direct', SecurityLevel.LOCAL_ONLY, 1400);
      expect((await service.evidenceFor(projected.id)).length).assertEqual(2);
    });
  });
}
