import { beforeAll, beforeEach, describe, expect, it } from '@ohos/hypium';
import { SecurityLevel } from '../../../main/ets/model/SecurityLevel';
import { createFreeformNoteDraft } from '../../../main/ets/note/NoteDraftFactory';
import { QuickNoteService } from '../../../main/ets/note/QuickNoteService';
import { resetData, rows, testContext } from '../support/DataTestSupport';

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
  });
}
