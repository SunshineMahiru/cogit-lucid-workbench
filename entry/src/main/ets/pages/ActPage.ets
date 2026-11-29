import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard, OfficialListRow, OfficialSectionTitle, OfficialSkeleton } from '../components/OfficialBlocks';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { BottomLineEditor } from '../components/BottomLineEditor';
import { ChoiceChip } from '../components/ChoiceChip';
import { TextButton } from '../components/TextButton';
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
import { beneficiaryWarning } from '../analysis/act/BottomLines';
import { term } from '../settings/Terms';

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
      showFeedback(this.getUIContext(), '建立行动失败');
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
      showFeedback(this.getUIContext(), '保存失败');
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

  @Builder
  fieldLabel(label: string) {
    Text(label)
      .fontSize(OfficialTokens.font.bodyS)
      .lineHeight(OfficialTokens.metric.lineNote)
      .fontColor(OfficialTokens.color.textSecondary)
      .width('100%')
  }

  @Builder
  hintLine(hint: string) {
    Text(hint)
      .fontSize(OfficialTokens.font.bodyS)
      .lineHeight(OfficialTokens.metric.lineNote)
      .fontColor(OfficialTokens.color.textTertiary)
      .width('100%')
  }

  @Builder
  weightsBlock() {
    if (this.selected !== null) {
      this.fieldLabel('六项权重（0–4）')
      ForEach(WEIGHT_KEYS, (key: string) => {
        Row({ space: OfficialTokens.metric.gapVp }) {
          Text(WEIGHT_LABELS[WEIGHT_KEYS.indexOf(key)])
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textSecondary)
            .layoutWeight(1)
          TextInput({ text: `${this.weightValue(key)}` })
            .id(`act_weight_${key}`)
            .type(InputType.Number)
            .fontSize(OfficialTokens.font.bodyM)
            .width(OfficialTokens.metric.timeColumnVp)
            .backgroundColor(OfficialTokens.color.secondary)
            .onChange((value: string) => {
              this.setWeight(key, value);
            })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }, (key: string) => `${key}_${this.weightValue(key)}`)
      TextInput({ text: this.selected.weightReason, placeholder: '这样分配的理由（权重不等时必填）' })
        .id('act_weight_reason')
        .fontSize(OfficialTokens.font.bodyM)
        .backgroundColor(OfficialTokens.color.secondary)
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
      this.fieldLabel('姿态与承担者')
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(POSTURES, (value: Posture) => {
          ChoiceChip({
            label: postureLabel(value),
            chipId: `act_posture_${value}`,
            selected: this.selected?.posture === value,
            onTap: () => {
              if (this.selected !== null) {
                this.selected.posture = value;
              }
            }
          })
        }, (value: Posture) => `${value}_${this.selected?.posture === value ? 1 : 0}`)
      }
      .width('100%')
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(BEARERS, (value: string) => {
          ChoiceChip({
            label: BEARER_LABELS[BEARERS.indexOf(value)],
            chipId: `act_bearer_${value}`,
            selected: this.selected?.bearer === value,
            onTap: () => {
              if (this.selected !== null) {
                this.selected.bearer = value as 'me' | 'other' | 'both' | 'unclear';
              }
            }
          })
        }, (value: string) => `${value}_${this.selected?.bearer === value ? 1 : 0}`)
      }
      .width('100%')
      TextInput({ text: this.selected.beneficiary, placeholder: '这件事服务谁（涉及他者或公开时必填）' })
        .id('act_beneficiary')
        .fontSize(OfficialTokens.font.bodyM)
        .backgroundColor(OfficialTokens.color.secondary)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.beneficiary = value;
          }
        })
      if (beneficiaryWarning(this.selected).length > 0) {
        Text(beneficiaryWarning(this.selected))
          .id('act_beneficiary_warning')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.warning)
          .width('100%')
      }
      this.fieldLabel('动机')
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(MOTIVATIONS, (value: string) => {
          ChoiceChip({
            label: MOTIVATION_LABELS[MOTIVATIONS.indexOf(value)],
            chipId: `act_motivation_${value}`,
            selected: this.selected?.motivation === value,
            onTap: () => {
              if (this.selected !== null) {
                this.selected.motivation = value as 'autonomous' | 'external' | 'internal_command' | 'unclear';
              }
            }
          })
        }, (value: string) => `${value}_${this.selected?.motivation === value ? 1 : 0}`)
      }
      .width('100%')
      Row() {
        ChoiceChip({
          label: this.selected.publicFacing ? '面向公开：是' : '面向公开：否',
          chipId: 'act_public_facing',
          selected: this.selected.publicFacing,
          onTap: () => {
            if (this.selected !== null) {
              this.selected.publicFacing = !this.selected.publicFacing;
            }
          }
        })
        Blank()
      }
      .width('100%')
    }
  }

  @Builder
  consequenceBlock() {
    if (this.selected !== null) {
      this.fieldLabel('谁在何时做什么')
      TextInput({ text: this.selected.whoWhatWhen, placeholder: '谁在何时做什么' })
        .id('act_who_what_when')
        .fontSize(OfficialTokens.font.bodyM)
        .backgroundColor(OfficialTokens.color.secondary)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.whoWhatWhen = value;
          }
        })
      TextInput({ text: this.selected.resolutionEvidence, placeholder: '问题确已解决的证据' })
        .id('act_resolution_evidence')
        .fontSize(OfficialTokens.font.bodyM)
        .backgroundColor(OfficialTokens.color.secondary)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.resolutionEvidence = value;
          }
        })
      TextArea({ text: this.selected.expectedConsequence, placeholder: '预期后果' })
        .id('act_expected')
        .fontSize(OfficialTokens.font.bodyM)
        .height(OfficialTokens.metric.lineBody * 4 - OfficialTokens.metric.gapLVp)
        .backgroundColor(OfficialTokens.color.secondary)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.expectedConsequence = value;
          }
        })
      TextArea({ text: this.selected.actualConsequence, placeholder: '实际后果' })
        .id('act_actual')
        .fontSize(OfficialTokens.font.bodyM)
        .height(OfficialTokens.metric.lineBody * 4 - OfficialTokens.metric.gapLVp)
        .backgroundColor(OfficialTokens.color.secondary)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.actualConsequence = value;
          }
        })
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(OUTCOMES, (value: ActOutcome) => {
          ChoiceChip({
            label: outcomeLabel(value),
            chipId: `act_outcome_${value}`,
            selected: this.selected?.outcome === value,
            onTap: () => {
              if (this.selected !== null) {
                this.selected.outcome = value;
              }
            }
          })
        }, (value: ActOutcome) => `${value}_${this.selected?.outcome === value ? 1 : 0}`)
      }
      .width('100%')
      this.hintLine('实际后果与判定成对保存；只有两者都有的行动才进入姿态统计。')
    }
  }

  @Builder
  journalBlock() {
    if (this.selected !== null) {
      this.fieldLabel('决策时留下的四项')
      TextInput({ text: this.selected.rejectedAlternatives, placeholder: '认真考虑过什么，为什么否决' })
        .id('act_rejected')
        .fontSize(OfficialTokens.font.bodyM)
        .backgroundColor(OfficialTokens.color.secondary)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.rejectedAlternatives = value;
          }
        })
      TextInput({ text: this.selected.outcomeRange, placeholder: '结果区间' })
        .id('act_outcome_range')
        .fontSize(OfficialTokens.font.bodyM)
        .backgroundColor(OfficialTokens.color.secondary)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.outcomeRange = value;
          }
        })
      TextInput({ text: this.selected.worstCaseAcceptable, placeholder: '最坏情形可否接受' })
        .id('act_worst_case')
        .fontSize(OfficialTokens.font.bodyM)
        .backgroundColor(OfficialTokens.color.secondary)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.worstCaseAcceptable = value;
          }
        })
      TextInput({ text: this.selected.opportunityCost, placeholder: '机会成本' })
        .id('act_opportunity_cost')
        .fontSize(OfficialTokens.font.bodyM)
        .backgroundColor(OfficialTokens.color.secondary)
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
      Column() {
        OfficialSectionTitle({ title: '策略实验' })
      }
      .width('100%')

      OfficialListCard() {
        if (this.report.rows.length === 0) {
          OfficialListRow({
            inGroup: true
          }) {
            Text('还没有成对保存的后果，统计留空。')
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .width('100%')
          }
        } else {
          ForEach(this.report.rows, (row: PostureOutcome, index: number) => {
            OfficialListRow({
              inGroup: true,
              dividerTop: index > 0
            }) {
              Text(this.rowText(row))
                .fontSize(OfficialTokens.font.bodyL)
                .lineHeight(OfficialTokens.metric.lineBody)
                .fontColor(OfficialTokens.color.textPrimary)
                .width('100%')
            }
          }, (row: PostureOutcome) => `${row.situation}_${row.posture}_${row.samples}`)
        }

        OfficialListRow({
          inGroup: true,
          dividerTop: true
        }) {
          Text(`排除 ${this.report.excluded} 条。`)
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textTertiary)
            .width('100%')
        }

        ForEach(this.report.excludeReasons, (line: string) => {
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

        ForEach(this.report.cannotSay, (line: string) => {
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
      }
    }
  }

  @Builder
  body() {
    Scroll() {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        Column() {
          OfficialSectionTitle({ title: '记一次行动' })
        }
        .width('100%')

        OfficialListRow({
          roundTop: true,
          roundBottom: true
        }) {
          Column({ space: OfficialTokens.metric.gapVp }) {
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(ACT_SITUATIONS, (value: ActSituation) => {
                ChoiceChip({
                  label: situationLabel(value),
                  chipId: `act_situation_${value}`,
                  selected: this.newSituation === value,
                  onTap: () => {
                    this.newSituation = value;
                  }
                })
              }, (value: ActSituation) => `${value}_${this.newSituation === value ? 1 : 0}`)
            }
            .width('100%')
            Row() {
              TextButton({
                label: '建立',
                buttonId: 'act_create',
                emphasized: true,
                onTap: () => {
                  this.create();
                }
              })
              Blank()
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        if (this.isLoading) {
          Column() {
            OfficialSkeleton({ rowCount: 4, skeletonId: 'act_loading' })
          }
          .width('100%')
          .padding({ top: OfficialTokens.size.gapM })
        } else if (this.acts.length === 0) {
          NoteEmptyState({
            title: '还没有行动',
            hint: '一次带预算的行动，配上权重、底线与成对的后果。',
            dashed: true
          })
        } else {
          Column() {
            OfficialSectionTitle({ title: `全部行动 ${this.acts.length} 条` })
          }
          .width('100%')
          OfficialListCard() {
            ForEach(this.acts, (item: Act, index: number) => {
              OfficialListRow({
                rowId: `act_row_${item.id}`,
                inGroup: true,
                dividerTop: index > 0,
                primaryText: item.whoWhatWhen.length === 0 ? '未写谁在何时做什么' : item.whoWhatWhen,
                secondaryText: this.actSummary(item),
                showChevron: true,
                a11yText: this.actSummary(item),
                onTap: () => {
                  this.selected = item;
                  this.notice = '';
                }
              })
            }, (item: Act) => `${item.id}_${item.posture}_${item.outcome ?? ''}`)
          }
        }

        if (this.selected !== null) {
          Column() {
            OfficialSectionTitle({ title: '这一条行动的细节' })
          }
          .width('100%')

          OfficialListCard() {
            OfficialListRow({
              inGroup: true
            }) {
              Column({ space: OfficialTokens.metric.gapVp }) {
                this.weightsBlock()
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            OfficialListRow({
              inGroup: true,
              dividerTop: true
            }) {
              Column({ space: OfficialTokens.metric.gapVp }) {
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
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            OfficialListRow({
              inGroup: true,
              dividerTop: true
            }) {
              Column({ space: OfficialTokens.metric.gapVp }) {
                this.postureBlock()
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            OfficialListRow({
              inGroup: true,
              dividerTop: true
            }) {
              Column({ space: OfficialTokens.metric.gapVp }) {
                this.consequenceBlock()
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            OfficialListRow({
              inGroup: true,
              dividerTop: true
            }) {
              Column({ space: OfficialTokens.metric.gapVp }) {
                this.journalBlock()
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            OfficialListRow({
              inGroup: true,
              dividerTop: true
            }) {
              Row({ space: OfficialTokens.metric.gapMVp }) {
                TextButton({
                  label: '保存行动',
                  buttonId: 'act_save',
                  emphasized: true,
                  onTap: () => {
                    this.save();
                  }
                })
                Blank()
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)
            }

            if (this.notice.length > 0) {
              OfficialListRow({
                inGroup: true,
                dividerTop: true
              }) {
                Text(this.notice)
                  .id('act_notice')
                  .fontSize(OfficialTokens.font.bodyS)
                  .lineHeight(OfficialTokens.metric.lineNote)
                  .fontColor(OfficialTokens.color.warning)
                  .width('100%')
              }
            }
          }

          TranslationSection({ actId: this.selected.id, act: this.selected })
        }

        this.reportCard()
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

  build() {
    AppDestination({
      route: 'act',
      title: `${term('act')}与表达`,
      content: () => {
        this.body();
      }
    })
  }
}
