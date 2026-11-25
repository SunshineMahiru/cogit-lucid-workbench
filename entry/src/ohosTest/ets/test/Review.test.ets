import { beforeAll, beforeEach, describe, expect, it } from '@ohos/hypium';
import { ReviewService } from '../../../main/ets/review/ReviewService';
import { ReviewPeriod } from '../../../main/ets/model/ReviewPeriod';
import { ReviewResultDao } from '../../../main/ets/db/dao/ReviewResultDao';
import { EvidenceItemDao } from '../../../main/ets/db/dao/EvidenceItemDao';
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
  });
}