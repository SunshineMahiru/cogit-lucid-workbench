import { AppTheme } from '../theme/AppTheme';
import { AppDestination } from '../components/AppDestination';
import { SectionCard } from '../components/SectionCard';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { BottomLineEditor } from '../components/BottomLineEditor';
import { TranslationSection } from '../components/TranslationSection';
import { ActService } from '../act/ActService';
import {
  ACT_SITUATIONS,
  Act,
  ActOutcome,
  ActSituation,
  BottomLine,
  BottomLineKey,
  BottomLineVerdict,
  POSTURES,
  Posture,
  needsFullChecks,
  postureLabel,
  situationLabel
} from '../model/Act';
import { PostureOutcome, PostureReport } from '../analysis/act/Posture';

const WEIGHT_KEYS: string[] = ['efficiency', 'meaning', 'sincerity', 'strategy', 'self', 'other'];
const WEIGHT_LABELS: string[] = ['效率', '意义', '真诚', '策略', '自己', '他者'];
const OUTCOMES: ActOutcome[] = ['better', 'as_expected', 'worse'];
const OUTCOME_LABELS: string[] = ['比预期好', '与预期一致', '比预期差'];
const BEARERS: string[] = ['me', 'other', 'both', 'unclear'];
const BEARER_LABELS: string[] = ['我承担', '对方承担', '共同承担', '尚不清楚'];
const MOTIVATIONS: string[] = ['autonomous', 'external', 'internal_command', 'unclear'];
const MOTIVATION_LABELS: string[] = ['自主', '外部要求', '内部命令', '暂不判断'];

function outcomeLabel(value: ActOutcome): string {
  const index = OUTCOMES.indexOf(value);
  return index < 0 ? OUTCOME_LABELS[1] : OUTCOME_LABELS[index];
}

/** One act with its weights, five lines, paired consequences and two-column copy. */
@ComponentV2
export struct ActPage {
  @Local acts: Act[] = [];
  @Local selected: Act | null = null;
  @Local report: PostureReport | null = null;
  @Local isLoading: boolean = true;
  @Local newSituation: ActSituation = 'task';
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
      const service = await ActService.open(hostContext);
      this.acts = await service.list();
      this.report = await service.postureReport();
      if (this.selected !== null) {
        const current = await service.find(this.selected.id);
        this.selected = current;
      }
    } catch (error) {
      this.acts = [];
    } finally {
      this.isLoading = false;
    }
  }

  private async create(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await ActService.open(hostContext);
      const act = await service.create(this.newSituation);
      await this.load();
      this.selected = act;
      this.notice = '';
    } catch (error) {
      this.getUIContext().getPromptAction().showToast({ message: '建立行动失败' });
    }
  }

  private async save(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selected === null) {
      return;
    }
    try {
      const service = await ActService.open(hostContext);
      const verdict = await service.save(this.selected);
      this.notice = verdict.accepted ? '已保存。' : verdict.reason;
      if (verdict.accepted) {
        await this.load();
      }
    } catch (error) {
      this.getUIContext().getPromptAction().showToast({ message: '保存失败' });
    }
  }

  private weightValue(key: string): number {
    if (this.selected === null) {
      return 2;
    }
    const weights = this.selected.weights;
    if (key === 'efficiency') {
      return weights.efficiency;
    }
    if (key === 'meaning') {
      return weights.meaning;
    }
    if (key === 'sincerity') {
      return weights.sincerity;
    }
    if (key === 'strategy') {
      return weights.strategy;
    }
    if (key === 'self') {
      return weights.self;
    }
    return weights.other;
  }

  private setWeight(key: string, raw: string): void {
    if (this.selected === null) {
      return;
    }
    const parsed = Number(raw.trim());
    const value = raw.trim().length === 0 || Number.isNaN(parsed) ?
      0 : Math.min(4, Math.max(0, Math.round(parsed)));
    const weights = this.selected.weights;
    if (key === 'efficiency') {
      weights.efficiency = value;
    } else if (key === 'meaning') {
      weights.meaning = value;
    } else if (key === 'sincerity') {
      weights.sincerity = value;
    } else if (key === 'strategy') {
      weights.strategy = value;
    } else if (key === 'self') {
      weights.self = value;
    } else {
      weights.other = value;
    }
  }

  private setVerdict(key: BottomLineKey, verdict: BottomLineVerdict): void {
    if (this.selected === null) {
      return;
    }
    const line = this.selected.bottomLines.find((item: BottomLine): boolean => item.key === key);
    if (line !== undefined) {
      line.verdict = verdict;
    }
    this.notice = '';
  }

  private setNote(key: BottomLineKey, note: string): void {
    if (this.selected === null) {
      return;
    }
    const line = this.selected.bottomLines.find((item: BottomLine): boolean => item.key === key);
    if (line !== undefined) {
      line.note = note;
    }
  }

  private actSummary(act: Act): string {
    const consequence = act.actualConsequence.length === 0 ? '还没有实际后果' :
      (act.outcome === null ? '有后果，未判定' : outcomeLabel(act.outcome));
    return `${situationLabel(act.situation)} · ${postureLabel(act.posture)} · ${consequence}`;
  }

  private rowText(row: PostureOutcome): string {
    return `${situationLabel(row.situation)} · ${postureLabel(row.posture)}：` +
      `${row.samples} 次，好 ${row.better}、一致 ${row.asExpected}、差 ${row.worse}`;
  }

  private chipColor(active: boolean): ResourceColor {
    return active ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary;
  }

  private chipBackground(active: boolean): ResourceColor {
    return active ? AppTheme.color.tint : AppTheme.color.chip;
  }

  @Builder
  weightsBlock() {
    if (this.selected !== null) {
      Text('六项权重（0–4）')
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
      ForEach(WEIGHT_KEYS, (key: string) => {
        Row({ space: AppTheme.spacing.s8 }) {
          Text(WEIGHT_LABELS[WEIGHT_KEYS.indexOf(key)])
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
            .layoutWeight(1)
          TextInput({ text: `${this.weightValue(key)}` })
            .id(`act_weight_${key}`)
            .fontSize(AppTheme.font.caption)
            .width(72)
            .padding(AppTheme.spacing.s6)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
            .onChange((value: string) => {
              this.setWeight(key, value);
            })
        }
        .width('100%')
      }, (key: string) => `${key}_${this.weightValue(key)}`)
      TextInput({ text: this.selected.weightReason, placeholder: '这样分配的理由（权重不等时必填）' })
        .id('act_weight_reason')
        .fontSize(AppTheme.font.caption)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.weightReason = value;
          }
        })
    }
  }

  @Builder
  postureBlock() {
    if (this.selected !== null) {
      Text('姿态与承担者')
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(POSTURES, (value: Posture) => {
          Text(postureLabel(value))
            .id(`act_posture_${value}`)
            .fontSize(AppTheme.font.caption)
            .fontColor(this.chipColor(this.selected?.posture === value))
            .backgroundColor(this.chipBackground(this.selected?.posture === value))
            .padding(AppTheme.spacing.s8)
            .margin({ right: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
            .borderRadius(AppTheme.radius.sm)
            .onClick(() => {
              if (this.selected !== null) {
                this.selected.posture = value;
              }
            })
        }, (value: Posture) => `${value}_${this.selected?.posture === value ? 1 : 0}`)
      }
      .width('100%')
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(BEARERS, (value: string) => {
          Text(BEARER_LABELS[BEARERS.indexOf(value)])
            .id(`act_bearer_${value}`)
            .fontSize(AppTheme.font.caption)
            .fontColor(this.chipColor(this.selected?.bearer === value))
            .backgroundColor(this.chipBackground(this.selected?.bearer === value))
            .padding(AppTheme.spacing.s8)
            .margin({ right: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
            .borderRadius(AppTheme.radius.sm)
            .onClick(() => {
              if (this.selected !== null) {
                this.selected.bearer = value as 'me' | 'other' | 'both' | 'unclear';
              }
            })
        }, (value: string) => `${value}_${this.selected?.bearer === value ? 1 : 0}`)
      }
      .width('100%')
      Text('动机')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(MOTIVATIONS, (value: string) => {
          Text(MOTIVATION_LABELS[MOTIVATIONS.indexOf(value)])
            .id(`act_motivation_${value}`)
            .fontSize(AppTheme.font.caption)
            .fontColor(this.chipColor(this.selected?.motivation === value))
            .backgroundColor(this.chipBackground(this.selected?.motivation === value))
            .padding(AppTheme.spacing.s8)
            .margin({ right: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
            .borderRadius(AppTheme.radius.sm)
            .onClick(() => {
              if (this.selected !== null) {
                this.selected.motivation = value as 'autonomous' | 'external' | 'internal_command' | 'unclear';
              }
            })
        }, (value: string) => `${value}_${this.selected?.motivation === value ? 1 : 0}`)
      }
      .width('100%')
      Text(this.selected.publicFacing ? '面向公开：是' : '面向公开：否')
        .id('act_public_facing')
        .fontSize(AppTheme.font.caption)
        .fontColor(this.chipColor(this.selected.publicFacing))
        .backgroundColor(this.chipBackground(this.selected.publicFacing))
        .padding(AppTheme.spacing.s8)
        .borderRadius(AppTheme.radius.sm)
        .onClick(() => {
          if (this.selected !== null) {
            this.selected.publicFacing = !this.selected.publicFacing;
          }
        })
    }
  }

  @Builder
  consequenceBlock() {
    if (this.selected !== null) {
      Text('谁在何时做什么')
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
      TextInput({ text: this.selected.whoWhatWhen, placeholder: '谁在何时做什么' })
        .id('act_who_what_when')
        .fontSize(AppTheme.font.caption)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.whoWhatWhen = value;
          }
        })
      TextInput({ text: this.selected.resolutionEvidence, placeholder: '问题确已解决的证据' })
        .id('act_resolution_evidence')
        .fontSize(AppTheme.font.caption)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.resolutionEvidence = value;
          }
        })
      TextArea({ text: this.selected.expectedConsequence, placeholder: '预期后果' })
        .id('act_expected')
        .fontSize(AppTheme.font.caption)
        .height(72)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.expectedConsequence = value;
          }
        })
      TextArea({ text: this.selected.actualConsequence, placeholder: '实际后果' })
        .id('act_actual')
        .fontSize(AppTheme.font.caption)
        .height(72)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.actualConsequence = value;
          }
        })
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(OUTCOMES, (value: ActOutcome) => {
          Text(outcomeLabel(value))
            .id(`act_outcome_${value}`)
            .fontSize(AppTheme.font.caption)
            .fontColor(this.chipColor(this.selected?.outcome === value))
            .backgroundColor(this.chipBackground(this.selected?.outcome === value))
            .padding(AppTheme.spacing.s8)
            .margin({ right: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
            .borderRadius(AppTheme.radius.sm)
            .onClick(() => {
              if (this.selected !== null) {
                this.selected.outcome = value;
              }
            })
        }, (value: ActOutcome) => `${value}_${this.selected?.outcome === value ? 1 : 0}`)
      }
      .width('100%')
      Text('实际后果与判定成对保存；只有两者都有的行动才进入姿态统计。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
    }
  }

  @Builder
  journalBlock() {
    if (this.selected !== null) {
      Text('决策时留下的四项')
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
      TextInput({ text: this.selected.rejectedAlternatives, placeholder: '认真考虑过什么，为什么否决' })
        .id('act_rejected')
        .fontSize(AppTheme.font.caption)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.rejectedAlternatives = value;
          }
        })
      TextInput({ text: this.selected.outcomeRange, placeholder: '结果区间' })
        .id('act_outcome_range')
        .fontSize(AppTheme.font.caption)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.outcomeRange = value;
          }
        })
      TextInput({ text: this.selected.worstCaseAcceptable, placeholder: '最坏情形可否接受' })
        .id('act_worst_case')
        .fontSize(AppTheme.font.caption)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.worstCaseAcceptable = value;
          }
        })
      TextInput({ text: this.selected.opportunityCost, placeholder: '机会成本' })
        .id('act_opportunity_cost')
        .fontSize(AppTheme.font.caption)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.opportunityCost = value;
          }
        })
    }
  }

  @Builder
  reportCard() {
    if (this.report !== null) {
      SectionCard() {
        Column({ space: AppTheme.spacing.s8 }) {
          Text('策略实验')
            .fontSize(AppTheme.font.bodyStrong)
            .fontColor(AppTheme.color.text)
            .width('100%')
          if (this.report.rows.length === 0) {
            Text('还没有成对保存的后果，统计留空。')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
          } else {
            ForEach(this.report.rows, (row: PostureOutcome) => {
              Text(this.rowText(row))
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.textSecondary)
                .width('100%')
            }, (row: PostureOutcome) => `${row.situation}_${row.posture}_${row.samples}`)
          }
          Text(`排除 ${this.report.excluded} 条。`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
          ForEach(this.report.excludeReasons, (line: string) => {
            Text(`· ${line}`)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
          }, (line: string) => line)
          ForEach(this.report.cannotSay, (line: string) => {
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
  body() {
    Scroll() {
      Column({ space: AppTheme.spacing.s12 }) {
        SectionCard() {
          Column({ space: AppTheme.spacing.s8 }) {
            Text('记一次行动')
              .fontSize(AppTheme.font.bodyStrong)
              .fontColor(AppTheme.color.text)
              .width('100%')
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(ACT_SITUATIONS, (value: ActSituation) => {
                Text(situationLabel(value))
                  .id(`act_situation_${value}`)
                  .fontSize(AppTheme.font.caption)
                  .fontColor(this.chipColor(this.newSituation === value))
                  .backgroundColor(this.chipBackground(this.newSituation === value))
                  .padding(AppTheme.spacing.s8)
                  .margin({ right: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
                  .borderRadius(AppTheme.radius.sm)
                  .onClick(() => {
                    this.newSituation = value;
                  })
              }, (value: ActSituation) => `${value}_${this.newSituation === value ? 1 : 0}`)
            }
            .width('100%')
            Text('建立')
              .id('act_create')
              .fontSize(AppTheme.font.body)
              .fontColor(AppTheme.color.primary)
              .padding(AppTheme.spacing.s10)
              .onClick(() => {
                this.create();
              })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        if (this.isLoading) {
          LoadingProgress().width(28).height(28).color(AppTheme.color.primary)
        } else if (this.acts.length === 0) {
          NoteEmptyState({
            title: '还没有行动',
            hint: '一次带预算的行动，配上权重、底线与成对的后果。',
            dashed: true
          })
        } else {
          SectionCard() {
            Column({ space: AppTheme.spacing.s8 }) {
              ForEach(this.acts, (item: Act) => {
                Column({ space: AppTheme.spacing.s2 }) {
                  Text(item.whoWhatWhen.length === 0 ? '未写谁在何时做什么' : item.whoWhatWhen)
                    .fontSize(AppTheme.font.bodyStrong)
                    .fontColor(AppTheme.color.text)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .width('100%')
                  Text(this.actSummary(item))
                    .fontSize(AppTheme.font.caption)
                    .fontColor(AppTheme.color.textMuted)
                    .width('100%')
                }
                .id(`act_row_${item.id}`)
                .width('100%')
                .alignItems(HorizontalAlign.Start)
                .padding(AppTheme.spacing.s10)
                .backgroundColor(AppTheme.color.surfaceAlt)
                .borderRadius(AppTheme.radius.sm)
                .onClick(() => {
                  this.selected = item;
                  this.notice = '';
                })
              }, (item: Act) => `${item.id}_${item.posture}_${item.outcome ?? ''}`)
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
        }

        if (this.selected !== null) {
          SectionCard() {
            Column({ space: AppTheme.spacing.s8 }) {
              this.weightsBlock()
              BottomLineEditor({
                lines: this.selected.bottomLines,
                required: needsFullChecks(this.selected),
                onVerdict: (key: BottomLineKey, verdict: BottomLineVerdict) => {
                  this.setVerdict(key, verdict);
                },
                onNote: (key: BottomLineKey, note: string) => {
                  this.setNote(key, note);
                }
              })
              this.postureBlock()
              this.consequenceBlock()
              this.journalBlock()
              Text('保存行动')
                .id('act_save')
                .fontSize(AppTheme.font.body)
                .fontColor(AppTheme.color.primary)
                .padding(AppTheme.spacing.s10)
                .onClick(() => {
                  this.save();
                })
              if (this.notice.length > 0) {
                Text(this.notice)
                  .id('act_notice')
                  .fontSize(AppTheme.font.caption)
                  .fontColor(AppTheme.color.warning)
                  .width('100%')
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
          TranslationSection({ actId: this.selected.id, act: this.selected })
        }

        this.reportCard()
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
      route: 'act',
      title: '行动与表达',
      content: () => {
        this.body();
      }
    })
  }
}