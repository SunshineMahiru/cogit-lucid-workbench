import { beforeAll, beforeEach, describe, expect, it } from '@ohos/hypium';
import { FREE_NOTE_TYPE, QuickNoteService } from '../../../main/ets/note/QuickNoteService';
import { createFreeformNoteDraft, createNoteDraft } from '../../../main/ets/note/NoteDraftFactory';
import { NoteDraft } from '../../../main/ets/note/NoteDraft';
import { NoteFieldKey } from '../../../main/ets/note/NoteFieldKey';
import { NoteTemplateId } from '../../../main/ets/note/NoteTemplateId';
import { count, lastRow, resetData, rows, testContext } from '../support/DataTestSupport';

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
  });
}
