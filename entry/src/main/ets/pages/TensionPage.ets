import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard, OfficialListRow, OfficialSectionTitle, OfficialSkeleton } from '../components/OfficialBlocks';
import { OfficialPrimaryButton } from '../components/OfficialButtons';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { MetricBar } from '../components/charts/MetricBar';
import { TensionService } from '../tension/TensionService';
import {
  Tension,
  TensionCondition,
  TensionNature,
  TensionRank,
  tensionLabel,
  tensionNatureText,
  tensionRankText,
  tensionStatusText
} from '../model/Tension';
import { RankAccuracy, TensionScore, tooManyPrimary } from '../analysis/tension/Decisiveness';
import { term } from '../settings/Terms';

/** Tensions ranked by what hangs on them; the author still decides which one is primary. */
@ComponentV2
export struct TensionPage {
  @Local tensions: Tension[] = [];
  @Local scores: TensionScore[] = [];
  @Local scoreLimits: string[] = [];
  @Local accuracy: RankAccuracy = { hits: 0, total: 0, rate: 0, missed: [] };
  @Local selected: Tension | null = null;
  @Local conditions: TensionCondition[] = [];
  @Local isLoading: boolean = true;
  @Local sideA: string = '';
  @Local sideB: string = '';
  @Local basis: string = '';
  @Local conditionText: string = '';
  @Local actualId: string = '';
  @Local missReason: string = '';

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
      const service = await TensionService.open(hostContext);
      this.tensions = await service.list();
      const ranked = await service.ranked();
      this.scores = ranked.value;
      this.scoreLimits = ranked.cannotSay;
      this.accuracy = await service.accuracy();
    } catch (error) {
      this.tensions = [];
    } finally {
      this.isLoading = false;
    }
  }

  private scoreFor(id: string): number {
    const found = this.scores.find((item: TensionScore): boolean => item.tensionId === id);
    return found === undefined ? 0 : found.decisiveness;
  }

  private maxScore(): number {
    let max = 0.0001;
    for (const item of this.scores) {
      if (item.decisiveness > max) {
        max = item.decisiveness;
      }
    }
    return max;
  }

  private primaryCount(): number {
    return this.tensions.filter((item: Tension): boolean =>
      item.rank === 'primary' && item.status === 'active').length;
  }

  private candidateId(): string {
    return this.scores.length > 0 ? this.scores[0].tensionId : '';
  }

  private isCandidate(id: string): boolean {
    return id === this.candidateId() && this.scores.length > 0;
  }

  private async createTension(): Promise<void> {
    if (this.sideA.trim().length === 0 || this.sideB.trim().length === 0) {
      showFeedback(this.getUIContext(), '先写出矛盾的双方');
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await TensionService.open(hostContext);
      await service.create(this.sideA, this.sideB);
      this.sideA = '';
      this.sideB = '';
      await this.load();
    } catch (error) {
      showFeedback(this.getUIContext(), '保存失败，请重试');
    }
  }

  private async openTension(item: Tension): Promise<void> {
    this.selected = item;
    this.basis = item.judgeBasis;
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.conditions = [];
      return;
    }
    try {
      const service = await TensionService.open(hostContext);
      this.conditions = await service.conditions(item.id);
    } catch (error) {
      this.conditions = [];
    }
  }

  private async setRank(rank: TensionRank): Promise<void> {
    if (this.selected === null) {
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await TensionService.open(hostContext);
      await service.judge(this.selected.id, rank, this.selected.nature, this.basis, this.selected.status);
      await this.load();
      this.selected = this.tensions.find((item: Tension): boolean =>
        item.id === this.selected?.id) ?? null;
    } catch (error) {
      showFeedback(this.getUIContext(), '判定保存失败');
    }
  }

  private async setNature(nature: TensionNature): Promise<void> {
    if (this.selected === null) {
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await TensionService.open(hostContext);
      await service.judge(this.selected.id, this.selected.rank, nature, this.basis, this.selected.status);
      await this.load();
      this.selected = this.tensions.find((item: Tension): boolean =>
        item.id === this.selected?.id) ?? null;
    } catch (error) {
      showFeedback(this.getUIContext(), '性质保存失败');
    }
  }

  private async addCondition(): Promise<void> {
    if (this.selected === null || this.conditionText.trim().length === 0) {
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await TensionService.open(hostContext);
      await service.addCondition(this.selected.id, this.conditionText, 'none', '');
      this.conditionText = '';
      this.conditions = await service.conditions(this.selected.id);
    } catch (error) {
      showFeedback(this.getUIContext(), '条件保存失败');
    }
  }

  private async fireCondition(item: TensionCondition): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selected === null) {
      return;
    }
    try {
      const service = await TensionService.open(hostContext);
      await service.fire(item.id);
      this.conditions = await service.conditions(this.selected.id);
      showFeedback(this.getUIContext(), '已记下条件出现，这条矛盾可能已转化');
    } catch (error) {
      showFeedback(this.getUIContext(), '记录失败');
    }
  }

  private async saveReview(): Promise<void> {
    if (this.selected === null || this.actualId.length === 0) {
      showFeedback(this.getUIContext(), '先选出事后真正起决定作用的那一条');
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await TensionService.open(hostContext);
      await service.review(this.selected.id, this.actualId, this.missReason);
      this.actualId = '';
      this.missReason = '';
      await this.load();
      showFeedback(this.getUIContext(), '复核已记下');
    } catch (error) {
      showFeedback(this.getUIContext(), '复核保存失败');
    }
  }

  private accuracyText(): string {
    if (this.accuracy.total === 0) {
      return '还没有复核记录，暂不计算识别命中率。';
    }
    return `主次识别命中 ${this.accuracy.hits}/${this.accuracy.total}` +
      `（${Math.round(this.accuracy.rate * 100)}%）`;
  }

  /** One rank or nature chip: brand fill when chosen, grey backboard otherwise. */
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
  tensionRow(item: Tension, index: number) {
    OfficialListRow({
      rowId: `tension_row_${item.id}`,
      inGroup: true,
      dividerTop: index > 0,
      showChevron: true,
      a11yText: tensionLabel(item),
      onTap: () => {
        this.openTension(item);
      }
    }) {
      Column({ space: OfficialTokens.metric.gapVp }) {
        Text(tensionLabel(item))
          .fontSize(OfficialTokens.font.bodyL)
          .fontWeight(FontWeight.Medium)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        Column({ space: OfficialTokens.metric.tightGapVp }) {
          MetricBar({
            label: '决定度',
            ratio: this.scoreFor(item.id) / this.maxScore(),
            caption: this.scoreFor(item.id).toFixed(2)
          })
          Text(`${tensionNatureText(item.nature)} · ${tensionStatusText(item.status)}` +
            (this.isCandidate(item.id) ? ' · 决定度候选' : ''))
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textTertiary)
            .width('100%')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  detailCard() {
    if (this.selected !== null) {
      OfficialListCard() {
        OfficialListRow({
          inGroup: true
        }) {
          Column({ space: OfficialTokens.metric.gapVp }) {
            Text(tensionLabel(this.selected))
              .fontSize(OfficialTokens.font.subtitleM)
              .fontWeight(FontWeight.Medium)
              .lineHeight(OfficialTokens.metric.lineSubtitle)
              .fontColor(OfficialTokens.color.textPrimary)
              .width('100%')
            Text('当前起决定作用的是哪一条，由你判定')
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
            Flex({ wrap: FlexWrap.Wrap }) {
              this.choiceChip('tension_rank_primary', tensionRankText('primary'),
                this.selected.rank === 'primary', () => {
                  this.setRank('primary');
                })
              this.choiceChip('tension_rank_secondary', tensionRankText('secondary'),
                this.selected.rank === 'secondary', () => {
                  this.setRank('secondary');
                })
              this.choiceChip('tension_nature_toggle', '对抗性',
                this.selected.nature === 'antagonistic', () => {
                  this.setNature(this.selected !== null && this.selected.nature === 'antagonistic' ?
                    'non_antagonistic' : 'antagonistic');
                })
            }
            .width('100%')
            TextInput({ text: this.basis, placeholder: '判定依据：为什么是这一条' })
              .id('tension_basis')
              .fontSize(OfficialTokens.font.bodyM)
              .backgroundColor(OfficialTokens.color.secondary)
              .onChange((value: string) => {
                this.basis = value;
              })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        OfficialListRow({
          inGroup: true,
          dividerTop: true
        }) {
          Column({ space: OfficialTokens.metric.gapVp }) {
            Text('转化条件')
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .width('100%')
            ForEach(this.conditions, (item: TensionCondition) => {
              Row({ space: OfficialTokens.metric.gapVp }) {
                Text(item.text)
                  .fontSize(OfficialTokens.font.bodyM)
                  .lineHeight(OfficialTokens.metric.lineBody)
                  .fontColor(OfficialTokens.color.textPrimary)
                  .layoutWeight(1)
                Text(item.firedAt > 0 ? '已出现' : '标为出现')
                  .id(`tension_fire_${item.id}`)
                  .fontSize(OfficialTokens.font.bodyM)
                  .fontColor(item.firedAt > 0 ? OfficialTokens.color.textTertiary : OfficialTokens.color.brand)
                  .constraintSize({ minHeight: OfficialTokens.size.touch })
                  .onClick(() => {
                    this.fireCondition(item);
                  })
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)
            }, (item: TensionCondition) => item.id)
            TextInput({ text: this.conditionText, placeholder: '什么条件出现时，这条矛盾会转化' })
              .id('tension_condition_new')
              .fontSize(OfficialTokens.font.bodyM)
              .backgroundColor(OfficialTokens.color.secondary)
              .onChange((value: string) => {
                this.conditionText = value;
              })
            Text('添加条件')
              .id('tension_condition_add')
              .fontSize(OfficialTokens.font.bodyM)
              .fontColor(OfficialTokens.color.brand)
              .constraintSize({ minHeight: OfficialTokens.size.touch })
              .onClick(() => {
                this.addCondition();
              })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        OfficialListRow({
          inGroup: true,
          dividerTop: true
        }) {
          Column({ space: OfficialTokens.metric.gapVp }) {
            Text('事后复核')
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .width('100%')
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.tensions, (item: Tension) => {
                this.choiceChip(`tension_actual_${item.id}`, tensionLabel(item),
                  this.actualId === item.id, () => {
                    this.actualId = item.id;
                  })
              }, (item: Tension) => item.id)
            }
            .width('100%')
            TextInput({ text: this.missReason, placeholder: '若认错了，漏掉了什么（可空）' })
              .id('tension_miss_reason')
              .fontSize(OfficialTokens.font.bodyM)
              .backgroundColor(OfficialTokens.color.secondary)
              .onChange((value: string) => {
                this.missReason = value;
              })
            Row() {
              OfficialPrimaryButton({
                label: '记下复核',
                buttonId: 'tension_review_save',
                onTap: () => {
                  this.saveReview();
                }
              })
            }
            .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
      }
    }
  }

  @Builder
  body() {
    Scroll() {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        Column() {
          OfficialSectionTitle({ title: '矛盾不可消除，只能转化' })
        }
        .width('100%')

        OfficialListRow({
          roundTop: true,
          roundBottom: true
        }) {
          Column({ space: OfficialTokens.metric.gapVp }) {
            Text(this.accuracyText())
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .width('100%')
            if (tooManyPrimary(this.primaryCount())) {
              Text(`同时有 ${this.primaryCount()} 条被标为主要。把所有矛盾都当成主要矛盾，会让精力分散。`)
                .fontSize(OfficialTokens.font.bodyS)
                .lineHeight(OfficialTokens.metric.lineNote)
                .fontColor(OfficialTokens.color.warning)
                .width('100%')
            }
            TextInput({ text: this.sideA, placeholder: '一方' })
              .id('tension_side_a')
              .fontSize(OfficialTokens.font.bodyM)
              .backgroundColor(OfficialTokens.color.secondary)
              .onChange((value: string) => {
                this.sideA = value;
              })
            TextInput({ text: this.sideB, placeholder: '另一方' })
              .id('tension_side_b')
              .fontSize(OfficialTokens.font.bodyM)
              .backgroundColor(OfficialTokens.color.secondary)
              .onChange((value: string) => {
                this.sideB = value;
              })
            Row() {
              OfficialPrimaryButton({
                label: '记下这条矛盾',
                buttonId: 'tension_create',
                onTap: () => {
                  this.createTension();
                }
              })
            }
            .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        if (this.isLoading) {
          Column() {
            OfficialSkeleton({ rowCount: 3, skeletonId: 'tension_loading' })
          }
          .width('100%')
          .padding({ top: OfficialTokens.size.gapM })
        } else if (this.tensions.length === 0) {
          NoteEmptyState({
            title: '还没有矛盾',
            hint: '写出双方，再判断当前哪一条起决定作用。',
            dashed: true
          })
        } else {
          Column() {
            OfficialSectionTitle({ title: '按决定度排序，判定权在你' })
          }
          .width('100%')

          OfficialListCard() {
            ForEach(this.scoreLimits, (line: string, index: number) => {
              OfficialListRow({
                inGroup: true,
                dividerTop: index > 0
              }) {
                Text(`· ${line}`)
                  .fontSize(OfficialTokens.font.bodyS)
                  .lineHeight(OfficialTokens.metric.lineNote)
                  .fontColor(OfficialTokens.color.textTertiary)
                  .width('100%')
              }
            }, (line: string) => line)
            ForEach(this.tensions, (item: Tension, index: number) => {
              this.tensionRow(item, index)
            }, (item: Tension) => `${item.id}_${item.rank}_${item.status}`)
          }
        }

        if (this.selected !== null) {
          Column() {
            OfficialSectionTitle({ title: '判定与复核' })
          }
          .width('100%')
        }

        this.detailCard()
      }
      .width('100%')
      .padding({
        left: OfficialTokens.size.pageStart,
        right: OfficialTokens.size.pageEnd,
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

  build() {
    AppDestination({
      route: 'tension',
      title: term('tension'),
      content: () => {
        this.body();
      }
    })
  }
}
