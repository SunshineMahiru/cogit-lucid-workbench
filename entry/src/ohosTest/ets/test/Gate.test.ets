import { beforeEach, describe, expect, it } from '@ohos/hypium';
import abilityDelegatorRegistry from '@ohos.app.ability.abilityDelegatorRegistry';
import { common } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';
import { GateService } from '../../../main/ets/gate/GateService';
import { ModelService } from '../../../main/ets/claim/ModelService';
import { DbHelper } from '../../../main/ets/db/DbHelper';
import { DB_TABLES, GATE_COLS, INSCRIPTION_COLS } from '../../../main/ets/db/DbConstants';
import { Inscription } from '../../../main/ets/model/Gate';
import { resetData, testContext } from '../support/DataTestSupport';

/** Covers the reply closure on a real device or emulator: replyTo, read-only original, due list. */
export default function gateTest() {
  describe('GateReply', () => {
    it('repliesLinkBackToTheOriginal', 0, async () => {
      const ability = await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility();
      const context: common.Context = ability.context;
      const service = await GateService.open(context);
      const now = Date.now();
      const gate = await service.ask(`设备测试门 ${now}`, 30, now);
      try {
        const original = await service.inscribe(gate.id, '设备测试原文', '原文正文', now - 1000, now - 2000);
        await service.seal(original.id, now, 'round');
        const sealedRows = await service.inscriptions(gate.id);
        const sealedOrigin = sealedRows.find((item: Inscription): boolean => item.id === original.id);
        expect(sealedOrigin !== undefined).assertTrue();
        const sealedAt = (sealedOrigin as Inscription).sealedAt;

        const reply = await service.reply(sealedOrigin as Inscription, '设备测试回应', '回应正文',
          now + 86400000, now);
        const rows = await service.inscriptions(gate.id);
        const savedReply = rows.find((item: Inscription): boolean => item.id === reply.id);
        expect(savedReply !== undefined).assertTrue();
        expect((savedReply as Inscription).replyTo).assertEqual(original.id);

        const originAfter = rows.find((item: Inscription): boolean => item.id === original.id);
        expect(originAfter !== undefined).assertTrue();
        expect((originAfter as Inscription).text).assertEqual('原文正文');
        expect((originAfter as Inscription).sealedAt).assertEqual(sealedAt);

        const due = await service.dueLetters(Date.now());
        expect(due.some((item: Inscription): boolean => item.id === original.id)).assertFalse();
      } finally {
        const store = await DbHelper.init(context);
        const letters = new relationalStore.RdbPredicates(DB_TABLES.INSCRIPTION);
        letters.equalTo(INSCRIPTION_COLS.GATE_ID, gate.id);
        await store.delete(letters);
        const gateRows = new relationalStore.RdbPredicates(DB_TABLES.GATE);
        gateRows.equalTo(GATE_COLS.ID, gate.id);
        await store.delete(gateRows);
      }
    });
  });

  describe('GateData', () => {
    beforeEach(async () => {
      await resetData();
    });

    it('门到期写下结论削弱关联模型', 0, async () => {
      const models = await ModelService.open(await testContext());
      const model = await models.create('例：需要时间检验的假设', 1000);
      const service = await GateService.open(await testContext());
      const day = 86400000;
      const gate = await service.ask('例：这件事现在能不能下结论', 1, 1000);
      await service.linkModel(gate.id, model.id);
      const linked = (await service.list())[0];
      expect(linked.modelId).assertEqual(model.id);

      const early = await service.conclude(linked, '例：提前结论', 1000 + day / 2);
      expect(early.accepted).assertFalse();
      expect((await models.challengesFor(model.id)).length).assertEqual(0);

      const done = await service.conclude(linked, '例：到期后的结论', 1000 + 2 * day);
      expect(done.accepted).assertTrue();
      const challenged = await models.find(model.id);
      expect(challenged !== null).assertTrue();
      if (challenged === null) {
        return;
      }
      expect(challenged.status).assertEqual('challenged');
      const challenges = await models.challengesFor(model.id);
      expect(challenges.length).assertEqual(1);
      expect(challenges[0].source).assertEqual('gate');
      expect(challenges[0].targetId).assertEqual(gate.id);
    });

    it('给过去回信是一封刻字，链接原记录且有自己的解锁日', 0, async () => {
      const service = await GateService.open(await testContext());
      const day = 86400000;
      const letter = await service.letterToRecord('anchor', 'anchor_1', '例：回信',
        '例：写给那时的自己', 1000 + 365 * day, 1000);
      expect(letter.gateId).assertEqual('');
      expect(letter.recordType).assertEqual('anchor');
      expect(letter.recordId).assertEqual('anchor_1');
      expect(letter.replyTo).assertEqual('');
      expect(letter.sealedAt).assertEqual(0);
      const stored = await service.lettersForRecord('anchor', 'anchor_1');
      expect(stored.length).assertEqual(1);
      expect(stored[0].unlockAt).assertEqual(1000 + 365 * day);

      await service.seal(letter.id, 1100);
      const sealed = (await service.lettersForRecord('anchor', 'anchor_1'))[0];
      expect(sealed.sealedAt).assertEqual(1100);
      expect((await service.lettersForRecord('scene', 'anchor_1')).length).assertEqual(0);
    });
  });
}