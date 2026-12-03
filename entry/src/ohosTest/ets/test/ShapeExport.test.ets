import { describe, expect, it } from '@ohos/hypium';
import abilityDelegatorRegistry from '@ohos.app.ability.abilityDelegatorRegistry';
import { fileIo } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { writeExportBytes } from '../../../main/ets/export/ExportFileWriter';
import { SHAPE_EXPORT_PREFIX, shapeExportFilter, shapeExportState } from '../../../main/ets/export/ShapeExport';

async function appContext(): Promise<common.Context> {
  const ability = await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility();
  return ability.context;
}

/** Reads a whole file as bytes; the caller owns the file's existence. */
async function readBytes(path: string): Promise<Uint8Array> {
  const file = await fileIo.open(path, fileIo.OpenMode.READ_ONLY);
  try {
    const stat = await fileIo.stat(path);
    const buffer = new ArrayBuffer(stat.size);
    await fileIo.read(file.fd, buffer);
    return new Uint8Array(buffer);
  } finally {
    await fileIo.close(file);
  }
}

/** Covers the figure image bytes and the export rules on a real device or emulator. */
export default function shapeExportTest() {
  describe('ShapeExport', () => {
    it('writesTheFigureAndReadsItBack', 0, async () => {
      const context = await appContext();
      const data = new ArrayBuffer(4);
      const view = new Uint8Array(data);
      view[0] = 0x89;
      view[1] = 0x50;
      view[2] = 0x4E;
      view[3] = 0x47;
      const name = `${SHAPE_EXPORT_PREFIX}-probe-${Date.now()}.png`;
      const path = await writeExportBytes(context, name, data);
      const bytes = await readBytes(path);
      expect(bytes.length > 0).assertTrue();
      expect(bytes[0] === 0x89 && bytes[1] === 0x50).assertTrue();
    });

    it('keepsTheFigureWhenTheWriteFails', 0, async () => {
      const context = await appContext();
      let thrown = '';
      try {
        // A name that escapes the export folder cannot be opened, so the write throws.
        await writeExportBytes(context, '../missing-folder/shape.png', new ArrayBuffer(8));
      } catch (error) {
        const failure = error as Error;
        thrown = failure.message ?? '写入失败';
      }
      expect(thrown.length > 0).assertTrue();
      const state = shapeExportState(thrown);
      expect(state.figureKept).assertTrue();
      expect(state.reason.length > 0).assertTrue();
      expect(shapeExportFilter({ level: 'SEALED', kind: 'scene', deleted: false })).assertFalse();
      expect(shapeExportFilter({ level: 'local_only', kind: 'voice', deleted: false })).assertFalse();
      expect(shapeExportFilter({ level: 'local_only', kind: 'scene', deleted: false })).assertTrue();
    });
  });
}
