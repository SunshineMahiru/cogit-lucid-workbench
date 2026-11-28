import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { OfficialListCard, OfficialListRow, OfficialSectionTitle, OfficialSkeleton } from '../components/OfficialBlocks';
import { OfficialPrimaryButton } from '../components/OfficialButtons';
import { TextButton } from '../components/TextButton';
import { RunTemplateService } from '../run/RunTemplateService';
import { RUN_ENTRIES, RunEntry, RunTemplate, runEntryLabel, templateSummary } from '../model/RunTemplate';
import { TEMPLATE_CANNOT_SAY } from '../analysis/run/Templates';
import { term } from '../settings/Terms';

const STEP_LABELS: string[] = ['现场', '关系', '模型', '证据', '代价', '调节'];
const STEP_INDICES: number[] = [0, 1, 2, 3, 4, 5];
const DEPTHS: string[] = ['surface', 'deep'];
const DEPTH_LABELS: string[] = ['表层', '深层'];
const BREADTHS: string[] = ['local', 'full'];
const BREADTH_LABELS: string[] = ['局部', '全面'];
const PRECISIONS: string[] = ['estimate', 'exact'];
const PRECISION_LABELS: string[] = ['估算', '精算'];

/** Writing your own method, not picking one from a library. */
@ComponentV2
export struct RunTemplatePage {
  @Local templates: RunTemplate[] = [];
  @Local selected: RunTemplate | null = null;
  @Local isLoading: boolean = true;
  @Local newName: string = '';
  @Local budgetText: string = '';
  @Local notice: string = '';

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
      const service = await RunTemplateService.open(hostContext);
      this.templates = await service.list();
      if (this.selected !== null) {
        const current = this.templates.find((item: RunTemplate): boolean => item.id === this.selected?.id);
        this.selected = current ?? null;
      }
    } catch (error) {
      this.templates = [];
    } finally {
      this.isLoading = false;
    }
  }

  private async create(): Promise<void> {
    if (this.newName.trim().length === 0) {
      this.notice = '给这套走法起个名字。';
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await RunTemplateService.open(hostContext);
      const template = await service.create(this.newName);
      this.newName = '';
      this.notice = '';
      await this.load();
      this.selected = template;
      this.budgetText = String(Math.round(template.budgetSeconds / 60));
    } catch (error) {
      showFeedback(this.getUIContext(), '建立失败');
    }
  }

  private async save(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selected === null) {
      return;
    }
    const minutes = Number(this.budgetText.trim());
    if (this.budgetText.trim().length > 0 && !Number.isNaN(minutes)) {
      this.selected.budgetSeconds = Math.max(0, Math.round(minutes)) * 60;
    }
    try {
      const service = await RunTemplateService.open(hostContext);
      const verdict = await service.save(this.selected);
      this.notice = verdict.accepted ? '已保存。' : verdict.reason;
      if (verdict.accepted) {
        await this.load();
      }
    } catch (error) {
      showFeedback(this.getUIContext(), '保存失败');
    }
  }

  private async move(id: string, delta: number): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await RunTemplateService.open(hostContext);
      await service.move(id, delta);
      await this.load();
    } catch (error) {
      showFeedback(this.getUIContext(), '排序失败');
    }
  }

  private async remove(id: string): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await RunTemplateService.open(hostContext);
      await service.remove(id);
      if (this.selected !== null && this.selected.id === id) {
        this.selected = null;
      }
      await this.load();
    } catch (error) {
      showFeedback(this.getUIContext(), '删除失败');
    }
  }

  private toggleStep(step: number): void {
    if (this.selected === null) {
      return;
    }
    if (this.selected.steps.includes(step)) {
      this.selected.steps = this.selected.steps.filter((item: number): boolean => item !== step);
    } else {
      this.selected.steps = this.selected.steps.concat([step]);
    }
  }

  private stepOrderText(): string {
    if (this.selected === null || this.selected.steps.length === 0) {
      return '当前顺序：只有现场';
    }
    const names = this.selected.steps.map((step: number): string => STEP_LABELS[step] ?? `${step}`);
    return `当前顺序：${names.join(' → ')}`;
  }

  /** One choice chip: brand fill when chosen, grey backboard otherwise. */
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
      .margin({ right: OfficialTokens.metric.gapVp, bottom: OfficialTokens.metric.gapVp })
      .backgroundColor(chosen ? OfficialTokens.color.brand : OfficialTokens.color.secondary)
      .borderRadius(OfficialTokens.radius.button)
      .textAlign(TextAlign.Center)
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .onClick(() => {
        onPick();
      })
  }

  @Builder
  fieldLabel(label: string) {
    Text(label)
      .fontSize(OfficialTokens.font.bodyS)
      .lineHeight(OfficialTokens.metric.lineNote)
      .fontColor(OfficialTokens.color.textSecondary)
      .width('100%')
  }

  @Builder
  templateRow(item: RunTemplate, index: number) {
    OfficialListRow({
      rowId: `template_row_${item.id}`,
      inGroup: true,
      dividerTop: index > 0,
      a11yText: `${item.name}，${templateSummary(item)}`,
      onTap: () => {
        this.selected = item;
        this.budgetText = String(Math.round(item.budgetSeconds / 60));
        this.notice = '';
      }
    }) {
      Column({ space: OfficialTokens.metric.gapVp }) {
        Column({ space: OfficialTokens.metric.tightGapVp }) {
          Text(item.name)
            .fontSize(OfficialTokens.font.bodyL)
            .fontWeight(FontWeight.Medium)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textPrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
          Text(templateSummary(item))
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        Row({ space: OfficialTokens.metric.gapVp }) {
          TextButton({
            label: '上移',
            buttonId: `template_up_${item.id}`,
            muted: true,
            onTap: () => {
              this.move(item.id, -1);
            }
          })
          TextButton({
            label: '下移',
            buttonId: `template_down_${item.id}`,
            muted: true,
            onTap: () => {
              this.move(item.id, 1);
            }
          })
          Blank()
          Text('删除')
            .id(`template_remove_${item.id}`)
            .fontSize(OfficialTokens.font.bodyM)
            .fontColor(OfficialTokens.color.warning)
            .constraintSize({ minHeight: OfficialTokens.size.touch })
            .onClick(() => {
              this.remove(item.id);
            })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  createCard() {
    OfficialListRow({
      roundTop: true,
      roundBottom: true
    }) {
      Column({ space: OfficialTokens.metric.gapVp }) {
        Text('三种起手是预设，不是模具。步骤、顺序、预算与是否计时都由你定。')
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
        TextInput({ text: this.newName, placeholder: '给这套走法起个名字' })
          .id('template_name')
          .fontSize(OfficialTokens.font.bodyM)
          .backgroundColor(OfficialTokens.color.secondary)
          .onChange((value: string) => {
            this.newName = value;
          })
        Row() {
          OfficialPrimaryButton({
            label: '新建',
            buttonId: 'template_create',
            onTap: () => {
              this.create();
            }
          })
        }
        .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  editor() {
    if (this.selected !== null) {
      OfficialListCard() {
        OfficialListRow({
          inGroup: true
        }) {
          Column({ space: OfficialTokens.metric.gapVp }) {
            Text(this.selected.name)
              .fontSize(OfficialTokens.font.subtitleM)
              .fontWeight(FontWeight.Medium)
              .lineHeight(OfficialTokens.metric.lineSubtitle)
              .fontColor(OfficialTokens.color.textPrimary)
              .width('100%')
            this.fieldLabel('从哪起手')
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(RUN_ENTRIES, (value: RunEntry) => {
                this.choiceChip(`template_entry_${value}`, runEntryLabel(value),
                  this.selected?.entry === value, () => {
                    if (this.selected !== null) {
                      this.selected.entry = value;
                    }
                  })
              }, (value: RunEntry) => `${value}_${this.selected?.entry === value ? 1 : 0}`)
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
            this.fieldLabel('走哪几步，按点击顺序排列')
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(STEP_INDICES, (step: number) => {
                this.choiceChip(`template_step_${step}`, STEP_LABELS[step],
                  this.selected !== null && this.selected.steps.includes(step), () => {
                    this.toggleStep(step);
                  })
              }, (step: number) =>
                `${step}_${this.selected !== null && this.selected.steps.includes(step) ? 1 : 0}`)
            }
            .width('100%')
            Text(this.stepOrderText())
              .id('template_step_order')
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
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
            this.fieldLabel('深度')
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(DEPTHS, (value: string) => {
                this.choiceChip(`template_depth_${value}`, DEPTH_LABELS[DEPTHS.indexOf(value)],
                  this.selected?.depth === value, () => {
                    if (this.selected !== null) {
                      this.selected.depth = value as 'surface' | 'deep';
                    }
                  })
              }, (value: string) => `${value}_${this.selected?.depth === value ? 1 : 0}`)
            }
            .width('100%')
            this.fieldLabel('广度')
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(BREADTHS, (value: string) => {
                this.choiceChip(`template_breadth_${value}`, BREADTH_LABELS[BREADTHS.indexOf(value)],
                  this.selected?.breadth === value, () => {
                    if (this.selected !== null) {
                      this.selected.breadth = value as 'local' | 'full';
                    }
                  })
              }, (value: string) => `${value}_${this.selected?.breadth === value ? 1 : 0}`)
            }
            .width('100%')
            this.fieldLabel('精度')
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(PRECISIONS, (value: string) => {
                this.choiceChip(`template_precision_${value}`, PRECISION_LABELS[PRECISIONS.indexOf(value)],
                  this.selected?.precision === value, () => {
                    if (this.selected !== null) {
                      this.selected.precision = value as 'estimate' | 'exact';
                    }
                  })
              }, (value: string) => `${value}_${this.selected?.precision === value ? 1 : 0}`)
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
            this.fieldLabel('预算与计时')
            TextInput({ text: this.budgetText, placeholder: '预算分钟数（0 表示不限时）' })
              .id('template_budget')
              .type(InputType.Number)
              .fontSize(OfficialTokens.font.bodyM)
              .backgroundColor(OfficialTokens.color.secondary)
              .onChange((value: string) => {
                this.budgetText = value;
              })
            Flex({ wrap: FlexWrap.Wrap }) {
              this.choiceChip('template_timer', this.selected.showTimer ? '显示计时' : '不显示计时',
                this.selected.showTimer, () => {
                  if (this.selected !== null) {
                    this.selected.showTimer = !this.selected.showTimer;
                  }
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
            Row() {
              OfficialPrimaryButton({
                label: '保存这套走法',
                buttonId: 'template_save',
                onTap: () => {
                  this.save();
                }
              })
            }
            .width('100%')
            if (this.notice.length > 0) {
              Text(this.notice)
                .id('template_notice')
                .fontSize(OfficialTokens.font.bodyS)
                .lineHeight(OfficialTokens.metric.lineNote)
                .fontColor(OfficialTokens.color.warning)
                .width('100%')
            }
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
          OfficialSectionTitle({ title: '写自己的方法' })
        }
        .width('100%')

        this.createCard()

        Column() {
          OfficialSectionTitle({ title: '我的走法' })
        }
        .width('100%')

        if (this.isLoading) {
          Column() {
            OfficialSkeleton({ rowCount: 3, skeletonId: 'template_loading' })
          }
          .width('100%')
          .padding({ top: OfficialTokens.size.gapM })
          .alignItems(HorizontalAlign.Start)
        } else if (this.templates.length === 0) {
          NoteEmptyState({
            title: '还没有自己的走法',
            hint: '先起个名字，再选走哪几步。只写现场也成立。',
            dashed: true
          })
        } else {
          OfficialListCard() {
            ForEach(this.templates, (item: RunTemplate, index: number) => {
              this.templateRow(item, index)
            }, (item: RunTemplate) => `${item.id}_${item.sortOrder}_${item.steps.length}`)
          }
        }

        if (this.selected !== null) {
          Column() {
            OfficialSectionTitle({ title: '这套走法' })
          }
          .width('100%')
        }

        this.editor()

        Column() {
          OfficialSectionTitle({ title: `这套走法属于${term('run')}` })
        }
        .width('100%')

        OfficialListCard() {
          ForEach(TEMPLATE_CANNOT_SAY, (line: string, index: number) => {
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
        }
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
      route: 'run_template',
      title: '我的走法',
      content: () => {
        this.body();
      }
    })
  }
}
