import { describe, it, expect, beforeAll, beforeEach } from '@ohos/hypium';
import { Driver, ON } from '@ohos.UiTest';
import abilityDelegatorRegistry from '@ohos.app.ability.abilityDelegatorRegistry';

const BUNDLE_NAME = 'com.sunshinemahiru.cogitlucid';
const WAIT_MS = 12000;

let driver: Driver;

/** Polls one id with short calls so no single UI command blocks the runner. */
async function waitForId(id: string, timeoutMs: number): Promise<void> {
  const deadline = Date.now() + timeoutMs;
  while (Date.now() < deadline) {
    const found = await driver.findComponent(ON.id(id));
    if (found !== null) {
      return;
    }
    await driver.delayMs(300);
  }
  throw new Error(`component not found: ${id}`);
}

/** Returns to the trace root whether the app is on a pushed page or on another root tab. */
async function goTrace(): Promise<void> {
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
      driver = Driver.create();
      await driver.delayMs(2000);
    });

    beforeEach(async () => {
      await goTrace();
    });

    it('showsTraceRoot', 0, async () => {
      await waitForId('trace.header.date', WAIT_MS);
    });

    it('opensMineAndSettingsModelTiers', 0, async () => {
      await waitForId('shell.tab.mine', WAIT_MS);
      const mineTab = await driver.findComponent(ON.id('shell.tab.mine'));
      expect(mineTab !== null).assertTrue();
      await mineTab.click();
      await waitForId('mine.entry.analytics', WAIT_MS);
      const settings = await driver.findComponent(ON.id('mine.shortcut.settings'));
      expect(settings !== null).assertTrue();
      await settings.click();
      await waitForId('settings_provider_template', WAIT_MS);
      await waitForId('settings_provider_model', WAIT_MS);
    });

    it('opensAnalyticsAndReturns', 0, async () => {
      await waitForId('shell.tab.mine', WAIT_MS);
      const mineTab = await driver.findComponent(ON.id('shell.tab.mine'));
      expect(mineTab !== null).assertTrue();
      await mineTab.click();
      await waitForId('mine.entry.analytics', WAIT_MS);
      const analytics = await driver.findComponent(ON.id('mine.entry.analytics'));
      expect(analytics !== null).assertTrue();
      await analytics.click();
      await waitForId('analytics_refresh', WAIT_MS);
      await waitForId('analytics_demo_toggle', WAIT_MS);
      const back = await driver.findComponent(ON.id('nav.destination.back'));
      expect(back !== null).assertTrue();
      await back.click();
      await waitForId('mine.entry.analytics', WAIT_MS);
    });
  });
}
