import { AppTheme } from '../theme/AppTheme';
import { AppDestination } from '../components/AppDestination';
import { SectionCard } from '../components/SectionCard';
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
      this.getUIContext().getPromptAction().showToast({ message: '建立失败' });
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
      this.getUIContext().getPromptAction().showToast({ message: '保存失败' });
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
      this.getUIContext().getPromptAction().showToast({ message: '移动失败' });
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
      this.getUIContext().getPromptAction().showToast({ message: '保存失败' });
    }
  }

  private rungText(rung: LadderRung): string {
    return `${rulePositionLabel(rung.position)} ${rung.count} 条`;
  }

  @Builder
  ladderCard() {
    if (this.ladder !== null) {
      SectionCard() {
        Column({ space: AppTheme.spacing.s8 }) {
          Text('规则阶梯')
            .fontSize(AppTheme.font.bodyStrong)
            .fontColor(AppTheme.color.text)
            .width('100%')
          ForEach(this.ladder.rungs, (rung: LadderRung) => {
            Text(this.rungText(rung))
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textSecondary)
              .width('100%')
          }, (rung: LadderRung) => `${rung.position}_${rung.count}`)
          Text(`共 ${this.ladder.total} 条在记录中，其中 ${this.ladder.making} 条参与了制定。`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
          ForEach(this.ladder.cannotSay, (line: string) => {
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
  editor() {
    if (this.selected !== null) {
      SectionCard() {
        Column({ space: AppTheme.spacing.s8 }) {
          Text(this.selected.statement)
            .fontSize(AppTheme.font.subtitle)
            .fontColor(AppTheme.color.text)
            .width('100%')
          TextInput({ text: this.selected.maker, placeholder: '它是谁定的' })
            .id('rule_maker')
            .fontSize(AppTheme.font.caption)
            .padding(AppTheme.spacing.s8)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
            .onChange((value: string) => {
              if (this.selected !== null) {
                this.selected.maker = value;
              }
            })
          TextInput({ text: this.selected.serves, placeholder: '它服务谁' })
            .id('rule_serves')
            .fontSize(AppTheme.font.caption)
            .padding(AppTheme.spacing.s8)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
            .onChange((value: string) => {
              if (this.selected !== null) {
                this.selected.serves = value;
              }
            })
          TextInput({ text: this.selected.effectOnMe, placeholder: '它在我身上起什么作用' })
            .id('rule_effect_me')
            .fontSize(AppTheme.font.caption)
            .padding(AppTheme.spacing.s8)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
            .onChange((value: string) => {
              if (this.selected !== null) {
                this.selected.effectOnMe = value;
              }
            })
          TextInput({ text: this.selected.effectOnOthers, placeholder: '它在他人身上起什么作用' })
            .id('rule_effect_others')
            .fontSize(AppTheme.font.caption)
            .padding(AppTheme.spacing.s8)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
            .onChange((value: string) => {
              if (this.selected !== null) {
                this.selected.effectOnOthers = value;
              }
            })
          Text('哪一类权力')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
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
          TextButton({
            label: '保存规则',
            buttonId: 'rule_save',
            onTap: () => {
              this.save();
            }
          })

          Text('我现在停在哪一档')
            .fontSize(AppTheme.font.bodyStrong)
            .fontColor(AppTheme.color.text)
            .width('100%')
          TextInput({ text: this.moveReason, placeholder: '位置为什么变了（移动前必填）' })
            .id('rule_move_reason')
            .fontSize(AppTheme.font.caption)
            .padding(AppTheme.spacing.s8)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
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
          ForEach(this.timeline, (item: RulePositionChange) => {
            Text(`${rulePositionLabel(item.from)} → ${rulePositionLabel(item.to)}：${item.reason}`)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textSecondary)
              .width('100%')
          }, (item: RulePositionChange) => item.id)

          Text('在这条规则里试过什么')
            .fontSize(AppTheme.font.bodyStrong)
            .fontColor(AppTheme.color.text)
            .width('100%')
          ForEach(this.trials, (item: RuleTrial) => {
            Text(`${item.whatIDid}${item.outcome.length > 0 ? ` → ${item.outcome}` : ''}`)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textSecondary)
              .width('100%')
          }, (item: RuleTrial) => item.id)
          TextInput({ text: this.trialText, placeholder: '我做了什么' })
            .id('rule_trial_text')
            .fontSize(AppTheme.font.caption)
            .padding(AppTheme.spacing.s8)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
            .onChange((value: string) => {
              this.trialText = value;
            })
          TextInput({ text: this.trialOutcome, placeholder: '结果如何（可空）' })
            .id('rule_trial_outcome')
            .fontSize(AppTheme.font.caption)
            .padding(AppTheme.spacing.s8)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
            .onChange((value: string) => {
              this.trialOutcome = value;
            })
          TextButton({
            label: '记下这次试用',
            buttonId: 'rule_trial_add',
            onTap: () => {
              this.addTrial();
            }
          })
          if (this.notice.length > 0) {
            Text(this.notice)
              .id('rule_notice')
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
            Text('记一条规则')
              .fontSize(AppTheme.font.bodyStrong)
              .fontColor(AppTheme.color.text)
              .width('100%')
            TextInput({ text: this.newStatement, placeholder: '这条规则是什么' })
              .id('rule_statement')
              .fontSize(AppTheme.font.caption)
              .padding(AppTheme.spacing.s8)
              .backgroundColor(AppTheme.color.surfaceAlt)
              .borderRadius(AppTheme.radius.sm)
              .onChange((value: string) => {
                this.newStatement = value;
              })
            TextButton({
              label: '建立',
              buttonId: 'rule_create',
              onTap: () => {
                this.create();
              }
            })
            Text('记录人与规则的关系，不是记录任务。')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        if (this.isLoading) {
          LoadingProgress().width(28).height(28).color(AppTheme.color.primary)
        } else if (this.rules.length === 0) {
          NoteEmptyState({
            title: '还没有记录规则',
            hint: '先写下一条你正身处其中的规则，再写它是谁定的。',
            dashed: true
          })
        } else {
          SectionCard() {
            Column({ space: AppTheme.spacing.s8 }) {
              ForEach(this.rules, (item: Rule) => {
                Column({ space: AppTheme.spacing.s2 }) {
                  Text(item.statement)
                    .fontSize(AppTheme.font.bodyStrong)
                    .fontColor(AppTheme.color.text)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .width('100%')
                  Text(`${rulePositionLabel(item.myPosition)} · ${powerKindLabel(item.powerKind)}`)
                    .fontSize(AppTheme.font.caption)
                    .fontColor(AppTheme.color.textMuted)
                    .width('100%')
                }
                .id(`rule_row_${item.id}`)
                .width('100%')
                .alignItems(HorizontalAlign.Start)
                .padding(AppTheme.spacing.s10)
                .backgroundColor(AppTheme.color.surfaceAlt)
                .borderRadius(AppTheme.radius.sm)
                .onClick(() => {
                  this.selected = item;
                  this.notice = '';
                  this.load();
                })
              }, (item: Rule) => `${item.id}_${item.myPosition}`)
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
        }

        this.editor()
        this.ladderCard()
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
      route: 'rule',
      title: '规则',
      content: () => {
        this.body();
      }
    })
  }
}