import { beforeAll, describe, expect, it } from '@ohos/hypium';
import { Driver, ON } from '@ohos.UiTest';
import abilityDelegatorRegistry from '@ohos.app.ability.abilityDelegatorRegistry';
import { fileIo } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { writeExportBytes } from '../../../main/ets/export/ExportFileWriter';
import { SHAPE_EXPORT_PREFIX, shapeExportState } from '../../../main/ets/export/ShapeExport';

const BUNDLE_NAME = 'com.sunshinemahiru.cogitlucid';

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

/** The newest shape image in the sandbox export folder, or null when none was written. */
async function newestShapeImage(context: common.Context): Promise<string | null> {
  const directory = `${context.filesDir}/exports`;
  if (!fileIo.accessSync(directory)) {
    return null;
  }
  const names = fileIo.listFileSync(directory)
    .filter((name: string) => name.startsWith(SHAPE_EXPORT_PREFIX) && name.endsWith('.png'))
    .sort();
  return names.length === 0 ? null : `${directory}/${names[names.length - 1]}`;
}

/** Covers the figure export on a real device or emulator; the Previewer path degrades. */
export default function shapeExportTest() {
  describe('ShapeExport', () => {
    beforeAll(async () => {
      const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      await delegator.startAbility({ bundleName: BUNDLE_NAME, abilityName: 'EntryAbility' });
      await Driver.create().delayMs(2000);
      const driver = Driver.create();
      // First launch may sit on the onboarding screens; leaving them keeps this suite stable.
      const skip = await driver.findComponent(ON.id('onboard.skip'));
      if (skip !== null) {
        await skip.click();
        await driver.delayMs(800);
      }
    });

    it('writesTheFigureAndReadsItBack', 0, async () => {
      const driver = Driver.create();
      const mineEntry = await driver.waitForComponent(ON.id('trace.entry.mine'), 3000);
      await mineEntry.click();
      await driver.waitForComponent(ON.id('mine.shape'), 3000);
      const exportButton = await driver.waitForComponent(ON.id('mine.shape.export'), 3000);
      await exportButton.click();
      await driver.waitForComponent(ON.text('已导出：'), 5000);
      const context = await appContext();
      const image = await newestShapeImage(context);
      expect(image !== null).assertTrue();
      const bytes = await readBytes(image as string);
      expect(bytes.length > 0).assertTrue();
      // PNG magic number; a JPEG start (0xFF 0xD8) is accepted equally by the judgment.
      const isPng = bytes[0] === 0x89 && bytes[1] === 0x50;
      const isJpeg = bytes[0] === 0xFF && bytes[1] === 0xD8;
      expect(isPng || isJpeg).assertTrue();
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
      const driver = Driver.create();
      const figure = await driver.findComponent(ON.id('mine.shape'));
      expect(figure !== null).assertTrue();
    });
  });
}
