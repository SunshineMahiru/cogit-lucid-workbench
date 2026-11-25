import { beforeEach, describe, expect, it } from '@ohos/hypium';
import { RunService } from '../../../main/ets/run/RunService';
import { RunTemplateService } from '../../../main/ets/run/RunTemplateService';
import { QuickNoteService } from '../../../main/ets/note/QuickNoteService';
import { createFreeformNoteDraft } from '../../../main/ets/note/NoteDraftFactory';
import { Run, RunEndKind, createRun } from '../../../main/ets/model/Run';
import { SecurityLevel } from '../../../main/ets/model/SecurityLevel';
import { resetData, rows, testContext } from '../support/DataTestSupport';

export default function runTest() {
  describe('RunData', () => {
    beforeEach(async () => {
      await resetData();
    });

    it('已放下可回看，含原因与已投入时长', 0, async () => {
      const runs = await RunService.open(await testContext());
      const make = (id: string, endKind: RunEndKind, reason: string, elapsed: number, at: number): Run => {
        const run = createRun('week', at);
        run.id = id;
        run.depth = 'surface';
        run.breadth = 'local';
        run.precision = 'estimate';
        run.budgetSeconds = 120;
        run.elapsedSeconds = elapsed;
        run.endKind = endKind;
        run.discardReason = reason;
        return run;
      };
      await runs.record(make('r1', 'discarded', '例：今天不想分析', 95, 1000));
      await runs.record(make('r2', 'saved', '', 200, 2000));
      await runs.record(make('r3', 'discarded', '', 40, 3000));
      const sealed = make('r4', 'discarded', '例：封存', 10, 4000);
      sealed.level = SecurityLevel.SEALED;
      await runs.record(sealed);
      const list = await runs.letGo();
      expect(list.length).assertEqual(2);
      expect(list[0].id).assertEqual('r3');
      expect(list[0].elapsedSeconds).assertEqual(40);
      expect(list[1].discardReason).assertEqual('例：今天不想分析');
      expect(list[1].elapsedSeconds).assertEqual(95);
      expect(await runs.discardedCount()).assertEqual(2);
    });

    it('运行模板可存可排可删，不记使用次数', 0, async () => {
      const service = await RunTemplateService.open(await testContext());
      const first = await service.create('例：睡前五分钟', 1000);
      first.showTimer = false;
      first.budgetSeconds = 0;
      first.steps = [];
      expect((await service.save(first)).accepted).assertTrue();
      const second = await service.create('例：周日盘一遍', 2000);
      second.entry = 'claim';
      second.depth = 'deep';
      second.breadth = 'full';
      second.steps = [2, 0, 3];
      second.budgetSeconds = 1200;
      await service.save(second);
      const stored = await service.list();
      expect(stored.length).assertEqual(2);
      expect(stored[1].steps).assertDeepEquals([2, 0, 3]);
      expect(stored[0].showTimer).assertFalse();
      expect(stored[0].budgetSeconds).assertEqual(0);

      await service.move(second.id, -1);
      const reordered = await service.list();
      expect(reordered[0].name).assertEqual('例：周日盘一遍');
      expect(reordered.map((item) => item.sortOrder)).assertDeepEquals([0, 1]);
      await service.remove(first.id);
      expect((await service.list()).length).assertEqual(1);
      const columns = Object.keys((await rows('run_template'))[0]);
      expect(columns.includes('use_count')).assertFalse();
      expect(columns.includes('usage')).assertFalse();
    });

    it('随便想想留下时标为非生产性，丢掉不写任何东西', 0, async () => {
      const service = await QuickNoteService.open(await testContext());
      const draft = createFreeformNoteDraft();
      draft.content = '例：想到什么写什么';
      draft.materials = [{
        kind: 'feeling', text: '例：想到什么写什么', source: 'direct', form: '', unproductive: true
      }];
      const saved = await service.save(draft);
      const material = (await rows('experience_material')).find((row) => row.event_id === saved.eventId);
      expect(material !== undefined).assertTrue();
      if (material === undefined) {
        return;
      }
      expect(material.unproductive).assertEqual(1);
      expect(material.kind).assertEqual('feeling');
      expect((await rows('event')).length).assertEqual(1);
    });
  });
}
