import { describe, expect, it } from '@ohos/hypium';
import abilityDelegatorRegistry from '@ohos.app.ability.abilityDelegatorRegistry';
import { common } from '@kit.AbilityKit';
import { PracticeStore } from '../../../main/ets/settings/PracticeStore';
import { ExportService } from '../../../main/ets/export/ExportService';
import { ChatService } from '../../../main/ets/review/ChatService';
import { ChatContextInput } from '../../../main/ets/security/ChatContext';

const PROBE_ID = 'ex_probe_not_exportable';

/** Covers the practice store on a real device or emulator: local-only by construction. */
export default function practiceTest() {
  describe('PracticeStore', () => {
    it('keepsAttemptsLocalAndClearable', 0, async () => {
      const ability = await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility();
      const context: common.Context = ability.context;

      const writer = await PracticeStore.open(context);
      const saved = await writer.saveAttempt({ id: PROBE_ID, choice: 0.7, outcome: 1 });
      expect(saved.length).assertEqual(1);

      const reader = await PracticeStore.open(context);
      const loaded = await reader.loadAttempts();
      expect(loaded.length).assertEqual(1);
      expect(loaded[0].id).assertEqual(PROBE_ID);
      expect(loaded[0].choice).assertEqual(0.7);
      expect(loaded[0].outcome).assertEqual(1);

      const exportService = await ExportService.open(context);
      const markdown = await exportService.buildMarkdown(Date.now());
      expect(markdown.includes(PROBE_ID)).assertFalse();

      const chat = await ChatService.create(context);
      const contextInput: ChatContextInput = {
        items: [],
        relationForbidsAnalysis: false,
        relationInvolved: false,
        relationId: '',
        relationBoundary: ''
      };
      const outcome = await chat.send('校准练习作答探测', [], contextInput, Date.now(), false);
      expect(outcome.reply.includes(PROBE_ID)).assertFalse();

      await reader.clear();
      const after = await PracticeStore.open(context);
      const emptied = await after.loadAttempts();
      expect(emptied.length).assertEqual(0);
    });
  });
}