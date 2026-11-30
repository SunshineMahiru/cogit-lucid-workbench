import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard, OfficialListRow, OfficialSectionTitle, OfficialSkeleton } from '../components/OfficialBlocks';
import { OfficialPrimaryButton } from '../components/OfficialButtons';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { ChoiceChip } from '../components/ChoiceChip';
import { TextButton } from '../components/TextButton';
import { RuleService } from '../rule/RuleService';
import {
  POWER_KINDS,
  PowerKind,
  RULE_POSITIONS,
  Rule,
  RulePosition,
  RulePositionChange,
  RuleTrial,
  powerKindLabel,
  rulePositionLabel
} from '../model/Rule';
import { LadderRung, RuleLadder } from '../analysis/rule/Ladder';
import { term } from '../settings/Terms';

/** Where each rule sits, and the moves the author recorded along the way. */
@ComponentV2
export struct RulePage {
  @Local rules: Rule[] = [];
  @Local selected: Rule | null = null;
  @Local ladder: RuleLadder | null = null;
  @Local trials: RuleTrial[] = [];
  @Local timeline: RulePositionChange[] = [];
  @Local isLoading: boolean = true;
  @Local newStatement: string = '';
  @Local moveReason: string = '';
  @Local trialText: string = '';
  @Local trialOutcome: string = '';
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
      const service = await RuleService.open(hostContext);
      this.rules = await service.list();
      this.ladder = await service.ladder();
      if (this.selected !== null) {
        const current = this.rules.find((item: Rule): boolean => item.id === this.selected?.id);
        this.selected = current ?? null;
        if (this.selected !== null) {
          this.trials = await service.trials(this.selected.id);
          this.timeline = await service.timeline(this.selected.id);
        }
      }
    } catch (error) {
      this.rules = [];
    } finally {
      this.isLoading = false;
    }
  }

  private async create(): Promise<void> {
    if (this.newStatement.trim().length === 0) {
      this.notice = '先写下这条规则是什么。';
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await RuleService.open(hostContext);
      const rule = await service.create(this.newStatement);
      this.newStatement = '';
      this.notice = '';
      await this.load();
      this.selected = rule;
      this.trials = [];
      this.timeline = [];
    } catch (error) {
      showFeedback(this.getUIContext(), '建立失败');
    }
  }

  private async save(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selected === null) {
      return;
    }
    try {
      const service = await RuleService.open(hostContext);
      const verdict = await service.save(this.selected);
      this.notice = verdict.accepted ? '已保存。' : verdict.reason;
      if (verdict.accepted) {
        await this.load();
      }
    } catch (error) {
      showFeedback(this.getUIContext(), '保存失败');
    }
  }

  private async move(to: RulePosition): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selected === null) {
      return;
    }
    try {
      const service = await RuleService.open(hostContext);
      const verdict = await service.move(this.selected, to, this.moveReason);
      this.notice = verdict.reason;
      if (verdict.accepted) {
        this.moveReason = '';
        await this.load();
      }
    } catch (error) {
      showFeedback(this.getUIContext(), '移动失败');
    }
  }

  private async addTrial(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selected === null) {
      return;
    }
    if (this.trialText.trim().length === 0) {
      this.notice = '先写下在这条规则里做了什么。';
      return;
    }
    try {
      const service = await RuleService.open(hostContext);
      await service.trial(this.selected.id, this.trialText, this.trialOutcome);
      this.trialText = '';
      this.trialOutcome = '';
      this.notice = '';
      this.trials = await service.trials(this.selected.id);
    } catch (error) {
      showFeedback(this.getUIContext(), '保存失败');
    }
  }

  private rungText(rung: LadderRung): string {
    return `${rulePositionLabel(rung.position)} ${rung.count} 条`;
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
  ladderCard() {
    if (this.ladder !== null) {
      Column() {
        OfficialSectionTitle({ title: '规则阶梯' })
      }
      .width('100%')

      OfficialListCard() {
        ForEach(this.ladder.rungs, (rung: LadderRung, index: number) => {
          OfficialListRow({
            inGroup: true,
            dividerTop: index > 0
          }) {
            Text(this.rungText(rung))
              .fontSize(OfficialTokens.font.bodyM)
              .lineHeight(OfficialTokens.metric.lineBody)
              .fontColor(OfficialTokens.color.textPrimary)
              .width('100%')
          }
        }, (rung: LadderRung) => `${rung.position}_${rung.count}`)

        OfficialListRow({
          inGroup: true,
          dividerTop: true
        }) {
          Text(`共 ${this.ladder.total} 条在记录中，其中 ${this.ladder.making} 条参与了制定。`)
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
        }

        ForEach(this.ladder.cannotSay, (line: string) => {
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
  editor() {
    if (this.selected !== null) {
      Column() {
        OfficialSectionTitle({ title: this.selected.statement })
      }
      .width('100%')

      OfficialListCard() {
        OfficialListRow({
          inGroup: true
        }) {
          Column({ space: OfficialTokens.metric.gapVp }) {
            TextInput({ text: this.selected.maker, placeholder: '它是谁定的' })
              .id('rule_maker')
              .fontSize(OfficialTokens.font.bodyM)
              .backgroundColor(OfficialTokens.color.secondary)
              .onChange((value: string) => {
                if (this.selected !== null) {
                  this.selected.maker = value;
                }
              })
            TextInput({ text: this.selected.serves, placeholder: '它服务谁' })
              .id('rule_serves')
              .fontSize(OfficialTokens.font.bodyM)
              .backgroundColor(OfficialTokens.color.secondary)
              .onChange((value: string) => {
                if (this.selected !== null) {
                  this.selected.serves = value;
                }
              })
            TextInput({ text: this.selected.effectOnMe, placeholder: '它在我身上起什么作用' })
              .id('rule_effect_me')
              .fontSize(OfficialTokens.font.bodyM)
              .backgroundColor(OfficialTokens.color.secondary)
              .onChange((value: string) => {
                if (this.selected !== null) {
                  this.selected.effectOnMe = value;
                }
              })
            TextInput({ text: this.selected.effectOnOthers, placeholder: '它在他人身上起什么作用' })
              .id('rule_effect_others')
              .fontSize(OfficialTokens.font.bodyM)
              .backgroundColor(OfficialTokens.color.secondary)
              .onChange((value: string) => {
                if (this.selected !== null) {
                  this.selected.effectOnOthers = value;
                }
              })
            this.fieldLabel('哪一类权力')
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(POWER_KINDS, (value: PowerKind) => {
                ChoiceChip({
                  label: powerKindLabel(value),
                  chipId: `rule_power_${value}`,
                  selected: this.selected?.powerKind === value,
                  onTap: () => {
                    if (this.selected !== null) {
                      this.selected.powerKind = value;
                    }
                  }
                })
              }, (value: PowerKind) => `${value}_${this.selected?.powerKind === value ? 1 : 0}`)
            }
            .width('100%')
            Row() {
              OfficialPrimaryButton({
                label: '保存规则',
                buttonId: 'rule_save',
                onTap: () => {
                  this.save();
                }
              })
            }
            .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
      }

      Column() {
        OfficialSectionTitle({ title: '我现在停在哪一档' })
      }
      .width('100%')

      OfficialListCard() {
        OfficialListRow({
          inGroup: true
        }) {
          Column({ space: OfficialTokens.metric.gapVp }) {
            TextInput({ text: this.moveReason, placeholder: '位置为什么变了（移动前必填）' })
              .id('rule_move_reason')
              .fontSize(OfficialTokens.font.bodyM)
              .backgroundColor(OfficialTokens.color.secondary)
              .onChange((value: string) => {
                this.moveReason = value;
              })
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(RULE_POSITIONS, (value: RulePosition) => {
                ChoiceChip({
                  label: rulePositionLabel(value),
                  chipId: `rule_position_${value}`,
                  selected: this.selected?.myPosition === value,
                  onTap: () => {
                    this.move(value);
                  }
                })
              }, (value: RulePosition) => `${value}_${this.selected?.myPosition === value ? 1 : 0}`)
            }
            .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        ForEach(this.timeline, (item: RulePositionChange) => {
          OfficialListRow({
            inGroup: true,
            dividerTop: true
          }) {
            Text(`${rulePositionLabel(item.from)} → ${rulePositionLabel(item.to)}：${item.reason}`)
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .width('100%')
          }
        }, (item: RulePositionChange) => item.id)
      }

      Column() {
        OfficialSectionTitle({ title: '在这条规则里试过什么' })
      }
      .width('100%')

      OfficialListCard() {
        ForEach(this.trials, (item: RuleTrial) => {
          OfficialListRow({
            inGroup: true,
            dividerTop: true
          }) {
            Text(`${item.whatIDid}${item.outcome.length > 0 ? ` → ${item.outcome}` : ''}`)
              .fontSize(OfficialTokens.font.bodyM)
              .lineHeight(OfficialTokens.metric.lineBody)
              .fontColor(OfficialTokens.color.textPrimary)
              .width('100%')
          }
        }, (item: RuleTrial) => item.id)

        OfficialListRow({
          inGroup: true,
          dividerTop: true
        }) {
          Column({ space: OfficialTokens.metric.gapVp }) {
            TextInput({ text: this.trialText, placeholder: '我做了什么' })
              .id('rule_trial_text')
              .fontSize(OfficialTokens.font.bodyM)
              .backgroundColor(OfficialTokens.color.secondary)
              .onChange((value: string) => {
                this.trialText = value;
              })
            TextInput({ text: this.trialOutcome, placeholder: '结果如何（可空）' })
              .id('rule_trial_outcome')
              .fontSize(OfficialTokens.font.bodyM)
              .backgroundColor(OfficialTokens.color.secondary)
              .onChange((value: string) => {
                this.trialOutcome = value;
              })
            Row() {
              OfficialPrimaryButton({
                label: '记下这次试用',
                buttonId: 'rule_trial_add',
                onTap: () => {
                  this.addTrial();
                }
              })
            }
            .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        if (this.notice.length > 0) {
          OfficialListRow({
            inGroup: true,
            dividerTop: true
          }) {
            Text(this.notice)
              .id('rule_notice')
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.warning)
              .width('100%')
          }
        }
      }
    }
  }

  @Builder
  body() {
    Scroll() {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        Column() {
          OfficialSectionTitle({ title: '记一条规则' })
        }
        .width('100%')

        OfficialListRow({
          roundTop: true,
          roundBottom: true
        }) {
          Column({ space: OfficialTokens.metric.gapVp }) {
            TextInput({ text: this.newStatement, placeholder: '这条规则是什么' })
              .id('rule_statement')
              .fontSize(OfficialTokens.font.bodyM)
              .backgroundColor(OfficialTokens.color.secondary)
              .onChange((value: string) => {
                this.newStatement = value;
              })
            Row() {
              TextButton({
                label: '建立',
                buttonId: 'rule_create',
                emphasized: true,
                onTap: () => {
                  this.create();
                }
              })
              Blank()
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
            Text('记录人与规则的关系，不是记录任务。')
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textTertiary)
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        if (this.isLoading) {
          Column() {
            OfficialSkeleton({ rowCount: 4, skeletonId: 'rule_loading' })
          }
          .width('100%')
          .padding({ top: OfficialTokens.size.gapM })
        } else if (this.rules.length === 0) {
          NoteEmptyState({
            title: '还没有记录规则',
            hint: '先写下一条你正身处其中的规则，再写它是谁定的。',
            dashed: true
          })
        } else {
          Column() {
            OfficialSectionTitle({ title: `全部规则 ${this.rules.length} 条` })
          }
          .width('100%')
          OfficialListCard() {
            ForEach(this.rules, (item: Rule, index: number) => {
              OfficialListRow({
                rowId: `rule_row_${item.id}`,
                inGroup: true,
                dividerTop: index > 0,
                primaryText: item.statement,
                secondaryText: `${rulePositionLabel(item.myPosition)} · ${powerKindLabel(item.powerKind)}`,
                showChevron: true,
                a11yText: item.statement,
                onTap: () => {
                  this.selected = item;
                  this.notice = '';
                  this.load();
                }
              })
            }, (item: Rule) => `${item.id}_${item.myPosition}`)
          }
        }

        this.editor()
        this.ladderCard()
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
      route: 'rule',
      title: term('rule'),
      content: () => {
        this.body();
      }
    })
  }
}
