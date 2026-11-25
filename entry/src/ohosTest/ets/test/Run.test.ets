import { beforeEach, describe, expect, it } from '@ohos/hypium';
import { RunService } from '../../../main/ets/run/RunService';
import { RunTemplateService } from '../../../main/ets/run/RunTemplateService';
import { QuickNoteService } from '../../../main/ets/note/QuickNoteService';
import { createFreeformNoteDraft } from '../../../main/ets/note/NoteDraftFactory';
import { Run, RunEndKind, createRun } from '../../../main/ets/model/Run';
import { RuleService } from '../../../main/ets/rule/RuleService';
import { MetaMetricsService } from '../../../main/ets/settings/MetaMetricsService';
import { SecurityLevel } from '../../../main/ets/model/SecurityLevel';
import { insertRow, resetData, rows, testContext } from '../support/DataTestSupport';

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

    it('内化三量读应用自己的行为', 0, async () => {
      const service = await MetaMetricsService.open(await testContext());
      const now = 40 * 86400000;
      const empty = await service.read(30, 30, now);
      expect(empty.repeatedPrompts).assertEqual(0);
      expect(empty.metaShare).assertNull();
      expect(empty.mandatorySteps).assertEqual(1);

      await service.recordAsk('q1', now);
      await service.recordAsk('q1', now - 1000);
      await service.recordAsk('q2', now);
      await service.recordAsk('', now);
      expect((await rows('prompt_ask')).length).assertEqual(3);
      const asked = await service.read(30, 30, now);
      expect(asked.repeatedPrompts).assertEqual(1);

      await insertRow('run', {
        id: 'run_1', source_plan_node_id: '', period: 'week', review_id: '',
        situation: 'scene', depth: 'deep', breadth: 'full', precision: 'estimate',
        budget_seconds: 600, elapsed_seconds: 200, end_kind: 'saved', discard_reason: '',
        path: JSON.stringify([
          { step: 0, enteredAt: 0, leftAt: 150000 },
          { step: 5, enteredAt: 150000, leftAt: 200000 }
        ]),
        extensions: '[]', principle: '', level: 'local_only', created_at: now,
        meta_seconds: 50, meta_answers: '["","",""]', meta_skipped: 0,
        decided_recorded: 1, joint_recorded: 0
      });
      const withRun = await service.read(30, 30, now);
      expect(withRun.metaShare).assertEqual(0.25);
      expect(withRun.mandatorySteps).assertEqual(2);
      expect(withRun.cannotSay.some((line) => line.includes('不描述人的状态'))).assertTrue();
    });

    it('规则位置由本人移动并留理由，阶梯只数分布', 0, async () => {
      const service = await RuleService.open(await testContext());
      const rule = await service.create('例：一条平台规则', 1000);
      const noMaker = await service.save(rule);
      expect(noMaker.accepted).assertFalse();
      rule.maker = '例：某个平台';
      rule.serves = '例：平台自身';
      rule.effectOnMe = '例：限制了我的入口';
      rule.effectOnOthers = '例：同样限制了别人';
      expect((await service.save(rule)).accepted).assertTrue();

      const noReason = await service.move(rule, 'recognizing', '  ', 1100);
      expect(noReason.accepted).assertFalse();
      expect((await service.timeline(rule.id)).length).assertEqual(0);
      expect((await service.move(rule, 'recognizing', '例：看清了它怎么运作', 1200)).accepted).assertTrue();
      expect((await service.move(rule, 'using', '例：在具体情境里用它', 1300)).accepted).assertTrue();
      const timeline = await service.timeline(rule.id);
      expect(timeline.length).assertEqual(2);
      expect(timeline[0].to).assertEqual('recognizing');
      expect(timeline[1].from).assertEqual('recognizing');

      await service.trial(rule.id, '例：我做了什么', '例：结果如何', 1400);
      expect((await service.trials(rule.id)).length).assertEqual(1);
      const ladder = await service.ladder();
      expect(ladder.total).assertEqual(1);
      const using = ladder.rungs.find((rung) => rung.position === 'using');
      expect(using !== undefined).assertTrue();
      if (using !== undefined) {
        expect(using.count).assertEqual(1);
      }
      expect(ladder.making).assertEqual(0);
      expect(ladder.cannotSay.some((line) => line.includes('不是评分'))).assertTrue();
    });
  });
}
