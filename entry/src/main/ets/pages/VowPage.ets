import { AppTheme } from '../theme/AppTheme';
import { AppDestination } from '../components/AppDestination';
import { SectionCard } from '../components/SectionCard';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { VowService } from '../vow/VowService';
import { MetaState, MetaStateStore, monitorLevelText } from '../settings/MetaStateStore';
import { MetaMetricsService } from '../settings/MetaMetricsService';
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
import { FatigueCondition, FatigueSignal, REDUCTION_ACTIONS, defaultThresholds } from '../analysis/meta/Fatigue';
import { ROUTES } from '../navigation/Routes';

/** Vows started where no ready narrative fits, and the signal that tells the app to step back. */
@ComponentV2
export struct VowPage {
  @Local vows: Vow[] = [];
  @Local selected: Vow | null = null;
  @Local cycles: VowCycle[] = [];
  @Local signal: FatigueSignal | null = null;
  @Local meta: MetaState | null = null;
  @Local isLoading: boolean = true;
  @Local newText: string = '';
  @Local rejectedTemplates: boolean = false;
  @Local pleasureText: string = '';
  @Local inner: Internalization | null = null;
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
    try {
      const metaStore = await MetaStateStore.open(hostContext);
      this.meta = await metaStore.load();
      const service = await VowService.open(hostContext);
      this.vows = await service.list();
      this.signal = await service.signal(this.meta.thresholds);
      const metrics = await MetaMetricsService.open(hostContext);
      this.inner = await metrics.read();
    } catch (error) {
      this.vows = [];
    } finally {
      this.isLoading = false;
    }
  }

  private async createVow(): Promise<void> {
    if (this.newText.trim().length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: '先写下一件能够承担的事' });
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
      this.getUIContext().getPromptAction().showToast({ message: '保存失败，请重试' });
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
      this.getUIContext().getPromptAction().showToast({ message: '保存失败' });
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
      this.signal = await service.signal(this.meta === null ? defaultThresholds() : this.meta.thresholds);
      this.pleasureText = '';
    } catch (error) {
      this.getUIContext().getPromptAction().showToast({ message: '轮次保存失败' });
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
      this.meta = await store.load();
      this.getUIContext().getPromptAction().showToast({
        message: on ? '已进无理由模式：不再询问意义' : '已恢复完整监控'
      });
      if (on && this.navStack !== null) {
        this.navStack.pushPathByName(ROUTES.QUIET_ROOM, null);
      }
    } catch (error) {
      this.getUIContext().getPromptAction().showToast({ message: '切换失败' });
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
        if (this.signal !== null) {
          ForEach(this.signal.conditions, (item: FatigueCondition) => {
            Column({ space: AppTheme.spacing.s2 }) {
              Row({ space: AppTheme.spacing.s8 }) {
                Text(item.label)
                  .fontSize(AppTheme.font.body)
                  .fontColor(AppTheme.color.text)
                  .layoutWeight(1)
                Text(item.fired ? '已触发' : '未触发')
                  .fontSize(AppTheme.font.caption)
                  .fontColor(item.fired ? AppTheme.color.warning : AppTheme.color.textMuted)
              }
              .width('100%')
              Text(item.detail)
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.textMuted)
                .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }, (item: FatigueCondition) => item.key)
          Text(`触发 ${this.signal.firedCount} 条，不给合成分数，不给等级。`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
          if (this.signal.suggestReduction) {
            Text('应用建议减少自己，而不是再给一个更宏大的理由：')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.warning)
              .width('100%')
            ForEach(REDUCTION_ACTIONS, (line: string) => {
              Text(`· ${line}`)
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.textSecondary)
                .width('100%')
            }, (line: string) => line)
          }
          ForEach(this.signal.cannotSay, (line: string) => {
            Text(`· ${line}`)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
          }, (line: string) => line)
        }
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
          LoadingProgress().width(28).height(28).color(AppTheme.color.primary)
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
      title: '承诺',
      content: () => {
        this.body();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
      }
    })
  }
}