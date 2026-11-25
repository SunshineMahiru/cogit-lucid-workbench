import { beforeAll, beforeEach, describe, expect, it } from '@ohos/hypium';
import { ReviewService } from '../../../main/ets/review/ReviewService';
import { ReviewPeriod } from '../../../main/ets/model/ReviewPeriod';
import { ReviewResultDao } from '../../../main/ets/db/dao/ReviewResultDao';
import { EvidenceItemDao } from '../../../main/ets/db/dao/EvidenceItemDao';
import { CostNoteDao } from '../../../main/ets/db/dao/CostNoteDao';
import { AnchorService } from '../../../main/ets/anchor/AnchorService';
import { QuickNoteService } from '../../../main/ets/note/QuickNoteService';
import { createFreeformNoteDraft } from '../../../main/ets/note/NoteDraftFactory';
import { SecurityLevel } from '../../../main/ets/model/SecurityLevel';
import {
  insertRow, resetData, rows, testContext, testStore, updateRow
} from '../support/DataTestSupport';

interface StoredReviewPayload {
  materialIds: string[];
  decisionIds: string[];
  scene: string;
  revision: string;
}

export default function reviewTest() {
  describe('ReviewData', () => {
    let service: ReviewService;
    beforeAll(async () => {
      service = await ReviewService.open(await testContext());
    });
    beforeEach(async () => {
      await resetData();
    });

    it('复盘保存后可查历史与锚点对照', 0, async () => {
      const anchorService = await AnchorService.open(await testContext());
      await anchorService.seedDemoAnchors();
      const anchors = await anchorService.list();

      const id = await service.save(ReviewPeriod.WEEK, {
        facts: '本周有三天晚睡',
        interpretation: '最近状态差',
        contradiction: '解释没有引用具体日期',
        action: '十点后不安排任务',
        anchorIds: [anchors[1].id]
      }, '10-21 ~ 10-27');

      const history = await service.history();
      expect(history.length).assertEqual(1);
      expect(history[0].id).assertEqual(id);
      expect(history[0].anchorCount).assertEqual(1);
      expect(history[0].periodLabel).assertEqual('周复盘');

      const detail = await service.find(id);
      expect(detail !== null).assertTrue();
      if (detail === null) {
        return;
      }
      expect(detail.anchors.length).assertEqual(1);
      expect(detail.anchors[0].id).assertEqual(anchors[1].id);
      expect(await service.find('missing')).assertNull();
    });

    it('复盘保存时按引用材料写下快照', 0, async () => {
      const noteService = await QuickNoteService.open(await testContext());
      const noteDraft = createFreeformNoteDraft();
      noteDraft.content = 'MARKER_SNAPSHOT_TEXT';
      noteDraft.materials = [
        { kind: 'scene', text: 'MARKER_SNAPSHOT_TEXT', source: 'reading', form: 'dialogue' }
      ];
      await noteService.save(noteDraft);
      const materialId = (await rows('experience_material'))[0].id as string;

      const reviewId = await service.save(ReviewPeriod.WEEK, {
        facts: '本周有三天晚睡',
        interpretation: '',
        contradiction: '',
        action: '',
        materialIds: [materialId],
        anchorIds: []
      }, '11-09 ~ 11-15');

      const stored = await rows('review_material');
      expect(stored.length).assertEqual(1);
      expect(stored[0].review_id).assertEqual(reviewId);
      expect(stored[0].material_id).assertEqual(materialId);
      expect(stored[0].text_snapshot).assertEqual('MARKER_SNAPSHOT_TEXT');
      expect(stored[0].source_snapshot).assertEqual('reading');
      expect(stored[0].snapshot_missing).assertEqual(0);

      const snapshots = await service.materials(reviewId);
      expect(snapshots.length).assertEqual(1);
      expect(snapshots[0].textSnapshot).assertEqual('MARKER_SNAPSHOT_TEXT');
      expect(snapshots[0].sourceSnapshot).assertEqual('reading');
    });

    it('复盘保存时按证据草稿写入证据行', 0, async () => {
      const reviewId = await service.save(ReviewPeriod.WEEK, {
        facts: '',
        interpretation: '',
        contradiction: '',
        action: '',
        payload: {
          scene: '只写了现场',
          model: '',
          relation: '',
          evidence: '',
          cost: '',
          revision: '',
          evidenceDrafts: [
            { sourceType: 'practice', note: 'MARKER_EVIDENCE_ONE', effect: 'supports' },
            { sourceType: 'book', note: 'MARKER_EVIDENCE_TWO', effect: 'challenges' }
          ]
        },
        anchorIds: []
      }, '11-09 ~ 11-15');

      const stored = await rows('evidence_item');
      expect(stored.length).assertEqual(2);
      expect(stored[0].target_type).assertEqual('review');
      expect(stored[0].target_id).assertEqual(reviewId);
      expect(stored[0].zone).assertEqual(4);
      expect(stored[0].level).assertEqual(SecurityLevel.LOCAL_ONLY);

      const dao = new EvidenceItemDao(await testStore());
      const items = await dao.queryByTarget('review', reviewId);
      expect(items.length).assertEqual(2);
      expect(items.map((item) => item.note))
        .assertDeepEquals(['MARKER_EVIDENCE_ONE', 'MARKER_EVIDENCE_TWO']);
      expect(items.map((item) => item.zone)).assertDeepEquals([4, 4]);
    });

    it('复盘保存时按成本草稿写入成本行', 0, async () => {
      const reviewId = await service.save(ReviewPeriod.WEEK, {
        facts: '',
        interpretation: '',
        contradiction: '',
        action: '',
        payload: {
          scene: '只写了现场',
          model: '',
          relation: '',
          evidence: '',
          cost: '',
          revision: '',
          costDrafts: [
            { dimension: 'time', text: 'MARKER_COST_TIME', bearable: true },
            { dimension: 'body', text: 'MARKER_COST_BODY', bearable: false }
          ]
        },
        anchorIds: []
      }, '11-09 ~ 11-15');

      const stored = await rows('cost_note');
      expect(stored.length).assertEqual(2);
      expect(stored[0].review_id).assertEqual(reviewId);
      expect(stored[0].bearable).assertEqual(1);
      expect(stored[1].bearable).assertEqual(0);

      const notes = await service.costs(reviewId);
      expect(notes.map((note) => note.dimension)).assertDeepEquals(['time', 'body']);
      expect(notes.map((note) => note.text))
        .assertDeepEquals(['MARKER_COST_TIME', 'MARKER_COST_BODY']);
      expect(notes.map((note) => note.bearable)).assertDeepEquals([true, false]);
    });

    it('复盘保存时按决定引用写入关联行且重复 id 只写一条', 0, async () => {
      const reviewId = await service.save(ReviewPeriod.WEEK, {
        facts: '',
        interpretation: '',
        contradiction: '',
        action: '',
        payload: {
          scene: '只写了现场',
          model: '',
          relation: '',
          evidence: '',
          cost: '',
          revision: '',
          decisionIds: ['dc_1', 'dc_2', 'dc_1']
        },
        anchorIds: []
      }, '11-09 ~ 11-15');

      const stored = await rows('review_decision');
      expect(stored.length).assertEqual(2);
      expect(stored[0].review_id).assertEqual(reviewId);
      expect(stored.map((row) => row.decision_id)).assertDeepEquals(['dc_1', 'dc_2']);

      const ids = await service.decisions(reviewId);
      expect(ids).assertDeepEquals(['dc_1', 'dc_2']);
    });

    it('复盘保存把引用编号写进关联表并从 payload 清空', 0, async () => {
      const noteDraft = createFreeformNoteDraft();
      noteDraft.content = 'MARKER_LINK_ONE';
      noteDraft.materials = [
        { kind: 'scene', text: 'MARKER_LINK_ONE', source: 'reading' },
        { kind: 'scene', text: 'MARKER_LINK_TWO', source: 'exercise' }
      ];
      const noteService = await QuickNoteService.open(await testContext());
      await noteService.save(noteDraft);
      const materialIds = (await rows('experience_material')).map((row) => row.id as string);
      expect(materialIds.length).assertEqual(2);

      const reviewId = await service.save(ReviewPeriod.WEEK, {
        facts: '',
        interpretation: '',
        contradiction: '',
        action: '',
        materialIds: materialIds,
        payload: {
          scene: '只写了现场',
          model: '',
          relation: '',
          evidence: '',
          cost: '',
          revision: '',
          decisionIds: ['dc_1', 'dc_2']
        },
        anchorIds: []
      }, '11-09 ~ 11-15');

      const stored = JSON.parse((await rows('review_result'))[0].payload as string) as StoredReviewPayload;
      expect(stored.materialIds).assertDeepEquals([]);
      expect(stored.decisionIds).assertDeepEquals([]);
      expect((await rows('review_material')).length).assertEqual(2);
      expect((await rows('review_decision')).length).assertEqual(2);

      const snapshots = await service.materials(reviewId);
      expect(snapshots.map((row) => row.materialId).sort())
        .assertDeepEquals(materialIds.slice().sort());
      expect(await service.decisions(reviewId)).assertDeepEquals(['dc_1', 'dc_2']);
    });

    it('旧复盘只有 payload 决定引用时 decisions 回退读取', 0, async () => {
      await insertRow('review_result', {
        id: 'rv_legacy_decision',
        period: 'week',
        range_label: '',
        facts: '',
        interpretation: '',
        contradiction: '',
        next_action: '',
        anchor_ids: '[]',
        level: 'local_only',
        payload: JSON.stringify({ decisionIds: ['dc_legacy_1', 'dc_legacy_2'] }),
        created_at: 1000
      });

      const ids = await service.decisions('rv_legacy_decision');
      expect(ids).assertDeepEquals(['dc_legacy_1', 'dc_legacy_2']);
    });

    it('按决定筛选只返回引用过它的复盘', 0, async () => {
      const cited = async (decisionIds: string[], rangeLabel: string): Promise<string> => {
        return service.save(ReviewPeriod.WEEK, {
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
            decisionIds: decisionIds
          },
          anchorIds: []
        }, rangeLabel);
      };

      const firstId = await cited(['dc_1'], '11-02 ~ 11-08');
      const secondId = await cited(['dc_1'], '11-09 ~ 11-15');
      const otherId = await cited(['dc_2'], '11-16 ~ 11-22');
      await updateRow('review_result', { created_at: 1000 }, firstId);
      await updateRow('review_result', { created_at: 2000 }, secondId);
      await updateRow('review_result', { created_at: 3000 }, otherId);

      const matched = await service.historyByDecision('dc_1');
      expect(matched.map((item) => item.id)).assertDeepEquals([secondId, firstId]);
      expect(matched.some((item) => item.id === otherId)).assertFalse();
      expect((await service.historyByDecision('dc_2')).map((item) => item.id))
        .assertDeepEquals([otherId]);
      expect(await service.historyByDecision('')).assertDeepEquals([]);
      expect(await service.historyByDecision('dc_missing')).assertDeepEquals([]);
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

    it('删除被引用的速记后快照清空正文并标记缺失', 0, async () => {
      const noteService = await QuickNoteService.open(await testContext());
      const noteDraft = createFreeformNoteDraft();
      noteDraft.content = 'MARKER_SNAPSHOT_GONE';
      const saved = await noteService.save(noteDraft);
      const materialId = (await rows('experience_material'))[0].id as string;

      const reviewId = await service.save(ReviewPeriod.WEEK, {
        facts: '本周有三天晚睡',
        interpretation: '',
        contradiction: '',
        action: '',
        materialIds: [materialId],
        anchorIds: []
      }, '11-09 ~ 11-15');
      expect((await rows('review_material'))[0].text_snapshot).assertEqual('MARKER_SNAPSHOT_GONE');

      await noteService.delete(saved.eventId);
      await noteService.purgeNow(saved.eventId);

      const row = (await rows('review_material'))[0];
      expect(row.text_snapshot).assertEqual('');
      expect(row.source_snapshot).assertEqual('');
      expect(row.snapshot_missing).assertEqual(1);
      const snapshots = await service.materials(reviewId);
      expect(snapshots.length).assertEqual(1);
      expect(snapshots[0].textSnapshot).assertEqual('');
      expect(snapshots[0].snapshotMissing).assertTrue();
    });

    it('六区有内容时旧四列按六区回填，草稿里的旧行动不进入记录', 0, async () => {
      const id = await service.save(ReviewPeriod.WEEK, {
        facts: '',
        interpretation: '',
        contradiction: '',
        action: '上次草稿留下的行动',
        payload: {
          scene: '只写了现场',
          model: '',
          relation: '',
          evidence: '',
          cost: '',
          revision: ''
        },
        anchorIds: []
      }, '11-09 ~ 11-15');

      const detail = await service.find(id);
      expect(detail !== null).assertTrue();
      if (detail === null) {
        return;
      }
      expect(detail.facts).assertEqual('只写了现场');
      expect(detail.action).assertEqual('');
      const stored = JSON.parse((await rows('review_result'))[0].payload as string) as StoredReviewPayload;
      expect(stored.scene).assertEqual('只写了现场');
      expect(stored.revision).assertEqual('');
    });

    it('复盘保存时同事务写入主决定', 0, async () => {
      const reviewId = await service.save(ReviewPeriod.WEEK, {
        facts: '',
        interpretation: '',
        contradiction: '',
        action: '',
        payload: {
          scene: '只写了现场',
          model: '',
          relation: '',
          evidence: '',
          cost: '',
          revision: '',
          depth: 'deep',
          timeBudget: 30,
          decisionDraft: {
            type: 'switch',
            reason: '换一种做法',
            action: '先试一周',
            commitment: '每天记录',
            relationId: '',
            planItemId: '',
            outcome: '',
            reviewAt: '2026-11-20'
          }
        },
        anchorIds: []
      }, '11-16 ~ 11-22');

      const decisionRows = await rows('decision_record');
      expect(decisionRows.length).assertEqual(1);
      expect(decisionRows[0].review_id).assertEqual(reviewId);
      expect(decisionRows[0].id).assertEqual(`${reviewId}_decision`);
      expect(decisionRows[0].type).assertEqual('switch');
      expect(decisionRows[0].reason).assertEqual('换一种做法');
      expect(decisionRows[0].action).assertEqual('先试一周');
      expect(decisionRows[0].commitment).assertEqual('每天记录');
      expect(decisionRows[0].review_at).assertEqual('2026-11-20');
      expect(decisionRows[0].level).assertEqual('local_only');
      expect(decisionRows[0].depth).assertEqual('deep');
      expect(decisionRows[0].time_budget).assertEqual(30);

      const read = await service.reviewDecision(reviewId);
      expect(read !== null).assertTrue();
      if (read === null) {
        return;
      }
      expect(read.type).assertEqual('switch');
      expect(read.planItemId).assertEqual('');
      expect(read.depth).assertEqual('deep');
      expect(read.timeBudget).assertEqual(30);
    });

    it('决定写入后成本失败时整笔复盘回滚', 0, async () => {
      const store = await testStore();
      await store.executeSql(
        `CREATE TRIGGER mig_b06_fail_cost BEFORE INSERT ON cost_note ` +
        `BEGIN SELECT RAISE(ABORT, 'insert failed: cost_note'); END`);
      let failed = false;
      try {
        try {
          await service.save(ReviewPeriod.WEEK, {
            facts: '',
            interpretation: '',
            contradiction: '',
            action: '',
            payload: {
              scene: '只写了现场',
              model: '',
              relation: '',
              evidence: '',
              cost: '',
              revision: '',
              decisionDraft: {
                type: 'continue',
                reason: '继续观察',
                action: '',
                commitment: '',
                relationId: '',
                planItemId: '',
                outcome: '',
                reviewAt: ''
              },
              costDrafts: [
                { dimension: 'time', text: '代价', bearable: true }
              ]
            },
            anchorIds: []
          }, '11-16 ~ 11-22');
        } catch (error) {
          failed = true;
        }
      } finally {
        await store.executeSql('DROP TRIGGER IF EXISTS mig_b06_fail_cost');
      }
      expect(failed).assertTrue();
      expect((await rows('decision_record')).length).assertEqual(0);
      expect((await rows('review_result')).length).assertEqual(0);
      expect((await rows('review_decision')).length).assertEqual(0);
      expect((await rows('cost_note')).length).assertEqual(0);
    });

    it('成本 DAO 读取旧维度时归一为其他', 0, async () => {
      await insertRow('cost_note', {
        id: 'cn_old',
        review_id: 'rv_cost',
        dimension: 'attention',
        text: '旧维度',
        bearable: 1,
        created_at: 1
      });
      const dao = new CostNoteDao(await testStore());
      const costRows = await dao.queryByReview('rv_cost');
      expect(costRows.length).assertEqual(1);
      expect(costRows[0].dimension).assertEqual('other');
    });

    it('复盘材料包含状态与关系候选', 0, async () => {
      await insertRow('status_record', {
        id: 'st_1',
        date: '2026-11-15',
        sleep_hours: 7,
        exercise_count: 1,
        alert_count: 0,
        note: '状态备注',
        body_signals: '肩颈紧',
        function_state: '能写两行',
        emotion: '',
        environment: '',
        capacity: '',
        function_gain: '',
        cost_paid: '晚上疲惫',
        unknown_readings: '',
        corrected_at: 0,
        revisions: '',
        level: 'local_only',
        deleted: 0
      });
      await insertRow('relation', {
        id: 'rl_1',
        name: '同事',
        trust_level: 'friendly',
        interaction_log: '[{"timestamp":1000,"content":"他说下周三有空","source":"stated","citation":"hidden","allowContext":false}]',
        raw_material_test: 0,
        forbid_analysis: 0,
        correction: '',
        correction_at: 0,
        level: 'local_only',
        deleted: 0,
        notes: ''
      });
      const items = await service.recentMaterials(20);
      const status = items.find((item) => item.id === 'status:st_1');
      const relation = items.find((item) => item.id === 'relation:rl_1');
      expect(status !== undefined).assertTrue();
      if (status === undefined) {
        return;
      }
      expect(status.source).assertEqual('direct');
      expect(status.text.includes('能写两行')).assertTrue();
      expect(relation !== undefined).assertTrue();
      if (relation === undefined) {
        return;
      }
      expect(relation.source).assertEqual('interaction');
      expect(relation.interactionSource).assertEqual('stated');
      expect(relation.text).assertEqual('他说下周三有空');
    });

    it('封存关系不进入材料候选', 0, async () => {
      await insertRow('relation', {
        id: 'rl_sealed',
        name: '封存关系',
        trust_level: 'friendly',
        interaction_log: '[]',
        raw_material_test: 0,
        forbid_analysis: 0,
        correction: '',
        correction_at: 0,
        level: 'sealed',
        deleted: 0,
        notes: ''
      });
      const items = await service.recentMaterials(20);
      expect(items.some((item) => item.id === 'relation:rl_sealed')).assertFalse();
    });

    it('引用状态与关系后写入快照', 0, async () => {
      await insertRow('status_record', {
        id: 'st_snap',
        date: '2026-11-15',
        sleep_hours: 7,
        exercise_count: 1,
        alert_count: 0,
        note: '状态快照',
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
        deleted: 0
      });
      await insertRow('relation', {
        id: 'rl_snap',
        name: '同事',
        trust_level: 'friendly',
        interaction_log: '[{"timestamp":1000,"content":"一起吃了午饭","source":"joint"}]',
        raw_material_test: 0,
        forbid_analysis: 0,
        correction: '',
        correction_at: 0,
        level: 'local_only',
        deleted: 0,
        notes: ''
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
          materialIds: ['status:st_snap', 'relation:rl_snap']
        },
        materialIds: ['status:st_snap', 'relation:rl_snap'],
        anchorIds: []
      }, '11-16 ~ 11-22');
      const snapshots = await service.materials(reviewId);
      expect(snapshots.length).assertEqual(2);
      expect(snapshots.every((row) => row.textSnapshot.length > 0)).assertTrue();
      expect(snapshots.every((row) => row.snapshotMissing === false)).assertTrue();
    });
  });
}