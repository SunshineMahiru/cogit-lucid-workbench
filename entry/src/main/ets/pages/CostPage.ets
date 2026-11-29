import { OfficialTokens } from '../theme/OfficialTokens';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard, OfficialListRow, OfficialSectionTitle, OfficialSkeleton } from '../components/OfficialBlocks';
import { OfficialPrimaryButton } from '../components/OfficialButtons';
import { OtherService } from '../other/OtherService';
import { Other } from '../model/Other';
import { ROUTES } from '../navigation/Routes';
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
import { term } from '../settings/Terms';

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
  @Local others: Other[] = [];
  @Local jointOtherId: string = '';
  @Local jointTask: string = '';
  @Local jointNotice: string = '';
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
      const service = await CostService.open(hostContext);
      this.report = await service.report();
      const otherService = await OtherService.open(hostContext);
      this.others = await otherService.list();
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
      OfficialTokens.color.warning : OfficialTokens.color.textTertiary;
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

  private currentOf(mine: boolean, value: Capacity): boolean {
    return (mine ? this.myCapacity : this.otherCapacity) === value;
  }

  /** One capacity or answer chip: brand fill when chosen, grey backboard otherwise. */
  @Builder
  choiceChip(chipId: string, label: string, chosen: boolean, onPick: () => void) {
    Text(label)
      .id(chipId)
      .fontSize(OfficialTokens.font.bodyM)
      .fontColor(chosen ? OfficialTokens.color.onBrand : OfficialTokens.color.textPrimary)
      .padding({
        left: OfficialTokens.size.gapM,
        right: OfficialTokens.size.gapM,
        top: OfficialTokens.size.gapS,
        bottom: OfficialTokens.size.gapS
      })
      .constraintSize({ minHeight: OfficialTokens.size.touch })
      .backgroundColor(chosen ? OfficialTokens.color.brand : OfficialTokens.color.secondary)
      .borderRadius(OfficialTokens.radius.button)
      .textAlign(TextAlign.Center)
      .margin({ right: OfficialTokens.metric.gapVp, bottom: OfficialTokens.metric.gapVp })
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .onClick(() => {
        onPick();
      })
  }

  @Builder
  capacityRow(label: string, mine: boolean) {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Text(label)
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textSecondary)
        .width('100%')
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(CAPACITIES, (value: Capacity) => {
          this.choiceChip(`cost_capacity_${mine ? 'me' : 'other'}_${value}`, capacityText(value),
            this.currentOf(mine, value), () => {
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
      Column() {
        OfficialSectionTitle({ title: '六维代价' })
      }
      .width('100%')

      OfficialListRow({
        roundTop: true,
        roundBottom: true
      }) {
        Text(`共 ${this.report.costSamples} 条代价记录；未标注的不按零计入。`)
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
      }

      OfficialListCard() {
        ForEach(this.report.dimensions, (item: DimensionTotal, index: number) => {
          OfficialListRow({
            inGroup: true,
            dividerTop: index > 0
          }) {
            Column({ space: OfficialTokens.metric.tightGapVp }) {
              MetricBar({
                label: costDimensionText(item.dimension),
                ratio: item.total / this.maxTotal(),
                caption: `计 ${item.total}`
              })
              Text(this.dimensionCaption(item))
                .fontSize(OfficialTokens.font.bodyS)
                .lineHeight(OfficialTokens.metric.lineNote)
                .fontColor(this.dimensionColor(item))
                .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
        }, (item: DimensionTotal) => item.dimension)

        OfficialListRow({
          inGroup: true,
          dividerTop: true
        }) {
          Text('不可承受与不可逆单独计数，平均数不会把它们抹掉。')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textTertiary)
            .width('100%')
        }
      }

      Column() {
        OfficialSectionTitle({ title: '承担流向' })
      }
      .width('100%')

      OfficialListCard() {
        OfficialListRow({
          inGroup: true
        }) {
          Column({ space: OfficialTokens.metric.gapVp }) {
            Text(`${bearerText('me')} ${this.report.flow.value.me} · ${bearerText('other')} ${this.report.flow.value.other}` +
              ` · ${bearerText('both')} ${this.report.flow.value.both} · ${bearerText('unclear')} ${this.report.flow.value.unclear}`)
              .fontSize(OfficialTokens.font.bodyM)
              .lineHeight(OfficialTokens.metric.lineBody)
              .fontColor(OfficialTokens.color.textPrimary)
              .width('100%')
            MetricBar({
              label: '已记录的承担偏向',
              ratio: (this.report.flow.value.imbalance + 1) / 2,
              caption: this.report.flow.value.imbalance.toFixed(2)
            })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        ForEach(this.report.flow.excludeReasons, (line: string) => {
          OfficialListRow({
            inGroup: true,
            dividerTop: true
          }) {
            Text(`· ${line}`)
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textTertiary)
              .width('100%')
          }
        }, (line: string) => line)

        ForEach(this.report.flow.cannotSay, (line: string) => {
          OfficialListRow({
            inGroup: true,
            dividerTop: true
          }) {
            Text(`· ${line}`)
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textTertiary)
              .width('100%')
          }
        }, (line: string) => line)

        OfficialListRow({
          inGroup: true,
          dividerTop: true
        }) {
          Text('关系走向属于需要更强证据的主张，走判断的强度闸门。')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textTertiary)
            .width('100%')
        }
      }

      Column() {
        OfficialSectionTitle({ title: '功能与愉悦的剪刀差' })
      }
      .width('100%')

      OfficialListRow({
        roundTop: true,
        roundBottom: true
      }) {
        Column({ space: OfficialTokens.metric.gapVp }) {
          Text(`平均差值 ${this.report.gap.toFixed(2)}（${this.report.daySamples} 天同时评过两项）`)
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
          ScissorChart({ points: this.report.scissor })
          Text('功能上升而愉悦下降的那段张口，是高阈值耐受的长期代价。')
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
  adjudicationCard() {
    Column() {
      OfficialSectionTitle({ title: '冲突不可避免时的三问' })
    }
    .width('100%')

    OfficialListCard() {
      OfficialListRow({
        inGroup: true
      }) {
        Column({ space: OfficialTokens.metric.gapVp }) {
          Text('我的稳定输出是否只能通过破坏对方稳定来实现')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
          Flex({ wrap: FlexWrap.Wrap }) {
            this.choiceChip('cost_break_yes', '是', this.onlyByBreaking, () => {
              this.onlyByBreaking = true;
            })
            this.choiceChip('cost_break_no', '否', !this.onlyByBreaking, () => {
              this.onlyByBreaking = false;
            })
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
          this.capacityRow('我的承受能力', true)
          this.capacityRow('对方的承受能力', false)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }

      OfficialListRow({
        inGroup: true,
        dividerTop: true
      }) {
        Column({ space: OfficialTokens.metric.gapVp }) {
          Text('对方承受能力的依据')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
          Flex({ wrap: FlexWrap.Wrap }) {
            this.choiceChip('cost_from_statement', '对方自述或共同确认', this.fromStatement, () => {
              this.fromStatement = true;
            })
            this.choiceChip('cost_from_observation', '只是我的观察', !this.fromStatement, () => {
              this.fromStatement = false;
            })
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
          Text('存在双方可接受的交换条件')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
          Flex({ wrap: FlexWrap.Wrap }) {
            this.choiceChip('cost_exchange_yes', '有', this.acceptableExchange, () => {
              this.acceptableExchange = true;
            })
            this.choiceChip('cost_exchange_no', '没有', !this.acceptableExchange, () => {
              this.acceptableExchange = false;
            })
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
          Text(`建议：${adviceText(this.verdict().advice)}`)
            .fontSize(OfficialTokens.font.bodyL)
            .fontWeight(FontWeight.Medium)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textPrimary)
            .width('100%')
          ForEach(this.verdict().basis, (line: string) => {
            Text(`· ${line}`)
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .width('100%')
          }, (line: string) => line)
          ForEach(this.verdict().cannotSay, (line: string) => {
            Text(`· ${line}`)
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
        Column({ space: OfficialTokens.metric.gapVp }) {
          this.jointBlock()
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
  }

  @Builder
  jointBlock() {
    if (this.verdict().advice === 'joint') {
      Text('共同承担落到一件一起做的事上')
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textSecondary)
        .width('100%')
      if (this.others.length === 0) {
        Text('还没有他者记录，先去他者页记一个代称。')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
      } else {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.others, (item: Other) => {
            this.choiceChip(`cost_joint_other_${item.id}`, item.alias, this.jointOtherId === item.id, () => {
              this.jointOtherId = item.id;
              this.jointNotice = '';
            })
          }, (item: Other) => `${item.id}_${this.jointOtherId === item.id ? 1 : 0}`)
        }
        .width('100%')
        TextInput({ text: this.jointTask, placeholder: '一起做什么' })
          .id('cost_joint_task')
          .fontSize(OfficialTokens.font.bodyM)
          .backgroundColor(OfficialTokens.color.secondary)
          .onChange((value: string) => {
            this.jointTask = value;
          })
        Row() {
          OfficialPrimaryButton({
            label: '建立共同实践',
            buttonId: 'cost_joint_create',
            onTap: () => {
              this.createJoint();
            }
          })
        }
        .width('100%')
        Text('参与方式与双方投入在他者页填写，来源只能是对方陈述或双方共同确认。')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
      }
      if (this.jointNotice.length > 0) {
        Text(this.jointNotice)
          .id('cost_joint_notice')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.warning)
          .width('100%')
      }
    }
  }

  @Builder
  body() {
    Scroll() {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        if (this.isLoading) {
          Column() {
            OfficialSkeleton({ rowCount: 4, skeletonId: 'cost_loading' })
          }
          .width('100%')
          .padding({ top: OfficialTokens.size.gapM })
        }
        this.ledgerCard()
        this.adjudicationCard()
      }
      .width('100%')
      .padding({
        left: OfficialTokens.metric.contentInsetVp,
        right: OfficialTokens.metric.contentInsetVp,
        top: OfficialTokens.size.gapM,
        bottom: OfficialTokens.size.pageEnd
      })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
    .backgroundColor(Color.Transparent)
  }

  private async createJoint(): Promise<void> {
    if (this.jointOtherId.length === 0) {
      this.jointNotice = '先选一个具体的人。';
      return;
    }
    if (this.jointTask.trim().length === 0) {
      this.jointNotice = '先写下一起做什么。';
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await OtherService.open(hostContext);
      await service.startJoint(this.jointOtherId, this.jointTask);
      this.jointTask = '';
      this.jointNotice = '已建立，去他者页填参与方式与双方投入。';
      if (this.navStack !== null) {
        this.navStack.pushPathByName(ROUTES.OTHER, null);
      }
    } catch (error) {
      this.jointNotice = '建立失败，请重试。';
    }
  }

  build() {
    AppDestination({
      route: 'cost',
      title: term('cost'),
      content: () => {
        this.body();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
      }
    })
  }
}
