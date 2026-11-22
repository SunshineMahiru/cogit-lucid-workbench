import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { SecurityLevel } from '../model/SecurityLevel';
import { AppSettings, LlmProvider, defaultAppSettings, sanitizeAppSettings } from './AppSettings';
import { SETTINGS_KEYS, SETTINGS_STORE_NAME } from './SettingsKeys';
import { SecretStore } from './SecretStore';

/** Reads and writes user options through Preferences. */
export class SettingsStore {
  private prefs: preferences.Preferences;

  private constructor(prefs: preferences.Preferences) {
    this.prefs = prefs;
  }

  /** Opens the settings store; values persist across launches. */
  static async open(context: common.Context): Promise<SettingsStore> {
    const prefs = await preferences.getPreferences(context, { name: SETTINGS_STORE_NAME });
    return new SettingsStore(prefs);
  }

  /** Returns stored options, falling back to defaults for missing or malformed keys. */
  async load(): Promise<AppSettings> {
    const defaults = defaultAppSettings();
    const enabled = await this.prefs.get(SETTINGS_KEYS.LLM_ENABLED, defaults.llmEnabled);
    const provider = await this.prefs.get(SETTINGS_KEYS.LLM_PROVIDER, defaults.llmProvider);
    const baseUrl = await this.prefs.get(SETTINGS_KEYS.LLM_BASE_URL, defaults.llmBaseUrl);
    let baseUrlValue = typeof baseUrl === 'string' ? baseUrl : defaults.llmBaseUrl;
    if (baseUrlValue === 'http://127.0.0.1:4523/v1') {
      baseUrlValue = 'http://localhost:4523/v1';
    }
    const storedApiKey = await this.prefs.get(SETTINGS_KEYS.LLM_API_KEY, defaults.llmApiKey);
    let apiKey = await SecretStore.load();
    if (apiKey.length === 0 && typeof storedApiKey === 'string' && storedApiKey.length > 0) {
      // Migrate the old plaintext value once, then remove it from Preferences.
      await SecretStore.save(storedApiKey);
      await this.prefs.put(SETTINGS_KEYS.LLM_API_KEY, '');
      await this.prefs.flush();
      apiKey = storedApiKey;
    }
    const model = await this.prefs.get(SETTINGS_KEYS.LLM_MODEL, defaults.llmModel);
    const budget = await this.prefs.get(SETTINGS_KEYS.LLM_MONTHLY_BUDGET, defaults.llmMonthlyBudget);
    const level = await this.prefs.get(SETTINGS_KEYS.DEFAULT_LEVEL, defaults.defaultLevel);
    const monitorPaused = await this.prefs.get(SETTINGS_KEYS.MONITOR_PAUSED, defaults.monitorPaused);
    const subtractionEnabled = await this.prefs.get(SETTINGS_KEYS.SUBTRACTION_ENABLED, defaults.subtractionEnabled);
    const subtractionDemo = await this.prefs.get(SETTINGS_KEYS.SUBTRACTION_DEMO, defaults.subtractionDemo);
    const dailyLine = await this.prefs.get(SETTINGS_KEYS.DAILY_LINE_ENABLED, defaults.dailyLineEnabled);
    const reduceMotion = await this.prefs.get(SETTINGS_KEYS.REDUCE_MOTION, defaults.reduceMotion);
    let providerValue = typeof provider === 'string' ? provider as LlmProvider : defaults.llmProvider;
    // Legacy installs only had llm_enabled; preserve "on" as the local mock provider.
    if (enabled === true && providerValue === 'template') {
      providerValue = 'mock';
    }
    return sanitizeAppSettings({
      llmEnabled: typeof enabled === 'boolean' ? enabled : defaults.llmEnabled,
      llmProvider: providerValue,
      llmBaseUrl: baseUrlValue,
      llmApiKey: typeof apiKey === 'string' ? apiKey : defaults.llmApiKey,
      llmModel: typeof model === 'string' ? model : defaults.llmModel,
      llmMonthlyBudget: typeof budget === 'number' ? budget : defaults.llmMonthlyBudget,
      defaultLevel: typeof level === 'string' ? level as SecurityLevel : defaults.defaultLevel,
      monitorPaused: typeof monitorPaused === 'boolean' ? monitorPaused : defaults.monitorPaused,
      subtractionEnabled: typeof subtractionEnabled === 'boolean' ? subtractionEnabled : defaults.subtractionEnabled,
      subtractionDemo: typeof subtractionDemo === 'boolean' ? subtractionDemo : defaults.subtractionDemo,
      dailyLineEnabled: typeof dailyLine === 'boolean' ? dailyLine : defaults.dailyLineEnabled,
      reduceMotion: typeof reduceMotion === 'boolean' ? reduceMotion : defaults.reduceMotion
    });
  }

  /** Restores non-secret options without touching the device-local model key. */
  static async savePreferencesOnly(context: common.Context, settings: AppSettings): Promise<void> {
    const safe = sanitizeAppSettings(settings);
    const prefs = await preferences.getPreferences(context, { name: SETTINGS_STORE_NAME });
    await prefs.put(SETTINGS_KEYS.LLM_ENABLED, safe.llmEnabled);
    await prefs.put(SETTINGS_KEYS.LLM_PROVIDER, safe.llmProvider);
    await prefs.put(SETTINGS_KEYS.LLM_BASE_URL, safe.llmBaseUrl);
    await prefs.put(SETTINGS_KEYS.LLM_MODEL, safe.llmModel);
    await prefs.put(SETTINGS_KEYS.LLM_MONTHLY_BUDGET, safe.llmMonthlyBudget);
    await prefs.put(SETTINGS_KEYS.DEFAULT_LEVEL, safe.defaultLevel);
    await prefs.put(SETTINGS_KEYS.MONITOR_PAUSED, safe.monitorPaused);
    await prefs.put(SETTINGS_KEYS.SUBTRACTION_ENABLED, safe.subtractionEnabled);
    await prefs.put(SETTINGS_KEYS.SUBTRACTION_DEMO, safe.subtractionDemo);
    await prefs.put(SETTINGS_KEYS.DAILY_LINE_ENABLED, safe.dailyLineEnabled);
    await prefs.put(SETTINGS_KEYS.REDUCE_MOTION, safe.reduceMotion);
    await prefs.flush();
  }

  /** Persists sanitized options and flushes them to disk. */
  async save(settings: AppSettings): Promise<void> {
    const safe = sanitizeAppSettings(settings);
    const stored = await SecretStore.save(safe.llmApiKey);
    if (!stored) {
      throw new Error('无法写入系统密钥库');
    }
    await this.prefs.put(SETTINGS_KEYS.LLM_ENABLED, safe.llmEnabled);
    await this.prefs.put(SETTINGS_KEYS.LLM_PROVIDER, safe.llmProvider);
    await this.prefs.put(SETTINGS_KEYS.LLM_BASE_URL, safe.llmBaseUrl);
    await this.prefs.put(SETTINGS_KEYS.LLM_API_KEY, '');
    await this.prefs.put(SETTINGS_KEYS.LLM_MODEL, safe.llmModel);
    await this.prefs.put(SETTINGS_KEYS.LLM_MONTHLY_BUDGET, safe.llmMonthlyBudget);
    await this.prefs.put(SETTINGS_KEYS.DEFAULT_LEVEL, safe.defaultLevel);
    await this.prefs.put(SETTINGS_KEYS.MONITOR_PAUSED, safe.monitorPaused);
    await this.prefs.put(SETTINGS_KEYS.SUBTRACTION_ENABLED, safe.subtractionEnabled);
    await this.prefs.put(SETTINGS_KEYS.SUBTRACTION_DEMO, safe.subtractionDemo);
    await this.prefs.put(SETTINGS_KEYS.DAILY_LINE_ENABLED, safe.dailyLineEnabled);
    await this.prefs.put(SETTINGS_KEYS.REDUCE_MOTION, safe.reduceMotion);
    await this.prefs.flush();
  }

  /** Prompt ids the author refused; refused questions are never shown again. */
  async loadRefusedPrompts(): Promise<string[]> {
    const raw = await this.prefs.get(SETTINGS_KEYS.PROMPT_REFUSED, '[]');
    if (typeof raw !== 'string') {
      return [];
    }
    try {
      const parsed: string[] = JSON.parse(raw);
      return Array.isArray(parsed) ? parsed : [];
    } catch (error) {
      return [];
    }
  }

  async saveRefusedPrompts(ids: string[]): Promise<void> {
    await this.prefs.put(SETTINGS_KEYS.PROMPT_REFUSED, JSON.stringify(ids));
    await this.prefs.flush();
  }
}
