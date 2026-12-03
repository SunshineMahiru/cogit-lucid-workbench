import { beforeAll, describe, expect, it } from '@ohos/hypium';
import abilityDelegatorRegistry from '@ohos.app.ability.abilityDelegatorRegistry';
import { common } from '@kit.AbilityKit';
import { ExportService } from '../../../main/ets/export/ExportService';
import { lexiconExportEntries } from '../../../main/ets/export/LexiconExport';
import { LexiconStore } from '../../../main/ets/settings/LexiconStore';

const BUNDLE_NAME = 'com.sunshinemahiru.cogitlucid';

/** Covers the private-concepts section of the export on a real device or emulator. */
export default function lexiconTest() {
  describe('LexiconExport', () => {
    beforeAll(async () => {
      const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      await delegator.startAbility({ bundleName: BUNDLE_NAME, abilityName: 'EntryAbility' });
    });

    it('keepsPrivateConceptMarkersInExport', 0, async () => {
      const ability = await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility();
      const context: common.Context = ability.context;
      const store = await LexiconStore.open(context);
      await store.setTerm('review', '过一遍', '');
      await store.setTerm('trace', '刻痕', '');
      const saved = await store.load();
      expect(saved.length >= 2).assertTrue();
      expect(lexiconExportEntries(saved).length >= 2).assertTrue();
      await store.activate();
      const exporter = await ExportService.open(context);
      const markdown = await exporter.buildMarkdown(Date.now());
      expect(markdown.includes('## 私人概念')).assertTrue();
      expect(markdown.includes('省察 → 过一遍（私人概念）')).assertTrue();
      expect(markdown.includes('痕迹 → 刻痕（私人概念）')).assertTrue();
      await store.clear();
    });
  });
}