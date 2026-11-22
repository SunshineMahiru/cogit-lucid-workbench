import { AppTheme } from '../theme/AppTheme';
import { AppDestination } from '../components/AppDestination';
import { SectionCard } from '../components/SectionCard';
import { MetricBar } from '../components/charts/MetricBar';
import { ScissorChart } from '../components/charts/ScissorChart';
import { CostReport, CostService } from '../cost/CostService';
import { DimensionTotal, bearerText } from '../analysis/cost/CostLedger';
import { costDimensionText } from '../model/CostNote';
import {
  Adjudication,
  AdjudicationInput,
  Capacity,
  adjudicate,
  adviceText,
  capacityText
} from '../analysis/cost/Adjudication';

const CAPACITIES: Capacity[] = ['can', 'cannot', 'unknown'];

/** What the method cost, who carried it, and what to do when a conflict cannot be avoided. */
@ComponentV2
export struct CostPage {
  @Local report: CostReport | null = null;
  @Local isLoading: boolean = true;
  @Local onlyByBreaking: boolean = false;
  @Local myCapacity: Capacity = 'unknown';
  @Local otherCapacity: Capacity = 'unknown';
  @Local fromStatement: boolean = false;
  @Local acceptableExchange: boolean = false;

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
      const service = await CostService.open(hostContext);
      this.report = await service.report();
    } catch (error) {
      this.report = null;
    } finally {
      this.isLoading = false;
    }
  }

  private maxTotal(): number {
    let max = 1;
    if (this.report !== null) {
      for (const item of this.report.dimensions) {
        if (item.total > max) {
          max = item.total;
        }
      }
    }
    return max;
  }

  private dimensionCaption(item: DimensionTotal): string {
    const parts: string[] = [`计 ${item.total}`, `已评 ${item.rated}`];
    if (item.unrated > 0) {
      parts.push(`未评 ${item.unrated}`);
    }
    if (item.unbearable > 0) {
      parts.push(`不可承受 ${item.unbearable}`);
    }
    if (item.irreversible > 0) {
      parts.push(`不可逆 ${item.irreversible}`);
    }
    return parts.join(' · ');
  }

  private dimensionColor(item: DimensionTotal): ResourceColor {
    return item.unbearable > 0 || item.irreversible > 0 ?
      AppTheme.color.warning : AppTheme.color.textMuted;
  }

  private verdict(): Adjudication {
    const input: AdjudicationInput = {
      onlyByBreakingOther: this.onlyByBreaking,
      myCapacity: this.myCapacity,
      otherCapacity: this.otherCapacity,
      otherCapacityFromStatement: this.fromStatement,
      acceptableExchange: this.acceptableExchange
    };
    return adjudicate(input);
  }

  private capacityColor(value: Capacity, mine: boolean): ResourceColor {
    const current = mine ? this.myCapacity : this.otherCapacity;
    return current === value ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary;
  }

  private capacityBackground(value: Capacity, mine: boolean): ResourceColor {
    const current = mine ? this.myCapacity : this.otherCapacity;
    return current === value ? AppTheme.color.tint : AppTheme.color.chip;
  }

  private toggleColor(on: boolean): ResourceColor {
    return on ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary;
  }

  private toggleBackground(on: boolean): ResourceColor {
    return on ? AppTheme.color.tint : AppTheme.color.chip;
  }

  @Builder
  capacityRow(label: string, mine: boolean) {
    Column({ space: AppTheme.spacing.s4 }) {
      Text(label)
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
      Row({ space: AppTheme.spacing.s6 }) {
        ForEach(CAPACITIES, (value: Capacity) => {
          Text(capacityText(value))
            .id(`cost_capacity_${mine ? 'me' : 'other'}_${value}`)
            .fontSize(AppTheme.font.caption)
            .fontColor(this.capacityColor(value, mine))
            .backgroundColor(this.capacityBackground(value, mine))
            .padding(AppTheme.spacing.s8)
            .borderRadius(AppTheme.radius.sm)
            .onClick(() => {
              if (mine) {
                this.myCapacity = value;
              } else {
                this.otherCapacity = value;
              }
            })
        }, (value: Capacity) => value)
      }
      .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  ledgerCard() {
    if (this.report !== null) {
      SectionCard() {
        Column({ space: AppTheme.spacing.s8 }) {
          Text('六维代价')
            .fontSize(AppTheme.font.subtitle)
            .fontColor(AppTheme.color.text)
            .width('100%')
          Text(`共 ${this.report.costSamples} 条代价记录；未标注的不按零计入。`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
          ForEach(this.report.dimensions, (item: DimensionTotal) => {
            Column({ space: AppTheme.spacing.s2 }) {
              MetricBar({
                label: costDimensionText(item.dimension),
                ratio: item.total / this.maxTotal(),
                caption: `计 ${item.total}`
              })
              Text(this.dimensionCaption(item))
                .fontSize(AppTheme.font.caption)
                .fontColor(this.dimensionColor(item))
                .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }, (item: DimensionTotal) => item.dimension)
          Text('不可承受与不可逆单独计数，平均数不会把它们抹掉。')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }

      SectionCard() {
        Column({ space: AppTheme.spacing.s8 }) {
          Text('承担流向')
            .fontSize(AppTheme.font.subtitle)
            .fontColor(AppTheme.color.text)
            .width('100%')
          Text(`${bearerText('me')} ${this.report.flow.me} · ${bearerText('other')} ${this.report.flow.other}` +
            ` · ${bearerText('both')} ${this.report.flow.both} · ${bearerText('unclear')} ${this.report.flow.unclear}`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
            .width('100%')
          MetricBar({
            label: '已记录的承担偏向',
            ratio: (this.report.flow.imbalance + 1) / 2,
            caption: this.report.flow.imbalance.toFixed(2)
          })
          Text('只表示已记录的承担次数，不表示关系质量、亲密程度或对方投入。' +
            '关系走向属于需要更强证据的主张，走判断的强度闸门。')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }

      SectionCard() {
        Column({ space: AppTheme.spacing.s8 }) {
          Text('功能与愉悦的剪刀差')
            .fontSize(AppTheme.font.subtitle)
            .fontColor(AppTheme.color.text)
            .width('100%')
          Text(`平均差值 ${this.report.gap.toFixed(2)}（${this.report.daySamples} 天同时评过两项）`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
          ScissorChart({ points: this.report.scissor })
          Text('功能上升而愉悦下降的那段张口，是高阈值耐受的长期代价。')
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
  adjudicationCard() {
    SectionCard() {
      Column({ space: AppTheme.spacing.s8 }) {
        Text('冲突不可避免时的三问')
          .fontSize(AppTheme.font.subtitle)
          .fontColor(AppTheme.color.text)
          .width('100%')
        Text('我的稳定输出是否只能通过破坏对方稳定来实现')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
        Row({ space: AppTheme.spacing.s6 }) {
          Text('是')
            .id('cost_break_yes')
            .fontSize(AppTheme.font.caption)
            .fontColor(this.toggleColor(this.onlyByBreaking))
            .backgroundColor(this.toggleBackground(this.onlyByBreaking))
            .padding(AppTheme.spacing.s8)
            .borderRadius(AppTheme.radius.sm)
            .onClick(() => {
              this.onlyByBreaking = true;
            })
          Text('否')
            .id('cost_break_no')
            .fontSize(AppTheme.font.caption)
            .fontColor(this.toggleColor(!this.onlyByBreaking))
            .backgroundColor(this.toggleBackground(!this.onlyByBreaking))
            .padding(AppTheme.spacing.s8)
            .borderRadius(AppTheme.radius.sm)
            .onClick(() => {
              this.onlyByBreaking = false;
            })
        }
        .width('100%')

        this.capacityRow('我的承受能力', true)
        this.capacityRow('对方的承受能力', false)
        Text('对方承受能力的依据')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
        Row({ space: AppTheme.spacing.s6 }) {
          Text('对方自述或共同确认')
            .id('cost_from_statement')
            .fontSize(AppTheme.font.caption)
            .fontColor(this.toggleColor(this.fromStatement))
            .backgroundColor(this.toggleBackground(this.fromStatement))
            .padding(AppTheme.spacing.s8)
            .borderRadius(AppTheme.radius.sm)
            .onClick(() => {
              this.fromStatement = true;
            })
          Text('只是我的观察')
            .id('cost_from_observation')
            .fontSize(AppTheme.font.caption)
            .fontColor(this.toggleColor(!this.fromStatement))
            .backgroundColor(this.toggleBackground(!this.fromStatement))
            .padding(AppTheme.spacing.s8)
            .borderRadius(AppTheme.radius.sm)
            .onClick(() => {
              this.fromStatement = false;
            })
        }
        .width('100%')
        Text('存在双方可接受的交换条件')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
        Row({ space: AppTheme.spacing.s6 }) {
          Text('有')
            .id('cost_exchange_yes')
            .fontSize(AppTheme.font.caption)
            .fontColor(this.toggleColor(this.acceptableExchange))
            .backgroundColor(this.toggleBackground(this.acceptableExchange))
            .padding(AppTheme.spacing.s8)
            .borderRadius(AppTheme.radius.sm)
            .onClick(() => {
              this.acceptableExchange = true;
            })
          Text('没有')
            .id('cost_exchange_no')
            .fontSize(AppTheme.font.caption)
            .fontColor(this.toggleColor(!this.acceptableExchange))
            .backgroundColor(this.toggleBackground(!this.acceptableExchange))
            .padding(AppTheme.spacing.s8)
            .borderRadius(AppTheme.radius.sm)
            .onClick(() => {
              this.acceptableExchange = false;
            })
        }
        .width('100%')

        Text(`建议：${adviceText(this.verdict().advice)}`)
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.primaryDeep)
          .width('100%')
        ForEach(this.verdict().basis, (line: string) => {
          Text(`· ${line}`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
            .width('100%')
        }, (line: string) => line)
        ForEach(this.verdict().cannotSay, (line: string) => {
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

  @Builder
  body() {
    Scroll() {
      Column({ space: AppTheme.spacing.s12 }) {
        if (this.isLoading) {
          LoadingProgress().width(28).height(28).color(AppTheme.color.primary)
        }
        this.ledgerCard()
        this.adjudicationCard()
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
      route: 'cost',
      title: '代价',
      content: () => {
        this.body();
      }
    })
  }
}