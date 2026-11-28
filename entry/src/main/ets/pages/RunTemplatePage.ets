import { AppTheme } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { OfficialListRow } from '../components/OfficialBlocks';
import { SectionCard } from '../components/SectionCard';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { ChoiceChip } from '../components/ChoiceChip';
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

  @Builder
  editor() {
    if (this.selected !== null) {
      SectionCard() {
        Column({ space: AppTheme.spacing.s8 }) {
          Text(this.selected.name)
            .fontSize(AppTheme.font.subtitle)
            .fontColor(AppTheme.color.text)
            .width('100%')
          Text('从哪起手')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(RUN_ENTRIES, (value: RunEntry) => {
              ChoiceChip({
                label: runEntryLabel(value),
                chipId: `template_entry_${value}`,
                selected: this.selected?.entry === value,
                onTap: () => {
                  if (this.selected !== null) {
                    this.selected.entry = value;
                  }
                }
              })
            }, (value: RunEntry) => `${value}_${this.selected?.entry === value ? 1 : 0}`)
          }
          .width('100%')
          Text('走哪几步，按点击顺序排列')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(STEP_INDICES, (step: number) => {
              ChoiceChip({
                label: STEP_LABELS[step],
                chipId: `template_step_${step}`,
                selected: this.selected !== null && this.selected.steps.includes(step),
                onTap: () => {
                  this.toggleStep(step);
                }
              })
            }, (step: number) =>
              `${step}_${this.selected !== null && this.selected.steps.includes(step) ? 1 : 0}`)
          }
          .width('100%')
          Text(this.stepOrderText())
            .id('template_step_order')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
            .width('100%')
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(DEPTHS, (value: string) => {
              ChoiceChip({
                label: DEPTH_LABELS[DEPTHS.indexOf(value)],
                chipId: `template_depth_${value}`,
                selected: this.selected?.depth === value,
                onTap: () => {
                  if (this.selected !== null) {
                    this.selected.depth = value as 'surface' | 'deep';
                  }
                }
              })
            }, (value: string) => `${value}_${this.selected?.depth === value ? 1 : 0}`)
          }
          .width('100%')
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(BREADTHS, (value: string) => {
              ChoiceChip({
                label: BREADTH_LABELS[BREADTHS.indexOf(value)],
                chipId: `template_breadth_${value}`,
                selected: this.selected?.breadth === value,
                onTap: () => {
                  if (this.selected !== null) {
                    this.selected.breadth = value as 'local' | 'full';
                  }
                }
              })
            }, (value: string) => `${value}_${this.selected?.breadth === value ? 1 : 0}`)
          }
          .width('100%')
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(PRECISIONS, (value: string) => {
              ChoiceChip({
                label: PRECISION_LABELS[PRECISIONS.indexOf(value)],
                chipId: `template_precision_${value}`,
                selected: this.selected?.precision === value,
                onTap: () => {
                  if (this.selected !== null) {
                    this.selected.precision = value as 'estimate' | 'exact';
                  }
                }
              })
            }, (value: string) => `${value}_${this.selected?.precision === value ? 1 : 0}`)
          }
          .width('100%')
          TextInput({ text: this.budgetText, placeholder: '预算分钟数（0 表示不限时）' })
            .id('template_budget')
            .fontSize(AppTheme.font.caption)
            .padding(AppTheme.spacing.s8)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
            .onChange((value: string) => {
              this.budgetText = value;
            })
          ChoiceChip({
            label: this.selected.showTimer ? '显示计时' : '不显示计时',
            chipId: 'template_timer',
            selected: this.selected.showTimer,
            onTap: () => {
              if (this.selected !== null) {
                this.selected.showTimer = !this.selected.showTimer;
              }
            }
          })
          TextButton({
            label: '保存这套走法',
            buttonId: 'template_save',
            emphasized: true,
            onTap: () => {
              this.save();
            }
          })
          if (this.notice.length > 0) {
            Text(this.notice)
              .id('template_notice')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.warning)
              .width('100%')
          }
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
            Text('写自己的方法')
              .fontSize(AppTheme.font.bodyStrong)
              .fontColor(AppTheme.color.text)
              .width('100%')
            TextInput({ text: this.newName, placeholder: '给这套走法起个名字' })
              .id('template_name')
              .fontSize(AppTheme.font.caption)
              .padding(AppTheme.spacing.s8)
              .backgroundColor(AppTheme.color.surfaceAlt)
              .borderRadius(AppTheme.radius.sm)
              .onChange((value: string) => {
                this.newName = value;
              })
            TextButton({
              label: '新建',
              buttonId: 'template_create',
              emphasized: true,
              onTap: () => {
                this.create();
              }
            })
            Text('三种起手是预设，不是模具。步骤、顺序、预算与是否计时都由你定。')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        if (this.isLoading) {
          LoadingProgress().width(OfficialTokens.size.tabIcon).height(OfficialTokens.size.tabIcon).color(AppTheme.color.primary)
        } else if (this.templates.length === 0) {
          NoteEmptyState({
            title: '还没有自己的走法',
            hint: '先起个名字，再选走哪几步。只写现场也成立。',
            dashed: true
          })
        } else {
          Column({ space: OfficialTokens.metric.gapMVp }) {
            ForEach(this.templates, (item: RunTemplate) => {
              OfficialListRow({
                rowId: `template_row_${item.id}`,
                roundTop: true,
                roundBottom: true,
                a11yText: `${item.name}，${templateSummary(item)}`,
                onTap: () => {
                  this.selected = item;
                  this.budgetText = String(Math.round(item.budgetSeconds / 60));
                  this.notice = '';
                }
              }) {
                Column({ space: AppTheme.spacing.s4 }) {
                  Text(item.name)
                    .fontSize(AppTheme.font.bodyStrong)
                    .fontColor(AppTheme.color.text)
                    .width('100%')
                  Text(templateSummary(item))
                    .fontSize(AppTheme.font.caption)
                    .fontColor(AppTheme.color.textMuted)
                    .width('100%')
                  Row({ space: AppTheme.spacing.s6 }) {
                    ChoiceChip({
                      label: '上移',
                      chipId: `template_up_${item.id}`,
                      onTap: () => {
                        this.move(item.id, -1);
                      }
                    })
                    ChoiceChip({
                      label: '下移',
                      chipId: `template_down_${item.id}`,
                      onTap: () => {
                        this.move(item.id, 1);
                      }
                    })
                    ChoiceChip({
                      label: '删除',
                      chipId: `template_remove_${item.id}`,
                      onTap: () => {
                        this.remove(item.id);
                      }
                    })
                  }
                  .width('100%')
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }
            }, (item: RunTemplate) => `${item.id}_${item.sortOrder}_${item.steps.length}`)
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        this.editor()

        SectionCard() {
          Column({ space: AppTheme.spacing.s6 }) {
            Text(`这套走法属于${term('run')}`)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textSecondary)
              .width('100%')
            ForEach(TEMPLATE_CANNOT_SAY, (line: string) => {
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
      route: 'run_template',
      title: '我的走法',
      content: () => {
        this.body();
      }
    })
  }
}