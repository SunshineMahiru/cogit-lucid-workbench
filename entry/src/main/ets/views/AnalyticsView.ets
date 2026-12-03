import { SectionCard } from '../components/SectionCard';
import { Skeleton } from '../components/Skeleton';
import { ChartSection } from '../components/charts/ChartSection';
import { SimpleLineChart } from '../components/charts/SimpleLineChart';
import { SimpleBarChart } from '../components/charts/SimpleBarChart';
import { SimplePieChart } from '../components/charts/SimplePieChart';
import { ChartPoint, ChartSeries, ChartSlice, HeatCell, HeatmapData, ScatterBucket } from '../components/charts/ChartModels';
import { HeatmapGrid } from '../components/charts/HeatmapGrid';
import { CalibrationScatter } from '../components/charts/CalibrationScatter';
import { MetricBar } from '../components/charts/MetricBar';
import { CalendarDay, YearCalendar } from '../components/charts/YearCalendar';
import { CoverageDay } from '../analytics/Coverage';
import { CalibrationBin, Decomposition, DomainRate, decompose, rateWithInterval } from '../analysis/calibration/CalibrationStats';
import { AnalysisResult } from '../analysis/types';
import { EvidenceChip } from '../components/EvidenceChip';
import { AppTheme, canvasArgb, offThemeChanged, onThemeChanged, THEME_FALLBACK } from '../theme/AppTheme';
import { evidenceStyle } from '../theme/EvidenceLanguage';
import { SAMPLE_FLOOR } from '../analysis/metrics/SampleFloor';
import { RemoteStatsRepository } from '../network/RemoteStatsRepository';
import { hostDisplayName, remoteHosts } from '../network/RemoteFallback';
import { ExerciseRepository } from '../network/ExerciseRepository';
import { CalibrationExercise, exerciseOptions } from '../network/CalibrationExercises';
import { PracticeStore } from '../settings/PracticeStore';
import { PracticeAttempt, practiceBuckets, practiceCannotSay,
  practiceLabels, practiceNotice } from '../analysis/calibration/PracticeStats';
import { renderDensity } from '../analysis/meta/Density';
import { remoteActivitySummary, remoteCoverageSummary, remoteMonthsSummary,
  remoteReadingsSummary } from '../analysis/metrics/RemoteSummary';
import { RemoteStats, StatsActivity, StatsCalibration, StatsConfidence, StatsCoverage, StatsHorizon,
  StatsInteraction, StatsMonthDetail, StatsOutcome, StatsReading, StatsSleepBucket } from '../network/RemoteStats';
import {
  buildLocalStats,
  loadLocalStats,
  EvidenceCount,
  LocalStatsInput,
  LocalStatsReport,
  RatioPoint,
  StatBucket
} from '../analytics/LocalStatsMapper';
import {
  DEMO_STATS_EVIDENCE,
  DEMO_STATS_MATERIALS,
  DEMO_STATS_PREDICTIONS,
  DEMO_STATS_RELATIONS
} from '../analytics/DemoStats';

/**
 * Local judgement dashboard body: six questions answered from the device itself. It renders a
 * plain column and never scrolls on its own, so it can sit inside the prediction list or inside
 * the standalone analytics page.
 */
@ComponentV2
export struct AnalyticsView {
  /** Host-owned counter; every change reloads the local statistics. */
  @Param refreshToken: number = 0;
  /** Hides the explanation, verdict and footnote of each card behind a notes toggle. */
  @Param collapsibleNotes: boolean = true;
  /** Prefix for element ids so the tab copy and the pushed page copy never collide. */
  @Param idPrefix: string = 'analytics';
  /** Monitoring strength passed by the host; the pushed analytics page keeps the fullest one. */
  @Param monitorLevel: string = 'full';
  @Param noReasonMode: boolean = false;
  /** Root node of the remote calibration block; the review-side copy names it distinctly. */
  @Param calibrationNodeId: string = 'analytics.calibration.chart';
  @Local report: LocalStatsReport | null = null;
  @Local isLoading: boolean = true;
  @Local errorText: string = '';
  @Local usingDemo: boolean = false;
  @Local demoEnabled: boolean = true;
  @Local hasReal: boolean = false;
  @Local isPreview: boolean = false;
  @Local remoteOpen: boolean = false;
  @Local remoteMonthIndex: number = 0;
  @Local remoteStats: RemoteStats | null = null;
  @Local remoteSource: string = '';
  @Local remoteLoading: boolean = false;
  @Local remoteError: string = '';
  @Local exercises: CalibrationExercise[] = [];
  @Local exercisesLoading: boolean = false;
  @Local exercisesError: string = '';
  @Local attempts: PracticeAttempt[] = [];
  @Local attemptSaveError: string = '';
  private repository: RemoteStatsRepository = new RemoteStatsRepository();
  private exerciseRepository: ExerciseRepository = new ExerciseRepository();
  private practiceStore: PracticeStore | null = null;
  private loadToken: number = 0;
  /** Bumped on a mode flip so the chart colours are recomputed from the tokens. */
  @Local themeTick: number = 0;
  private themeListener: () => void = (): void => {
    this.themeTick += 1;
  };

  aboutToAppear(): void {
    onThemeChanged(this.themeListener);
    this.load();
  }

  aboutToDisappear(): void {
    offThemeChanged(this.themeListener);
  }

  @Monitor('refreshToken')
  onRefreshToken(): void {
    this.load();
  }

  /** Chart series colours resolve through the same official tokens as the rest of the page. */
  private brandColor(): number {
    return canvasArgb(AppTheme.color.primary, this.getUIContext().getHostContext(),
      THEME_FALLBACK.brand, THEME_FALLBACK.brandDark);
  }

  private referenceColor(): number {
    return canvasArgb(AppTheme.color.textSecondary, this.getUIContext().getHostContext(),
      THEME_FALLBACK.textSecondary, THEME_FALLBACK.textSecondaryDark);
  }

  private successColor(): number {
    return canvasArgb(AppTheme.color.success, this.getUIContext().getHostContext(),
      THEME_FALLBACK.success, THEME_FALLBACK.successDark);
  }

  private warningColor(): number {
    return canvasArgb(AppTheme.color.warning, this.getUIContext().getHostContext(),
      THEME_FALLBACK.warning, THEME_FALLBACK.warningDark);
  }

  private demoInput(): LocalStatsInput {
    return {
      predictions: DEMO_STATS_PREDICTIONS,
      materials: DEMO_STATS_MATERIALS,
      relations: DEMO_STATS_RELATIONS,
      evidence: DEMO_STATS_EVIDENCE
    };
  }

  private showDemo(): void {
    this.report = buildLocalStats(this.demoInput());
    this.usingDemo = true;
  }

  private async load(): Promise<void> {
    const token = ++this.loadToken;
    // Only the first read blanks the cards; later refreshes update them in place so the cards,
    // their expanded state and the scroll position survive a tab switch.
    this.isLoading = this.report === null;
    this.errorText = '';
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.isPreview = true;
      this.hasReal = false;
      this.showDemo();
      this.isLoading = false;
      return;
    }
    try {
      const loaded = await loadLocalStats(context);
      if (token !== this.loadToken) {
        return;
      }
      this.hasReal = loaded.hasRecords;
      if (loaded.hasRecords) {
        this.report = loaded;
        this.usingDemo = false;
      } else if (this.demoEnabled) {
        this.showDemo();
      } else {
        this.report = null;
        this.usingDemo = false;
      }
    } catch (error) {
      if (token !== this.loadToken) {
        return;
      }
      this.errorText = error instanceof Error ? error.message : '本机数据读取失败';
      if (this.demoEnabled) {
        this.showDemo();
      } else {
        this.report = null;
        this.usingDemo = false;
      }
    } finally {
      if (token === this.loadToken) {
        this.isLoading = false;
      }
    }
  }

  private setDemoEnabled(isOn: boolean): void {
    this.demoEnabled = isOn;
    if (this.hasReal) {
      return;
    }
    if (isOn) {
      this.showDemo();
    } else {
      this.report = null;
      this.usingDemo = false;
    }
  }

  private statusTitle(): string {
    if (this.isPreview) {
      return '演示数据 · Previewer 无法读取本机数据库';
    }
    if (this.usingDemo) {
      return '演示数据·非真实记录';
    }
    if (this.hasReal) {
      return '已切换为真实数据';
    }
    return '等待本地记录';
  }

  private statusDetail(): string {
    const settled = this.report === null ? 0 : this.report.settled;
    return `本机已结算 ${settled} 条 · 预测、速记、关系与证据只在本机计算`;
  }

  private calibrationPoints(report: LocalStatsReport): ChartPoint[] {
    const points: ChartPoint[] = [];
    for (const bucket of report.calibration.buckets) {
      if (bucket.total < SAMPLE_FLOOR) {
        continue;
      }
      points.push({
        label: bucket.label,
        value: bucket.hitRate,
        note: `${bucket.total} 条`,
        x: bucket.mid
      });
    }
    return points;
  }

  private calibrationReady(report: LocalStatsReport): boolean {
    return this.calibrationPoints(report).length >= 2;
  }

  private calibrationSeries(report: LocalStatsReport): ChartSeries[] {
    const ideal: ChartPoint[] = [
      { label: '0%', value: 0, note: '', x: 0 },
      { label: '100%', value: 100, note: '', x: 100 }
    ];
    return [
      { name: '实际命中', color: this.brandColor(), points: this.calibrationPoints(report) },
      { name: '理想校准', color: this.referenceColor(), points: ideal }
    ];
  }

  private monthSeries(report: LocalStatsReport): ChartSeries[] {
    const points: ChartPoint[] = [];
    for (const month of report.months) {
      points.push({
        label: month.label,
        value: month.hitRate,
        note: `${month.settled} 条`
      });
    }
    return [{ name: '命中率', color: this.brandColor(), points: points }];
  }

  private confidencePoints(report: LocalStatsReport): ChartPoint[] {
    const points: ChartPoint[] = [];
    for (const bucket of report.confidence.buckets) {
      if (!bucket.enough) {
        continue;
      }
      points.push({ label: bucket.label, value: bucket.hitRate, note: `${bucket.total} 条` });
    }
    return points;
  }

  private horizonPoints(report: LocalStatsReport): ChartPoint[] {
    const points: ChartPoint[] = [];
    for (const bucket of report.horizon.buckets) {
      if (!bucket.enough) {
        continue;
      }
      points.push({ label: bucket.label, value: bucket.hitRate, note: `${bucket.total} 条` });
    }
    return points;
  }

  private ratioSeries(report: LocalStatsReport): ChartSeries[] {
    const points: ChartPoint[] = report.interpretation.points.map((point: RatioPoint): ChartPoint => {
      return {
        label: point.label,
        value: Math.round(point.ratio * 100),
        note: `${point.interpretationChars}/${point.sceneFeelingChars} 字`
      };
    });
    return [{ name: '解释/现场', color: this.warningColor(), points: points }];
  }

  private ratioMax(report: LocalStatsReport): number {
    let max = 100;
    for (const point of report.interpretation.points) {
      max = Math.max(max, Math.round(point.ratio * 100));
    }
    return Math.ceil(max * 1.2 / 50) * 50;
  }

  private correctionSlices(report: LocalStatsReport): ChartSlice[] {
    return [
      { label: '已回应', value: report.correction.responded, color: this.successColor() },
      { label: '待回应', value: report.correction.pending, color: this.warningColor() }
    ];
  }

  private revisionSlices(report: LocalStatsReport): ChartSlice[] {
    return [
      { label: '实质重建', value: report.revision.substantive, color: this.successColor() },
      { label: '仅术语增加', value: report.revision.termOnly, color: this.warningColor() }
    ];
  }

  private missingBuckets(buckets: StatBucket[]): string {
    const labels: string[] = [];
    for (const bucket of buckets) {
      if (bucket.total > 0 && !bucket.enough) {
        labels.push(`${bucket.label} ${bucket.total} 条`);
      }
    }
    return labels.join('、');
  }

  private bucketFooter(report: LocalStatsReport): string {
    const parts: string[] = [];
    const confidenceMissing = this.missingBuckets(report.confidence.buckets);
    const horizonMissing = this.missingBuckets(report.horizon.buckets);
    if (confidenceMissing.length > 0) {
      parts.push(`置信分档样本不足未绘制：${confidenceMissing}`);
    }
    if (horizonMissing.length > 0) {
      parts.push(`期限分档样本不足未绘制：${horizonMissing}`);
    }
    const head = parts.length === 0 ? '' : `${parts.join('；')}；`;
    return `${head}口径：样本达到 ${SAMPLE_FLOOR} 条才绘制分档，非二值结果与封存记录不计入。`;
  }

  private remoteSeries(): ChartSeries[] {
    if (this.remoteStats === null) {
      return [];
    }
    const points: ChartPoint[] = [];
    for (const month of this.remoteStats.months) {
      points.push({
        label: month.label,
        value: Math.round(month.hitRate * 100),
        note: `${month.settled} 条`
      });
    }
    return [{ name: '远端命中率', color: this.brandColor(), points: points }];
  }

  private remoteGeneratedAt(): string {
    return this.remoteStats === null ? '' : this.remoteStats.generatedAt;
  }

  private remoteScatter(): ScatterBucket[] {
    if (this.remoteStats === null) {
      return [];
    }
    return this.remoteStats.calibration.map((item: StatsCalibration): ScatterBucket => {
      const bucket: ScatterBucket = {
        label: item.bucket,
        predicted: item.predicted,
        actual: item.actual,
        samples: item.samples
      };
      return bucket;
    });
  }

  private remoteHeatmap(): HeatmapData {
    const empty: HeatmapData = { rows: [], columns: [], cells: [], legend: '' };
    if (this.remoteStats === null) {
      return empty;
    }
    const present: number[] = [];
    this.remoteStats.activity.forEach((item: StatsActivity) => {
      if (!present.includes(item.hour)) {
        present.push(item.hour);
      }
    });
    if (present.length === 0) {
      return empty;
    }
    present.sort((a: number, b: number): number => a - b);
    // Fill the hours between the first and last recorded one so gaps stay visible.
    const hours: number[] = [];
    for (let hour = present[0]; hour <= present[present.length - 1]; hour += 1) {
      hours.push(hour);
    }
    const cells: HeatCell[] = this.remoteStats.activity.map((item: StatsActivity): HeatCell => {
      const cell: HeatCell = { row: item.weekday - 1, column: hours.indexOf(item.hour), value: item.count };
      return cell;
    });
    const columns: string[] = hours.map((hour: number): string => `${hour}`);
    const result: HeatmapData = {
      rows: ['一', '二', '三', '四', '五', '六', '日'],
      columns: columns,
      cells: cells,
      legend: `记录次数（星期 × 小时） · ${remoteActivitySummary(this.remoteStats).label}`
    };
    return result;
  }

  private remoteHeatMax(): number {
    if (this.remoteStats === null) {
      return 1;
    }
    let max = 1;
    this.remoteStats.activity.forEach((item: StatsActivity) => {
      if (item.count > max) {
        max = item.count;
      }
    });
    return max;
  }

  private remoteSleep(): StatsSleepBucket[] {
    return this.remoteStats === null ? [] : this.remoteStats.sleepBuckets;
  }

  private localMonthRange(report: LocalStatsReport): string {
    const months = report.months;
    if (months.length < 2) {
      return '';
    }
    return `${months[0].label} → ${months[months.length - 1].label}`;
  }

  private remoteMonthRange(): string {
    if (this.remoteStats === null) {
      return '';
    }
    const months = this.remoteStats.months;
    if (months.length < 2) {
      return '';
    }
    return `${months[0].label} → ${months[months.length - 1].label}`;
  }

  private remoteHorizon(): StatsHorizon[] {
    return this.remoteStats === null ? [] : this.remoteStats.horizon;
  }

  private remoteConfidence(): StatsConfidence[] {
    return this.remoteStats === null ? [] : this.remoteStats.confidence;
  }

  private remoteConfidenceMax(): number {
    let max = 1;
    this.remoteConfidence().forEach((item: StatsConfidence) => {
      if (item.count > max) {
        max = item.count;
      }
    });
    return max;
  }

  private remoteReadings(): StatsReading[] {
    return this.remoteStats === null ? [] : this.remoteStats.readings.slice(-7);
  }

  private remoteInteractions(): StatsInteraction[] {
    return this.remoteStats === null ? [] : this.remoteStats.interactions;
  }

  private remoteCoverage(): StatsCoverage[] {
    return this.remoteStats === null ? [] : this.remoteStats.coverage.slice(-30);
  }

  private remoteCalendar(): CalendarDay[] {
    return this.remoteCoverage().map((item: StatsCoverage): CalendarDay => {
      const day: CalendarDay = { date: item.date, count: item.recorded ? 1 : 0 };
      return day;
    });
  }

  private remoteMonthsLine(): string {
    return this.remoteStats === null ? '' : remoteMonthsSummary(this.remoteStats).label;
  }

  private remoteReadingsTitle(): string {
    return this.remoteStats === null ? '最近读数' : remoteReadingsSummary(this.remoteStats).label;
  }

  private remoteCoverageLine(): string {
    return this.remoteStats === null ? '' : remoteCoverageSummary(this.remoteStats).label;
  }

  private localCalendar(report: LocalStatsReport): CalendarDay[] {
    return report.coverage.map((item: CoverageDay): CalendarDay => {
      const day: CalendarDay = { date: item.date, count: item.count };
      return day;
    });
  }

  private localCalendarMax(report: LocalStatsReport): number {
    let max = 1;
    report.coverage.forEach((item: CoverageDay) => {
      if (item.count > max) {
        max = item.count;
      }
    });
    return max;
  }

  private calibrationBins(report: LocalStatsReport): CalibrationBin[] {
    const bins: CalibrationBin[] = [];
    for (const bucket of report.calibration.buckets) {
      const bin: CalibrationBin = {
        label: bucket.label,
        predicted: bucket.meanPredicted ?? 0,
        actual: bucket.hitRate / 100,
        samples: bucket.total
      };
      bins.push(bin);
    }
    return bins;
  }

  private decomposition(report: LocalStatsReport): AnalysisResult<Decomposition> {
    return decompose(this.calibrationBins(report), report.calibration.settled);
  }

  private hitIntervalText(report: LocalStatsReport): string {
    let hits = 0;
    let total = 0;
    for (const bucket of report.calibration.buckets) {
      hits += bucket.hits;
      total += bucket.total;
    }
    return rateWithInterval(hits, total);
  }

  private remoteMonths(): StatsMonthDetail[] {
    return this.remoteStats === null ? [] : this.remoteStats.monthly;
  }

  private remoteMonth(): StatsMonthDetail | null {
    const months = this.remoteMonths();
    if (months.length === 0) {
      return null;
    }
    const index = Math.min(this.remoteMonthIndex, months.length - 1);
    return months[index];
  }

  private remoteMonthOutcomes(): StatsOutcome {
    const month = this.remoteMonth();
    if (month === null) {
      return { hit: 0, miss: 0, void: 0, superseded: 0 };
    }
    return month.outcomes;
  }

  private remoteMonthScatter(): ScatterBucket[] {
    const month = this.remoteMonth();
    if (month === null) {
      return [];
    }
    return month.calibration.map((item: StatsCalibration): ScatterBucket => {
      const bucket: ScatterBucket = {
        label: item.bucket,
        predicted: item.predicted,
        actual: item.actual,
        samples: item.samples
      };
      return bucket;
    });
  }

  private toggleRemote(): void {
    this.remoteOpen = !this.remoteOpen;
    if (this.remoteOpen && this.remoteStats === null && !this.remoteLoading) {
      this.loadRemote();
    }
    if (this.remoteOpen && this.exercises.length === 0 && !this.exercisesLoading) {
      this.loadExercises();
    }
  }

  private async loadExercises(): Promise<void> {
    this.exercisesLoading = true;
    this.exercisesError = '';
    try {
      this.exercises = await this.exerciseRepository.fetch();
    } catch (error) {
      const message = error instanceof Error ? error.message : '练习加载失败';
      const hostKeys = remoteHosts().map((host) => host.key).join('、');
      this.exercisesError = `${hostKeys} 均不可达：${message}`;
    } finally {
      this.exercisesLoading = false;
    }
    await this.loadAttempts();
  }

  private async loadAttempts(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      if (this.practiceStore === null) {
        this.practiceStore = await PracticeStore.open(context);
      }
      this.attempts = await this.practiceStore.loadAttempts();
    } catch (error) {
      this.attemptSaveError = '练习作答读取失败，可重答';
    }
  }

  private async answer(exercise: CalibrationExercise, choice: number): Promise<void> {
    this.attemptSaveError = '';
    const context = this.getUIContext().getHostContext();
    if (this.practiceStore === null) {
      if (context === undefined) {
        this.attemptSaveError = '本机存储不可用，作答没有存上，可重答';
        return;
      }
      try {
        this.practiceStore = await PracticeStore.open(context);
      } catch (error) {
        this.attemptSaveError = '练习作答没有存上，可重答';
        return;
      }
    }
    try {
      this.attempts = await (this.practiceStore as PracticeStore).saveAttempt({
        id: exercise.id, choice: choice, outcome: exercise.outcome
      });
    } catch (error) {
      this.attemptSaveError = '练习作答没有存上，可重答';
    }
  }

  private async clearAttempts(): Promise<void> {
    this.attemptSaveError = '';
    if (this.practiceStore === null) {
      return;
    }
    try {
      await this.practiceStore.clear();
      this.attempts = [];
    } catch (error) {
      this.attemptSaveError = '清空没有完成，可再试一次';
    }
  }

  private attemptFor(exercise: CalibrationExercise): PracticeAttempt | null {
    for (const attempt of this.attempts) {
      if (attempt.id === exercise.id) {
        return attempt;
      }
    }
    return null;
  }

  private chosenLevel(exercise: CalibrationExercise): number {
    const attempt = this.attemptFor(exercise);
    return attempt === null ? 0 : attempt.choice;
  }

  private outcomeText(exercise: CalibrationExercise): string {
    return `实际结果：${exercise.outcome === 1 ? '成立' : '未成立'} · ${exercise.explanation}`;
  }

  private async loadRemote(): Promise<void> {
    this.remoteLoading = true;
    this.remoteError = '';
    this.remoteSource = '';
    try {
      const fetched = await this.repository.fetch('/stats-12m.json');
      this.remoteStats = fetched.stats;
      this.remoteSource = fetched.source;
    } catch (error) {
      const message = error instanceof Error ? error.message : '远端数据加载失败';
      const hostKeys = remoteHosts().map((host) => host.key).join('、');
      this.remoteError = `${hostKeys} 均不可达：${message}`;
    } finally {
      this.remoteLoading = false;
    }
  }

  @Builder
  header() {
    Row({ space: AppTheme.spacing.s8 }) {
      Column({ space: AppTheme.spacing.s2 }) {
        Text(this.statusTitle())
          .fontSize(AppTheme.font.caption)
          .fontColor(this.usingDemo ? AppTheme.color.warning : AppTheme.color.textMuted)
        Text(this.statusDetail())
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textSecondary)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      Text('刷新')
        .id(`${this.idPrefix}_refresh`)
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.primary)
        .onClick(() => {
          this.load();
        })
    }
    .width('100%')
  }

  @Builder
  demoBanner() {
    Column({ space: AppTheme.spacing.s4 }) {
      Text('演示数据·非真实记录')
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.warning)
        .width('100%')
      Text('本地还没有可统计的记录。图表来自内置脱敏样例；写入任意速记、预测或关系后会自动切换为真实数据。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textSecondary)
        .width('100%')
    }
    .width('100%')
    .padding(AppTheme.spacing.s12)
    .backgroundColor(AppTheme.color.warningSurface)
    .borderRadius(AppTheme.radius.lg)
  }

  @Builder
  demoToggle() {
    Row({ space: AppTheme.spacing.s8 }) {
      Column({ space: AppTheme.spacing.s2 }) {
        Text('显示演示数据')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.text)
        Text('本地没有可统计记录时，用内置脱敏样例填满看板')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      Toggle({ type: ToggleType.Switch, isOn: this.demoEnabled })
        .id(`${this.idPrefix}_demo_toggle`)
        .onChange((isOn: boolean) => {
          this.setDemoEnabled(isOn);
        })
    }
    .width('100%')
  }

  @Builder
  stateCard() {
    if (this.isLoading) {
      SectionCard() {
        Skeleton({ surface: 'block', nodeId: `${this.idPrefix}_local_skeleton` })
      }
    } else if (this.errorText.length > 0) {
      Column({ space: AppTheme.spacing.s4 }) {
        Text(this.report !== null ? '本机数据读取失败，当前显示演示数据' : '本机数据读取失败')
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.danger)
        Text(this.errorText)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
        Text('重试')
          .id(`${this.idPrefix}_retry`)
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.primary)
          .onClick(() => {
            this.load();
          })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    } else if (this.report === null) {
      SectionCard() {
        Column({ space: AppTheme.spacing.s6 }) {
          Text('本地还没有可统计的记录')
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.text)
            .width('100%')
          Text('写入速记、预测、关系或证据后，图表会自动出现。也可以打开上方「显示演示数据」查看样例。')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
        }
        .width('100%')
      }
    }
  }

  @Builder
  evidenceBars(report: LocalStatsReport) {
    Column({ space: AppTheme.spacing.s8 }) {
      ForEach(report.evidence.rows, (row: EvidenceCount) => {
        Column({ space: AppTheme.spacing.s4 }) {
          Row() {
            EvidenceChip({ source: row.source })
            Blank()
            Text(`${row.count} 条 · ${row.percent}%`)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textSecondary)
          }
          .width('100%')
          Row() {
            Row()
              .width(`${row.percent}%`)
              .height(6)
              .backgroundColor(evidenceStyle(row.source).color)
              .borderRadius(AppTheme.radius.xs)
          }
          .width('100%')
          .height(6)
          .backgroundColor(AppTheme.color.track)
          .borderRadius(AppTheme.radius.xs)
        }
        .width('100%')
      }, (row: EvidenceCount) => row.source)
    }
    .width('100%')
  }

  @Builder
  metricCards(report: LocalStatsReport) {
    ChartSection({
      title: '校准与命中率',
      sectionId: 'calibration',
      hint: '我是否过度自信？横轴为提交时的信心，纵轴为实际命中率；斜线为理想校准。',
      verdict: report.calibration.verdict,
      footer: `已结算 ${report.settled} 条，其中可判断 ${report.binarySettled} 条，命中率 ${report.hitRate}%；` +
        `Brier ${report.calibration.brierScore.toFixed(3)}，校准样本 ${report.calibration.settled} 条。` +
        (report.unconverted > 0 ?
          `另有 ${report.unconverted} 条强主张尚未改写成可检验假设，只作线索，不进命中率与校准。` : '') +
        '未记录按缺失留空，不补零；封存记录不参与统计。',
      demoTag: this.usingDemo,
      collapsible: this.collapsibleNotes
    }) {
      if (this.calibrationReady(report)) {
        SimpleLineChart({
          series: this.calibrationSeries(report),
          maxValue: 100,
          minValue: 0,
          showXLabels: false,
          xMin: 0,
          xMax: 100,
          themeTick: this.themeTick
        })
      } else {
        Text(`校准样本不足 ${SAMPLE_FLOOR} 条，暂不绘制曲线`)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
      if (report.months.length >= 2) {
        Text('最近六个月命中率')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
        SimpleLineChart({
          series: this.monthSeries(report),
          maxValue: 100,
          minValue: 0,
          axisLabelMode: 'month',
          themeTick: this.themeTick
        })
        Text(`月份 ${this.localMonthRange(report)}`)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
    }

    ChartSection({
      title: '命中率分档',
      sectionId: 'buckets',
      hint: '我的判断在哪些条件下更准？按期限与提交信心分档，样本不足只标注数量。',
      verdict: `${report.horizon.verdict}；${report.confidence.verdict}`,
      footer: this.bucketFooter(report),
      demoTag: this.usingDemo,
      collapsible: this.collapsibleNotes
    }) {
      Text('期限分档')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
      if (this.horizonPoints(report).length > 0) {
        SimpleBarChart({
          points: this.horizonPoints(report),
          color: this.brandColor(),
          maxValue: 100,
          horizontal: true,
          chartHeight: 140,
          themeTick: this.themeTick
        })
      } else {
        Text('各期限分档样本不足')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
      Text('置信度分档')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
      if (this.confidencePoints(report).length > 0) {
        SimpleBarChart({
          points: this.confidencePoints(report),
          color: this.brandColor(),
          maxValue: 100,
          chartHeight: 140,
          themeTick: this.themeTick
        })
      } else {
        Text('各置信分档样本不足')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
    }

    ChartSection({
      title: '解释比例趋势',
      sectionId: 'ratio',
      hint: '我是否在用解释代替现场？每月的解释字数除以现场与感受字数，100 表示两者相当。',
      verdict: report.interpretation.verdict,
      footer: '口径：只统计现场、感受、解释三类材料；封存材料不参与。月份按材料记录日期归月。',
      demoTag: this.usingDemo,
      collapsible: this.collapsibleNotes
    }) {
      if (report.interpretation.points.length >= 2) {
        SimpleLineChart({
          series: this.ratioSeries(report),
          minValue: 0,
          maxValue: this.ratioMax(report),
          themeTick: this.themeTick
        })
      } else {
        Text('至少两个月有现场、感受或解释材料后才绘制趋势')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
    }

    ChartSection({
      title: '证据来源分布',
      sectionId: 'evidence',
      hint: '我的证据秩序是否偏食？六类证据来源的占比。',
      verdict: report.evidence.verdict,
      footer: '口径：统计复盘与预测上记录的证据条目；封存证据不参与。',
      demoTag: this.usingDemo,
      collapsible: this.collapsibleNotes
    }) {
      if (report.evidence.total > 0) {
        this.evidenceBars(report)
      } else {
        Text('还没有证据记录')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
    }

    ChartSection({
      title: '纠正回应率',
      sectionId: 'correction',
      hint: '我是否回应了他者纠正？他者纠正后，是否留下自己的观察。',
      verdict: report.correction.verdict,
      footer: '口径：一份纠正记录在纠正时间之后出现我自己的观察，才算已回应；未回应的按待回应显示。',
      demoTag: this.usingDemo,
      collapsible: this.collapsibleNotes
    }) {
      if (report.correction.corrected > 0) {
        SimplePieChart({
          slices: this.correctionSlices(report),
          centerText: `${report.correction.rate}%`,
          themeTick: this.themeTick
        })
      } else {
        Text('还没有他者纠正记录')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
    }

    ChartSection({
      title: '修订质量',
      sectionId: 'revision',
      hint: '我的重建是否只有术语？修订中仅增加术语、没有写新增解释力的比例。',
      verdict: report.revision.verdict,
      footer: '口径：版本大于 1 的预测记为一次修订；未填写新增解释力的修订归为仅术语增加。',
      demoTag: this.usingDemo,
      collapsible: this.collapsibleNotes
    }) {
      if (report.revision.revised > 0) {
        SimplePieChart({
          slices: this.revisionSlices(report),
          centerText: `${report.revision.rate}%`,
          themeTick: this.themeTick
        })
      } else {
        Text('还没有修订记录')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
    }
  }

  @Builder
  decompositionCard(report: LocalStatsReport) {
    ChartSection({
      title: '校准分解',
      hint: '把 Brier 拆成三项，过度自信与缺乏区分力分开看',
      verdict: `命中率 ${this.hitIntervalText(report)}`,
      footer: '可靠性偏高说明概率与实际频率脱节；分辨率过低说明各档之间没有区分力。' +
        '不确定性由基础命中率决定，与判断质量无关。三项只描述概率与结果的匹配，不衡量人的能力。',
      demoTag: this.usingDemo,
      collapsible: this.collapsibleNotes,
      sectionId: `${this.idPrefix}_decomposition`
    }) {
      Column({ space: AppTheme.spacing.s6 }) {
        MetricBar({
          label: '可靠性（越低越好）',
          ratio: this.decomposition(report).value.reliability / 0.25,
          caption: this.decomposition(report).value.reliability.toFixed(4)
        })
        MetricBar({
          label: '分辨率（越高越好）',
          ratio: this.decomposition(report).value.resolution / 0.25,
          caption: this.decomposition(report).value.resolution.toFixed(4)
        })
        MetricBar({
          label: '不确定性',
          ratio: this.decomposition(report).value.uncertainty / 0.25,
          caption: this.decomposition(report).value.uncertainty.toFixed(4)
        })
        Text(`Brier ${this.decomposition(report).value.brier.toFixed(4)} · ` +
          `参与样本 ${this.decomposition(report).samples} 条`)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  private domainCaption(item: DomainRate): string {
    const low = Math.round(item.interval.low * 100);
    const high = Math.round(item.interval.high * 100);
    return `${Math.round(item.hits / Math.max(1, item.total) * 100)}% · ${low}–${high}% · n=${item.total}`;
  }

  private coverageLine(report: LocalStatsReport): string {
    if (report.coverageSamples === 0) {
      return '还没有可计算持有时间的已结算判断。';
    }
    return `判断平均持有 ${Math.round(report.coverageMean * 100)}% 的有效期` +
      `（${report.coverageSamples} 条）；最后一刻改对的判断持有比例低。`;
  }

  @Builder
  domainCard(report: LocalStatsReport) {
    ChartSection({
      title: '分域校准',
      hint: '对人的判断、对任务的判断、对身体的判断分别算',
      verdict: this.coverageLine(report),
      footer: '不同主题的证据不能共享同一份证明，一个总命中率会把强项与弱项混在一起。' +
        '未量化概率的行进入命中率，但不进入 Brier；样本很少时区间会很宽。',
      demoTag: this.usingDemo,
      collapsible: this.collapsibleNotes,
      sectionId: `${this.idPrefix}_domains`
    }) {
      Column({ space: AppTheme.spacing.s6 }) {
        if (report.domains.length === 0) {
          Text('还没有可判断的已结算样本')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
        }
        ForEach(report.domains, (item: DomainRate) => {
          Column({ space: AppTheme.spacing.s2 }) {
            MetricBar({
              label: item.label,
              ratio: item.hits / Math.max(1, item.total),
              caption: this.domainCaption(item)
            })
            Text(`Brier ${item.brier.toFixed(4)} · 可评分 ${item.scored} 条`)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }, (item: DomainRate) => item.scope)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  localCoverageCard(report: LocalStatsReport) {
    ChartSection({
      title: '本机记录覆盖',
      hint: '最近六十天里哪些日子留下过现场',
      footer: '按材料的观察日计数，封存材料不参与；空白格不是中断，也不需要补齐。',
      demoTag: this.usingDemo,
      collapsible: this.collapsibleNotes,
      sectionId: `${this.idPrefix}_local_cover`
    }) {
      YearCalendar({
        days: this.localCalendar(report),
        maxValue: this.localCalendarMax(report),
        idPrefix: `${this.idPrefix}_local_cover_day`
      })
    }
  }

  @Builder
  remoteCalibrationBlock() {
    Column({ space: AppTheme.spacing.s4 }) {
      Text('校准对照')
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
      if (renderDensity(this.monitorLevel, this.noReasonMode).calibrationChart) {
        CalibrationScatter({ buckets: this.remoteScatter() })
      }
      Text('只画样本量达标的档；它描述概率与实际频率的匹配程度，不衡量人的能力。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
    }
    .id(this.calibrationNodeId)
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ top: AppTheme.spacing.s12 })
  }

  @Builder
  practiceChoice(exercise: CalibrationExercise, level: number) {
    Text(`${level}`)
      .id(`${this.idPrefix}_exercise_${exercise.id}_choice_${level}`)
      .fontSize(AppTheme.font.body)
      .fontColor(this.chosenLevel(exercise) === level ?
        AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
      .textAlign(TextAlign.Center)
      .width(48)
      .height(AppTheme.spacing.touch)
      .backgroundColor(this.chosenLevel(exercise) === level ? AppTheme.color.tint : AppTheme.color.chip)
      .borderRadius(AppTheme.radius.sm)
      .onClick(() => {
        this.answer(exercise, level);
      })
  }

  @Builder
  practiceItem(exercise: CalibrationExercise, index: number) {
    Column({ space: AppTheme.spacing.s4 }) {
      Text(`${index + 1}. ${exercise.prompt}`)
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.text)
        .width('100%')
      Row({ space: AppTheme.spacing.s6 }) {
        ForEach(exerciseOptions(), (level: number) => {
          this.practiceChoice(exercise, level)
        }, (level: number) => `${level}`)
      }
      .width('100%')
      if (this.attemptFor(exercise) !== null) {
        Text(this.outcomeText(exercise))
          .id(`${this.idPrefix}_exercise_${exercise.id}_outcome`)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textSecondary)
          .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  practiceBlock() {
    Column({ space: AppTheme.spacing.s6 }) {
      Text('校准练习')
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
      Text(practiceNotice())
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.warning)
        .width('100%')
      if (this.exercisesError.length > 0) {
        Column({ space: AppTheme.spacing.s4 }) {
          Text(this.exercisesError)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.danger)
          Text('重试')
            .id(`${this.idPrefix}_exercise_retry`)
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.primary)
            .onClick(() => {
              this.loadExercises();
            })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      } else if (this.exercisesLoading) {
        Skeleton({ surface: 'block', nodeId: `${this.idPrefix}_exercise_skeleton` })
      } else if (this.exercises.length === 0) {
        Text(practiceLabels()[5])
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.textSecondaryStrong)
          .width('100%')
      } else {
        ForEach(this.exercises, (exercise: CalibrationExercise, index: number) => {
          this.practiceItem(exercise, index)
        }, (exercise: CalibrationExercise) => exercise.id)
        if (this.attemptSaveError.length > 0) {
          Text(this.attemptSaveError)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.warning)
            .width('100%')
        }
        if (renderDensity(this.monitorLevel, this.noReasonMode).calibrationChart) {
          Text('练习校准')
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.text)
            .width('100%')
          CalibrationScatter({ buckets: practiceBuckets(this.attempts), minSamples: 1 })
            .id(`${this.idPrefix}_exercise_scatter`)
          Text(practiceCannotSay())
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
        }
        Text(practiceLabels()[4])
          .id(`${this.idPrefix}_exercise_reset`)
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.primary)
          .onClick(() => {
            this.clearAttempts();
          })
      }
    }
    .id(`${this.idPrefix}_exercise`)
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ top: AppTheme.spacing.s12 })
  }

  @Builder
  remoteActivityBlock() {
    Column({ space: AppTheme.spacing.s4 }) {
      Text('记录时段分布')
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
      HeatmapGrid({ data: this.remoteHeatmap(), maxValue: this.remoteHeatMax(), gridHeight: 126 })
      Text('格子只表示记录次数，不表示状态好坏，也不构成作息建议。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
      Text('相关展示不构成因果证明。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ top: AppTheme.spacing.s12 })
  }

  @Builder
  remoteSleepBlock() {
    Column({ space: AppTheme.spacing.s4 }) {
      Text('睡眠分档命中率')
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
      ForEach(this.remoteSleep(), (item: StatsSleepBucket) => {
        MetricBar({
          label: item.label,
          ratio: item.hitRate,
          caption: `${Math.round(item.hitRate * 100)}% · n=${item.samples}`
        })
      }, (item: StatsSleepBucket) => item.label)
      Text('相关展示不构成因果证明；读数来自远端合成示例。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ top: AppTheme.spacing.s12 })
  }

  @Builder
  remoteHorizonBlock() {
    Column({ space: AppTheme.spacing.s4 }) {
      Text('期限分档命中率')
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
      ForEach(this.remoteHorizon(), (item: StatsHorizon) => {
        MetricBar({
          label: item.label,
          ratio: item.hitRate,
          caption: `${Math.round(item.hitRate * 100)}% · n=${item.samples}`
        })
      }, (item: StatsHorizon) => item.label)
      Text('期限长短只描述判断的时间跨度，不描述判断难度。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ top: AppTheme.spacing.s12 })
  }

  @Builder
  remoteConfidenceBlock() {
    Column({ space: AppTheme.spacing.s4 }) {
      Text('置信度分布')
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
      ForEach(this.remoteConfidence(), (item: StatsConfidence) => {
        MetricBar({
          label: item.bucket,
          ratio: item.count / this.remoteConfidenceMax(),
          caption: `${item.count} 条`
        })
      }, (item: StatsConfidence) => item.bucket)
      Text('只表示各档写了多少条，不表示哪一档更好。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ top: AppTheme.spacing.s12 })
  }

  @Builder
  outcomeRow(outcome: StatsOutcome) {
    Row({ space: AppTheme.spacing.s8 }) {
      Text(`成立 ${outcome.hit}`)
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textSecondary)
        .layoutWeight(1)
      Text(`未成立 ${outcome.miss}`)
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textSecondary)
        .layoutWeight(1)
      Text(`不进入命中率 ${outcome.void}`)
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .layoutWeight(1)
      Text(`已被新版取代 ${outcome.superseded}`)
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .layoutWeight(1)
    }
    .width('100%')
  }

  @Builder
  remoteOutcomesBlock() {
    if (this.remoteStats !== null) {
      Column({ space: AppTheme.spacing.s4 }) {
        Text('结算构成')
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.text)
          .width('100%')
        this.outcomeRow(this.remoteStats.outcomes)
        Text('只有成立与未成立进入二值命中率；其余分别列出，不并入分母。')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ top: AppTheme.spacing.s12 })
    }
  }

  @Builder
  remoteReadingsBlock() {
    Column({ space: AppTheme.spacing.s4 }) {
      Text(this.remoteReadingsTitle())
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
      ForEach(this.remoteReadings(), (item: StatsReading) => {
        Row({ space: AppTheme.spacing.s8 }) {
          Text(item.date)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
            .layoutWeight(1)
          Text(`睡眠 ${item.sleep} 小时 · 运动 ${item.exercise} 次 · 报警 ${item.alert} 次`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .layoutWeight(2)
            .textAlign(TextAlign.End)
        }
        .width('100%')
      }, (item: StatsReading) => item.date)
      Text('原始读数逐日列出，不作健康判断，也不推断长期轨迹。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
      Text('相关展示不构成因果证明。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ top: AppTheme.spacing.s12 })
  }

  @Builder
  remoteInteractionsBlock() {
    Column({ space: AppTheme.spacing.s4 }) {
      Text('互动记录次数')
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
      ForEach(this.remoteInteractions(), (item: StatsInteraction) => {
        MetricBar({ label: item.alias, ratio: 1, caption: `${item.count} 次` })
      }, (item: StatsInteraction) => item.alias)
      Text('只表示记录次数，不表示关系质量、亲密程度或对方投入。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
      Text('相关展示不构成因果证明。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ top: AppTheme.spacing.s12 })
  }

  @Builder
  remoteCoverageBlock() {
    Column({ space: AppTheme.spacing.s4 }) {
      Text('记录覆盖')
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
      YearCalendar({
        days: this.remoteCalendar(),
        maxValue: 1,
        idPrefix: `${this.idPrefix}_remote_cover`
      })
      Text(this.remoteCoverageLine())
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ top: AppTheme.spacing.s12 })
  }

  @Builder
  remoteMonthBlock() {
    if (this.remoteMonths().length > 0) {
      Column({ space: AppTheme.spacing.s4 }) {
        Text('按月明细')
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.text)
          .width('100%')
        Scroll() {
          Row({ space: AppTheme.spacing.s6 }) {
            ForEach(this.remoteMonths(), (item: StatsMonthDetail, index: number) => {
              Text(item.month)
                .id(`${this.idPrefix}_remote_month_${item.month}`)
                .fontSize(AppTheme.font.caption)
                .fontColor(index === this.remoteMonthIndex ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
                .backgroundColor(index === this.remoteMonthIndex ? AppTheme.color.tint : AppTheme.color.chip)
                .padding({
                  left: AppTheme.spacing.s10,
                  right: AppTheme.spacing.s10,
                  top: AppTheme.spacing.s6,
                  bottom: AppTheme.spacing.s6
                })
                .borderRadius(AppTheme.radius.sm)
                .onClick(() => {
                  this.remoteMonthIndex = index;
                })
            }, (item: StatsMonthDetail) => item.month)
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%')

        if (this.remoteMonth() !== null) {
          this.outcomeRow(this.remoteMonthOutcomes())
          CalibrationScatter({ buckets: this.remoteMonthScatter(), plotHeight: 150 })
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ top: AppTheme.spacing.s12 })
    }
  }

  @Builder
  remoteSection() {
    SectionCard() {
      Column({ space: AppTheme.spacing.s6 }) {
        Row() {
          Column({ space: AppTheme.spacing.s2 }) {
            Text('远端参考')
              .fontSize(AppTheme.font.bodyStrong)
              .fontColor(AppTheme.color.text)
            Text('可选附加区块，默认折叠；远端示例不参与本地判断')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Text(this.remoteOpen ? '收起' : '展开')
            .id(`${this.idPrefix}_remote_toggle`)
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.primary)
            .onClick(() => {
              this.toggleRemote();
            })
        }
        .width('100%')

        if (this.remoteOpen) {
          if (this.remoteLoading) {
            Skeleton({ surface: 'remote', nodeId: `${this.idPrefix}_skeleton` })
          } else if (this.remoteError.length > 0) {
            Column({ space: AppTheme.spacing.s4 }) {
              Text(this.remoteError)
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.danger)
              Text('重试')
                .id(`${this.idPrefix}_remote_retry`)
                .fontSize(AppTheme.font.body)
                .fontColor(AppTheme.color.primary)
                .onClick(() => {
                  this.loadRemote();
                })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          } else if (this.remoteStats !== null) {
            SimpleLineChart({
              series: this.remoteSeries(),
              maxValue: 100,
              minValue: 0,
              axisLabelMode: 'month',
              themeTick: this.themeTick
            })
            Text(this.remoteMonthsLine())
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
            Text(`月份 ${this.remoteMonthRange()}`)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
            Text(`远端示例生成于 ${this.remoteGeneratedAt()}，仅作参考。`)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
            Text(`来源：${hostDisplayName(this.remoteSource)}`)
              .id(`${this.idPrefix}_remote_source`)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
            this.remoteCalibrationBlock()
            this.practiceBlock()
            this.remoteActivityBlock()
            this.remoteSleepBlock()
            this.remoteHorizonBlock()
            this.remoteConfidenceBlock()
            this.remoteOutcomesBlock()
            this.remoteReadingsBlock()
            this.remoteInteractionsBlock()
            this.remoteCoverageBlock()
            this.remoteMonthBlock()
          } else {
            Text('展开后加载远端示例')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
          }
        }
      }
      .width('100%')
    }
  }

  build() {
    Column({ space: AppTheme.spacing.s12 }) {
      this.header()
      if (this.usingDemo) {
        this.demoBanner()
      }
      if (!this.hasReal && !this.isPreview) {
        this.demoToggle()
      }
      this.stateCard()
      if (this.report !== null) {
        this.metricCards(this.report)
        this.decompositionCard(this.report)
        this.domainCard(this.report)
        this.localCoverageCard(this.report)
      }
      this.remoteSection()
    }
    .width('100%')
  }
}
