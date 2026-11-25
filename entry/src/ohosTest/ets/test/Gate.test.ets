import { describe, expect, it } from '@ohos/hypium';
import abilityDelegatorRegistry from '@ohos.app.ability.abilityDelegatorRegistry';
import { common } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';
import { GateService } from '../../../main/ets/gate/GateService';
import { DbHelper } from '../../../main/ets/db/DbHelper';
import { DB_TABLES, GATE_COLS, INSCRIPTION_COLS } from '../../../main/ets/db/DbConstants';
import { Inscription } from '../../../main/ets/model/Gate';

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
}