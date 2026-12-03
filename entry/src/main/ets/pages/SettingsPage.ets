import { bundleManager, common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { showFeedback } from '../components/Feedback';
import { OfficialTokens } from '../theme/OfficialTokens';
import { officialSheetType } from '../components/OfficialSheets';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard, OfficialListRow, OfficialSectionTitle, OfficialSkeleton } from '../components/OfficialBlocks';
import { OfficialPrimaryButton } from '../components/OfficialButtons';
import { OfficialStatusPill, OfficialStatusTone } from '../components/OfficialStatusPill';
import { notifyHomeRefresh } from '../app/HomeRefreshBus';
import { notifyProfileRefresh } from '../app/ProfileRefreshBus';
import { requestTabRefresh } from '../app/TabRefreshBus';
import { TabKey } from '../navigation/TabItems';
import { DemoSeedService } from '../settings/DemoSeedService';
import { profileCache } from '../profile/ProfileCache';
import {
  AppSettings,
  LlmProvider,
  LlmSpendStore,
  MAX_MONTHLY_BUDGET,
  SettingsStore,
  defaultAppSettings,
  sanitizeAppSettings
} from '../settings';
import { MetaStateStore } from '../settings/MetaStateStore';
import {
  FatigueThresholds,
  defaultThresholds,
  sanitizeThresholds
} from '../analysis/meta/Fatigue';
import { BackupService, RestoreOutcome, RestoreReport } from '../settings/BackupService';
import { BackupOptionsStore } from '../settings/BackupOptionsStore';
import { BackupCopy, BackupInventory } from '../settings/BackupInventory';
import { ROUTES } from '../navigation/Routes';
import { ExportService, totalExportRecords, ExportOptions, carriesLocalContent, describeExportOptions } from '../export';
import { SecurityLevel } from '../model/SecurityLevel';
import { DbHelper, getSchemaIssues } from '../db/DbHelper';
import { DebugFaults } from '../app/DebugFaults';
import BuildProfile from 'BuildProfile';
import { DebugPanel } from '../components/settings/DebugPanel';
import { DataManagementCard } from '../components/settings/DataManagementCard';
import { securityLevelText } from '../note';
import { TextButton } from '../components/TextButton';
import { setReduceMotion } from '../theme/MotionState';

interface ModelOption {
  id: string;
  label: string;
}

const MODEL_OPTIONS: ModelOption[] = [
  { id: 'glm-4.7-flash', label: 'GLM-4.7-Flash' },
  { id: 'deepseek-v4-flash', label: 'DeepSeek V4-Flash' }
];

const DOMAIN = 0x0000;
const TAG = 'CogitLucidSettings';

/** Settings: review LLM, default security level, Markdown export and privacy notes. */
@ComponentV2
export struct SettingsPage {
  @Local settings: AppSettings = defaultAppSettings();
  @Local isLoading: boolean = true;
  @Local isSaving: boolean = false;
  @Local isDirty: boolean = false;
  @Local isExporting: boolean = false;
  @Local exportLocalOnly: boolean = false;
  @Local exportStatements: boolean = false;
  @Local exportDemo: boolean = false;
  @Local exportHistory: boolean = false;
  @Local schemaIssueCount: number = 0;
  @Local backupIncludeBackgrounds: boolean = false;
  @Local safetyCount: number = 0;
  @Local safetyLatest: string = '';
  @Local safetyCopies: BackupCopy[] = [];
  @Local lastExportName: string = '';
  @Local lastExportPath: string = '';
  @Local lastExportChars: number = 0;
  @Local lastExportTotal: number = 0;
  @Local publicExportName: string = '';
  @Local publicExportPath: string = '';
  @Local publicExportChars: number = 0;
  @Local publicExportTotal: number = 0;
  @Local spentYuan: number = 0;
  @Local dataBusy: boolean = false;
  @Local clearArmed: boolean = false;
  @Local encryptionFallback: boolean = false;
  @Local thresholdCycles: string = '';
  @Local thresholdShare: string = '';
  @Local thresholdAlertDays: string = '';
  @Local thresholdReduceAt: string = '';
  @Local thresholdNotice: string = '';
  @Local demoTraceCount: number = 0;
  @Local demoBusy: boolean = false;
  @Local demoReadable: boolean = true;
  @Local demoConfirmVisible: boolean = false;
  @Local demoNotice: string = '';
  @Local demoError: string = '';
  @Local aboutVisible: boolean = false;
  @Local versionName: string = '';
  private store: SettingsStore | null = null;
  private metaStore: MetaStateStore | null = null;
  private hostContext: common.Context | null = null;
  private navStack: NavPathStack = new NavPathStack();

  private showToast(message: string): void {
    try {
      showFeedback(this.getUIContext(), message);
    } catch (error) {
    }
  }

  private async loadVersion(): Promise<void> {
    try {
      const info = await bundleManager.getBundleInfoForSelf(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT);
      this.versionName = info.versionName;
    } catch (error) {
      this.versionName = '';
    }
  }

  async aboutToAppear(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.isLoading = false;
      return;
    }
    this.hostContext = context;
    this.loadVersion();
    this.encryptionFallback = DbHelper.usesPlaintextFallback() ||
      DebugFaults.encryptionFallback(context);
    try {
      this.store = await SettingsStore.open(context);
      this.settings = await this.store.load();
      try {
        const spend = await LlmSpendStore.open(context);
        this.spentYuan = (await spend.load()).spentYuan;
      } catch (error) {
        this.spentYuan = 0;
      }
      try {
        this.backupIncludeBackgrounds = await (await BackupOptionsStore.open(context)).includeBackgrounds();
      } catch (error) {
        this.backupIncludeBackgrounds = false;
      }
      await this.loadSafetyCopies();
      await this.loadThresholds(context);
      await this.loadDemoState();
      this.schemaIssueCount = getSchemaIssues().length;
      this.isLoading = false;
    } catch (error) {
      this.isLoading = false;
      this.showToast('设置读取失败，已使用默认值');
    }
  }

  private async loadThresholds(context: common.Context): Promise<void> {
    try {
      this.metaStore = await MetaStateStore.open(context);
      const meta = await this.metaStore.load();
      this.fillThresholdFields(meta.thresholds);
    } catch (error) {
      this.fillThresholdFields(defaultThresholds());
    }
  }

  private fillThresholdFields(thresholds: FatigueThresholds): void {
    this.thresholdCycles = `${thresholds.minCycles}`;
    this.thresholdShare = `${Math.round(thresholds.internalCommandShare * 100)}`;
    this.thresholdAlertDays = `${thresholds.alertDays}`;
    this.thresholdReduceAt = `${thresholds.reduceAt}`;
  }

  /** Reads the trace total; only an empty library may load the synthetic package. */
  private async loadDemoState(): Promise<void> {
    if (this.hostContext === null) {
      return;
    }
    try {
      const service = await DemoSeedService.open(this.hostContext);
      this.demoTraceCount = await service.traceCount();
      this.demoReadable = true;
    } catch (error) {
      this.demoTraceCount = 0;
      this.demoReadable = false;
    }
  }

  private demoCanLoad(): boolean {
    return this.demoReadable && !this.demoBusy && this.demoTraceCount === 0;
  }

  private demoBlockedReason(): string {
    if (!this.demoReadable) {
      return '暂时读不到痕迹总数。重新打开设置页后再试。';
    }
    if (this.demoTraceCount > 0) {
      return '库里已有记录，载入会混入真实记录。清空全部数据后才能载入。';
    }
    return '';
  }

  private requestDemoSeed(): void {
    if (!this.demoCanLoad()) {
      return;
    }
    this.demoError = '';
    this.demoConfirmVisible = true;
  }

  /** Writes one row at a time; a failure keeps the written part and the retry resumes there. */
  private async seedDemoData(): Promise<void> {
    if (this.demoBusy || this.hostContext === null) {
      return;
    }
    this.demoConfirmVisible = false;
    this.demoBusy = true;
    this.demoNotice = '';
    this.demoError = '';
    try {
      const service = await DemoSeedService.open(this.hostContext);
      const report = await service.seedDemoPackage(this.hostContext);
      if (report.failure.length > 0) {
        this.demoError = report.failure;
      } else {
        this.demoNotice = report.inserted > 0 ?
          `已载入 ${report.inserted} 条合成记录。` : '演示数据已经在本机。';
      }
      await this.loadDemoState();
      notifyHomeRefresh();
      notifyProfileRefresh();
      requestTabRefresh(TabKey.TRACE);
      requestTabRefresh(TabKey.RUN);
      requestTabRefresh(TabKey.LIMIT);
    } catch (error) {
      this.demoError = '数据库没有打开，载入没有开始。可以重试。';
    } finally {
      this.demoBusy = false;
    }
  }

  /** Writes one threshold set per valid keystroke; invalid text leaves the stored value alone. */
  private async writeThresholds(): Promise<void> {
    if (this.hostContext === null) {
      return;
    }
    const cyclesText = this.thresholdCycles.trim();
    const shareText = this.thresholdShare.trim();
    const daysText = this.thresholdAlertDays.trim();
    const reduceText = this.thresholdReduceAt.trim();
    if (cyclesText.length === 0 || shareText.length === 0 ||
      daysText.length === 0 || reduceText.length === 0) {
      return;
    }
    const cycles = Number(cyclesText);
    const share = Number(shareText);
    const days = Number(daysText);
    const reduceAt = Number(reduceText);
    if (!Number.isFinite(cycles) || !Number.isFinite(share) ||
      !Number.isFinite(days) || !Number.isFinite(reduceAt)) {
      return;
    }
    try {
      if (this.metaStore === null) {
        this.metaStore = await MetaStateStore.open(this.hostContext);
      }
      await this.metaStore.setThresholds(sanitizeThresholds({
        minCycles: cycles,
        internalCommandShare: share / 100,
        alertDays: days,
        reduceAt: reduceAt
      }));
      this.thresholdNotice = '';
    } catch (error) {
      this.thresholdNotice = '门槛没写进去';
      await this.loadThresholds(this.hostContext);
    }
  }

  private async resetThresholds(): Promise<void> {
    if (this.hostContext === null) {
      return;
    }
    const defaults = defaultThresholds();
    try {
      if (this.metaStore === null) {
        this.metaStore = await MetaStateStore.open(this.hostContext);
      }
      await this.metaStore.setThresholds(defaults);
      this.fillThresholdFields(defaults);
      this.thresholdNotice = '';
    } catch (error) {
      this.thresholdNotice = '门槛没写进去';
      await this.loadThresholds(this.hostContext);
    }
  }

  private withProvider(provider: LlmProvider): void {
    this.settings = this.copySettings(provider, this.settings.llmModel, this.settings.llmMonthlyBudget,
      this.settings.defaultLevel, this.settings.llmBaseUrl, this.settings.llmApiKey);
    this.isDirty = true;
  }

  private withModel(model: string): void {
    this.settings = this.copySettings(this.settings.llmProvider, model, this.settings.llmMonthlyBudget,
      this.settings.defaultLevel, this.settings.llmBaseUrl, this.settings.llmApiKey);
    this.isDirty = true;
  }

  private withBudget(budget: number): void {
    this.settings = this.copySettings(this.settings.llmProvider, this.settings.llmModel, Math.round(budget),
      this.settings.defaultLevel, this.settings.llmBaseUrl, this.settings.llmApiKey);
    this.isDirty = true;
  }

  private withLevel(level: SecurityLevel): void {
    this.settings = this.copySettings(this.settings.llmProvider, this.settings.llmModel,
      this.settings.llmMonthlyBudget, level, this.settings.llmBaseUrl, this.settings.llmApiKey);
    this.isDirty = true;
  }

  private withBaseUrl(baseUrl: string): void {
    this.settings = this.copySettings(this.settings.llmProvider, this.settings.llmModel,
      this.settings.llmMonthlyBudget, this.settings.defaultLevel, baseUrl, this.settings.llmApiKey);
    this.isDirty = true;
  }

  private withApiKey(apiKey: string): void {
    this.settings = this.copySettings(this.settings.llmProvider, this.settings.llmModel,
      this.settings.llmMonthlyBudget, this.settings.defaultLevel, this.settings.llmBaseUrl, apiKey);
    this.isDirty = true;
  }

  private copySettings(provider: LlmProvider, model: string, budget: number, level: SecurityLevel,
    baseUrl: string, apiKey: string): AppSettings {
    return {
      llmEnabled: provider !== 'template',
      llmProvider: provider,
      llmBaseUrl: baseUrl,
      llmApiKey: apiKey,
      llmModel: model,
      llmMonthlyBudget: budget,
      defaultLevel: level,
      monitorPaused: this.settings.monitorPaused,
      subtractionEnabled: this.settings.subtractionEnabled,
      subtractionDemo: this.settings.subtractionDemo,
      dailyLineEnabled: this.settings.dailyLineEnabled,
      reduceMotion: this.settings.reduceMotion,
      ringsEnabled: this.settings.ringsEnabled,
      encounterEnabled: this.settings.encounterEnabled,
      freeThinkEnabled: this.settings.freeThinkEnabled,
      quietRoomEnabled: this.settings.quietRoomEnabled,
      shapeEnabled: this.settings.shapeEnabled
    };
  }

  private async save(): Promise<void> {
    if (this.isSaving) {
      return;
    }
    if (this.store === null) {
      this.showToast('设置存储未就绪');
      return;
    }
    this.isSaving = true;
    try {
      this.settings = sanitizeAppSettings(this.settings);
      await this.store.save(this.settings);
      setReduceMotion(this.settings.reduceMotion);
      this.isDirty = false;
      this.showToast('设置已保存');
    } catch (error) {
      this.showToast('保存失败，请重试');
    } finally {
      this.isSaving = false;
    }
  }

  private async shareExport(): Promise<void> {
    if (this.isExporting || this.hostContext === null) {
      return;
    }
    this.isExporting = true;
    try {
      const service = await ExportService.open(this.hostContext);
      const result = await service.exportPublicMarkdown(this.hostContext, Date.now());
      this.publicExportName = result.fileName;
      this.publicExportPath = result.filePath;
      this.publicExportChars = result.charCount;
      this.publicExportTotal = totalExportRecords(result.counts);
      this.getUIContext().showAlertDialog({
        title: '公共副本预览',
        message: `文件：${this.publicExportName}\n${this.publicExportChars} 字符 · 共 ${this.publicExportTotal} 条记录\n已隐藏仅本地内容、对方陈述、锚点理由与请求元数据。\n分享后文件会离开本机，可能被其他应用读取。`,
        primaryButton: {
          value: '取消',
          action: () => {
          }
        },
        secondaryButton: {
          value: '继续分享',
          action: () => {
            this.doShare();
          }
        }
      });
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'public export failed: %{private}s', (error as Error).message);
      this.showToast('公共副本生成失败；请检查存储空间');
    } finally {
      this.isExporting = false;
    }
  }

  private async doShare(): Promise<void> {
    if (this.hostContext === null || this.publicExportPath.length === 0) {
      return;
    }
    try {
      const service = await ExportService.open(this.hostContext);
      await service.share(this.hostContext, this.publicExportPath);
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'share export failed: %{private}s', (error as Error).message);
      this.showToast('系统分享暂不可用，请使用另存为');
    }
  }

  private async backupData(): Promise<void> {
    if (this.hostContext === null || this.dataBusy) {
      return;
    }
    this.dataBusy = true;
    try {
      const name = await BackupService.backupToUser(this.hostContext);
      this.showToast(name.length > 0 ? `已备份 ${name}` : '已生成备份，但未另存');
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'backup failed: %{private}s', (error as Error).message);
      this.showToast('备份失败；请检查存储空间或目录权限');
    } finally {
      this.dataBusy = false;
    }
  }

  private confirmRestore(): void {
    if (this.safetyCount === 0) {
      this.restoreData();
      return;
    }
    this.getUIContext().showAlertDialog({
      title: '恢复旧备份？',
      message: `本机已有 ${this.safetyCount} 份恢复前副本。恢复旧备份可能带回已删除的记录；当前数据库会先另存一份再替换。`,
      primaryButton: {
        value: '继续恢复',
        action: () => {
          this.restoreData();
        }
      },
      secondaryButton: {
        value: '取消',
        action: () => {
        }
      }
    });
  }

  private confirmDeleteCopy(copy: BackupCopy): void {
    this.getUIContext().showAlertDialog({
      title: '删除这份安全副本？',
      message: `${formatCopyTime(copy.createdAt)} · ${copy.name}\n删除后无法再从这份副本回退。`,
      primaryButton: {
        value: '删除',
        action: () => {
          this.deleteCopy(copy.name);
        }
      },
      secondaryButton: {
        value: '取消',
        action: () => {
        }
      }
    });
  }

  private async deleteCopy(name: string): Promise<void> {
    if (this.hostContext === null) {
      return;
    }
    const removed = await BackupInventory.deleteOne(this.hostContext, name);
    await this.loadSafetyCopies();
    this.showToast(removed ? '已删除该安全副本' : '删除失败，请检查文件权限');
  }

  private async restoreData(): Promise<void> {
    if (this.hostContext === null || this.dataBusy) {
      return;
    }
    this.dataBusy = true;
    try {
      const report = await BackupService.restoreFromUser(this.hostContext);
      if (report.outcome === RestoreOutcome.CANCELLED) {
        this.showToast('未选择备份文件');
        return;
      }
      this.showRestoreReport(report);
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'restore failed: %{private}s', (error as Error).message);
      this.showToast('恢复失败；请确认文件是本应用导出的备份');
    } finally {
      this.dataBusy = false;
    }
  }

  private showRestoreReport(report: RestoreReport): void {
    const lines: string[] = [
      `记录：${report.records ? '已恢复' : '未恢复'}`,
      `设置：${report.settings ? '已恢复' : '未恢复'}`,
      `身份：${report.profile ? '已恢复' : '未恢复'}`,
      `背景：${report.backgrounds ? report.backgroundNote : '未恢复，' + report.backgroundNote}`
    ];
    const allDone = report.outcome === RestoreOutcome.RESTORED;
    this.getUIContext().showAlertDialog({
      title: allDone ? '恢复完成' : '部分恢复完成',
      message: `${lines.join('\n')}\n\n恢复前已保留当前数据库副本。建议重启应用后核对。`,
      primaryButton: {
        value: '知道了',
        action: () => {
        }
      }
    });
  }

  /** Debug only: makes the next launch report an unencrypted store. */
  private simulateEncryptionFailure(): void {
    if (this.hostContext === null) {
      this.showToast('运行环境未就绪');
      return;
    }
    DebugFaults.enableEncryptionFallback(this.hostContext);
    this.showToast('已开启加密失败模拟，重启应用后生效');
  }

  /** Debug only: makes the next restore fail after the database has been replaced. */
  private simulateRestoreFailure(): void {
    if (this.hostContext === null) {
      this.showToast('运行环境未就绪');
      return;
    }
    DebugFaults.enableRestoreFailure(this.hostContext);
    this.showToast('已开启恢复失败模拟，下次恢复会返回部分成功');
  }

  private clearDebugFlags(): void {
    if (this.hostContext === null) {
      this.showToast('运行环境未就绪');
      return;
    }
    const cleared = DebugFaults.clear(this.hostContext);
    this.encryptionFallback = DbHelper.usesPlaintextFallback() || DebugFaults.encryptionFallback(this.hostContext);
    this.showToast(cleared ? '调试标记已清除' : '没有调试标记');
  }

  /** Clears the failed-encryption marker; the next launch retries the rekey. */
  private retryEncryption(): void {
    if (this.hostContext === null) {
      this.showToast('运行环境未就绪');
      return;
    }
    const clearedFlag = DbHelper.clearEncryptionFailure(this.hostContext);
    const clearedDebug = DebugFaults.clear(this.hostContext);
    this.showToast(clearedFlag || clearedDebug ? '已登记重试，重启应用后将再次尝试加密' : '没有需要重试的加密失败记录');
    this.encryptionFallback = DbHelper.usesPlaintextFallback() || DebugFaults.encryptionFallback(this.hostContext);
  }

  /** Re-reads local records so the home header counters reflect the latest data. */
  private refreshHome(): void {
    notifyHomeRefresh();
    this.showToast('首页数据已刷新');
  }

  private async clearData(): Promise<void> {
    if (this.hostContext === null || this.dataBusy) {
      return;
    }
    if (!this.clearArmed) {
      this.clearArmed = true;
      this.showToast('再次点击“确认清空”才会删除全部记录');
      return;
    }
    this.dataBusy = true;
    try {
      await BackupService.clearAll(this.hostContext);
      profileCache.reset();
      notifyHomeRefresh();
      notifyProfileRefresh();
      await this.loadDemoState();
      this.clearArmed = false;
      this.showToast('全部记录、设置与本地文件已清空');
    } catch (error) {
      this.showToast('清空失败，请重试');
    } finally {
      this.dataBusy = false;
    }
  }

  private async loadSafetyCopies(): Promise<void> {
    if (this.hostContext === null) {
      return;
    }
    try {
      const copies = await BackupInventory.list(this.hostContext);
      this.safetyCopies = copies;
      this.safetyCount = copies.length;
      this.safetyLatest = copies.length > 0 ? formatCopyTime(copies[0].createdAt) : '';
    } catch (error) {
      this.safetyCopies = [];
      this.safetyCount = 0;
      this.safetyLatest = '';
    }
  }

  private confirmClearSafetyCopies(): void {
    if (this.safetyCount === 0) {
      return;
    }
    this.getUIContext().showAlertDialog({
      title: '清理本机安全副本？',
      message: `会删除 ${this.safetyCount} 份恢复前自动保留的数据库副本。删除后无法再从这些副本回退。`,
      primaryButton: {
        value: '清理',
        action: () => {
          this.clearSafetyCopies();
        }
      },
      secondaryButton: {
        value: '取消',
        action: () => {
        }
      }
    });
  }

  private async clearSafetyCopies(): Promise<void> {
    if (this.hostContext === null) {
      return;
    }
    try {
      const removed = await BackupInventory.deleteAll(this.hostContext);
      await this.loadSafetyCopies();
      this.showToast(`已清理 ${removed} 份安全副本`);
    } catch (error) {
      this.showToast('清理失败，请重试');
    }
  }

  private async toggleBackupBackgrounds(): Promise<void> {
    if (this.hostContext === null) {
      return;
    }
    const next = !this.backupIncludeBackgrounds;
    try {
      await (await BackupOptionsStore.open(this.hostContext)).saveIncludeBackgrounds(next);
      this.backupIncludeBackgrounds = next;
      this.showToast(next ? '背景图片会写入备份' : '背景图片不写入备份');
    } catch (error) {
      this.showToast('保存失败，请重试');
    }
  }

  private currentExportOptions(): ExportOptions {
    return {
      includeLocalOnly: this.exportLocalOnly,
      includeOtherStatements: this.exportStatements,
      includeDemoRecords: this.exportDemo,
      includeHistory: this.exportHistory
    };
  }

  private requestExport(): void {
    if (this.isExporting) {
      return;
    }
    const options = this.currentExportOptions();
    if (!carriesLocalContent(options)) {
      this.exportMarkdown();
      return;
    }
    this.getUIContext().showAlertDialog({
      title: '文件会离开应用沙箱',
      message: '你选择了仅本地内容或对方陈述原文。导出文件可以被其他应用打开，也可能被分享出去。',
      primaryButton: {
        value: '继续导出',
        action: () => {
          this.exportMarkdown();
        }
      },
      secondaryButton: {
        value: '取消',
        action: () => {
        }
      }
    });
  }

  private async exportMarkdown(): Promise<void> {
    if (this.isExporting) {
      return;
    }
    if (this.hostContext === null) {
      this.showToast('运行环境未就绪');
      return;
    }
    this.isExporting = true;
    try {
      const service = await ExportService.open(this.hostContext);
      const result = await service.exportMarkdown(this.hostContext, Date.now(), this.currentExportOptions());
      this.lastExportName = result.fileName;
      this.lastExportPath = result.filePath;
      this.lastExportChars = result.charCount;
      this.lastExportTotal = totalExportRecords(result.counts);
      const saved = await service.saveAs(this.hostContext, result);
      this.showToast(saved ? `已另存为 ${result.fileName}` : '已生成，但未另存');
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'export failed: %{private}s', (error as Error).message);
      this.showToast('导出失败；请检查存储空间或选择其他目录');
    } finally {
      this.isExporting = false;
    }
  }

  @Builder
  providerChip(label: string, provider: LlmProvider) {
    Text(label)
      .id(`settings_provider_${provider}`)
      .fontSize(OfficialTokens.font.bodyS)
      .fontColor(this.settings.llmProvider === provider ?
        OfficialTokens.color.onBrand : OfficialTokens.color.onEmphasize)
      .padding({
        left: OfficialTokens.size.gapM,
        right: OfficialTokens.size.gapM
      })
      .height(OfficialTokens.metric.compactActionVp)
      .backgroundColor(this.settings.llmProvider === provider ?
        OfficialTokens.color.brand : OfficialTokens.color.emphasize)
      .borderRadius(OfficialTokens.metric.compactActionVp / 2)
      .textAlign(TextAlign.Center)
      .onClick(() => {
        this.withProvider(provider);
      })
  }

  @Builder
  modelChip(option: ModelOption) {
    Text(option.label)
      .fontSize(OfficialTokens.font.bodyS)
      .fontColor(this.settings.llmModel === option.id ?
        OfficialTokens.color.onBrand : OfficialTokens.color.onEmphasize)
      .padding({
        left: OfficialTokens.size.gapM,
        right: OfficialTokens.size.gapM
      })
      .height(OfficialTokens.metric.compactActionVp)
      .backgroundColor(this.settings.llmModel === option.id ?
        OfficialTokens.color.brand : OfficialTokens.color.emphasize)
      .borderRadius(OfficialTokens.metric.compactActionVp / 2)
      .textAlign(TextAlign.Center)
      .margin({ right: OfficialTokens.metric.gapSVp, bottom: OfficialTokens.metric.gapSVp })
      .onClick(() => {
        this.withModel(option.id);
      })
  }

  @Builder
  levelChip(level: SecurityLevel) {
    Text(securityLevelText(level))
      .fontSize(OfficialTokens.font.bodyS)
      .fontColor(this.settings.defaultLevel === level ?
        OfficialTokens.color.onBrand : OfficialTokens.color.onEmphasize)
      .padding({
        left: OfficialTokens.size.gapM,
        right: OfficialTokens.size.gapM
      })
      .height(OfficialTokens.metric.compactActionVp)
      .backgroundColor(this.settings.defaultLevel === level ?
        OfficialTokens.color.brand : OfficialTokens.color.emphasize)
      .borderRadius(OfficialTokens.metric.compactActionVp / 2)
      .textAlign(TextAlign.Center)
      .margin({ right: OfficialTokens.metric.gapSVp, bottom: OfficialTokens.metric.gapSVp })
      .onClick(() => {
        this.withLevel(level);
      })
  }

  @Builder
  demoConfirmSheet() {
    Column({ space: OfficialTokens.metric.gapMVp }) {
      Text('载入演示数据')
        .fontSize(OfficialTokens.font.subtitleM)
        .fontWeight(FontWeight.Medium)
        .lineHeight(OfficialTokens.metric.lineSubtitle)
        .fontColor(OfficialTokens.color.textPrimary)
        .width('100%')
      Text('全部是合成数据，只写在本机，不会上传。载入后可以像普通记录一样阅读、修改与删除。对方的自述与封存正文仍只显示来源、日期与密级。')
        .fontSize(OfficialTokens.font.bodyM)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textSecondary)
        .width('100%')
      Row({ space: OfficialTokens.metric.gapMVp }) {
        TextButton({
          label: '取消',
          buttonId: 'settings_demo_cancel',
          muted: true,
          onTap: () => {
            this.demoConfirmVisible = false;
          }
        })
        Blank()
        OfficialPrimaryButton({
          label: this.demoBusy ? '正在载入，请稍候…' : '载入',
          buttonId: 'settings_demo_confirm',
          allowsTap: !this.demoBusy,
          onTap: () => {
            this.seedDemoData();
          }
        })
      }
      .width('100%')
      .margin({ top: OfficialTokens.size.gapS })
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({
      left: OfficialTokens.size.pageStart,
      right: OfficialTokens.size.pageEnd,
      top: OfficialTokens.size.gapL,
      bottom: OfficialTokens.size.gapL
    })
  }

  /** A secondary page that used to be listed on the mine tab. */
  @Builder
  linkRow(rowId: string, label: string, hint: string, route: string) {
    OfficialListRow({
      rowId: rowId,
      primaryText: label,
      secondaryText: hint,
      showChevron: true,
      inGroup: true,
      a11yText: label,
      onTap: () => {
        this.navStack.pushPathByName(route, null);
      }
    })
  }

  @Builder
  aboutSheet() {
    Column({ space: OfficialTokens.metric.gapMVp }) {
      Text('关于')
        .fontSize(OfficialTokens.font.subtitleM)
        .fontWeight(FontWeight.Medium)
        .fontColor(OfficialTokens.color.textPrimary)
        .width('100%')
      Row() {
        Text('版本')
          .fontSize(OfficialTokens.font.bodyM)
          .fontColor(OfficialTokens.color.textSecondary)
          .layoutWeight(1)
        Text(this.versionName.length > 0 ? this.versionName : '读不到版本号')
          .fontSize(OfficialTokens.font.bodyM)
          .fontColor(OfficialTokens.color.textPrimary)
      }
      .width('100%')
      Row() {
        Text('许可')
          .fontSize(OfficialTokens.font.bodyM)
          .fontColor(OfficialTokens.color.textSecondary)
          .layoutWeight(1)
        Text('AGPL-3.0')
          .fontSize(OfficialTokens.font.bodyM)
          .fontColor(OfficialTokens.color.textPrimary)
      }
      .width('100%')
      Text('所有记录留在本机，导出与备份由你逐次确认。')
        .fontSize(OfficialTokens.font.bodyS)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')
    }
    .id('settings.about.sheet')
    .width('100%')
    .padding(OfficialTokens.size.gapL)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  aboutSheetBody() {
    Column() {
      this.aboutSheet()
    }
    .width('100%')
    .backgroundColor(OfficialTokens.color.sheet)
  }

  build() {
    AppDestination({
      route: 'settings',
      title: '设置',
      content: () => {
        this.settingsBody();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
      },
      onDestinationShown: () => {
        if (this.hostContext !== null) {
          this.loadDemoState();
        }
      }
    })
  }

  @Builder
  settingsBody() {
      if (this.isLoading) {
        Column() {
          OfficialSkeleton({ rowCount: 4, skeletonId: 'settings_loading' })
        }
        .width('100%')
        .height('100%')
        .padding({
          left: OfficialTokens.size.pageStart,
          right: OfficialTokens.size.pageEnd,
          top: OfficialTokens.size.gapL
        })
        .backgroundColor(Color.Transparent)
      } else {
        Column() {
          Scroll() {
            Column({ space: OfficialTokens.metric.gapMVp }) {
              Column() {
                OfficialSectionTitle({ title: '复盘 Agent 模式' })
              }
              .width('100%')
              .margin({ top: OfficialTokens.size.gapS })

              OfficialListCard() {
                OfficialListRow({
                  inGroup: true
                }) {
                  Column({ space: OfficialTokens.metric.gapVp }) {
                    Text('模板离线可用；本地模拟走 mock-server；模型端点走 OpenAI 兼容接口')
                      .fontSize(OfficialTokens.font.bodyS)
                      .lineHeight(OfficialTokens.metric.lineNote)
                      .fontColor(OfficialTokens.color.textSecondary)
                      .width('100%')
                    Row({ space: OfficialTokens.metric.gapVp }) {
                      this.providerChip('模板', 'template')
                      this.providerChip('本地模拟', 'mock')
                      this.providerChip('模型', 'model')
                    }
                    .width('100%')
                  }
                  .width('100%')
                  .alignItems(HorizontalAlign.Start)
                }

                if (this.settings.llmProvider !== 'template') {
                  OfficialListRow({
                    inGroup: true,
                    dividerTop: true
                  }) {
                    Column({ space: OfficialTokens.metric.gapVp }) {
                      Text('模型')
                        .fontSize(OfficialTokens.font.bodyM)
                        .fontColor(OfficialTokens.color.textSecondary)
                        .width('100%')
                      Flex({ wrap: FlexWrap.Wrap }) {
                        ForEach(MODEL_OPTIONS, (option: ModelOption) => {
                          this.modelChip(option)
                        }, (option: ModelOption) =>
                          `${option.id}_${this.settings.llmModel === option.id ? 1 : 0}`)
                      }
                      .width('100%')
                    }
                    .width('100%')
                    .alignItems(HorizontalAlign.Start)
                  }

                  OfficialListRow({
                    inGroup: true,
                    dividerTop: true
                  }) {
                    Column({ space: OfficialTokens.metric.gapVp }) {
                      Row() {
                        Text('月预算')
                          .fontSize(OfficialTokens.font.bodyM)
                          .fontColor(OfficialTokens.color.textSecondary)
                        Blank()
                        Text(`¥${this.settings.llmMonthlyBudget}`)
                          .fontSize(OfficialTokens.font.bodyM)
                          .fontColor(OfficialTokens.color.brand)
                      }
                      .width('100%')

                      Slider({
                        value: this.settings.llmMonthlyBudget,
                        min: 0,
                        max: MAX_MONTHLY_BUDGET,
                        step: 10
                      })
                        .width('100%')
                        .selectedColor(OfficialTokens.color.brand)
                        .onChange((value: number) => {
                          this.withBudget(value);
                        })

                      Text('上限 500 元；0 表示不进行付费调用；模型调用按字符估算并记账')
                        .fontSize(OfficialTokens.font.bodyS)
                        .lineHeight(OfficialTokens.metric.lineNote)
                        .fontColor(OfficialTokens.color.textTertiary)
                        .width('100%')

                      Text(`本月已记账 ¥${this.spentYuan.toFixed(2)} / 预算 ¥${this.settings.llmMonthlyBudget}`)
                        .fontSize(OfficialTokens.font.bodyS)
                        .lineHeight(OfficialTokens.metric.lineNote)
                        .fontColor(OfficialTokens.color.textTertiary)
                        .width('100%')
                    }
                    .width('100%')
                    .alignItems(HorizontalAlign.Start)
                  }
                }

                if (this.settings.llmProvider === 'model') {
                  OfficialListRow({
                    inGroup: true,
                    dividerTop: true
                  }) {
                    Column({ space: OfficialTokens.metric.gapVp }) {
                      Text('接口地址')
                        .fontSize(OfficialTokens.font.bodyM)
                        .fontColor(OfficialTokens.color.textSecondary)
                        .width('100%')
                      TextInput({ text: this.settings.llmBaseUrl, placeholder: 'http://localhost:4523/v1' })
                        .backgroundColor(OfficialTokens.color.secondary)
                        .onChange((value: string) => {
                          this.withBaseUrl(value);
                        })
                      Text('真机请填写宿主机局域网地址；Mock 提示与模型请求共用此主机。')
                        .fontSize(OfficialTokens.font.bodyS)
                        .lineHeight(OfficialTokens.metric.lineNote)
                        .fontColor(OfficialTokens.color.textTertiary)
                        .width('100%')
                    }
                    .width('100%')
                    .alignItems(HorizontalAlign.Start)
                  }

                  OfficialListRow({
                    inGroup: true,
                    dividerTop: true
                  }) {
                    Column({ space: OfficialTokens.metric.gapVp }) {
                      Text('API Key（可空，仅存本机）')
                        .fontSize(OfficialTokens.font.bodyM)
                        .fontColor(OfficialTokens.color.textSecondary)
                        .width('100%')
                      TextInput({ text: this.settings.llmApiKey, placeholder: 'sk-...' })
                        .type(InputType.Password)
                        .backgroundColor(OfficialTokens.color.secondary)
                        .onChange((value: string) => {
                          this.withApiKey(value);
                        })
                      Text('开启模型模式后，事实、解释与锚点会发往该地址；Key 只保存在本机，不进导出。')
                        .fontSize(OfficialTokens.font.bodyS)
                        .lineHeight(OfficialTokens.metric.lineNote)
                        .fontColor(OfficialTokens.color.textTertiary)
                        .width('100%')
                    }
                    .width('100%')
                    .alignItems(HorizontalAlign.Start)
                  }
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Text('小艺接入需要 HarmonyOS 7 与已发布智能体，当前 SDK 不提供，暂不开放。')
                    .fontSize(OfficialTokens.font.bodyS)
                    .lineHeight(OfficialTokens.metric.lineNote)
                    .fontColor(OfficialTokens.color.textTertiary)
                    .width('100%')
                }
              }

              Column() {
                OfficialSectionTitle({ title: '新速记默认密级' })
              }
              .width('100%')

              OfficialListRow({
                roundTop: true,
                roundBottom: true
              }) {
                Column({ space: OfficialTokens.metric.gapVp }) {
                  Text('仅影响新建记录；已有记录保持原密级')
                    .fontSize(OfficialTokens.font.bodyS)
                    .lineHeight(OfficialTokens.metric.lineNote)
                    .fontColor(OfficialTokens.color.textSecondary)
                    .width('100%')
                  Flex({ wrap: FlexWrap.Wrap }) {
                    this.levelChip(SecurityLevel.ANALYZABLE)
                    this.levelChip(SecurityLevel.LOCAL_ONLY)
                    this.levelChip(SecurityLevel.SEALED)
                  }
                  .width('100%')
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }

              Column() {
                OfficialSectionTitle({ title: '导出' })
              }
              .width('100%')

              OfficialListCard() {
                OfficialListRow({
                  inGroup: true
                }) {
                  Column({ space: OfficialTokens.metric.gapVp }) {
                    Text('先选要写进文件的内容，再另存到你选择的位置。')
                      .fontSize(OfficialTokens.font.bodyS)
                      .lineHeight(OfficialTokens.metric.lineNote)
                      .fontColor(OfficialTokens.color.textSecondary)
                      .width('100%')
                    ForEach(describeExportOptions(), (line: string) => {
                      Text(line)
                        .fontSize(OfficialTokens.font.bodyS)
                        .lineHeight(OfficialTokens.metric.lineNote)
                        .fontColor(OfficialTokens.color.textTertiary)
                        .width('100%')
                    }, (line: string) => line)
                  }
                  .width('100%')
                  .alignItems(HorizontalAlign.Start)
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Row() {
                    Text('仅本地内容')
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textPrimary)
                    Blank()
                    OfficialStatusPill({
                      label: this.exportLocalOnly ? '纳入 · 已开启' : '不纳入',
                      tone: this.exportLocalOnly ? OfficialStatusTone.ACTIVE : OfficialStatusTone.ENDED,
                      pillId: 'settings_export_local'
                    })
                  }
                  .width('100%')
                  .constraintSize({ minHeight: OfficialTokens.size.touch })
                  .alignItems(VerticalAlign.Center)
                  .onClick(() => {
                    this.exportLocalOnly = !this.exportLocalOnly;
                  })
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Row() {
                    Text('对方陈述原文')
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textPrimary)
                    Blank()
                    OfficialStatusPill({
                      label: this.exportStatements ? '纳入 · 已开启' : '不纳入',
                      tone: this.exportStatements ? OfficialStatusTone.ACTIVE : OfficialStatusTone.ENDED,
                      pillId: 'settings_export_statement'
                    })
                  }
                  .width('100%')
                  .constraintSize({ minHeight: OfficialTokens.size.touch })
                  .alignItems(VerticalAlign.Center)
                  .onClick(() => {
                    this.exportStatements = !this.exportStatements;
                  })
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Row() {
                    Text('示例数据')
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textPrimary)
                    Blank()
                    OfficialStatusPill({
                      label: this.exportDemo ? '纳入 · 已开启' : '不纳入',
                      tone: this.exportDemo ? OfficialStatusTone.ACTIVE : OfficialStatusTone.ENDED,
                      pillId: 'settings_export_demo'
                    })
                  }
                  .width('100%')
                  .constraintSize({ minHeight: OfficialTokens.size.touch })
                  .alignItems(VerticalAlign.Center)
                  .onClick(() => {
                    this.exportDemo = !this.exportDemo;
                  })
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Row() {
                    Text('包含历史版本')
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textPrimary)
                    Blank()
                    OfficialStatusPill({
                      label: this.exportHistory ? '纳入 · 已开启' : '不纳入',
                      tone: this.exportHistory ? OfficialStatusTone.ACTIVE : OfficialStatusTone.ENDED,
                      pillId: 'settings_export_history'
                    })
                  }
                  .width('100%')
                  .constraintSize({ minHeight: OfficialTokens.size.touch })
                  .alignItems(VerticalAlign.Center)
                  .onClick(() => {
                    this.exportHistory = !this.exportHistory;
                  })
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Row({ space: OfficialTokens.metric.gapMVp }) {
                    OfficialPrimaryButton({
                      label: this.isExporting ? '正在导出，请稍候…' : '导出并另存为',
                      buttonId: 'settings_export_button',
                      allowsTap: !this.isExporting,
                      onTap: () => {
                        this.requestExport();
                      }
                    })
                    Text('分享公共副本')
                      .fontSize(OfficialTokens.font.bodyM)
                      .fontColor(OfficialTokens.color.brand)
                      .constraintSize({ minHeight: OfficialTokens.size.touch })
                      .onClick(() => {
                        this.shareExport();
                      })
                    Blank()
                  }
                  .width('100%')
                  .alignItems(VerticalAlign.Center)
                }

                if (this.lastExportName.length > 0) {
                  OfficialListRow({
                    inGroup: true,
                    dividerTop: true
                  }) {
                    Column({ space: OfficialTokens.metric.tightGapVp }) {
                      Text(`已写入 ${this.lastExportName}`)
                        .fontSize(OfficialTokens.font.bodyM)
                        .lineHeight(OfficialTokens.metric.lineBody)
                        .fontColor(OfficialTokens.color.textPrimary)
                        .width('100%')
                      Text(`${this.lastExportChars} 字符 · 共 ${this.lastExportTotal} 条记录`)
                        .fontSize(OfficialTokens.font.bodyS)
                        .lineHeight(OfficialTokens.metric.lineNote)
                        .fontColor(OfficialTokens.color.textTertiary)
                        .width('100%')
                    }
                    .width('100%')
                    .alignItems(HorizontalAlign.Start)
                  }
                }
              }

              if (this.schemaIssueCount > 0) {
                OfficialListRow({
                  roundTop: true,
                  roundBottom: true
                }) {
                  Text(`数据结构未就绪：${this.schemaIssueCount} 项，请先备份再升级`)
                    .id('settings_schema_issue')
                    .fontSize(OfficialTokens.font.bodyM)
                    .lineHeight(OfficialTokens.metric.lineBody)
                    .fontColor(OfficialTokens.color.warning)
                    .width('100%')
                }
              }

              Column() {
                OfficialSectionTitle({ title: '备份范围' })
              }
              .width('100%')

              OfficialListCard() {
                OfficialListRow({
                  inGroup: true
                }) {
                  Text('记录、身份与设置始终写入备份；封存内容只留本机，不进备份，也不支持随备份迁移。')
                    .fontSize(OfficialTokens.font.bodyS)
                    .lineHeight(OfficialTokens.metric.lineNote)
                    .fontColor(OfficialTokens.color.textSecondary)
                    .width('100%')
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Row() {
                    Text('备份包含背景图片')
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textPrimary)
                    Blank()
                    OfficialStatusPill({
                      label: this.backupIncludeBackgrounds ? '包含 · 已开启' : '不包含',
                      tone: this.backupIncludeBackgrounds ? OfficialStatusTone.ACTIVE : OfficialStatusTone.ENDED,
                      pillId: 'settings_export_backup_background'
                    })
                  }
                  .width('100%')
                  .constraintSize({ minHeight: OfficialTokens.size.touch })
                  .alignItems(VerticalAlign.Center)
                  .onClick(() => {
                    this.toggleBackupBackgrounds();
                  })
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Text('背景图片默认只留在本机；开启后才会写进备份文件。')
                    .fontSize(OfficialTokens.font.bodyS)
                    .lineHeight(OfficialTokens.metric.lineNote)
                    .fontColor(OfficialTokens.color.textTertiary)
                    .width('100%')
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Row() {
                    Text(this.safetyCount === 0 ? '本机安全副本：暂无' :
                      `本机安全副本：${this.safetyCount} 份 · 最近 ${this.safetyLatest}`)
                      .fontSize(OfficialTokens.font.bodyS)
                      .lineHeight(OfficialTokens.metric.lineNote)
                      .fontColor(OfficialTokens.color.textTertiary)
                      .layoutWeight(1)
                    if (this.safetyCount > 0) {
                      Text('清理')
                        .fontSize(OfficialTokens.font.bodyM)
                        .fontColor(OfficialTokens.color.warning)
                        .constraintSize({ minHeight: OfficialTokens.size.touch })
                        .id('settings_backup_clean')
                        .onClick(() => {
                          this.confirmClearSafetyCopies();
                        })
                    }
                  }
                  .width('100%')
                  .alignItems(VerticalAlign.Center)
                }

                if (this.safetyCopies.length > 0) {
                  ForEach(this.safetyCopies.slice(0, 5), (copy: BackupCopy) => {
                    OfficialListRow({
                      inGroup: true,
                      dividerTop: true
                    }) {
                      Row({ space: OfficialTokens.metric.gapVp }) {
                        Column({ space: OfficialTokens.metric.tightGapVp }) {
                          Text(formatCopyTime(copy.createdAt))
                            .fontSize(OfficialTokens.font.bodyS)
                            .lineHeight(OfficialTokens.metric.lineNote)
                            .fontColor(OfficialTokens.color.textSecondary)
                          Text(`${Math.max(1, Math.round(copy.bytes / 1024))} KB · ${copy.name}`)
                            .fontSize(OfficialTokens.font.bodyS)
                            .lineHeight(OfficialTokens.metric.lineNote)
                            .fontColor(OfficialTokens.color.textTertiary)
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                        }
                        .layoutWeight(1)
                        .alignItems(HorizontalAlign.Start)
                        Text('删除')
                          .fontSize(OfficialTokens.font.bodyM)
                          .fontColor(OfficialTokens.color.warning)
                          .constraintSize({ minHeight: OfficialTokens.size.touch })
                          .onClick(() => {
                            this.confirmDeleteCopy(copy);
                          })
                      }
                      .width('100%')
                      .alignItems(VerticalAlign.Center)
                    }
                  }, (copy: BackupCopy) => copy.name)
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Text('每次恢复前都会先保留一份当前数据库副本；清理后无法再从这些副本回退。')
                    .fontSize(OfficialTokens.font.bodyS)
                    .lineHeight(OfficialTokens.metric.lineNote)
                    .fontColor(OfficialTokens.color.textTertiary)
                    .width('100%')
                }
              }

              DataManagementCard({
                dataBusy: this.dataBusy,
                clearArmed: this.clearArmed,
                encryptionFallback: this.encryptionFallback,
                onBackup: () => {
                  this.backupData();
                },
                onRestore: () => {
                  this.confirmRestore();
                },
                onClear: () => {
                  this.clearData();
                },
                onRetryEncryption: () => {
                  this.retryEncryption();
                },
                onRefreshHome: () => {
                  this.refreshHome();
                }
              })

              Column() {
                OfficialSectionTitle({ title: '演示数据' })
              }
              .width('100%')

              OfficialListCard() {
                OfficialListRow({
                  inGroup: true
                }) {
                  Text('载入一组合成记录：按周分布的痕迹、一扇等待中的门、一扇到期的门、一位他者、一条完整省察与十二次结算判断。全部写在编号以 demo_ 开头的行里，可以像普通记录一样阅读与删除。')
                    .fontSize(OfficialTokens.font.bodyS)
                    .lineHeight(OfficialTokens.metric.lineNote)
                    .fontColor(OfficialTokens.color.textSecondary)
                    .width('100%')
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Row({ space: OfficialTokens.metric.gapMVp }) {
                    OfficialPrimaryButton({
                      label: this.demoBusy ? '正在载入，请稍候…' : '载入演示数据',
                      buttonId: 'settings_demo_seed',
                      allowsTap: this.demoCanLoad(),
                      onTap: () => {
                        this.requestDemoSeed();
                      }
                    })
                    Blank()
                    Text(this.demoTraceCount === 0 ? '库里还没有痕迹' : `库里已有 ${this.demoTraceCount} 条痕迹`)
                      .fontSize(OfficialTokens.font.bodyS)
                      .lineHeight(OfficialTokens.metric.lineNote)
                      .fontColor(OfficialTokens.color.textTertiary)
                  }
                  .width('100%')
                  .alignItems(VerticalAlign.Center)
                }

                if (this.demoBlockedReason().length > 0) {
                  OfficialListRow({
                    inGroup: true,
                    dividerTop: true
                  }) {
                    Text(this.demoBlockedReason())
                      .id('settings_demo_blocked')
                      .fontSize(OfficialTokens.font.bodyS)
                      .lineHeight(OfficialTokens.metric.lineNote)
                      .fontColor(OfficialTokens.color.textTertiary)
                      .width('100%')
                  }
                }

                if (this.demoNotice.length > 0) {
                  OfficialListRow({
                    inGroup: true,
                    dividerTop: true
                  }) {
                    Text(this.demoNotice)
                      .id('settings_demo_notice')
                      .fontSize(OfficialTokens.font.bodyS)
                      .lineHeight(OfficialTokens.metric.lineNote)
                      .fontColor(OfficialTokens.color.textSecondary)
                      .width('100%')
                  }
                }

                if (this.demoError.length > 0) {
                  OfficialListRow({
                    inGroup: true,
                    dividerTop: true
                  }) {
                    Row({ space: OfficialTokens.metric.gapVp }) {
                      Text(this.demoError)
                        .id('settings_demo_error')
                        .fontSize(OfficialTokens.font.bodyS)
                        .lineHeight(OfficialTokens.metric.lineNote)
                        .fontColor(OfficialTokens.color.textPrimary)
                        .layoutWeight(1)
                      TextButton({
                        label: '重试',
                        buttonId: 'settings_demo_retry',
                        muted: true,
                        onTap: () => {
                          this.seedDemoData();
                        }
                      })
                    }
                    .width('100%')
                    .alignItems(VerticalAlign.Center)
                  }
                }
              }

              if (BuildProfile.DEBUG) {
                DebugPanel({
                  onSimulateEncryption: () => {
                    this.simulateEncryptionFailure();
                  },
                  onSimulateRestore: () => {
                    this.simulateRestoreFailure();
                  },
                  onClearFlags: () => {
                    this.clearDebugFlags();
                  }
                })
              }

              Column() {
                OfficialSectionTitle({ title: '入口' })
              }
              .width('100%')

              OfficialListCard() {
                this.linkRow('settings_entry_lexicon', '我的词典', '改应用里的称呼', ROUTES.LEXICON)
                this.linkRow('settings_entry_relation', '旧关系', '只读历史', ROUTES.RELATION)
                this.linkRow('settings_entry_rule', '规则', '五档位置与试用', ROUTES.RULE)
              }

              Column() {
                OfficialSectionTitle({ title: '监控与减法' })
              }
              .width('100%')

              OfficialListCard() {
                OfficialListRow({
                  inGroup: true
                }) {
                  Row() {
                    Text('暂停元监控提问')
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textPrimary)
                      .layoutWeight(1)
                    Toggle({ type: ToggleType.Switch, isOn: this.settings.monitorPaused })
                      .id('settings_monitor_paused')
                      .onChange((on: boolean) => {
                        this.settings.monitorPaused = on;
                        this.isDirty = true;
                      })
                  }
                  .width('100%')
                  .constraintSize({ minHeight: OfficialTokens.size.touch })
                  .alignItems(VerticalAlign.Center)
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Row() {
                    Text('允许减法模式（自动减少要求）')
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textPrimary)
                      .layoutWeight(1)
                    Toggle({ type: ToggleType.Switch, isOn: this.settings.subtractionEnabled })
                      .id('settings_subtraction_enabled')
                      .onChange((on: boolean) => {
                        this.settings.subtractionEnabled = on;
                        this.isDirty = true;
                      })
                  }
                  .width('100%')
                  .constraintSize({ minHeight: OfficialTokens.size.touch })
                  .alignItems(VerticalAlign.Center)
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Row() {
                    Text('答辩演示：强制减法模式')
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textPrimary)
                      .layoutWeight(1)
                    Toggle({ type: ToggleType.Switch, isOn: this.settings.subtractionDemo })
                      .id('settings_subtraction_demo')
                      .onChange((on: boolean) => {
                        this.settings.subtractionDemo = on;
                        this.isDirty = true;
                      })
                  }
                  .width('100%')
                  .constraintSize({ minHeight: OfficialTokens.size.touch })
                  .alignItems(VerticalAlign.Center)
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Text('减法模式默认隐藏状态；写入一条现场或感受即自然退出。')
                    .fontSize(OfficialTokens.font.bodyS)
                    .lineHeight(OfficialTokens.metric.lineNote)
                    .fontColor(OfficialTokens.color.textTertiary)
                    .width('100%')
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Row() {
                    Text('今日一签（首屏显示自己写过的一句）')
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textPrimary)
                      .layoutWeight(1)
                    Toggle({ type: ToggleType.Switch, isOn: this.settings.dailyLineEnabled })
                      .id('settings_daily_line')
                      .onChange((on: boolean) => {
                        this.settings.dailyLineEnabled = on;
                        this.isDirty = true;
                      })
                  }
                  .width('100%')
                  .constraintSize({ minHeight: OfficialTokens.size.touch })
                  .alignItems(VerticalAlign.Center)
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Text('默认开。只取本人的现场与感受，优先一百八十天以前；同一天多次打开是同一条。关掉之后首屏少一行，其余不变。')
                    .fontSize(OfficialTokens.font.bodyS)
                    .lineHeight(OfficialTokens.metric.lineNote)
                    .fontColor(OfficialTokens.color.textTertiary)
                    .width('100%')
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Row() {
                    Text('减少动效（仪式保留状态变化，去掉动效与触感）')
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textPrimary)
                      .layoutWeight(1)
                    Toggle({ type: ToggleType.Switch, isOn: this.settings.reduceMotion })
                      .id('settings_reduce_motion')
                      .onChange((on: boolean) => {
                        this.settings.reduceMotion = on;
                        this.isDirty = true;
                      })
                  }
                  .width('100%')
                  .constraintSize({ minHeight: OfficialTokens.size.touch })
                  .alignItems(VerticalAlign.Center)
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Text('默认关。开启后封蜡、收束等仪式仍然发生，只是不再播放动效，也不触发振动。')
                    .fontSize(OfficialTokens.font.bodyS)
                    .lineHeight(OfficialTokens.metric.lineNote)
                    .fontColor(OfficialTokens.color.textTertiary)
                    .width('100%')
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Column({ space: OfficialTokens.metric.gapVp }) {
                    Text('疲惫条件门槛')
                      .fontSize(OfficialTokens.font.subtitleM)
                      .fontWeight(FontWeight.Medium)
                      .lineHeight(OfficialTokens.metric.lineSubtitle)
                      .fontColor(OfficialTokens.color.textPrimary)
                      .width('100%')
                    Text('阈值全部可改；改完立即生效，下一次评估按新值。')
                      .fontSize(OfficialTokens.font.bodyS)
                      .lineHeight(OfficialTokens.metric.lineNote)
                      .fontColor(OfficialTokens.color.textTertiary)
                      .width('100%')
                  }
                  .width('100%')
                  .alignItems(HorizontalAlign.Start)
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Row() {
                    Text('完整轮次门槛（1–50）')
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textSecondary)
                      .layoutWeight(1)
                    TextInput({ text: this.thresholdCycles })
                      .id('settings_fatigue_min_cycles')
                      .type(InputType.Number)
                      .width(OfficialTokens.metric.timeColumnVp)
                      .fontSize(OfficialTokens.font.bodyM)
                      .backgroundColor(OfficialTokens.color.secondary)
                      .borderRadius(OfficialTokens.radius.small)
                      .onChange((value: string) => {
                        this.thresholdCycles = value;
                        this.writeThresholds();
                      })
                  }
                  .width('100%')
                  .alignItems(VerticalAlign.Center)
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Row() {
                    Text('内部命令占比 %（5–100）')
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textSecondary)
                      .layoutWeight(1)
                    TextInput({ text: this.thresholdShare })
                      .id('settings_fatigue_command_share')
                      .type(InputType.Number)
                      .width(OfficialTokens.metric.timeColumnVp)
                      .fontSize(OfficialTokens.font.bodyM)
                      .backgroundColor(OfficialTokens.color.secondary)
                      .borderRadius(OfficialTokens.radius.small)
                      .onChange((value: string) => {
                        this.thresholdShare = value;
                        this.writeThresholds();
                      })
                  }
                  .width('100%')
                  .alignItems(VerticalAlign.Center)
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Row() {
                    Text('报警天数门槛（1–7）')
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textSecondary)
                      .layoutWeight(1)
                    TextInput({ text: this.thresholdAlertDays })
                      .id('settings_fatigue_alert_days')
                      .type(InputType.Number)
                      .width(OfficialTokens.metric.timeColumnVp)
                      .fontSize(OfficialTokens.font.bodyM)
                      .backgroundColor(OfficialTokens.color.secondary)
                      .borderRadius(OfficialTokens.radius.small)
                      .onChange((value: string) => {
                        this.thresholdAlertDays = value;
                        this.writeThresholds();
                      })
                  }
                  .width('100%')
                  .alignItems(VerticalAlign.Center)
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Row() {
                    Text('触发门槛：命中几条（1–5）')
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textSecondary)
                      .layoutWeight(1)
                    TextInput({ text: this.thresholdReduceAt })
                      .id('settings_fatigue_reduce_at')
                      .type(InputType.Number)
                      .width(OfficialTokens.metric.timeColumnVp)
                      .fontSize(OfficialTokens.font.bodyM)
                      .backgroundColor(OfficialTokens.color.secondary)
                      .borderRadius(OfficialTokens.radius.small)
                      .onChange((value: string) => {
                        this.thresholdReduceAt = value;
                        this.writeThresholds();
                      })
                  }
                  .width('100%')
                  .alignItems(VerticalAlign.Center)
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  TextButton({
                    label: '恢复默认',
                    buttonId: 'settings_fatigue_reset',
                    muted: true,
                    onTap: () => {
                      this.resetThresholds();
                    }
                  })
                }

                if (this.thresholdNotice.length > 0) {
                  OfficialListRow({
                    inGroup: true,
                    dividerTop: true
                  }) {
                    Text(this.thresholdNotice)
                      .id('settings_fatigue_notice')
                      .fontSize(OfficialTokens.font.bodyS)
                      .lineHeight(OfficialTokens.metric.lineNote)
                      .fontColor(OfficialTokens.color.warning)
                      .width('100%')
                  }
                }
              }

              Column() {
                OfficialSectionTitle({ title: '装饰' })
              }
              .width('100%')

              OfficialListCard() {
                OfficialListRow({
                  inGroup: true
                }) {
                  Text('所有装饰可关，默认克制。关掉之后应用完整可用。')
                    .fontSize(OfficialTokens.font.bodyS)
                    .lineHeight(OfficialTokens.metric.lineNote)
                    .fontColor(OfficialTokens.color.textSecondary)
                    .width('100%')
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Row() {
                    Text('年轮')
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textPrimary)
                      .layoutWeight(1)
                    Toggle({ type: ToggleType.Switch, isOn: this.settings.ringsEnabled })
                      .id('settings_deco_rings')
                      .onChange((on: boolean) => {
                        this.settings.ringsEnabled = on;
                        this.isDirty = true;
                      })
                  }
                  .width('100%')
                  .constraintSize({ minHeight: OfficialTokens.size.touch })
                  .alignItems(VerticalAlign.Center)
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Text('关掉之后痕迹页只有时间线与年历；按日计数照常累计，其余不变。')
                    .fontSize(OfficialTokens.font.bodyS)
                    .lineHeight(OfficialTokens.metric.lineNote)
                    .fontColor(OfficialTokens.color.textTertiary)
                    .width('100%')
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Row() {
                    Text('偶然相遇')
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textPrimary)
                      .layoutWeight(1)
                    Toggle({ type: ToggleType.Switch, isOn: this.settings.encounterEnabled })
                      .id('settings_deco_encounter')
                      .onChange((on: boolean) => {
                        this.settings.encounterEnabled = on;
                        this.isDirty = true;
                      })
                  }
                  .width('100%')
                  .constraintSize({ minHeight: OfficialTokens.size.touch })
                  .alignItems(VerticalAlign.Center)
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Text('关掉之后「我的」页少这一行；旧痕迹照常保留，其余不变。')
                    .fontSize(OfficialTokens.font.bodyS)
                    .lineHeight(OfficialTokens.metric.lineNote)
                    .fontColor(OfficialTokens.color.textTertiary)
                    .width('100%')
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Row() {
                    Text('随便想想')
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textPrimary)
                      .layoutWeight(1)
                    Toggle({ type: ToggleType.Switch, isOn: this.settings.freeThinkEnabled })
                      .id('settings_deco_free_think')
                      .onChange((on: boolean) => {
                        this.settings.freeThinkEnabled = on;
                        this.isDirty = true;
                      })
                  }
                  .width('100%')
                  .constraintSize({ minHeight: OfficialTokens.size.touch })
                  .alignItems(VerticalAlign.Center)
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Text('关掉之后输入条回到普通现场；写下的痕迹照常保存，其余不变。')
                    .fontSize(OfficialTokens.font.bodyS)
                    .lineHeight(OfficialTokens.metric.lineNote)
                    .fontColor(OfficialTokens.color.textTertiary)
                    .width('100%')
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Row() {
                    Text('安静房间')
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textPrimary)
                      .layoutWeight(1)
                    Toggle({ type: ToggleType.Switch, isOn: this.settings.quietRoomEnabled })
                      .id('settings_deco_quiet_room')
                      .onChange((on: boolean) => {
                        this.settings.quietRoomEnabled = on;
                        this.isDirty = true;
                      })
                  }
                  .width('100%')
                  .constraintSize({ minHeight: OfficialTokens.size.touch })
                  .alignItems(VerticalAlign.Center)
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Text('关掉之后「今天不讲道理」只设模式不进入房间页；无理由模式照常可用，其余不变。')
                    .fontSize(OfficialTokens.font.bodyS)
                    .lineHeight(OfficialTokens.metric.lineNote)
                    .fontColor(OfficialTokens.color.textTertiary)
                    .width('100%')
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Row() {
                    Text('我的图')
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textPrimary)
                      .layoutWeight(1)
                    Toggle({ type: ToggleType.Switch, isOn: this.settings.shapeEnabled })
                      .id('settings_deco_shape')
                      .onChange((on: boolean) => {
                        this.settings.shapeEnabled = on;
                        this.isDirty = true;
                      })
                  }
                  .width('100%')
                  .constraintSize({ minHeight: OfficialTokens.size.touch })
                  .alignItems(VerticalAlign.Center)
                }

                OfficialListRow({
                  inGroup: true,
                  dividerTop: true
                }) {
                  Text('关掉之后「我的」页少这张卡与挑句入口；身份与设置照常可达，其余不变。')
                    .fontSize(OfficialTokens.font.bodyS)
                    .lineHeight(OfficialTokens.metric.lineNote)
                    .fontColor(OfficialTokens.color.textTertiary)
                    .width('100%')
                }

                this.linkRow('settings_entry_background', '页面背景', '选择图片与透明度', ROUTES.BACKGROUND_APPLY)
              }

              Column() {
                OfficialSectionTitle({ title: '数据与隐私' })
              }
              .width('100%')

              OfficialListRow({
                roundTop: true,
                roundBottom: true
              }) {
                Column({ space: OfficialTokens.metric.gapVp }) {
                  Text('业务数据只保存在本机；LLM 默认关闭，开启后仅发送复盘所需文本。')
                    .fontSize(OfficialTokens.font.bodyS)
                    .lineHeight(OfficialTokens.metric.lineNote)
                    .fontColor(OfficialTokens.color.textSecondary)
                    .width('100%')
                  Text('密级为「已封存」的记录不会进入导出、备份与模型上下文。')
                    .fontSize(OfficialTokens.font.bodyS)
                    .lineHeight(OfficialTokens.metric.lineNote)
                    .fontColor(OfficialTokens.color.textSecondary)
                    .width('100%')
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }

              OfficialListCard() {
                OfficialListRow({
                  rowId: 'settings_entry_about',
                  showChevron: true,
                  roundTop: true,
                  roundBottom: true,
                  a11yText: '关于',
                  onTap: () => {
                    this.aboutVisible = true;
                  }
                }) {
                  Text('关于')
                    .fontSize(OfficialTokens.font.bodyM)
                    .lineHeight(OfficialTokens.metric.lineBody)
                    .fontColor(OfficialTokens.color.textPrimary)
                    .width('100%')
                }
              }
            }
            .width('100%')
            .padding({
              left: OfficialTokens.size.pageStart,
              right: OfficialTokens.size.pageEnd,
              top: OfficialTokens.size.gapM,
              bottom: OfficialTokens.size.gapL
            })
          }
          .layoutWeight(1)
          .scrollBar(BarState.Off)
          .align(Alignment.Top)
          .bindSheet($$this.aboutVisible, this.aboutSheetBody(), {
            detents: [OfficialTokens.metric.shortSheetHeight],
            detentSelection: OfficialTokens.metric.shortSheetHeight,
            dragBar: true,
            showClose: true,
            preferType: officialSheetType(this.getUIContext()),
            maskColor: OfficialTokens.color.mask,
            backgroundColor: OfficialTokens.color.sheet,
            radius: {
              topLeft: OfficialTokens.radius.panel,
              topRight: OfficialTokens.radius.panel,
              bottomLeft: OfficialTokens.radius.none,
              bottomRight: OfficialTokens.radius.none
            }
          })

          Row() {
            Blank()
            OfficialPrimaryButton({
              label: this.isSaving ? '正在保存，请稍候…' : '保存设置',
              allowsTap: this.isDirty && !this.isSaving,
              onTap: () => {
                this.save();
              }
            })
            Blank()
          }
          .width('100%')
          .padding({
            left: OfficialTokens.size.pageStart,
            right: OfficialTokens.size.pageEnd,
            top: OfficialTokens.size.gapS,
            bottom: OfficialTokens.size.gapL
          })
        }
        .width('100%')
        .height('100%')
        .backgroundColor(Color.Transparent)
        .bindSheet($$this.demoConfirmVisible, this.demoConfirmSheet(), {
          detents: [OfficialTokens.metric.mediumSheetHeight],
          detentSelection: OfficialTokens.metric.mediumSheetHeight,
          dragBar: true,
          showClose: true,
          preferType: officialSheetType(this.getUIContext()),
          maskColor: OfficialTokens.color.mask,
          backgroundColor: OfficialTokens.color.sheet,
          radius: {
            topLeft: OfficialTokens.radius.panel,
            topRight: OfficialTokens.radius.panel,
            bottomLeft: OfficialTokens.radius.none,
            bottomRight: OfficialTokens.radius.none
          }
        })
      }
  }
}

/** Formats a safety-copy timestamp as YYYY-MM-DD HH:mm. */
function formatCopyTime(stamp: number): string {
  if (stamp <= 0) {
    return '时间未知';
  }
  const date = new Date(stamp);
  const month = date.getMonth() + 1;
  const day = date.getDate();
  const hour = date.getHours();
  const minute = date.getMinutes();
  const pad = (value: number): string => value < 10 ? `0${value}` : `${value}`;
  return `${date.getFullYear()}-${pad(month)}-${pad(day)} ${pad(hour)}:${pad(minute)}`;
}
