import { AppTheme, LINE_HEIGHT } from '../theme/AppTheme';
import { showFeedback } from '../components/Feedback';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { HomeSnapshotService } from '../data/HomeSnapshotService';
import { GateService } from '../gate/GateService';
import { OtherService } from '../other/OtherService';
import { MetaState, MetaStateStore, monitorLevelText } from '../settings/MetaStateStore';
import { MetaMetricsService } from '../settings/MetaMetricsService';
import { asksQuestions, quietIndicators } from '../analysis/meta/Fatigue';
import { Inscription } from '../model/Gate';
import { HomeSnapshot } from '../model/HomeSnapshot';
import { BodyReading, HomeSummary, formatHitRate, todayLabel } from '../model/HomeModel';
import { NoteListItem } from '../note/NoteListItem';
import { AgendaItem, AgendaKind, buildAgenda } from '../home/AgendaMapper';
import { HomeLayoutStore } from '../settings/HomeLayoutStore';
import { HomeBlockKind, homeBlockTitle, normalizeBlockOrder } from '../model/HomeBlock';
import { TabKey } from '../navigation/TabItems';
import {
  activeTab,
  requestTabRefresh,
  subscribeTabRefresh,
  unsubscribeTabRefresh
} from '../app/TabRefreshBus';
import { notifyHomeRefresh } from '../app/HomeRefreshBus';
import { setBackHandler } from '../app/BackGuard';
import { ROUTES } from '../navigation/Routes';
import {
  NoteDetailParams,
  NoteEditParams,
  PlanNodeParams,
  PredictionDetailParams,
  PredictionSettleParams,
  RelationDetailParams
} from '../navigation/RouteParams';
import { AgendaCard } from './dashboard/AgendaCard';
import { RecentNotesCard } from './dashboard/RecentNotesCard';
import { ModuleRail, ModuleStatus } from './dashboard/ModuleRail';
import { ReadingCard } from '../components/ReadingCard';
import { SectionCard } from '../components/SectionCard';
import { WelcomeCard } from '../components/WelcomeCard';
import { ReviewPromptPanel } from '../components/ReviewPromptPanel';
import { QuickCaptureBar } from '../components/QuickCaptureBar';
import { HomeQuickMenuPanel } from '../components/HomeQuickMenuPanel';
import { appHealth, isDatabaseUnsupported } from '../app/AppHealth';
import { consumeJsonIssues } from '../db/SafeJson';
import { DbHelper } from '../db/DbHelper';
import { ExperienceMaterialDao } from '../db/dao/ExperienceMaterialDao';
import { DailyLine, pickDailyLine } from '../analysis/note/DailyLine';
import { todayDateString } from '../prediction/PredictionValidation';
import { DebugFaults } from '../app/DebugFaults';
import { previewStore } from '../preview/PreviewStore';
import { planPreviewStore } from '../preview/PlanPreviewStore';
import { PREVIEW_RELATION_ITEMS } from '../preview/PreviewData';
import { PREVIEW_BANNER } from '../preview/PreviewMode';
import { OnboardingStore } from '../settings/OnboardingStore';
import { SettingsStore } from '../settings/SettingsStore';
import { AppSettings, defaultAppSettings } from '../settings/AppSettings';
import { shouldEnterSubtraction, WriteSample, PromptStats } from '../analysis/meta/SubtractionMode';
import { PromptStatsStore } from '../settings/PromptStatsStore';
import { ExperienceMaterial } from '../model/ExperienceMaterial';
import { PlanItem } from '../model/PlanItem';
import { PlanNode } from '../model/PlanNode';
import { PlanNodeStatus } from '../model/PlanStatus';
import { ReviewPeriod } from '../review';
import { formatClock } from '../analysis/time/DateTime';
import { reduceMotionOn } from '../theme/MotionState';

const ONE_MINUTE_MS = 60000;

/** Placeholder readings used when the reading query fails, so the block never renders empty. */
function placeholderReadings(): BodyReading[] {
  return [
    { label: '睡眠', value: '--', unit: ' 小时' },
    { label: '运动', value: '--', unit: ' 次' },
    { label: '速记', value: '--', unit: ' 条' }
  ];
}

/**
 * Workbench tab: a fixed date-and-time header, one small button that opens the layout panel, and
 * the six sortable blocks in one vertical list. The identity band, the settings shortcut and the
 * whole-page slide were removed; settings now live behind the panel and inside the mine tab.
 */
@ComponentV2
export struct WorkbenchView {
  @Require @Param pathStack: NavPathStack;
  /** Cross-tab jumps raised by the blocks; the shell performs the actual switch. */
  @Event onSwitchTab: (key: TabKey) => void = () => {
  };
  @Local today: string = todayLabel();
  @Local clock: string = formatClock(Date.now());
  @Local order: HomeBlockKind[] = normalizeBlockOrder([]);
  @Local sortMode: boolean = false;
  @Local panelVisible: boolean = false;
  @Local readings: BodyReading[] = [];
  @Local recentNotes: NoteListItem[] = [];
  @Local summary: HomeSummary = {
    totalNotes: 0, todayNotes: 0, totalPredictions: 0, pendingPredictions: 0, settledPredictions: 0, hitRate: 0,
    unreviewedDecisions: 0, totalAnchors: 0, totalRelations: 0
  };
  @Local agenda: AgendaItem[] = [];
  @Local agendaPending: number = 0;
  @Local agendaReply: number = 0;
  @Local planOpenCount: number = 0;
  @Local planNodeCount: number = 0;
  @Local dataVersion: number = 0;
  @Local isLoading: boolean = true;
  @Local loadFailed: boolean = false;
  /** True when only part of the snapshot loaded; the banner stays softer than a hard failure. */
  @Local dataPartial: boolean = false;
  @Local isPreview: boolean = false;
  @Local dbBlocked: boolean = false;
  @Local dbMessage: string = '';
  @Local dataNotice: string = '';
  @Local encryptionNotice: string = '';
  @Local showWelcome: boolean = false;
  @Local promptVisible: boolean = true;
  @Local appSettings: AppSettings = defaultAppSettings();
  @Local promptStats: PromptStats = { shown: 0, refused: 0 };
  @Local recentMaterials: ExperienceMaterial[] = [];
  @Local dueLetters: Inscription[] = [];
  @Local awaitingReply: number = 0;
  @Local meta: MetaState | null = null;
  @Local dailyLine: DailyLine | null = null;
  @Local subtractionExited: boolean = false;
  private promptStore: PromptStatsStore | null = null;
  private snapshotService: HomeSnapshotService | null = null;
  private layoutStore: HomeLayoutStore | null = null;
  private clockTimer: number = -1;
  private tabListener: (() => void) | null = null;
  private backHandler: (() => boolean) | null = null;
  private lastPushAt: number = 0;
  private loadToken: number = 0;

  aboutToAppear(): void {
    this.startClock();
    this.loadSettings();
    this.loadLayout();
    this.loadWelcome();
    this.loadPromptStats();
    if (this.tabListener === null) {
      this.tabListener = () => {
        this.onTabActivated();
      };
      subscribeTabRefresh(TabKey.TRACE, this.tabListener);
    }
    if (this.backHandler === null) {
      this.backHandler = () => {
        return this.handleBack();
      };
      setBackHandler(this.backHandler);
    }
    this.openSnapshot();
  }

  aboutToDisappear(): void {
    if (this.tabListener !== null) {
      unsubscribeTabRefresh(TabKey.TRACE, this.tabListener);
      this.tabListener = null;
    }
    if (this.backHandler !== null) {
      setBackHandler(null);
      this.backHandler = null;
    }
    if (this.clockTimer >= 0) {
      clearInterval(this.clockTimer);
      this.clockTimer = -1;
    }
  }

  /** Minute timer: the header stays correct without any data reload. */
  private startClock(): void {
    this.updateClock();
    if (this.clockTimer < 0) {
      this.clockTimer = setInterval(() => {
        this.updateClock();
      }, ONE_MINUTE_MS);
    }
  }

  private updateClock(): void {
    this.today = todayLabel();
    this.clock = formatClock(Date.now());
  }

  private onTabActivated(): void {
    if (activeTab() !== TabKey.TRACE) {
      return;
    }
    // A panel left open while another tab was shown does not reappear on return.
    this.panelVisible = false;
    this.sortMode = false;
    // Settings can change while this tab is hidden; reload so subtraction and monitor rules follow.
    this.loadSettings();
    this.updateClock();
    this.refresh();
  }

  /** Page-level back: close the panel or leave sort mode before the app exits. */
  private handleBack(): boolean {
    if (activeTab() !== TabKey.TRACE) {
      return false;
    }
    if (this.panelVisible) {
      this.setPanel(false);
      return true;
    }
    if (this.sortMode) {
      this.exitSortMode();
      return true;
    }
    return false;
  }

  private async loadLayout(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      this.layoutStore = await HomeLayoutStore.open(context);
      this.order = await this.layoutStore.load();
    } catch (error) {
      this.order = normalizeBlockOrder([]);
    }
  }

  private async loadSettings(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      const store = await SettingsStore.open(context);
      this.appSettings = await store.load();
    } catch (error) {
    }
  }

  private async loadWelcome(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      const onboarding = await OnboardingStore.open(context);
      this.showWelcome = !(await onboarding.isSeen());
    } catch (error) {
      this.showWelcome = true;
    }
  }

  private async loadPromptStats(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      this.promptStore = await PromptStatsStore.open(context);
      this.promptStats = await this.promptStore.load();
    } catch (error) {
      this.promptStore = null;
    }
  }

  /** Letters whose day arrived; a line in the trace, never a notification. */
  private async loadDueLetters(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      const service = await GateService.open(context);
      this.dueLetters = await service.dueLetters();
    } catch (error) {
      this.dueLetters = [];
    }
  }

  /** Accounts waiting for the other person's answer, read from the separated tables. */
  private async loadAwaitingReply(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      const service = await OtherService.open(context);
      this.awaitingReply = await service.awaitingReplyCount();
    } catch (error) {
      this.awaitingReply = 0;
    }
  }

  /** One of the author's own old traces, fixed for the whole day. */
  private async loadDailyLine(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined || !this.appSettings.dailyLineEnabled) {
      this.dailyLine = null;
      return;
    }
    try {
      const store = await DbHelper.init(context);
      const materials = await new ExperienceMaterialDao(store).queryOldestVisible(200);
      const now = Date.now();
      this.dailyLine = pickDailyLine(materials, now, todayDateString(now));
    } catch (error) {
      this.dailyLine = null;
    }
  }

  /** Which question the app asked, so repeats of the same one can be counted. */
  private async recordPromptAsk(promptKey: string): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      const service = await MetaMetricsService.open(context);
      await service.recordAsk(promptKey);
    } catch (error) {
    }
  }

  /** How much the app is currently asking; the vow page is where it is lowered. */
  private async loadMetaState(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      const store = await MetaStateStore.open(context);
      this.meta = await store.load();
    } catch (error) {
      this.meta = null;
    }
  }

  private quiet(): boolean {
    return this.meta !== null &&
      quietIndicators(this.meta.monitorLevel, this.meta.noReasonMode);
  }

  private asking(): boolean {
    return this.meta === null ||
      asksQuestions(this.meta.monitorLevel, this.meta.noReasonMode);
  }

  private reductionNotice(): string {
    if (this.meta === null) {
      return '';
    }
    const level = monitorLevelText(this.meta.monitorLevel);
    if (this.meta.noReasonMode) {
      return '无理由模式：计数与趋势已收起，不再询问意义。在承诺页恢复。';
    }
    return `监控${level}：计数与趋势已收起。在承诺页恢复完整监控。`;
  }

  private async openSnapshot(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.loadPreview();
      return;
    }
    try {
      this.snapshotService = await HomeSnapshotService.open(context);
      await this.refresh();
    } catch (error) {
      const failure = error as BusinessError;
      const code: number = failure.code ?? 0;
      if (isDatabaseUnsupported(code)) {
        this.loadPreview();
        return;
      }
      appHealth.markFailed(failure.message ?? '');
      this.dbMessage = failure.message ?? '';
      this.dbBlocked = true;
      this.isLoading = false;
    }
  }

  /** Previewer and capability-missing runs keep the whole workbench usable with demo data. */
  private loadPreview(): void {
    this.isPreview = true;
    this.readings = previewStore.previewReadings();
    this.recentNotes = previewStore.recentNotes(20);
    this.summary = previewStore.homeSummary();
    const primary = planPreviewStore.primary();
    const nodes: PlanNode[] = primary === null ? [] : planPreviewStore.nodes(primary.id);
    const items: PlanItem[] = [];
    for (const node of nodes) {
      for (const item of planPreviewStore.listItems(node.id)) {
        items.push(item);
      }
    }
    const agenda = buildAgenda({
      plans: planPreviewStore.list(),
      nodes: nodes,
      items: items,
      predictions: previewStore.listPredictions(null),
      relations: PREVIEW_RELATION_ITEMS,
      todayNotes: this.recentNotes
    });
    this.agenda = agenda.items;
    this.agendaPending = agenda.pendingCount;
    this.agendaReply = agenda.replyCount;
    this.planNodeCount = nodes.length;
    this.planOpenCount = nodes.filter((node: PlanNode) => node.status === PlanNodeStatus.OPEN).length;
    this.dataVersion += 1;
    this.isLoading = false;
    this.loadFailed = false;
    this.dataPartial = false;
    this.dbBlocked = false;
  }

  async refresh(): Promise<void> {
    if (this.dbBlocked) {
      return;
    }
    if (this.isPreview) {
      this.loadPreview();
      return;
    }
    if (this.snapshotService === null) {
      this.isLoading = false;
      return;
    }
    const token = ++this.loadToken;
    this.isLoading = true;
    try {
      const snapshot: HomeSnapshot = await this.snapshotService.load();
      if (token !== this.loadToken) {
        return;
      }
      this.applySnapshot(snapshot);
      this.loadDueLetters();
      this.loadAwaitingReply();
      this.loadMetaState();
      this.loadDailyLine();
      this.loadFailed = false;
      this.dataPartial = snapshot.partial;
      this.dataNotice = consumeJsonIssues() > 0 ? '部分记录格式异常，已跳过' : '';
      const context = this.getUIContext().getHostContext();
      this.encryptionNotice = context !== undefined &&
        (DbHelper.usesPlaintextFallback() || DebugFaults.encryptionFallback(context)) ?
        '数据库未能加密，记录以明文保存在本机；建议更新系统或重装应用' : '';
      appHealth.markReady();
    } catch (error) {
      if (token !== this.loadToken) {
        return;
      }
      this.loadFailed = true;
      showFeedback(this.getUIContext(), '数据加载失败，请稍后重试');
    } finally {
      if (token === this.loadToken) {
        this.isLoading = false;
      }
    }
  }

  private applySnapshot(snapshot: HomeSnapshot): void {
    this.readings = snapshot.readings.length > 0 ? snapshot.readings : placeholderReadings();
    this.recentNotes = snapshot.recentNotes;
    this.recentMaterials = snapshot.recentMaterials;
    this.summary = snapshot.summary;
    this.agenda = snapshot.agenda;
    this.agendaPending = snapshot.agendaPending;
    this.agendaReply = snapshot.agendaReply;
    this.planOpenCount = snapshot.planOpenCount;
    this.planNodeCount = snapshot.planNodeCount;
    this.dataVersion += 1;
  }

  private retryDatabase(): void {
    appHealth.reset();
    this.snapshotService = null;
    this.dbBlocked = false;
    this.dbMessage = '';
    this.isLoading = true;
    this.openSnapshot();
  }

  private exitApplication(): void {
    const context = this.getUIContext().getHostContext();
    if (context !== undefined) {
      (context as common.UIAbilityContext).terminateSelf();
    }
  }

  private dismissWelcome(): void {
    this.showWelcome = false;
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    OnboardingStore.open(context).then((store: OnboardingStore) => {
      store.markSeen().catch(() => {
      });
    }).catch(() => {
    });
  }

  private afterCapture(): void {
    this.subtractionExited = true;
    this.promptStats = { shown: 0, refused: 0 };
    if (this.promptStore !== null) {
      this.promptStore.reset();
    }
    notifyHomeRefresh();
    this.refresh();
    requestTabRefresh(TabKey.LIMIT);
  }

  /** Recent writes as subtraction-mode samples, taken from the materials' own kind. */
  private recentWrites(): WriteSample[] {
    return this.recentMaterials.map((item: ExperienceMaterial): WriteSample => {
      const sample: WriteSample = {
        kind: item.kind,
        chars: item.text.length,
        hour: new Date(item.observedAt).getHours()
      };
      return sample;
    });
  }

  /** Subtraction mode: demo switch, or the end-side heuristic when enabled. */
  private isSubtraction(): boolean {
    if (this.subtractionExited) {
      return false;
    }
    if (this.appSettings.subtractionDemo) {
      return true;
    }
    if (!this.appSettings.subtractionEnabled) {
      return false;
    }
    return shouldEnterSubtraction({
      writes: this.recentWrites(),
      prompts: this.promptStats
    });
  }

  private async countPromptShown(): Promise<void> {
    if (this.promptStore === null) {
      this.promptStats = { shown: this.promptStats.shown + 1, refused: this.promptStats.refused };
      return;
    }
    this.promptStats = await this.promptStore.recordShown();
  }

  private async countPromptRefused(): Promise<void> {
    if (this.promptStore === null) {
      this.promptStats = { shown: this.promptStats.shown, refused: this.promptStats.refused + 1 };
      return;
    }
    this.promptStats = await this.promptStore.recordRefused();
  }

  private reviewPromptHint(): string {
    if (this.meta !== null && this.meta.noReasonMode) {
      return '无理由模式：记录行动，不询问意义';
    }
    if (!this.asking()) {
      return '监控静默：提示已收起，在承诺页恢复';
    }
    if (this.appSettings.monitorPaused) {
      return '提示已暂停，可在设置中恢复';
    }
    if (this.isSubtraction()) {
      return '当前处于减法模式，提示暂时收起';
    }
    return '本期提示已收起';
  }

  private guardedPush(name: string, param: Object | null, onPop: () => void): void {
    const now = Date.now();
    if (now - this.lastPushAt < 600) {
      return;
    }
    this.lastPushAt = now;
    this.pathStack.pushPathByName(name, param, onPop);
  }

  private openNoteEditor(): void {
    const params: NoteEditParams = { templateId: null };
    this.guardedPush(ROUTES.NOTE_EDIT, params, () => {
      this.refresh();
    });
  }

  private openNoteDetail(noteId: string): void {
    const params: NoteDetailParams = { noteId: noteId };
    this.guardedPush(ROUTES.NOTE_DETAIL, params, () => {
      this.refresh();
    });
  }

  private openPredictionDetail(predictionId: string): void {
    const params: PredictionDetailParams = { predictionId: predictionId };
    this.guardedPush(ROUTES.PREDICTION_DETAIL, params, () => {
      this.refresh();
    });
  }

  private openPredictionSettle(predictionId: string): void {
    const params: PredictionSettleParams = { predictionId: predictionId };
    this.guardedPush(ROUTES.PREDICTION_SETTLE, params, () => {
      this.refresh();
    });
  }

  private openRelationDetail(relationId: string): void {
    const params: RelationDetailParams = { relationId: relationId };
    this.guardedPush(ROUTES.RELATION_DETAIL, params, () => {
      this.refresh();
    });
  }

  private openPlanNode(nodeId: string): void {
    const params: PlanNodeParams = { nodeId: nodeId };
    this.guardedPush(ROUTES.PLAN_NODE, params, () => {
      this.refresh();
    });
  }

  private openAgenda(item: AgendaItem): void {
    if (item.kind === AgendaKind.NOTE_TODAY) {
      this.openNoteDetail(item.targetId);
      return;
    }
    if (item.kind === AgendaKind.PLAN_NODE) {
      this.openPlanNode(item.targetId);
      return;
    }
    if (item.kind === AgendaKind.PREDICTION_SETTLE) {
      this.openPredictionSettle(item.targetId);
      return;
    }
    if (item.kind === AgendaKind.RELATION_REPLY) {
      this.openRelationDetail(item.targetId);
      return;
    }
    this.openPredictionDetail(item.targetId);
  }

  /** Detail pages push; the two prediction cards switch to the prediction tab instead. */
  private openModule(module: ModuleStatus): void {
    if (module.tabKey !== null) {
      this.onSwitchTab(module.tabKey);
      return;
    }
    this.guardedPush(module.route, null, () => {
      this.refresh();
    });
  }

  private moduleStatuses(): ModuleStatus[] {
    const modules: ModuleStatus[] = [
      {
        icon: $r('sys.symbol.calendar'),
        title: '计划',
        value: `${this.planOpenCount} / ${this.planNodeCount}`,
        caption: '开放 / 总节点',
        tone: AppTheme.color.evPractice,
        route: ROUTES.PLAN,
        tabKey: null
      },
      {
        icon: $r('sys.symbol.scope'),
        title: '预测',
        value: `${this.summary.pendingPredictions}`,
        caption: '待结算',
        tone: AppTheme.color.evTime,
        route: '',
        tabKey: TabKey.LIMIT
      },
      {
        icon: $r('sys.symbol.person_2'),
        title: '他者',
        value: `${this.awaitingReply}`,
        caption: '待回应',
        tone: AppTheme.color.evPublic,
        route: ROUTES.OTHER,
        tabKey: null
      },
      {
        icon: $r('sys.symbol.diagnostic_analytics'),
        title: '命中率',
        value: formatHitRate(this.summary.hitRate, this.summary.settledPredictions),
        caption: '预测命中率',
        tone: AppTheme.color.evOther,
        route: '',
        tabKey: TabKey.LIMIT
      }
    ];
    if (!this.quiet()) {
      return modules;
    }
    // The modules stay reachable; only their numbers are collapsed.
    return modules.map((item: ModuleStatus): ModuleStatus => {
      return {
        icon: item.icon,
        title: item.title,
        value: '—',
        caption: '已收起',
        tone: item.tone,
        route: item.route,
        tabKey: item.tabKey
      };
    });
  }

  /** Opens the panel with a short rise; the scrim and the panel share the same animated flag. */
  private setPanel(visible: boolean): void {
    this.getUIContext().animateTo({ duration: reduceMotionOn() ? 0 : 160, curve: Curve.EaseOut }, () => {
      this.panelVisible = visible;
    });
  }

  private enterSortMode(): void {
    this.setPanel(false);
    this.sortMode = true;
  }

  private exitSortMode(): void {
    this.sortMode = false;
    this.persistOrder();
  }

  private async resetOrder(): Promise<void> {
    if (this.layoutStore === null) {
      this.order = normalizeBlockOrder([]);
      this.persistOrder();
      return;
    }
    this.order = await this.layoutStore.reset();
  }

  /** Saves the current order immediately; the store is opened on demand if the first read failed. */
  private persistOrder(): void {
    const order = this.order;
    if (this.layoutStore !== null) {
      this.layoutStore.save(order).catch(() => {
      });
      return;
    }
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    HomeLayoutStore.open(context).then((store: HomeLayoutStore) => {
      this.layoutStore = store;
      // Read the current order, not the snapshot taken before the store opened.
      store.save(this.order).catch(() => {
      });
    }).catch(() => {
    });
  }

  /** Reorders the in-memory list and stores it at once, so a restart keeps the new order. */
  private moveBlock(from: number, to: number): void {
    if (from === to || from < 0 || to < 0 || from >= this.order.length || to >= this.order.length) {
      return;
    }
    const next: HomeBlockKind[] = this.order.slice();
    const moved = next.splice(from, 1);
    next.splice(to, 0, moved[0]);
    this.order = next;
    this.persistOrder();
  }

  @Builder
  timeHeader() {
    Row({ space: AppTheme.spacing.s8 }) {
      Text(this.today)
        .fontSize(AppTheme.font.title)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppTheme.color.text)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .flexShrink(1)
      Text(this.clock)
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.textSecondary)
        .flexShrink(0)

      Blank()

      Stack() {
        SymbolGlyph($r('sys.symbol.chevron_down'))
          .fontSize(18)
          .fontColor([AppTheme.color.primary])
      }
      .id('home_menu_button')
      .width(36)
      .height(36)
      .backgroundColor(AppTheme.color.tint)
      .borderRadius(AppTheme.radius.lg)
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
      .accessibilityText('打开首页面板：自定义顺序与设置')
      .onClick(() => {
        this.setPanel(true);
      })
    }
    .width('100%')
    .padding({
      left: AppTheme.spacing.s20,
      right: AppTheme.spacing.s16,
      top: AppTheme.spacing.s12,
      bottom: AppTheme.spacing.s8
    })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  dueLetterLine() {
    if (this.dueLetters.length > 0) {
      Row({ space: AppTheme.spacing.s8 }) {
        Text(this.dueLetters.length === 1 ? '有一封到期的刻字' :
          `有 ${this.dueLetters.length} 封到期的刻字`)
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.text)
          .layoutWeight(1)
        Text('去读')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.primary)
      }
      .id('home_due_letters')
      .width('100%')
      .padding({
        left: AppTheme.spacing.s16,
        right: AppTheme.spacing.s16,
        top: AppTheme.spacing.s10,
        bottom: AppTheme.spacing.s10
      })
      .backgroundColor(AppTheme.color.tint)
      .borderRadius(AppTheme.radius.sm)
      .onClick(() => {
        this.guardedPush(ROUTES.GATE, null, () => {
          this.refresh();
        });
      })
    }
  }

  @Builder
  dailyLineRow() {
    if (this.dailyLine !== null && !this.quiet()) {
      Column({ space: AppTheme.spacing.s2 }) {
        Text(this.dailyLine.text)
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.textSecondary)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        Text(`${this.dailyLine.daysAgo} 天前写过`)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
      .id('home_daily_line')
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({
        left: AppTheme.spacing.s16,
        right: AppTheme.spacing.s16,
        top: AppTheme.spacing.s6,
        bottom: AppTheme.spacing.s6
      })
      .onClick(() => {
        this.openNoteDetail(this.dailyLine?.eventId ?? '');
      })
    }
  }

  @Builder
  reductionLine() {
    if (this.quiet()) {
      Text(this.reductionNotice())
        .id('home_reduction_notice')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
        .padding({
          left: AppTheme.spacing.s16,
          right: AppTheme.spacing.s16,
          top: AppTheme.spacing.s6,
          bottom: AppTheme.spacing.s6
        })
    }
  }

  @Builder
  sortToolbar() {
    Row({ space: AppTheme.spacing.s8 }) {
      Text('长按区块并拖动调整顺序')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .layoutWeight(1)

      Text('恢复默认')
        .id('home_sort_reset')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.primary)
        .padding({
          left: AppTheme.spacing.s8,
          right: AppTheme.spacing.s8,
          top: AppTheme.spacing.s4,
          bottom: AppTheme.spacing.s4
        })
        .onClick(() => {
          this.resetOrder();
        })

      Text('完成')
        .id('home_sort_done')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.onPrimary)
        .padding({
          left: AppTheme.spacing.s12,
          right: AppTheme.spacing.s12,
          top: AppTheme.spacing.s6,
          bottom: AppTheme.spacing.s6
        })
        .backgroundColor(AppTheme.color.primary)
        .borderRadius(AppTheme.radius.sm)
        .onClick(() => {
          this.exitSortMode();
        })
    }
    .width('100%')
    .padding({ left: AppTheme.spacing.s20, right: AppTheme.spacing.s16, bottom: AppTheme.spacing.s8 })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  readingsBlock() {
    SectionCard() {
      Column({ space: AppTheme.spacing.s6 }) {
        Text('身体读数')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.textSecondary)
          .width('100%')

        Grid() {
          ForEach(this.readings, (reading: BodyReading) => {
            GridItem() {
              ReadingCard({ reading: reading })
            }
          }, (reading: BodyReading) => `${reading.label}_${this.dataVersion}`)
        }
        .columnsTemplate('1fr 1fr 1fr')
        .rowsGap(0)
        .columnsGap(0)
        .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  reviewPromptBlock() {
    if (this.promptVisible && !this.appSettings.monitorPaused && !this.isSubtraction() && this.asking()) {
      ReviewPromptPanel({
        period: ReviewPeriod.WEEK,
        onDismiss: () => {
          this.promptVisible = false;
        },
        onRefuse: () => {
          this.countPromptRefused();
        },
        onShown: () => {
          this.countPromptShown();
        },
        onAsk: (promptKey: string) => {
          this.recordPromptAsk(promptKey);
        }
      })
    } else {
      SectionCard() {
        Column({ space: AppTheme.spacing.s2 }) {
          Text('复盘提示')
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.textSecondary)
            .width('100%')
          Text(this.reviewPromptHint())
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
  }

  @Builder
  blockContent(kind: HomeBlockKind) {
    if (kind === HomeBlockKind.QUICK_CAPTURE) {
      QuickCaptureBar({
        placeholder: '此刻发生了什么',
        hint: '一句现场、一种感受、一个身体信号都可以。不必解释。',
        onSaved: () => {
          this.afterCapture();
        }
      })
    } else if (kind === HomeBlockKind.AGENDA) {
      AgendaCard({
        items: this.agenda,
        onOpen: (item: AgendaItem) => {
          this.openAgenda(item);
        }
      })
    } else if (kind === HomeBlockKind.RECENT_NOTES) {
      RecentNotesCard({
        notes: this.recentNotes,
        dataVersion: this.dataVersion,
        onOpenAll: () => {
          this.onSwitchTab(TabKey.TRACE);
        },
        onNoteTap: (noteId: string) => {
          this.openNoteDetail(noteId);
        },
        onWrite: () => {
          this.openNoteEditor();
        }
      })
    } else if (kind === HomeBlockKind.MODULE_STATUS) {
      ModuleRail({
        modules: this.moduleStatuses(),
        onOpen: (module: ModuleStatus) => {
          this.openModule(module);
        }
      })
    } else if (kind === HomeBlockKind.READINGS) {
      this.readingsBlock()
    } else {
      this.reviewPromptBlock()
    }
  }

  /** Sort mode adds a title label above each block so the order is readable while dragging. */
  @Builder
  sortableBlock(kind: HomeBlockKind) {
    Column({ space: AppTheme.spacing.s6 }) {
      Row({ space: AppTheme.spacing.s6 }) {
        Text(homeBlockTitle(kind))
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
        Blank()
      }
      .width('100%')

      this.blockContent(kind)
    }
    .width('100%')
  }

  @Builder
  normalList() {
    List({ space: AppTheme.spacing.s12 }) {
      if (this.showWelcome) {
        ListItem() {
          WelcomeCard({
            onStart: () => {
              this.dismissWelcome();
              this.openNoteEditor();
            },
            onDismiss: () => {
              this.dismissWelcome();
            }
          })
        }
      }
      ForEach(this.order, (kind: HomeBlockKind) => {
        ListItem() {
          this.blockContent(kind)
        }
      }, (kind: HomeBlockKind) => kind)
    }
    .width('100%')
    .layoutWeight(1)
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
    .padding({
      left: AppTheme.spacing.s16,
      right: AppTheme.spacing.s16,
      top: AppTheme.spacing.s4,
      bottom: AppTheme.spacing.s24
    })
  }

  /** Only this branch enables drag sorting, so long presses in normal mode never reorder. */
  @Builder
  sortList() {
    List({ space: AppTheme.spacing.s12 }) {
      ForEach(this.order, (kind: HomeBlockKind) => {
        ListItem() {
          this.sortableBlock(kind)
        }
      }, (kind: HomeBlockKind) => kind)
        .onMove((from: number, to: number) => {
          this.moveBlock(from, to);
        })
    }
    .width('100%')
    .layoutWeight(1)
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
    .padding({
      left: AppTheme.spacing.s16,
      right: AppTheme.spacing.s16,
      top: AppTheme.spacing.s4,
      bottom: AppTheme.spacing.s24
    })
  }

  @Builder
  statusBanner() {
    if (this.loadFailed) {
      Row({ space: AppTheme.spacing.s8 }) {
        Text('本地数据暂不可用，当前仅展示界面')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.warning)
          .layoutWeight(1)
        Text('重试')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.primary)
          .onClick(() => {
            this.refresh();
          })
      }
      .width('100%')
      .padding({
        left: AppTheme.spacing.s20,
        right: AppTheme.spacing.s20,
        top: AppTheme.spacing.s6,
        bottom: AppTheme.spacing.s6
      })
      .backgroundColor(AppTheme.color.warningSurface)
    } else if (this.isPreview) {
      Text(PREVIEW_BANNER)
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.primaryDeep)
        .width('100%')
        .padding({
          left: AppTheme.spacing.s20,
          right: AppTheme.spacing.s20,
          top: AppTheme.spacing.s6,
          bottom: AppTheme.spacing.s6
        })
        .backgroundColor(AppTheme.color.tint)
    } else if (this.encryptionNotice.length > 0) {
      Text(this.encryptionNotice)
        .fontSize(AppTheme.font.caption)
        .lineHeight(LINE_HEIGHT.caption)
        .fontColor(AppTheme.color.danger)
        .width('100%')
        .padding({
          left: AppTheme.spacing.s20,
          right: AppTheme.spacing.s20,
          top: AppTheme.spacing.s6,
          bottom: AppTheme.spacing.s2
        })
    } else if (this.dataPartial) {
      Row({ space: AppTheme.spacing.s8 }) {
        Text('部分数据未读取，已展示可用内容')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.warning)
          .layoutWeight(1)
        Text('重试')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.primary)
          .onClick(() => {
            this.refresh();
          })
      }
      .width('100%')
      .padding({
        left: AppTheme.spacing.s20,
        right: AppTheme.spacing.s20,
        top: AppTheme.spacing.s6,
        bottom: AppTheme.spacing.s2
      })
    } else if (this.dataNotice.length > 0) {
      Text(this.dataNotice)
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.warning)
        .width('100%')
        .padding({
          left: AppTheme.spacing.s20,
          right: AppTheme.spacing.s20,
          top: AppTheme.spacing.s6,
          bottom: AppTheme.spacing.s2
        })
    }
  }

  @Builder
  loadingView() {
    Column({ space: AppTheme.spacing.s12 }) {
      LoadingProgress()
        .width(36)
        .height(36)
        .color(AppTheme.color.primary)
      Text('加载中...')
        .fontSize(AppTheme.font.subtitle)
        .fontColor(AppTheme.color.textSecondary)
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  blockedBody() {
    Column({ space: AppTheme.spacing.s12 }) {
      Text('数据库打不开')
        .fontSize(AppTheme.font.headline)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppTheme.color.text)
      Text('记录仍保存在本机。可以先重试；一直失败时请重启应用。备份与导出需要数据库打开后才能使用。')
        .fontSize(AppTheme.font.bodyStrong)
        .lineHeight(LINE_HEIGHT.bodyStrong)
        .fontColor(AppTheme.color.textSecondary)
        .textAlign(TextAlign.Center)
      if (this.dbMessage.length > 0) {
        Text(this.dbMessage)
          .fontSize(AppTheme.font.caption)
          .maxLines(3)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .fontColor(AppTheme.color.textMuted)
          .textAlign(TextAlign.Center)
      }
      Text('重试')
        .fontSize(AppTheme.font.subtitle)
        .fontColor(AppTheme.color.onPrimary)
        .width('100%')
        .textAlign(TextAlign.Center)
        .padding({ top: AppTheme.spacing.s12, bottom: AppTheme.spacing.s12 })
        .backgroundColor(AppTheme.color.primary)
        .borderRadius(AppTheme.radius.lg)
        .onClick(() => {
          this.retryDatabase();
        })
      Text('退出应用')
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.textSecondary)
        .padding({ top: AppTheme.spacing.s4, bottom: AppTheme.spacing.s4 })
        .onClick(() => {
          this.exitApplication();
        })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .padding({ left: AppTheme.spacing.s24, right: AppTheme.spacing.s24 })
    .backgroundColor(AppTheme.color.page)
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        if (this.dbBlocked) {
          this.blockedBody()
        } else {
          this.statusBanner()
          this.timeHeader()
          this.dueLetterLine()
          this.dailyLineRow()
          this.reductionLine()
          if (this.sortMode) {
            this.sortToolbar()
          }
          if (this.isLoading && this.dataVersion === 0) {
            this.loadingView()
          } else if (this.sortMode) {
            this.sortList()
          } else {
            this.normalList()
          }
        }
      }
      .width('100%')
      .height('100%')

      HomeQuickMenuPanel({
        visible: this.panelVisible,
        onClose: () => {
          this.setPanel(false);
        },
        onCustomize: () => {
          this.enterSortMode();
        },
        onSettings: () => {
          this.setPanel(false);
          this.guardedPush(ROUTES.SETTINGS, null, () => {
            this.refresh();
          });
        }
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Transparent)
  }
}