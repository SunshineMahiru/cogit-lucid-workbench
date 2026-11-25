import { beforeAll, beforeEach, describe, expect, it } from '@ohos/hypium';
import { FREE_NOTE_TYPE, QuickNoteService } from '../../../main/ets/note/QuickNoteService';
import { createFreeformNoteDraft, createNoteDraft } from '../../../main/ets/note/NoteDraftFactory';
import { NoteDraft } from '../../../main/ets/note/NoteDraft';
import { NoteFieldKey } from '../../../main/ets/note/NoteFieldKey';
import { NoteTemplateId } from '../../../main/ets/note/NoteTemplateId';
import { DELETED_NOTE_TITLE } from '../../../main/ets/note/NoteListMapper';
import { HomeDataService } from '../../../main/ets/data/HomeDataService';
import { ExportService } from '../../../main/ets/export/ExportService';
import { ExportOptions } from '../../../main/ets/export/ExportOptions';
import { SecurityLevel } from '../../../main/ets/model/SecurityLevel';
import {
  count, lastRow, resetData, rows, testContext, testStore, updateRow
} from '../support/DataTestSupport';

/** Opens every export category so the assertions can tell what the file carries. */
function allExportOptions(): ExportOptions {
  return {
    includeLocalOnly: true,
    includeOtherStatements: false,
    includeDemoRecords: true,
    includeHistory: false
  };
}

function fill(draft: NoteDraft, key: NoteFieldKey, value: string): void {
  for (const entry of draft.entries) {
    if (entry.key === key) {
      entry.value = value;
    }
  }
}

export default function noteTest() {
  describe('NoteData', () => {
    let service: QuickNoteService;
    beforeAll(async () => {
      service = await QuickNoteService.open(await testContext());
    });
    beforeEach(async () => {
      await resetData();
    });

    it('决策速记同时写入事件与决策并互相关联', 0, async () => {
      const draft = createNoteDraft(NoteTemplateId.DECISION);
      fill(draft, NoteFieldKey.BACKGROUND, '连续几天精力不足\n想做调整');
      fill(draft, NoteFieldKey.OPTIONS, '早起、减少晚间安排');
      fill(draft, NoteFieldKey.CHOICE, '减少晚间安排');
      fill(draft, NoteFieldKey.EXPECTED_OUTCOME, '睡眠回升');
      draft.tags.push('决策', '  ');
      const saved = await service.save(draft);
      expect(await count('event')).assertEqual(1);
      expect(await count('decision')).assertEqual(1);
      const eventRow = await lastRow('event');
      const decisionRow = await lastRow('decision');
      expect(eventRow.id).assertEqual(saved.eventId);
      expect(decisionRow.id).assertEqual(saved.decisionId);
      expect(eventRow.type).assertEqual('决策');
      expect(eventRow.title).assertEqual('连续几天精力不足');
      expect(eventRow.content).assertEqual('背景：连续几天精力不足\n想做调整\n选项：早起、减少晚间安排\n选择：减少晚间安排\n预期：睡眠回升');
      expect(JSON.parse(eventRow.tags as string)).assertDeepEquals(['决策']);
      expect(JSON.parse(eventRow.related_decision_ids as string)).assertDeepEquals([saved.decisionId]);
      expect(JSON.parse(decisionRow.related_event_ids as string)).assertDeepEquals([saved.eventId]);
      expect(decisionRow.background).assertEqual('连续几天精力不足\n想做调整');
      expect(JSON.parse(decisionRow.options as string)).assertDeepEquals(['早起', '减少晚间安排']);
      expect(decisionRow.reviewed).assertEqual(0);
      expect(decisionRow.level).assertEqual('local_only');
    });

    it('自由速记只写入事件', 0, async () => {
      const draft = createFreeformNoteDraft();
      draft.content = '随手记一条';
      const saved = await service.save(draft);
      expect(await count('event')).assertEqual(1);
      expect(await count('decision')).assertEqual(0);
      expect(saved.decisionId).assertNull();
      const row = await lastRow('event');
      expect(row.type).assertEqual(FREE_NOTE_TYPE);
      expect(row.title).assertEqual('随手记一条');
    });

    it('删除只标记，正文与材料留到撤销窗口结束', 0, async () => {
      const draft = createFreeformNoteDraft();
      draft.content = 'MARKER_DELETE_KEEP';
      draft.materials = [{ kind: 'scene', text: 'MARKER_DELETE_MATERIAL' }];
      const saved = await service.save(draft);
      await service.delete(saved.eventId);
      const row = (await rows('event'))[0];
      expect(row.deleted).assertEqual(1);
      expect(row.content).assertEqual('MARKER_DELETE_KEEP');
      expect((await rows('experience_material'))[0].text).assertEqual('MARKER_DELETE_MATERIAL');
      expect((await service.listRecent()).length).assertEqual(0);
      await service.purgeNow(saved.eventId);
    });

    it('撤销删除后恢复可见且正文不变', 0, async () => {
      const draft = createFreeformNoteDraft();
      draft.content = 'MARKER_UNDO_BODY';
      const saved = await service.save(draft);
      await service.delete(saved.eventId);
      expect(await service.undoDelete(saved.eventId)).assertTrue();
      const row = (await rows('event'))[0];
      expect(row.deleted).assertEqual(0);
      expect(row.content).assertEqual('MARKER_UNDO_BODY');
      const items = await service.listRecent();
      expect(items.length).assertEqual(1);
      expect(items[0].id).assertEqual(saved.eventId);
      expect(await service.undoDelete(saved.eventId)).assertFalse();
    });

    it('校验失败的草稿不落库', 0, async () => {
      let message = '';
      try {
        await service.save(createNoteDraft(NoteTemplateId.EMOTION));
      } catch (error) {
        message = (error as Error).message;
      }
      expect(message).assertEqual('触发不能为空');
      expect(await count('event')).assertEqual(0);
      expect(await count('decision')).assertEqual(0);
    });

    it('决策写入失败时回滚已写入的事件', 0, async () => {
      const store = await testStore();
      await store.executeSql(
        `CREATE TRIGGER mig_b01_fail_decision BEFORE INSERT ON decision ` +
        `BEGIN SELECT RAISE(ABORT, 'insert failed: decision'); END`);
      let failed = false;
      try {
        const draft = createNoteDraft(NoteTemplateId.DECISION);
        fill(draft, NoteFieldKey.BACKGROUND, '背景');
        try {
          await service.save(draft);
        } catch (error) {
          failed = true;
        }
      } finally {
        await store.executeSql('DROP TRIGGER IF EXISTS mig_b01_fail_decision');
      }
      expect(failed).assertTrue();
      expect(await count('event')).assertEqual(0);
      expect(await count('decision')).assertEqual(0);
    });

    it('时间戳为 0 时用当前时间补上', 0, async () => {
      const draft = createFreeformNoteDraft();
      draft.content = '补时间戳';
      draft.timestamp = 0;
      const before = Date.now();
      await service.save(draft);
      const savedAt = (await lastRow('event')).timestamp as number;
      expect(savedAt >= before && savedAt <= Date.now()).assertTrue();
    });

    it('列表按时间倒序并遵守条数上限', 0, async () => {
      for (let index = 0; index < 3; index += 1) {
        const draft = createFreeformNoteDraft();
        draft.content = `第 ${index} 条`;
        draft.timestamp = 1000 + index;
        await service.save(draft);
      }
      const items = await service.listRecent(2);
      expect(items.length).assertEqual(2);
      expect(items.map((item) => item.timestamp)).assertDeepEquals([1002, 1001]);
      expect((await service.listRecent(0)).length).assertEqual(3);
      expect((await service.listRecent(-5)).length).assertEqual(3);
    });

    it('按类型筛选列表，空类型退化为全部', 0, async () => {
      const emotion = createNoteDraft(NoteTemplateId.EMOTION);
      fill(emotion, NoteFieldKey.TRIGGER, '临时改期');
      await service.save(emotion);

      const body = createNoteDraft(NoteTemplateId.BODY);
      fill(body, NoteFieldKey.BODY_SIGNAL, '早起头沉');
      await service.save(body);

      const emotions = await service.listByType('情绪');
      expect(emotions.length).assertEqual(1);
      expect(emotions[0].type).assertEqual('情绪');
      expect((await service.listByType('  ')).length).assertEqual(2);
      expect((await service.listByType('人际')).length).assertEqual(0);
    });

    it('列表行带摘要与时间标签', 0, async () => {
      const draft = createFreeformNoteDraft();
      draft.content = '第一行\n第二行';
      await service.save(draft);
      const items = await service.listRecent();
      expect(items[0].title).assertEqual('第一行');
      expect(items[0].summary).assertEqual('第一行 第二行');
      expect(/^\d{2}:\d{2}$/.test(items[0].timeLabel)).assertTrue();
    });

    it('按 id 查询详情，缺失返回 null', 0, async () => {
      const draft = createFreeformNoteDraft();
      draft.content = '详情内容';
      const saved = await service.save(draft);
      const detail = await service.findNote(saved.eventId);
      expect(detail !== null).assertTrue();
      if (detail === null) {
        return;
      }
      expect(detail.id).assertEqual(saved.eventId);
      expect(detail.content).assertEqual('详情内容');
      expect(detail.type).assertEqual(FREE_NOTE_TYPE);
      expect(detail.level).assertEqual('local_only');
      expect(detail.timeLabel.length > 0).assertTrue();
      expect(await service.findNote('missing')).assertNull();
    });

    it('修订写入新版本，列表只显示最新版', 0, async () => {
      const first = createFreeformNoteDraft();
      first.content = '原始正文';
      first.timestamp = 1000;
      const saved = await service.save(first);
      const originalRow = await lastRow('event');
      expect(originalRow.version).assertEqual(1);
      expect(originalRow.revision_of).assertEqual('');

      const draft = createFreeformNoteDraft();
      draft.content = '修订正文';
      draft.timestamp = 2000;
      const revision = await service.saveRevision(saved.eventId, draft);
      expect(revision.version).assertEqual(2);
      expect(revision.eventId === saved.eventId).assertFalse();

      const allRows = await rows('event');
      expect(allRows.length).assertEqual(2);
      const revisionRow = allRows.find((row) => row.id === revision.eventId);
      expect(revisionRow !== undefined).assertTrue();
      if (revisionRow === undefined) {
        return;
      }
      expect(revisionRow.revision_of).assertEqual(saved.eventId);
      expect(revisionRow.version).assertEqual(2);
      expect(revisionRow.content).assertEqual('修订正文');
      const keptRow = allRows.find((row) => row.id === saved.eventId);
      expect(keptRow !== undefined).assertTrue();
      if (keptRow === undefined) {
        return;
      }
      expect(keptRow.content).assertEqual('原始正文');
      expect(keptRow.version).assertEqual(1);
      expect(keptRow.revision_of).assertEqual('');

      const items = await service.listRecent();
      expect(items.length).assertEqual(1);
      expect(items[0].id).assertEqual(revision.eventId);
      expect(items[0].version).assertEqual(2);

      const second = createFreeformNoteDraft();
      second.content = '再次修订';
      second.timestamp = 3000;
      const third = await service.saveRevision(revision.eventId, second);
      expect(third.version).assertEqual(3);
      const thirdRow = (await rows('event')).find((row) => row.id === third.eventId);
      expect(thirdRow !== undefined).assertTrue();
      if (thirdRow !== undefined) {
        expect(thirdRow.revision_of).assertEqual(saved.eventId);
      }
      const latest = await service.listRecent();
      expect(latest.length).assertEqual(1);
      expect(latest[0].id).assertEqual(third.eventId);
    });

    it('按类型筛选与首页近期都只显示最新版', 0, async () => {
      const first = createFreeformNoteDraft();
      first.content = '初稿';
      first.timestamp = 1000;
      const saved = await service.save(first);

      const draft = createFreeformNoteDraft();
      draft.content = '改稿';
      draft.timestamp = 2000;
      const revision = await service.saveRevision(saved.eventId, draft);

      const typed = await service.listByTypePage(FREE_NOTE_TYPE, 10, 0);
      expect(typed.length).assertEqual(1);
      expect(typed[0].id).assertEqual(revision.eventId);

      const home = await HomeDataService.open(await testContext());
      const recent = await home.loadRecentNotes(5);
      expect(recent.length).assertEqual(1);
      expect(recent[0].id).assertEqual(revision.eventId);
    });

    it('分页按去重后的根切片，第二页不含重复根', 0, async () => {
      const expectedIds: string[] = [];
      for (let index = 0; index < 3; index += 1) {
        const draft = createFreeformNoteDraft();
        draft.content = `根 ${index}`;
        draft.timestamp = 1000 + index * 10;
        const saved = await service.save(draft);
        expectedIds.push(saved.eventId);
        if (index < 2) {
          const revision = createFreeformNoteDraft();
          revision.content = `根 ${index} 修订`;
          revision.timestamp = 1005 + index * 10;
          const savedRevision = await service.saveRevision(saved.eventId, revision);
          expectedIds[expectedIds.length - 1] = savedRevision.eventId;
        }
      }
      const pageOne = await service.listRecentPage(2, 0);
      const pageTwo = await service.listRecentPage(2, 2);
      expect(pageOne.length).assertEqual(2);
      expect(pageTwo.length).assertEqual(1);
      const ids = pageOne.concat(pageTwo).map((item) => item.id);
      expect(new Set(ids).size).assertEqual(3);
      for (const id of ids) {
        expect(expectedIds.includes(id)).assertTrue();
      }
    });

    it('删除最新版后整条链不再出现在列表', 0, async () => {
      const first = createFreeformNoteDraft();
      first.content = '待删初稿';
      first.timestamp = 1000;
      const saved = await service.save(first);

      const draft = createFreeformNoteDraft();
      draft.content = '待删改稿';
      draft.timestamp = 2000;
      const revision = await service.saveRevision(saved.eventId, draft);

      await service.delete(revision.eventId);

      expect((await service.listRecent()).length).assertEqual(0);
      expect((await service.listByTypePage(FREE_NOTE_TYPE, 10, 0)).length).assertEqual(0);
      const home = await HomeDataService.open(await testContext());
      expect((await home.loadRecentNotes(5)).length).assertEqual(0);
      const chain = await rows('event');
      expect(chain.length).assertEqual(2);
      for (const row of chain) {
        expect(row.deleted).assertEqual(1);
        expect((row.content as string).length > 0).assertTrue();
        expect(row.title === DELETED_NOTE_TITLE).assertFalse();
      }
      await service.purgeNow(revision.eventId);
    });

    it('连续两次修订版本号递增且不重复', 0, async () => {
      const first = createFreeformNoteDraft();
      first.content = 'v1';
      first.timestamp = 1000;
      const saved = await service.save(first);

      const second = createFreeformNoteDraft();
      second.content = 'v2';
      second.timestamp = 2000;
      const v2 = await service.saveRevision(saved.eventId, second);

      const third = createFreeformNoteDraft();
      third.content = 'v3';
      third.timestamp = 3000;
      const v3 = await service.saveRevision(v2.eventId, third);

      expect(v2.version).assertEqual(2);
      expect(v3.version).assertEqual(3);
      const versions = (await rows('event')).map((row) => row.version as number)
        .sort((left, right) => left - right);
      expect(versions).assertDeepEquals([1, 2, 3]);
      const items = await service.listRecent();
      expect(items.length).assertEqual(1);
      expect(items[0].version).assertEqual(3);
    });

    it('历史版本按序号升序返回，导出只带最新版', 0, async () => {
      const first = createFreeformNoteDraft();
      first.content = 'MARKER_V1';
      first.timestamp = 1000;
      first.level = SecurityLevel.ANALYZABLE;
      const saved = await service.save(first);

      const draft = createFreeformNoteDraft();
      draft.content = 'MARKER_V2';
      draft.timestamp = 2000;
      draft.level = SecurityLevel.ANALYZABLE;
      const revision = await service.saveRevision(saved.eventId, draft);

      const versions = await service.listRevisions(revision.eventId);
      expect(versions.length).assertEqual(2);
      expect(versions.map((item) => item.version)).assertDeepEquals([1, 2]);
      expect(versions[0].id).assertEqual(saved.eventId);
      expect(versions[1].id).assertEqual(revision.eventId);

      const detail = await service.findNote(revision.eventId);
      expect(detail !== null).assertTrue();
      if (detail === null) {
        return;
      }
      expect(detail.version).assertEqual(2);
      expect(detail.revisionOf).assertEqual(saved.eventId);

      const exportService = await ExportService.open(await testContext());
      const markdown = await exportService.buildMarkdown(3000, allExportOptions());
      expect(markdown.includes('MARKER_V2')).assertTrue();
      expect(markdown.includes('MARKER_V1')).assertFalse();
    });

    it('按时间范围取速记时间戳，封存记录不计入', 0, async () => {
      const early = createFreeformNoteDraft();
      early.content = '早一条';
      early.timestamp = 1000;
      await service.save(early);
      const late = createFreeformNoteDraft();
      late.content = '晚一条';
      late.timestamp = 2000;
      const savedLate = await service.save(late);

      expect(await service.timestampsBetween(1500, 2500)).assertDeepEquals([2000]);
      await updateRow('event', { level: 'sealed' }, savedLate.eventId);
      expect(await service.timestampsBetween(1500, 2500)).assertDeepEquals([]);
    });
  });
}
