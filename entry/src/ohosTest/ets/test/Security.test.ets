import { beforeAll, beforeEach, describe, expect, it } from '@ohos/hypium';
import { SecurityLevel } from '../../../main/ets/model/SecurityLevel';
import { createFreeformNoteDraft } from '../../../main/ets/note/NoteDraftFactory';
import { QuickNoteService } from '../../../main/ets/note/QuickNoteService';
import { ExperienceMaterialDao } from '../../../main/ets/db/dao/ExperienceMaterialDao';
import { RequestAuditDao } from '../../../main/ets/db/dao/RequestAuditDao';
import { ReviewService } from '../../../main/ets/review/ReviewService';
import { ReviewPeriod } from '../../../main/ets/model/ReviewPeriod';
import { buildAnalysisInput } from '../../../main/ets/security/RequestBuilder';
import { insertRow, resetData, rows, testContext, testStore } from '../support/DataTestSupport';

export default function securityTest() {
  describe('SecurityData', () => {
    let service: QuickNoteService;
    beforeAll(async () => {
      service = await QuickNoteService.open(await testContext());
    });
    beforeEach(async () => {
      await resetData();
    });

    it('材料密级保存时不宽于记录级', 0, async () => {
      const local = createFreeformNoteDraft();
      local.content = '仅本地正文';
      local.level = SecurityLevel.LOCAL_ONLY;
      local.materials = [
        { kind: 'scene', text: '想标成可分析', level: SecurityLevel.ANALYZABLE },
        { kind: 'body', text: '保持封存', level: SecurityLevel.SEALED }
      ];
      await service.save(local);
      expect((await rows('experience_material')).map((row) => row.level))
        .assertDeepEquals([SecurityLevel.LOCAL_ONLY, SecurityLevel.SEALED]);
      const sealed = createFreeformNoteDraft();
      sealed.content = '封存正文';
      sealed.level = SecurityLevel.SEALED;
      sealed.materials = [
        { kind: 'scene', text: '另一条想标成可分析', level: SecurityLevel.ANALYZABLE },
        { kind: 'body', text: '另一条仅本地', level: SecurityLevel.LOCAL_ONLY }
      ];
      await service.save(sealed);
      expect((await rows('experience_material')).slice(-2).map((row) => row.level))
        .assertDeepEquals([SecurityLevel.SEALED, SecurityLevel.SEALED]);
      const analyzable = createFreeformNoteDraft();
      analyzable.content = '可分析正文';
      analyzable.level = SecurityLevel.ANALYZABLE;
      analyzable.materials = [{ kind: 'scene', text: '自己选封存', level: SecurityLevel.SEALED }];
      await service.save(analyzable);
      const materials = await rows('experience_material');
      expect(materials[materials.length - 1].level).assertEqual(SecurityLevel.SEALED);
    });

    it('整条改密级只收窄宽于记录的材料的级', 0, async () => {
      await insertRow('experience_material', {
        id: 'mt_1', event_id: 'ev_1', kind: 'body', form: '', text: '胸闷', observed_at: 1,
        source: 'direct', source_stance: '', level: 'analyzable', revision_of: '', deleted: 0, created_at: 1
      });
      await insertRow('experience_material', {
        id: 'mt_2', event_id: 'ev_1', kind: 'scene', form: '', text: '现场', observed_at: 2,
        source: 'direct', source_stance: '', level: 'sealed', revision_of: '', deleted: 0, created_at: 1
      });
      await insertRow('experience_material', {
        id: 'mt_3', event_id: 'ev_1', kind: 'feeling', form: '', text: '紧张', observed_at: 3,
        source: 'direct', source_stance: '', level: 'local_only', revision_of: '', deleted: 0, created_at: 1
      });
      const dao = new ExperienceMaterialDao(await testStore());
      await dao.clampLevelsByEvent('ev_1', SecurityLevel.LOCAL_ONLY);
      expect((await rows('experience_material')).map((row) => row.level))
        .assertDeepEquals(['local_only', 'sealed', 'local_only']);
      await dao.clampLevelsByEvent('ev_1', SecurityLevel.SEALED);
      expect((await rows('experience_material')).map((row) => row.level))
        .assertDeepEquals(['sealed', 'sealed', 'sealed']);
    });

    it('记录密级降为仅本地后快照跟着收窄', 0, async () => {
      const noteDraft = createFreeformNoteDraft();
      noteDraft.content = 'MARKER_SNAPSHOT_LEVEL';
      noteDraft.level = SecurityLevel.ANALYZABLE;
      noteDraft.materials = [
        { kind: 'scene', text: 'MARKER_SNAPSHOT_LEVEL', level: SecurityLevel.ANALYZABLE }
      ];
      const saved = await service.save(noteDraft);
      const materialId = (await rows('experience_material'))[0].id as string;

      const reviewService = await ReviewService.open(await testContext());
      const reviewId = await reviewService.save(ReviewPeriod.WEEK, {
        facts: '本周有三天晚睡',
        interpretation: '',
        contradiction: '',
        action: '',
        materialIds: [materialId],
        anchorIds: []
      }, '11-09 ~ 11-15');
      expect((await rows('review_material'))[0].level_snapshot).assertEqual(SecurityLevel.ANALYZABLE);

      const lowered = createFreeformNoteDraft();
      lowered.content = 'MARKER_SNAPSHOT_LEVEL';
      lowered.level = SecurityLevel.LOCAL_ONLY;
      lowered.materials = [{ kind: 'scene', text: 'MARKER_SNAPSHOT_LEVEL' }];
      await service.updateNote(saved.eventId, lowered);

      const row = (await rows('review_material'))[0];
      expect(row.level_snapshot).assertEqual(SecurityLevel.LOCAL_ONLY);
      expect(row.text_snapshot).assertEqual('MARKER_SNAPSHOT_LEVEL');
      const snapshots = await reviewService.materials(reviewId);
      expect(snapshots[0].levelSnapshot).assertEqual(SecurityLevel.LOCAL_ONLY);
    });

    it('改密级后材料跟着改，并决定请求是否放行', 0, async () => {
      const draft = createFreeformNoteDraft();
      draft.content = 'MARKER_BODY_4a1';
      draft.timestamp = 1000;
      const saved = await service.save(draft);
      expect((await rows('experience_material')).length).assertEqual(1);
      expect((await rows('experience_material'))[0].level).assertEqual(SecurityLevel.LOCAL_ONLY);

      const loosened = createFreeformNoteDraft();
      loosened.content = 'MARKER_BODY_4a1';
      loosened.timestamp = 1000;
      loosened.level = SecurityLevel.ANALYZABLE;
      await service.updateNote(saved.eventId, loosened);
      expect((await rows('experience_material'))[0].level).assertEqual(SecurityLevel.ANALYZABLE);

      const allowed = buildAnalysisInput({
        facts: 'MARKER_BODY_4a1',
        interpretation: '',
        anchors: [],
        factsLevel: (await rows('experience_material'))[0].level as SecurityLevel,
        interpretationLevel: SecurityLevel.LOCAL_ONLY,
        relationForbidsAnalysis: false
      }, 'model');
      expect(allowed.input.facts).assertEqual('MARKER_BODY_4a1');
      expect(allowed.dropped.map((item) => item.kind)).assertDeepEquals([]);

      const sealedDraft = createFreeformNoteDraft();
      sealedDraft.content = 'MARKER_BODY_4a1';
      sealedDraft.timestamp = 1000;
      sealedDraft.level = SecurityLevel.SEALED;
      await service.updateNote(saved.eventId, sealedDraft);
      expect((await rows('experience_material'))[0].level).assertEqual(SecurityLevel.SEALED);

      const blocked = buildAnalysisInput({
        facts: 'MARKER_BODY_4a1',
        interpretation: '',
        anchors: [],
        factsLevel: (await rows('experience_material'))[0].level as SecurityLevel,
        interpretationLevel: SecurityLevel.LOCAL_ONLY,
        relationForbidsAnalysis: false
      }, 'model');
      expect(blocked.input.facts).assertEqual('');
      expect(blocked.dropped.map((item) => item.kind)).assertDeepEquals(['facts']);
      expect(!JSON.stringify(blocked).includes('MARKER_BODY_4a1')).assertTrue();
    });

    it('改密级时材料写失败，记录密级一并回滚', 0, async () => {
      const draft = createFreeformNoteDraft();
      draft.content = '回滚正文';
      const saved = await service.save(draft);

      const edited = createFreeformNoteDraft();
      edited.content = '回滚正文';
      edited.level = SecurityLevel.SEALED;
      const store = await testStore();
      await store.executeSql(
        `CREATE TRIGGER mig_b14_fail_material BEFORE INSERT ON experience_material ` +
        `BEGIN SELECT RAISE(ABORT, 'insert failed: experience_material'); END`);
      let failed = false;
      try {
        await service.updateNote(saved.eventId, edited);
      } catch (error) {
        failed = true;
      } finally {
        await store.executeSql('DROP TRIGGER IF EXISTS mig_b14_fail_material');
      }
      expect(failed).assertTrue();
      expect((await rows('event'))[0].level).assertEqual(SecurityLevel.LOCAL_ONLY);
      expect((await rows('experience_material'))[0].level).assertEqual(SecurityLevel.LOCAL_ONLY);
    });

    it('审计只保存编号密级与剔除数，不保存正文', 0, async () => {
      const dao = new RequestAuditDao(await testStore());
      await dao.insert({
        id: 'aud_1',
        provider: 'mock',
        host: 'http://127.0.0.1:8787',
        materialIds: ['relation:rl_1', 'facts'],
        levels: ['local_only', 'analyzable'],
        chars: 128,
        confirmed: true,
        fellBack: false,
        removedCount: 2,
        createdAt: 1000
      });
      const auditRows = await dao.queryRecent(1);
      expect(auditRows.length).assertEqual(1);
      expect(auditRows[0].removedCount).assertEqual(2);
      expect(auditRows[0].materialIds).assertDeepEquals(['relation:rl_1', 'facts']);
      expect(auditRows[0].levels).assertDeepEquals(['local_only', 'analyzable']);
      expect(JSON.stringify(auditRows[0]).includes('正文内容')).assertFalse();
    });

    it('旧审计行缺少剔除数时读作零', 0, async () => {
      await insertRow('request_audit', {
        id: 'aud_old',
        provider: 'mock',
        host: 'http://127.0.0.1:8787',
        material_ids: '[]',
        levels: '[]',
        chars: 10,
        confirmed: 1,
        fell_back: 0,
        created_at: 1
      });
      const auditRows = await new RequestAuditDao(await testStore()).queryRecent(1);
      expect(auditRows.length).assertEqual(1);
      expect(auditRows[0].removedCount).assertEqual(0);
    });
  });
}
