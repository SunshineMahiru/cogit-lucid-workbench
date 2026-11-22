import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { isHexColor } from '../theme/Contrast';
import { setBrandColor } from '../theme/BrandState';

const STORE_NAME = 'cogit_brand';
const COLOR_KEY = 'brand_color';

/** The author's own primary colour, kept on the device; empty keeps the built-in palette. */
export class BrandStore {
  private prefs: preferences.Preferences;

  private constructor(prefs: preferences.Preferences) {
    this.prefs = prefs;
  }

  static async open(context: common.Context): Promise<BrandStore> {
    const prefs = await preferences.getPreferences(context, { name: STORE_NAME });
    return new BrandStore(prefs);
  }

  async load(): Promise<string> {
    const raw = await this.prefs.get(COLOR_KEY, '');
    const value = typeof raw === 'string' ? raw : '';
    return isHexColor(value) ? value.trim().toUpperCase() : '';
  }

  /** Loads the colour and puts it into effect for the running interface. */
  async activate(): Promise<string> {
    const value = await this.load();
    setBrandColor(value);
    return value;
  }

  async save(hex: string): Promise<string> {
    const value = isHexColor(hex) ? hex.trim().toUpperCase() : '';
    await this.prefs.put(COLOR_KEY, value);
    await this.prefs.flush();
    setBrandColor(value);
    return value;
  }
}