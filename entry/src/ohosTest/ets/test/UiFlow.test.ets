import { describe, it, expect, beforeAll, beforeEach } from '@ohos/hypium';
import { Driver, ON } from '@ohos.UiTest';
import abilityDelegatorRegistry from '@ohos.app.ability.abilityDelegatorRegistry';

const BUNDLE_NAME = 'com.sunshinemahiru.cogitlucid';

/** Returns to the trace root whether the app is on a pushed page or on another root tab. */
async function goTrace(driver: Driver): Promise<void> {
  for (let attempt = 0; attempt < 3; attempt += 1) {
    const tab = await driver.findComponent(ON.id('shell.tab.trace'));
    if (tab !== null) {
      await tab.click();
      await driver.delayMs(600);
      return;
    }
    await driver.pressBack();
    await driver.delayMs(600);
  }
}

/** Covers the four-position shell, the settings model tiers and the analytics dashboard. */
export default function shellFlowTest() {
  describe('ShellFlow', () => {
    beforeAll(async () => {
      const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      await delegator.startAbility({ bundleName: BUNDLE_NAME, abilityName: 'EntryAbility' });
      await Driver.create().delayMs(2000);
    });

    beforeEach(async () => {
      const driver = Driver.create();
      await goTrace(driver);
    });

    it('showsTraceRoot', 0, async () => {
      const driver = Driver.create();
      await driver.waitForComponent(ON.id('trace.header.date'), 3000);
      const input = await driver.findComponent(ON.id('trace_capture_input'));
      expect(input !== null).assertTrue();
    });

    it('opensMineAndSettingsModelTiers', 0, async () => {
      const driver = Driver.create();
      const mineTab = await driver.findComponent(ON.id('shell.tab.mine'));
      expect(mineTab !== null).assertTrue();
      await mineTab.click();
      await driver.waitForComponent(ON.id('mine.entry.analytics'), 3000);
      const settings = await driver.findComponent(ON.id('mine.shortcut.settings'));
      expect(settings !== null).assertTrue();
      await settings.click();
      await driver.waitForComponent(ON.id('settings_provider_template'), 3000);
      const modelTier = await driver.findComponent(ON.id('settings_provider_model'));
      expect(modelTier !== null).assertTrue();
    });

    it('opensAnalyticsAndReturns', 0, async () => {
      const driver = Driver.create();
      const mineTab = await driver.findComponent(ON.id('shell.tab.mine'));
      expect(mineTab !== null).assertTrue();
      await mineTab.click();
      await driver.waitForComponent(ON.id('mine.entry.analytics'), 3000);
      const analytics = await driver.findComponent(ON.id('mine.entry.analytics'));
      expect(analytics !== null).assertTrue();
      await analytics.click();
      await driver.waitForComponent(ON.id('chart_section_toggle_calibration'), 3000);
      const calibration = await driver.findComponent(ON.id('chart_section_toggle_calibration'));
      expect(calibration !== null).assertTrue();
      await driver.pressBack();
      await driver.waitForComponent(ON.id('mine.entry.analytics'), 3000);
    });
  });
}
