import { OfficialTokens } from '../theme/OfficialTokens';
import { officialSheetType } from '../components/OfficialSheets';
import { showFeedback } from '../components/Feedback';
import { HdsNavigationMenuItemOptions, TextStyleMode } from '@kit.UIDesignKit';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard, OfficialListRow, OfficialSectionTitle, OfficialSkeleton } from '../components/OfficialBlocks';
import { OfficialPrimaryButton } from '../components/OfficialButtons';
import { TextButton } from '../components/TextButton';
import { StatusDayRow } from '../components/StatusDayRow';
import { StatusTrendCard } from '../components/StatusTrendCard';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { StatusDayRow as StatusRow, StatusOverview, StatusService, defaultRule } from '../status';
import { ReadingFlag } from '../analysis/status/ReadingRules';
import { ObservationRule, OBSERVATION_RULE_NOTE, sanitizeObservationRule } from '../analysis/status/ObservationRule';
import { capacityText } from '../model/CapacityJudgment';
import { ROUTES } from '../navigation/Routes';
import { StatusEditParams } from '../navigation/RouteParams';
import { PREVIEW_STATUS_OVERVIEW } from '../preview/PreviewData';
import { PREVIEW_WRITE_BLOCKED } from '../preview/PreviewMode';

/** Physiological status panel: latest reading, seven-record summary and recent rows. */
@ComponentV2
export struct StatusPage {
  @Local service: StatusService | null = null;
  @Local overview: StatusOverview = {
    latest: null,
    summary: { days: 0, averageSleep: 0, sleepDays: 0, totalExercise: 0, totalAlerts: 0, unknownDays: 0, flaggedDays: 0 },
    recent: []
  };
  @Local isLoading: boolean = true;
  @Local isSeeding: boolean = false;
  @Local isPreview: boolean = false;
  @Local listVersion: number = 0;
  @Local rule: ObservationRule = defaultRule();
  @Local ruleVisible: boolean = false;
  @Local ruleSleep: string = '';
  @Local ruleAlert: string = '';
  @Local ruleHints: boolean = true;
  @Local ruleError: string = '';
  @Local isSavingRule: boolean = false;
  private navStack: NavPathStack | null = null;
  private hasShownOnce: boolean = false;

  aboutToAppear(): void {
    this.load();
  }

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.loadPreview();
      return;
    }
    try {
      this.service = await StatusService.open(hostContext);
      this.rule = this.service.observationRule();
      this.overview = await this.service.overview();
      this.listVersion += 1;
      this.isLoading = false;
    } catch (error) {
      this.loadPreview();
      showFeedback(this.getUIContext(), '状态数据加载失败，已切换到演示数据');
    }
  }

  private loadPreview(): void {
    this.isPreview = true;
    this.overview = PREVIEW_STATUS_OVERVIEW;
    this.listVersion += 1;
    this.isLoading = false;
  }

  private async refresh(): Promise<void> {
    if (this.isPreview) {
      this.overview = PREVIEW_STATUS_OVERVIEW;
      this.listVersion += 1;
      this.isLoading = false;
      return;
    }
    if (this.service === null) {
      return;
    }
    this.isLoading = true;
    try {
      this.overview = await this.service.overview();
      this.listVersion += 1;
    } catch (error) {
      showFeedback(this.getUIContext(), '状态数据加载失败');
    } finally {
      this.isLoading = false;
    }
  }

  private async seed(): Promise<void> {
    if (this.isPreview) {
      showFeedback(this.getUIContext(), PREVIEW_WRITE_BLOCKED);
      return;
    }
    if (this.service === null || this.isSeeding) {
      return;
    }
    this.isSeeding = true;
    try {
      const added = await this.service.seedDemoRecords();
      await this.refresh();
      showFeedback(this.getUIContext(), added > 0 ? `已载入 ${added} 天示例读数` : '已有读数，未重复载入');
    } catch (error) {
      showFeedback(this.getUIContext(), '载入失败，请重试');
    } finally {
      this.isSeeding = false;
    }
  }

  private openHistory(): void {
    if (this.navStack === null) {
      return;
    }
    this.navStack.pushPathByName(ROUTES.STATUS_HISTORY, null);
  }

  private openEditor(): void {
    if (this.isPreview) {
      showFeedback(this.getUIContext(), '演示模式下不能录入读数');
      return;
    }
    if (this.navStack === null) {
      return;
    }
    const params: StatusEditParams = { date: null };
    this.navStack.pushPathByName(ROUTES.STATUS_EDIT, params, () => {
      this.refresh();
    });
  }

  private openVow(): void {
    if (this.navStack === null) {
      return;
    }
    this.navStack.pushPathByName(ROUTES.VOW, null);
  }

  private openRule(): void {
    this.ruleSleep = String(this.rule.sleepMinHours);
    this.ruleAlert = String(this.rule.alertWarnCount);
    this.ruleHints = this.rule.hintsEnabled;
    this.ruleError = '';
    this.ruleVisible = true;
  }

  private async saveRule(): Promise<void> {
    if (this.isSavingRule || this.isPreview) {
      return;
    }
    const sleep = Number(this.ruleSleep);
    const alerts = Number(this.ruleAlert);
    if (!Number.isFinite(sleep) || sleep < 3 || sleep > 10) {
      this.ruleError = '睡眠下限需在 3–10 小时之间';
      return;
    }
    if (!Number.isInteger(alerts) || alerts < 1 || alerts > 10) {
      this.ruleError = '报警次数需为 1–10 的整数';
      return;
    }
    if (this.service === null) {
      return;
    }
    this.isSavingRule = true;
    this.ruleError = '';
    try {
      await this.service.saveObservationRule(sanitizeObservationRule({
        sleepMinHours: sleep,
        alertWarnCount: alerts,
        hintsEnabled: this.ruleHints
      }));
      this.rule = this.service.observationRule();
      this.ruleVisible = false;
      await this.refresh();
      showFeedback(this.getUIContext(), '观察规则已保存');
    } catch (error) {
      this.ruleError = '保存失败，请重试';
    } finally {
      this.isSavingRule = false;
    }
  }

  private async restoreRule(): Promise<void> {
    if (this.service === null || this.isPreview) {
      return;
    }
    try {
      this.rule = await this.service.resetObservationRule();
      this.ruleSleep = String(this.rule.sleepMinHours);
      this.ruleAlert = String(this.rule.alertWarnCount);
      this.ruleHints = this.rule.hintsEnabled;
      this.ruleError = '';
      await this.refresh();
      showFeedback(this.getUIContext(), '已恢复默认观察规则');
    } catch (error) {
      this.ruleError = '恢复失败，请重试';
    }
  }

  @Builder
  ruleSheet() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Text('观察规则')
        .fontSize(OfficialTokens.font.titleS)
        .fontWeight(FontWeight.Bold)
        .lineHeight(OfficialTokens.metric.lineTitle)
        .fontColor(OfficialTokens.color.textPrimary)
      Text(OBSERVATION_RULE_NOTE)
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')
      Row({ space: OfficialTokens.metric.gapVp }) {
        Text('睡眠下限（小时）')
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textSecondary)
          .layoutWeight(1)
        TextInput({ text: this.ruleSleep, placeholder: '6.5' })
          .id('status_rule_sleep')
          .type(InputType.NUMBER_DECIMAL)
          .width(OfficialTokens.metric.timeColumnVp)
          .fontSize(OfficialTokens.font.bodyM)
          .backgroundColor(OfficialTokens.color.secondary)
          .borderRadius(OfficialTokens.radius.small)
          .onChange((value: string) => {
            this.ruleSleep = value;
            this.ruleError = '';
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      Row({ space: OfficialTokens.metric.gapVp }) {
        Text('报警次数起算')
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textSecondary)
          .layoutWeight(1)
        TextInput({ text: this.ruleAlert, placeholder: '1' })
          .id('status_rule_alert')
          .type(InputType.Number)
          .width(OfficialTokens.metric.timeColumnVp)
          .fontSize(OfficialTokens.font.bodyM)
          .backgroundColor(OfficialTokens.color.secondary)
          .borderRadius(OfficialTokens.radius.small)
          .onChange((value: string) => {
            this.ruleAlert = value;
            this.ruleError = '';
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      Text(this.ruleHints ? '观察提示 · 已开启' : '观察提示 · 已关闭')
        .id('status_rule_hints')
        .fontSize(OfficialTokens.font.bodyM)
        .fontColor(this.ruleHints ? OfficialTokens.color.onBrand : OfficialTokens.color.textPrimary)
        .padding({
          left: OfficialTokens.size.gapM,
          right: OfficialTokens.size.gapM,
          top: OfficialTokens.size.gapS,
          bottom: OfficialTokens.size.gapS
        })
        .constraintSize({ minHeight: OfficialTokens.size.touch })
        .backgroundColor(this.ruleHints ? OfficialTokens.color.brand : OfficialTokens.color.secondary)
        .borderRadius(OfficialTokens.radius.button)
        .textAlign(TextAlign.Center)
        .onClick(() => {
          this.ruleHints = !this.ruleHints;
        })
      if (this.ruleError.length > 0) {
        Text(this.ruleError)
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.warning)
          .width('100%')
      }
      Row({ space: OfficialTokens.metric.gapVp }) {
        Blank()
        TextButton({
          label: '恢复默认',
          buttonId: 'status_rule_reset',
          muted: true,
          onTap: () => {
            this.restoreRule();
          }
        })
        OfficialPrimaryButton({
          label: this.isSavingRule ? '正在保存，请稍候…' : '保存规则',
          buttonId: 'status_rule_save',
          allowsTap: !this.isSavingRule,
          onTap: () => {
            this.saveRule();
          }
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
    .id('status_rule_panel')
    .width('100%')
    .height('100%')
    .padding({
      left: OfficialTokens.size.pageStart,
      right: OfficialTokens.size.pageEnd,
      top: OfficialTokens.size.gapL,
      bottom: OfficialTokens.size.gapL
    })
    .alignItems(HorizontalAlign.Start)
  }

  private addMenuItems(): Array<HdsNavigationMenuItemOptions> {
    return [{
      content: {
        label: '＋',
        type: TextStyleMode.NORMAL,
        componentId: 'status_menu_add',
        action: () => {
          this.openEditor();
        }
      }
    }];
  }

  @Builder
  statItem(value: string, label: string) {
    Column({ space: OfficialTokens.metric.tightGapVp }) {
      Text(value)
        .fontSize(OfficialTokens.font.titleM)
        .fontWeight(FontWeight.Medium)
        .lineHeight(OfficialTokens.metric.lineTitle)
        .fontColor(OfficialTokens.color.textPrimary)
      Text(label)
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textSecondary)
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center)
  }

  build() {
    AppDestination({
      route: 'status',
      title: '状态面板',
      content: () => {
        this.statusBody();
      },
      menuItems: this.addMenuItems(),
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
      },
      onDestinationShown: () => {
        if (this.hasShownOnce) {
          this.refresh();
        } else {
          this.hasShownOnce = true;
        }
      }
    })
  }

  @Builder
  vowEntry() {
    OfficialListRow({
      rowId: 'limit.body.vow',
      roundTop: true,
      roundBottom: true,
      primaryText: '承诺',
      secondaryText: '六步与疲惫信号，承诺没有做到时看得到',
      showChevron: true,
      a11yText: '承诺，六步与疲惫信号',
      onTap: () => {
        this.openVow();
      }
    })
  }

  @Builder
  latestReadingCard() {
    OfficialListRow({
      roundTop: true,
      roundBottom: true
    }) {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        Row() {
          Text('最近一次读数')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
          Blank()
          Text(this.overview.latest!.date)
            .fontSize(OfficialTokens.font.bodyS)
            .fontColor(OfficialTokens.color.textTertiary)
        }
        .width('100%')

        Row({ space: OfficialTokens.metric.gapVp }) {
          if (this.overview.latest!.unknownReadings.indexOf('sleep') >= 0) {
            Text('睡眠未记录')
              .fontSize(OfficialTokens.font.titleS)
              .fontWeight(FontWeight.Medium)
              .lineHeight(OfficialTokens.metric.lineTitle)
              .fontColor(OfficialTokens.color.textTertiary)
          } else {
            Text(`${this.overview.latest!.sleepHours}`)
              .fontSize(OfficialTokens.font.titleM)
              .fontWeight(FontWeight.Medium)
              .lineHeight(OfficialTokens.metric.lineReading)
              .fontColor(this.overview.latest!.flags.length > 0 ?
                OfficialTokens.color.warning : OfficialTokens.color.textPrimary)
            Text('小时睡眠')
              .fontSize(OfficialTokens.font.bodyS)
              .fontColor(OfficialTokens.color.textSecondary)
          }
          Blank()
          Text(`运动 ${this.overview.latest!.unknownReadings.indexOf('exercise') >= 0 ? '未记录' : `${this.overview.latest!.exerciseCount} 次`} · 报警 ${this.overview.latest!.unknownReadings.indexOf('alert') >= 0 ? '未记录' : `${this.overview.latest!.alertCount} 次`}`)
            .fontSize(OfficialTokens.font.bodyS)
            .fontColor(OfficialTokens.color.textSecondary)
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        if (this.overview.latest!.unknownReadings.indexOf('sleep') < 0) {
          Progress({ value: this.overview.latest!.sleepHours, total: 10, type: ProgressType.Linear })
            .height(8)
            .color(this.overview.latest!.flags.length > 0 ?
              OfficialTokens.color.warning : OfficialTokens.color.brand)
            .backgroundColor(OfficialTokens.color.secondary)
        }

        if (this.overview.latest!.flags.length > 0) {
          Text('观察提示（只描述数据条件）')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textTertiary)
            .width('100%')
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.overview.latest!.flags, (flag: ReadingFlag) => {
              Text(flag.message)
                .fontSize(OfficialTokens.font.bodyS)
                .fontColor(OfficialTokens.color.warning)
                .padding({
                  left: OfficialTokens.size.gapS,
                  right: OfficialTokens.size.gapS,
                  top: OfficialTokens.metric.gapSVp,
                  bottom: OfficialTokens.metric.gapSVp
                })
                .backgroundColor(OfficialTokens.color.secondary)
                .borderRadius(OfficialTokens.radius.small)
                .margin({ right: OfficialTokens.metric.gapVp, bottom: OfficialTokens.metric.gapVp })
            }, (flag: ReadingFlag) => `${flag.code}_${flag.message}`)
          }
          .width('100%')
        }

        if (this.overview.latest!.capacity.length > 0) {
          Text(`我的判断：${capacityText(this.overview.latest!.capacity)}`)
            .fontSize(OfficialTokens.font.bodyL)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.brand)
            .width('100%')
        }

        if (this.overview.latest!.bodySignals.length > 0) {
          Text(`身体信号：${this.overview.latest!.bodySignals}`)
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
        }

        if (this.overview.latest!.functionState.length > 0) {
          Text(`当下功能：${this.overview.latest!.functionState}`)
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
        }

        if (this.overview.latest!.functionGain.length > 0 || this.overview.latest!.costPaid.length > 0) {
          Text(`功能：${this.overview.latest!.functionGain.length > 0 ? this.overview.latest!.functionGain : '未填写'}`)
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
          Text(`成本：${this.overview.latest!.costPaid.length > 0 ? this.overview.latest!.costPaid : '未填写'}`)
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
        }

        if (this.overview.latest!.note.length > 0) {
          Text(this.overview.latest!.note)
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textTertiary)
            .width('100%')
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  ruleCard() {
    OfficialListCard() {
      OfficialListRow({
        inGroup: true
      }) {
        Row() {
          Text('观察规则')
            .fontSize(OfficialTokens.font.bodyL)
            .fontWeight(FontWeight.Medium)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textPrimary)
          Blank()
          Text('设置')
            .id('status_rule_entry')
            .fontSize(OfficialTokens.font.bodyM)
            .fontColor(OfficialTokens.color.brand)
            .constraintSize({ minHeight: OfficialTokens.size.touch })
            .onClick(() => {
              this.openRule();
            })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }

      OfficialListRow({
        inGroup: true,
        dividerTop: true
      }) {
        Column({ space: OfficialTokens.metric.tightGapVp }) {
          Text(`睡眠低于 ${this.rule.sleepMinHours} 小时、报警达到 ${this.rule.alertWarnCount} 次时给提示；${this.rule.hintsEnabled ? '提示已开启' : '提示已关闭'}`)
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
          Text(OBSERVATION_RULE_NOTE)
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

  @Builder
  summaryCard() {
    OfficialListRow({
      roundTop: true,
      roundBottom: true
    }) {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        Row() {
          this.statItem(`${this.overview.summary.averageSleep}`, '平均睡眠')
          this.statItem(`${this.overview.summary.totalExercise}`, '运动合计')
          this.statItem(`${this.overview.summary.totalAlerts}`, '凌晨报警')
        }
        .width('100%')
        Text(`最近 ${this.overview.summary.days} 天 · 睡眠有读数 ${this.overview.summary.sleepDays} 天 · 有未记录项 ${this.overview.summary.unknownDays} 天 · 观察提示 ${this.overview.summary.flaggedDays} 天`)
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
          .textAlign(TextAlign.Center)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  recentCard() {
    OfficialListCard() {
      OfficialListRow({
        inGroup: true
      }) {
        Row() {
          Text('最近记录')
            .fontSize(OfficialTokens.font.bodyL)
            .fontWeight(FontWeight.Medium)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textPrimary)
          Blank()
          Text('全部记录')
            .fontSize(OfficialTokens.font.bodyM)
            .fontColor(OfficialTokens.color.brand)
            .constraintSize({ minHeight: OfficialTokens.size.touch })
            .onClick(() => {
              this.openHistory();
            })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }

      ForEach(this.overview.recent.slice(0, 3), (row: StatusRow) => {
        OfficialListRow({
          inGroup: true,
          dividerTop: true
        }) {
          StatusDayRow({ row: row, compact: true })
        }
      }, (row: StatusRow) => `${row.id}_${this.listVersion}`)
    }
  }

  @Builder
  statusBody() {
    Column() {
      if (this.isLoading) {
        Column() {
          OfficialSkeleton({ rowCount: 5, skeletonId: 'status.skeleton' })
        }
        .width('100%')
        .layoutWeight(1)
        .padding(OfficialTokens.size.gapM)
        .alignItems(HorizontalAlign.Start)
      } else if (this.overview.latest === null) {
        Column({ space: OfficialTokens.metric.gapLVp }) {
          NoteEmptyState({
            title: '还没有状态读数',
            hint: '状态面板优先展示睡眠、运动与凌晨报警；示例数据仅用于演示',
            actionLabel: this.isSeeding ? '正在载入，请稍候…' : '载入示例读数',
            dashed: true,
            onAction: () => {
              this.seed();
            }
          })
          this.vowEntry()
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding({
          left: OfficialTokens.size.pageStart,
          right: OfficialTokens.size.pageEnd
        })
      } else {
        Scroll() {
          Column({ space: OfficialTokens.metric.gapMVp }) {
            this.latestReadingCard()
            this.ruleCard()
            this.summaryCard()
            StatusTrendCard({ rows: this.overview.recent })
            this.recentCard()
            this.vowEntry()
          }
          .width('100%')
          .padding({
            left: OfficialTokens.size.pageStart,
            right: OfficialTokens.size.pageEnd,
            top: OfficialTokens.size.gapM,
            bottom: OfficialTokens.size.pageEnd
          })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
        .bindSheet($$this.ruleVisible, this.ruleSheet(), {
          detents: [OfficialTokens.metric.mediumSheetHeight],
          detentSelection: OfficialTokens.metric.mediumSheetHeight,
          dragBar: false,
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
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Transparent)
  }
}
