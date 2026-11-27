import { AppTheme } from '../theme/AppTheme';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { SectionCard } from '../components/SectionCard';
import { Skeleton } from '../components/Skeleton';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { VowService } from '../vow/VowService';
import { MetaState, MetaStateStore, monitorLevelText } from '../settings/MetaStateStore';
import { MetaMetricsService, InternalizationReadout } from '../settings/MetaMetricsService';
import { FatigueReduction, FatigueService } from '../meta/FatigueService';
import { SelfReviewService } from '../meta/SelfReviewService';
import { FatigueCondition, REDUCTION_ACTIONS } from '../analysis/meta/Fatigue';
import { SELF_REVIEW_NOTICE, SELF_REVIEW_WINDOW_MS } from '../analysis/meta/SelfReview';
import { NoteDetailParams } from '../navigation/RouteParams';
import { SettingsStore } from '../settings';
import { Internalization } from '../analysis/meta/Internalization';
import {
  READY_NARRATIVES,
  VOW_STEPS,
  VOW_STEP_HINTS,
  VOW_STEP_LABELS,
  Vow,
  VowCycle,
  vowOriginText,
  vowStatusText
} from '../model/Vow';
import { ROUTES } from '../navigation/Routes';
import { term } from '../settings/Terms';

/** Vows started where no ready narrative fits, and the signal that tells the app to step back. */
@ComponentV2
export struct VowPage {
  @Local vows: Vow[] = [];
  @Local selected: Vow | null = null;
  @Local cycles: VowCycle[] = [];
  @Local meta: MetaState | null = null;
  @Local isLoading: boolean = true;
  @Local newText: string = '';
  @Local rejectedTemplates: boolean = false;
  @Local pleasureText: string = '';
  @Local inner: Internalization | null = null;
  @Local trend: InternalizationReadout | null = null;
  @Local quietRoomEnabled: boolean = true;
  @Local fatigue: FatigueReduction | null = null;
  @Local lastSelfReviewNoteId: string = '';
  @Local selfReviewFresh: boolean = false;
  private navStack: NavPathStack | null = null;

  aboutToAppear(): void {
    this.load();
  }

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.isLoading = false;
      return;
    }
    // The fatigue evaluation runs before the level is read, so this page shows the new level.
    try {
      this.fatigue = await FatigueService.reduceIfTriggered(hostContext);
      await SelfReviewService.review(hostContext);
    } catch (error) {
      this.fatigue = null;
    }
    try {
      const metaStore = await MetaStateStore.open(hostContext);
      this.readMeta(await metaStore.load());
      const service = await VowService.open(hostContext);
      this.vows = await service.list();
      const metrics = await MetaMetricsService.open(hostContext);
      this.inner = await metrics.read();
      this.trend = await metrics.readTrend();
    } catch (error) {
      this.vows = [];
    } finally {
      this.isLoading = false;
    }
    try {
      const settingsStore = await SettingsStore.open(hostContext);
      this.quietRoomEnabled = (await settingsStore.load()).quietRoomEnabled;
    } catch (error) {
    }
  }

  /** Keeps the self-review line tied to the newest pause action the app wrote. */
  private readMeta(meta: MetaState): void {
    this.meta = meta;
    this.lastSelfReviewNoteId = meta.lastSelfReviewNoteId;
    this.selfReviewFresh = meta.lastSelfReviewNoteId.length > 0 &&
      Date.now() - meta.lastSelfReviewAt < SELF_REVIEW_WINDOW_MS;
  }

  private openRoute(route: string): void {
    if (this.navStack === null) {
      return;
    }
    this.navStack.pushPathByName(route, null);
  }

  private openSelfReviewTrace(): void {
    if (this.navStack === null) {
      return;
    }
    const params: NoteDetailParams = { noteId: this.lastSelfReviewNoteId };
    this.navStack.pushPathByName(ROUTES.NOTE_DETAIL, params);
  }

  private async createVow(): Promise<void> {
    if (this.newText.trim().length === 0) {
      showFeedback(this.getUIContext(), '先写下一件能够承担的事');
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await VowService.open(hostContext);
      const vow = await service.create(this.newText);
      vow.origin = this.rejectedTemplates ? 'vacuum' : 'unmarked';
      vow.step = 3;
      await service.save(vow);
      await service.openCycle(vow.id);
      this.newText = '';
      await this.load();
      await this.openVow(vow);
    } catch (error) {
      showFeedback(this.getUIContext(), '保存失败，请重试');
    }
  }

  private async openVow(vow: Vow): Promise<void> {
    this.selected = vow;
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.cycles = [];
      return;
    }
    try {
      const service = await VowService.open(hostContext);
      this.cycles = await service.cycles(vow.id);
    } catch (error) {
      this.cycles = [];
    }
  }

  private async advance(step: number): Promise<void> {
    if (this.selected === null) {
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    const next = this.selected;
    next.step = step;
    try {
      const service = await VowService.open(hostContext);
      await service.save(next);
      await this.load();
      this.selected = this.vows.find((item: Vow): boolean => item.id === next.id) ?? next;
    } catch (error) {
      showFeedback(this.getUIContext(), '保存失败');
    }
  }

  private async markCycle(kind: string): Promise<void> {
    if (this.cycles.length === 0) {
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    const cycle = this.cycles[this.cycles.length - 1];
    const now = Date.now();
    if (kind === 'realized') {
      cycle.realizedAt = now;
    } else if (kind === 'lost') {
      cycle.lostAt = now;
    } else if (kind === 'rebuilt') {
      cycle.rebuiltAt = now;
    }
    const parsed = Number(this.pleasureText.trim());
    if (this.pleasureText.trim().length > 0 && !Number.isNaN(parsed)) {
      cycle.pleasure = Math.min(4, Math.max(0, Math.round(parsed)));
    }
    try {
      const service = await VowService.open(hostContext);
      await service.saveCycle(cycle);
      if (kind === 'rebuilt') {
        await service.openCycle(cycle.vowId);
      }
      this.cycles = await service.cycles(cycle.vowId);
      this.pleasureText = '';
      // A completed round is one of the moments the app re-reads its own fatigue signal.
      this.fatigue = await FatigueService.reduceIfTriggered(hostContext);
      await SelfReviewService.review(hostContext);
      this.readMeta(await (await MetaStateStore.open(hostContext)).load());
    } catch (error) {
      showFeedback(this.getUIContext(), '轮次保存失败');
    }
  }

  private async setNoReason(on: boolean): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const store = await MetaStateStore.open(hostContext);
      await store.setNoReasonMode(on);
      await store.setMonitorLevel(on ? 'silent' : 'full');
      this.readMeta(await store.load());
      showFeedback(this.getUIContext(), on ? '已进无理由模式：不再询问意义' : '已恢复完整监控');
      if (on && this.quietRoomEnabled && this.navStack !== null) {
        this.navStack.pushPathByName(ROUTES.QUIET_ROOM, null);
      }
    } catch (error) {
      showFeedback(this.getUIContext(), '切换失败');
    }
  }

  private stepColor(step: number): ResourceColor {
    if (this.selected === null) {
      return AppTheme.color.textSecondary;
    }
    return this.selected.step >= step ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary;
  }

  private stepBackground(step: number): ResourceColor {
    if (this.selected === null) {
      return AppTheme.color.chip;
    }
    return this.selected.step >= step ? AppTheme.color.tint : AppTheme.color.chip;
  }

  private cycleState(cycle: VowCycle): string {
    const parts: string[] = ['建立'];
    if (cycle.realizedAt > 0) {
      parts.push('实现');
    }
    if (cycle.lostAt > 0) {
      parts.push('失去');
    }
    if (cycle.rebuiltAt > 0) {
      parts.push('重建');
    }
    const pleasure = cycle.pleasure === null ? '愉悦未评' : `愉悦 ${cycle.pleasure}`;
    return `${parts.join(' → ')} · ${pleasure}`;
  }

  @Builder
  internalizationCard() {
    if (this.inner !== null) {
      SectionCard() {
        Column({ space: AppTheme.spacing.s8 }) {
          Text('应用自身的强制程度')
            .fontSize(AppTheme.font.bodyStrong)
            .fontColor(AppTheme.color.text)
            .width('100%')
          Text(`强制步骤数 ${this.inner.mandatorySteps}（趋向 1，只有现场）`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
            .width('100%')
          Text(`重复追问数 ${this.inner.repeatedPrompts}（近三十天，趋向 0）`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
            .width('100%')
          Text(this.inner.metaShare === null ? '监控占比：还没有运行时长，留空' :
            `监控占比 ${Math.round(this.inner.metaShare * 100)}%（趋向下降）`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
            .width('100%')
          if (this.inner.notice.length > 0) {
            Text(this.inner.notice)
              .id('vow_internalization_notice')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.warning)
              .width('100%')
          }
          if (this.trend !== null && this.trend.advice.suggestLower) {
            Text('有一个量比上一窗口上升，可以选择降低监控强度。')
              .id('vow_internalization_trend')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.warning)
              .width('100%')
          }
          ForEach(this.inner.cannotSay, (line: string) => {
            Text(`· ${line}`)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
          }, (line: string) => line)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
  }

  @Builder
  signalCard() {
    SectionCard() {
      Column({ space: AppTheme.spacing.s8 }) {
        Text('方法自身的消耗')
          .fontSize(AppTheme.font.subtitle)
          .fontColor(AppTheme.color.text)
          .width('100%')
        Text(this.meta === null ? '监控强度：完整' :
          `监控强度：${monitorLevelText(this.meta.monitorLevel)}`)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
        Row({ space: AppTheme.spacing.s8 }) {
          Text('今天不讲道理')
            .id('vow_no_reason_on')
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.primary)
            .padding(AppTheme.spacing.s10)
            .onClick(() => {
              this.setNoReason(true);
            })
          Text('恢复完整监控')
            .id('vow_no_reason_off')
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.textSecondary)
            .padding(AppTheme.spacing.s10)
            .onClick(() => {
              this.setNoReason(false);
            })
        }
        .width('100%')
        Text('无理由模式下记录行动，不询问意义、不要求理由、不显示评分。')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  fatigueAction(rowId: string, text: string) {
    Text(text)
      .id(rowId)
      .fontSize(AppTheme.font.caption)
      .fontColor(AppTheme.color.textSecondary)
      .width('100%')
  }

  /** Five observation conditions, the count, the reduction it led to, and what it removes. */
  @Builder
  fatigueCard() {
    if (this.fatigue !== null) {
      Column() {
        SectionCard() {
          Column({ space: AppTheme.spacing.s8 }) {
            Text('疲惫信号')
              .fontSize(AppTheme.font.bodyStrong)
              .fontColor(AppTheme.color.text)
              .width('100%')

            ForEach(this.fatigue.signal.conditions, (item: FatigueCondition) => {
              Column({ space: AppTheme.spacing.s2 }) {
                Row({ space: AppTheme.spacing.s8 }) {
                  Text(item.label)
                    .fontSize(AppTheme.font.body)
                    .fontColor(AppTheme.color.text)
                    .layoutWeight(1)
                  Text(item.fired ? '命中' : '未命中')
                    .fontSize(AppTheme.font.caption)
                    .fontColor(item.fired ? AppTheme.color.warning : AppTheme.color.textMuted)
                }
                .width('100%')
                Text(item.detail)
                  .id(`limit.fatigue.condition.${item.key}`)
                  .fontSize(AppTheme.font.caption)
                  .fontColor(AppTheme.color.textMuted)
                  .width('100%')
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }, (item: FatigueCondition) => item.key)

            Text(`命中 ${this.fatigue.signal.firedCount} / ${this.fatigue.thresholds.reduceAt} 条，不显示合成分数。`)
              .id('limit.fatigue.count')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textSecondary)
              .width('100%')

            if (this.fatigue.signal.suggestReduction) {
              Text(this.fatigue.decision.notice)
                .id('limit.fatigue.notice')
                .fontSize(AppTheme.font.body)
                .fontColor(AppTheme.color.text)
                .width('100%')
            }

            this.fatigueAction('limit.fatigue.action.counts', REDUCTION_ACTIONS[0])
            this.fatigueAction('limit.fatigue.action.scene', REDUCTION_ACTIONS[1])
            this.fatigueAction('limit.fatigue.action.noreason', REDUCTION_ACTIONS[2])
            this.fatigueAction('limit.fatigue.action.strength', REDUCTION_ACTIONS[3])
            if (this.fatigue.anchor !== null) {
              Column({ space: AppTheme.spacing.s2 }) {
                Text(REDUCTION_ACTIONS[4])
                  .id('limit.fatigue.action.anchor')
                  .fontSize(AppTheme.font.caption)
                  .fontColor(AppTheme.color.textSecondary)
                  .width('100%')
                Text(this.fatigue.anchor.text)
                  .fontSize(AppTheme.font.body)
                  .fontColor(AppTheme.color.text)
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
              }
              .width('100%')
              .constraintSize({ minHeight: AppTheme.spacing.touch })
              .alignItems(HorizontalAlign.Start)
              .accessibilityText(`阅读锚：${this.fatigue.anchor.text}`)
              .onClick(() => {
                this.openRoute(ROUTES.ANCHOR);
              })
            }
            this.fatigueAction('limit.fatigue.action.quiet', REDUCTION_ACTIONS[5])

            Row({ space: AppTheme.spacing.s4 }) {
              Text('门槛可改')
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.primary)
                .layoutWeight(1)
              SymbolGlyph($r('sys.symbol.chevron_forward'))
                .fontSize(14)
                .fontColor([AppTheme.color.primary])
            }
            .id('limit.fatigue.thresholds.entry')
            .width('100%')
            .constraintSize({ minHeight: AppTheme.spacing.touchMin })
            .accessibilityText('门槛可改，进入设置')
            .onClick(() => {
              this.openRoute(ROUTES.SETTINGS);
            })

            ForEach(this.fatigue.decision.cannotSay, (line: string) => {
              Text(`· ${line}`)
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.textMuted)
                .width('100%')
            }, (line: string) => line)

            if (this.selfReviewFresh) {
              Text(SELF_REVIEW_NOTICE)
                .id('limit.selfreview.notice')
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.text)
                .width('100%')
              Row({ space: AppTheme.spacing.s4 }) {
                Text('看这次暂停行动')
                  .fontSize(AppTheme.font.caption)
                  .fontColor(AppTheme.color.primary)
                  .layoutWeight(1)
                SymbolGlyph($r('sys.symbol.chevron_forward'))
                  .fontSize(14)
                  .fontColor([AppTheme.color.primary])
              }
              .id('limit.selfreview.trace')
              .width('100%')
              .constraintSize({ minHeight: AppTheme.spacing.touchMin })
              .accessibilityText('看这次暂停行动')
              .onClick(() => {
                this.openSelfReviewTrace();
              })
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
      }
      .id('limit.fatigue')
      .width('100%')
    }
  }

  @Builder
  detailCard() {
    if (this.selected !== null) {
      SectionCard() {
        Column({ space: AppTheme.spacing.s8 }) {
          Text(this.selected.text)
            .fontSize(AppTheme.font.subtitle)
            .fontColor(AppTheme.color.text)
            .width('100%')
          Text(`${vowOriginText(this.selected.origin)} · ${vowStatusText(this.selected.status)}`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
          ForEach(VOW_STEPS, (step: number) => {
            Column({ space: AppTheme.spacing.s2 }) {
              Text(`${step}. ${VOW_STEP_LABELS[step - 1]}`)
                .id(`vow_step_${step}`)
                .fontSize(AppTheme.font.body)
                .fontColor(this.stepColor(step))
                .backgroundColor(this.stepBackground(step))
                .padding(AppTheme.spacing.s8)
                .borderRadius(AppTheme.radius.sm)
                .width('100%')
                .onClick(() => {
                  this.advance(step);
                })
              Text(VOW_STEP_HINTS[step - 1])
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.textMuted)
                .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }, (step: number) => `${step}`)

          Text('意义循环')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
          ForEach(this.cycles, (item: VowCycle) => {
            Text(this.cycleState(item))
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textSecondary)
              .width('100%')
          }, (item: VowCycle) => item.id)
          TextInput({ text: this.pleasureText, placeholder: '本轮智识愉悦 0–4（可空）' })
            .id('vow_pleasure')
            .fontSize(AppTheme.font.caption)
            .padding(AppTheme.spacing.s8)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
            .onChange((value: string) => {
              this.pleasureText = value;
            })
          Row({ space: AppTheme.spacing.s6 }) {
            Text('实现')
              .id('vow_cycle_realized')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.primary)
              .padding(AppTheme.spacing.s8)
              .onClick(() => {
                this.markCycle('realized');
              })
            Text('失去')
              .id('vow_cycle_lost')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.primary)
              .padding(AppTheme.spacing.s8)
              .onClick(() => {
                this.markCycle('lost');
              })
            Text('重建')
              .id('vow_cycle_rebuilt')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.primary)
              .padding(AppTheme.spacing.s8)
              .onClick(() => {
                this.markCycle('rebuilt');
              })
          }
          .width('100%')
          Text('重建后自动开下一轮；愉悦未评就是未评，不按零计入。')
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
  body() {
    Scroll() {
      Column({ space: AppTheme.spacing.s12 }) {
        SectionCard() {
          Column({ space: AppTheme.spacing.s8 }) {
            Text('现成叙事放得下这段经历吗')
              .fontSize(AppTheme.font.bodyStrong)
              .fontColor(AppTheme.color.text)
              .width('100%')
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(READY_NARRATIVES, (item: string) => {
                Text(item)
                  .fontSize(AppTheme.font.caption)
                  .fontColor(AppTheme.color.textSecondary)
                  .backgroundColor(AppTheme.color.chip)
                  .padding(AppTheme.spacing.s8)
                  .margin({ right: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
                  .borderRadius(AppTheme.radius.sm)
              }, (item: string) => item)
              Text('都不适用')
                .id('vow_reject_templates')
                .fontSize(AppTheme.font.caption)
                .fontColor(this.rejectedTemplates ?
                  AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
                .backgroundColor(this.rejectedTemplates ?
                  AppTheme.color.tint : AppTheme.color.chip)
                .padding(AppTheme.spacing.s8)
                .margin({ right: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
                .borderRadius(AppTheme.radius.sm)
                .onClick(() => {
                  this.rejectedTemplates = true;
                })
            }
            .width('100%')
            TextInput({ text: this.newText, placeholder: '一件能够承担的事' })
              .id('vow_new_text')
              .fontSize(AppTheme.font.caption)
              .padding(AppTheme.spacing.s8)
              .backgroundColor(AppTheme.color.surfaceAlt)
              .borderRadius(AppTheme.radius.sm)
              .onChange((value: string) => {
                this.newText = value;
              })
            Text('作出承诺')
              .id('vow_create')
              .fontSize(AppTheme.font.body)
              .fontColor(AppTheme.color.primary)
              .padding(AppTheme.spacing.s10)
              .onClick(() => {
                this.createVow();
              })
            Text('选「都不适用」才记为叙事真空处启动；系统不提供逆袭或成功模板。')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        if (this.isLoading) {
          Skeleton({ surface: 'list', nodeId: 'vow_loading' })
        } else if (this.vows.length === 0) {
          NoteEmptyState({
            title: '还没有承诺',
            hint: '现成叙事放不下时，选一件能承担的事，直接赋予它意义。',
            dashed: true
          })
        } else {
          SectionCard() {
            Column({ space: AppTheme.spacing.s8 }) {
              ForEach(this.vows, (item: Vow) => {
                Row({ space: AppTheme.spacing.s8 }) {
                  Text(item.text)
                    .fontSize(AppTheme.font.bodyStrong)
                    .fontColor(AppTheme.color.text)
                    .layoutWeight(1)
                  Text(`第 ${item.step} 步`)
                    .fontSize(AppTheme.font.caption)
                    .fontColor(AppTheme.color.textMuted)
                }
                .width('100%')
                .id(`vow_row_${item.id}`)
                .padding(AppTheme.spacing.s10)
                .backgroundColor(AppTheme.color.surfaceAlt)
                .borderRadius(AppTheme.radius.sm)
                .onClick(() => {
                  this.openVow(item);
                })
              }, (item: Vow) => `${item.id}_${item.step}`)
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
        }

        this.detailCard()
        this.signalCard()
        this.fatigueCard()
        this.internalizationCard()
      }
      .width('100%')
      .padding(AppTheme.spacing.page)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
    .backgroundColor(Color.Transparent)
  }

  build() {
    AppDestination({
      route: 'vow',
      title: term('vow'),
      content: () => {
        this.body();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
      }
    })
  }
}