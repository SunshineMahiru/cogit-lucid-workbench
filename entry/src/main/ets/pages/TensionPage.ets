import { AppTheme } from '../theme/AppTheme';
import { AppDestination } from '../components/AppDestination';
import { SectionCard } from '../components/SectionCard';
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

  private rankColor(item: Tension): ResourceColor {
    return item.rank === 'primary' ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary;
  }

  private rankBackground(item: Tension): ResourceColor {
    return item.rank === 'primary' ? AppTheme.color.tint : AppTheme.color.chip;
  }

  private async createTension(): Promise<void> {
    if (this.sideA.trim().length === 0 || this.sideB.trim().length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: '先写出矛盾的双方' });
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
      this.getUIContext().getPromptAction().showToast({ message: '保存失败，请重试' });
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
      this.getUIContext().getPromptAction().showToast({ message: '判定保存失败' });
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
      this.getUIContext().getPromptAction().showToast({ message: '性质保存失败' });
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
      this.getUIContext().getPromptAction().showToast({ message: '条件保存失败' });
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
      this.getUIContext().getPromptAction().showToast({ message: '已记下条件出现，这条矛盾可能已转化' });
    } catch (error) {
      this.getUIContext().getPromptAction().showToast({ message: '记录失败' });
    }
  }

  private async saveReview(): Promise<void> {
    if (this.selected === null || this.actualId.length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: '先选出事后真正起决定作用的那一条' });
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
      this.getUIContext().getPromptAction().showToast({ message: '复核已记下' });
    } catch (error) {
      this.getUIContext().getPromptAction().showToast({ message: '复核保存失败' });
    }
  }

  private accuracyText(): string {
    if (this.accuracy.total === 0) {
      return '还没有复核记录，暂不计算识别命中率。';
    }
    return `主次识别命中 ${this.accuracy.hits}/${this.accuracy.total}` +
      `（${Math.round(this.accuracy.rate * 100)}%）`;
  }

  @Builder
  tensionRow(item: Tension) {
    Column({ space: AppTheme.spacing.s4 }) {
      Row({ space: AppTheme.spacing.s8 }) {
        Text(tensionLabel(item))
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.text)
          .layoutWeight(1)
        Text(tensionRankText(item.rank))
          .fontSize(AppTheme.font.caption)
          .fontColor(this.rankColor(item))
          .backgroundColor(this.rankBackground(item))
          .padding(AppTheme.spacing.s6)
          .borderRadius(AppTheme.radius.xs)
      }
      .width('100%')
      MetricBar({
        label: '决定度',
        ratio: this.scoreFor(item.id) / this.maxScore(),
        caption: this.scoreFor(item.id).toFixed(2)
      })
      Text(`${tensionNatureText(item.nature)} · ${tensionStatusText(item.status)}` +
        (this.isCandidate(item.id) ? ' · 决定度候选' : ''))
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
    }
    .width('100%')
    .id(`tension_row_${item.id}`)
    .padding(AppTheme.spacing.s10)
    .backgroundColor(AppTheme.color.surfaceAlt)
    .borderRadius(AppTheme.radius.sm)
    .alignItems(HorizontalAlign.Start)
    .onClick(() => {
      this.openTension(item);
    })
  }

  @Builder
  detailCard() {
    if (this.selected !== null) {
      SectionCard() {
        Column({ space: AppTheme.spacing.s8 }) {
          Text(tensionLabel(this.selected))
            .fontSize(AppTheme.font.subtitle)
            .fontColor(AppTheme.color.text)
            .width('100%')
          Text('当前起决定作用的是哪一条，由你判定')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
          Row({ space: AppTheme.spacing.s6 }) {
            Text('主要')
              .id('tension_rank_primary')
              .fontSize(AppTheme.font.caption)
              .fontColor(this.selected.rank === 'primary' ?
                AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
              .backgroundColor(this.selected.rank === 'primary' ?
                AppTheme.color.tint : AppTheme.color.chip)
              .padding(AppTheme.spacing.s8)
              .borderRadius(AppTheme.radius.sm)
              .onClick(() => {
                this.setRank('primary');
              })
            Text('次要')
              .id('tension_rank_secondary')
              .fontSize(AppTheme.font.caption)
              .fontColor(this.selected.rank === 'secondary' ?
                AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
              .backgroundColor(this.selected.rank === 'secondary' ?
                AppTheme.color.tint : AppTheme.color.chip)
              .padding(AppTheme.spacing.s8)
              .borderRadius(AppTheme.radius.sm)
              .onClick(() => {
                this.setRank('secondary');
              })
            Blank().layoutWeight(1)
            Text('对抗性')
              .id('tension_nature_toggle')
              .fontSize(AppTheme.font.caption)
              .fontColor(this.selected.nature === 'antagonistic' ?
                AppTheme.color.warning : AppTheme.color.textSecondary)
              .padding(AppTheme.spacing.s8)
              .onClick(() => {
                this.setNature(this.selected !== null && this.selected.nature === 'antagonistic' ?
                  'non_antagonistic' : 'antagonistic');
              })
          }
          .width('100%')

          TextInput({ text: this.basis, placeholder: '判定依据：为什么是这一条' })
            .id('tension_basis')
            .fontSize(AppTheme.font.caption)
            .padding(AppTheme.spacing.s8)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
            .onChange((value: string) => {
              this.basis = value;
            })

          Text('转化条件')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
          ForEach(this.conditions, (item: TensionCondition) => {
            Row({ space: AppTheme.spacing.s8 }) {
              Text(item.text)
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.text)
                .layoutWeight(1)
              Text(item.firedAt > 0 ? '已出现' : '标为出现')
                .id(`tension_fire_${item.id}`)
                .fontSize(AppTheme.font.caption)
                .fontColor(item.firedAt > 0 ? AppTheme.color.warning : AppTheme.color.primary)
                .padding(AppTheme.spacing.s8)
                .onClick(() => {
                  this.fireCondition(item);
                })
            }
            .width('100%')
          }, (item: TensionCondition) => item.id)
          TextInput({ text: this.conditionText, placeholder: '什么条件出现时，这条矛盾会转化' })
            .id('tension_condition_new')
            .fontSize(AppTheme.font.caption)
            .padding(AppTheme.spacing.s8)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
            .onChange((value: string) => {
              this.conditionText = value;
            })
          Text('添加条件')
            .id('tension_condition_add')
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.primary)
            .padding(AppTheme.spacing.s8)
            .onClick(() => {
              this.addCondition();
            })

          Text('事后复核')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.tensions, (item: Tension) => {
              Text(tensionLabel(item))
                .id(`tension_actual_${item.id}`)
                .fontSize(AppTheme.font.caption)
                .fontColor(this.actualId === item.id ?
                  AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
                .backgroundColor(this.actualId === item.id ?
                  AppTheme.color.tint : AppTheme.color.chip)
                .padding(AppTheme.spacing.s6)
                .margin({ right: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
                .borderRadius(AppTheme.radius.xs)
                .onClick(() => {
                  this.actualId = item.id;
                })
            }, (item: Tension) => item.id)
          }
          .width('100%')
          TextInput({ text: this.missReason, placeholder: '若认错了，漏掉了什么（可空）' })
            .id('tension_miss_reason')
            .fontSize(AppTheme.font.caption)
            .padding(AppTheme.spacing.s8)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
            .onChange((value: string) => {
              this.missReason = value;
            })
          Text('记下复核')
            .id('tension_review_save')
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.primary)
            .padding(AppTheme.spacing.s8)
            .onClick(() => {
              this.saveReview();
            })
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
            Text('矛盾不可消除，只能转化')
              .fontSize(AppTheme.font.bodyStrong)
              .fontColor(AppTheme.color.text)
              .width('100%')
            Text(this.accuracyText())
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
            if (tooManyPrimary(this.primaryCount())) {
              Text(`同时有 ${this.primaryCount()} 条被标为主要。把所有矛盾都当成主要矛盾，会让精力分散。`)
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.warning)
                .width('100%')
            }
            TextInput({ text: this.sideA, placeholder: '一方' })
              .id('tension_side_a')
              .fontSize(AppTheme.font.caption)
              .padding(AppTheme.spacing.s8)
              .backgroundColor(AppTheme.color.surfaceAlt)
              .borderRadius(AppTheme.radius.sm)
              .onChange((value: string) => {
                this.sideA = value;
              })
            TextInput({ text: this.sideB, placeholder: '另一方' })
              .id('tension_side_b')
              .fontSize(AppTheme.font.caption)
              .padding(AppTheme.spacing.s8)
              .backgroundColor(AppTheme.color.surfaceAlt)
              .borderRadius(AppTheme.radius.sm)
              .onChange((value: string) => {
                this.sideB = value;
              })
            Text('记下这条矛盾')
              .id('tension_create')
              .fontSize(AppTheme.font.body)
              .fontColor(AppTheme.color.primary)
              .padding(AppTheme.spacing.s10)
              .onClick(() => {
                this.createTension();
              })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        if (this.isLoading) {
          LoadingProgress().width(28).height(28).color(AppTheme.color.primary)
        } else if (this.tensions.length === 0) {
          NoteEmptyState({
            title: '还没有矛盾',
            hint: '写出双方，再判断当前哪一条起决定作用。',
            dashed: true
          })
        } else {
          SectionCard() {
            Column({ space: AppTheme.spacing.s8 }) {
              Text('按决定度排序，判定权在你')
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.textMuted)
                .width('100%')
              ForEach(this.scoreLimits, (line: string) => {
                Text(`· ${line}`)
                  .fontSize(AppTheme.font.caption)
                  .fontColor(AppTheme.color.textMuted)
                  .width('100%')
              }, (line: string) => line)
              ForEach(this.tensions, (item: Tension) => {
                this.tensionRow(item)
              }, (item: Tension) => `${item.id}_${item.rank}_${item.status}`)
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
        }

        this.detailCard()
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
      route: 'tension',
      title: '矛盾',
      content: () => {
        this.body();
      }
    })
  }
}