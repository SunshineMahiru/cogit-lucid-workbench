import { AppTheme } from '../theme/AppTheme';
import { ModelVariable } from '../model/ModelVersion';
import {
  CoverageItem,
  CoverageState,
  FAILURE_SOURCES,
  FAILURE_TARGETS,
  FailureSource,
  FailureTarget,
  NegationInput,
  NegationVerdict,
  PreservedItem,
  REPOSITIONS,
  Reposition,
  checkNegation,
  coverageStateText,
  failureSourceText,
  failureTargetText,
  repositionText
} from '../analysis/model/Negation';

/** One settled case the author can point at. */
export interface CaseOption {
  id: string;
  label: string;
}

const COVERAGE_STATES: CoverageState[] = ['still', 'narrowed', 'no_longer'];

/**
 * The five steps of determinate negation. It never blocks writing: an incomplete
 * revision is kept as a draft and simply does not take a version number.
 */
@ComponentV2
export struct NegationGate {
  @Param value: NegationInput = {
    target: '', sources: [], sourceNote: '', preserved: [],
    keptCases: [], failingCase: '', coverage: []
  };
  @Param variables: ModelVariable[] = [];
  @Param caseOptions: CaseOption[] = [];
  @Param idPrefix: string = 'negation';
  @Event onChange: (value: NegationInput) => void = () => {};

  private emit(next: NegationInput): void {
    this.onChange(next);
  }

  private copy(): NegationInput {
    return {
      target: this.value.target,
      sources: this.value.sources.slice(),
      sourceNote: this.value.sourceNote,
      preserved: this.value.preserved.slice(),
      keptCases: this.value.keptCases.slice(),
      failingCase: this.value.failingCase,
      coverage: this.value.coverage.slice()
    };
  }

  private verdict(): NegationVerdict {
    return checkNegation(this.value);
  }

  private stepDone(step: number): boolean {
    return !this.verdict().missingSteps.includes(step);
  }

  private stepMark(step: number): string {
    return this.stepDone(step) ? '已填' : '待填';
  }

  private stepColor(step: number): ResourceColor {
    return this.stepDone(step) ? AppTheme.color.primaryDeep : AppTheme.color.textMuted;
  }

  private targetColor(value: FailureTarget): ResourceColor {
    return this.value.target === value ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary;
  }

  private targetBackground(value: FailureTarget): ResourceColor {
    return this.value.target === value ? AppTheme.color.tint : AppTheme.color.chip;
  }

  private sourceColor(value: FailureSource): ResourceColor {
    return this.value.sources.includes(value) ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary;
  }

  private sourceBackground(value: FailureSource): ResourceColor {
    return this.value.sources.includes(value) ? AppTheme.color.tint : AppTheme.color.chip;
  }

  private isPreserved(key: string): boolean {
    return this.value.preserved.some((item: PreservedItem): boolean => item.variableKey === key);
  }

  private repositionOf(key: string): string {
    const found = this.value.preserved.find((item: PreservedItem): boolean => item.variableKey === key);
    return found === undefined ? '' : found.reposition;
  }

  private isKept(id: string): boolean {
    return this.value.keptCases.includes(id);
  }

  private coverageOf(id: string): string {
    const found = this.value.coverage.find((item: CoverageItem): boolean => item.claimId === id);
    return found === undefined ? 'still' : found.state;
  }

  private toggleTarget(value: FailureTarget): void {
    const next = this.copy();
    next.target = value;
    this.emit(next);
  }

  private toggleSource(value: FailureSource): void {
    const next = this.copy();
    next.sources = next.sources.includes(value) ?
      next.sources.filter((item: FailureSource): boolean => item !== value) :
      next.sources.concat([value]);
    this.emit(next);
  }

  private togglePreserved(key: string): void {
    const next = this.copy();
    next.preserved = this.isPreserved(key) ?
      next.preserved.filter((item: PreservedItem): boolean => item.variableKey !== key) :
      next.preserved.concat([{ variableKey: key, reposition: '' }]);
    this.emit(next);
  }

  private setReposition(key: string, value: Reposition): void {
    const next = this.copy();
    next.preserved = next.preserved.map((item: PreservedItem): PreservedItem => {
      if (item.variableKey !== key) {
        return item;
      }
      return { variableKey: key, reposition: value };
    });
    this.emit(next);
  }

  private toggleKept(id: string): void {
    const next = this.copy();
    next.keptCases = next.keptCases.includes(id) ?
      next.keptCases.filter((item: string): boolean => item !== id) :
      next.keptCases.concat([id]);
    if (!next.coverage.some((item: CoverageItem): boolean => item.claimId === id)) {
      next.coverage = next.coverage.concat([{ claimId: id, state: 'still', note: '' }]);
    }
    this.emit(next);
  }

  private setCoverage(id: string, state: CoverageState): void {
    const next = this.copy();
    const existing = next.coverage.find((item: CoverageItem): boolean => item.claimId === id);
    const note = existing === undefined ? '' : existing.note;
    next.coverage = next.coverage
      .filter((item: CoverageItem): boolean => item.claimId !== id)
      .concat([{ claimId: id, state: state, note: note }]);
    this.emit(next);
  }

  @Builder
  stepHeader(step: number, title: string) {
    Row({ space: AppTheme.spacing.s8 }) {
      Text(`${step}. ${title}`)
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .layoutWeight(1)
      Text(this.stepMark(step))
        .fontSize(AppTheme.font.caption)
        .fontColor(this.stepColor(step))
    }
    .width('100%')
  }

  build() {
    Column({ space: AppTheme.spacing.s12 }) {
      Column({ space: AppTheme.spacing.s6 }) {
        this.stepHeader(1, '失效对象')
        Row({ space: AppTheme.spacing.s6 }) {
          ForEach(FAILURE_TARGETS, (item: FailureTarget) => {
            Text(failureTargetText(item))
              .id(`${this.idPrefix}_target_${item}`)
              .fontSize(AppTheme.font.caption)
              .fontColor(this.targetColor(item))
              .backgroundColor(this.targetBackground(item))
              .padding(AppTheme.spacing.s8)
              .borderRadius(AppTheme.radius.sm)
              .onClick(() => {
                this.toggleTarget(item);
              })
          }, (item: FailureTarget) => item)
        }
        .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      Column({ space: AppTheme.spacing.s6 }) {
        this.stepHeader(2, '失效来源')
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(FAILURE_SOURCES, (item: FailureSource) => {
            Text(failureSourceText(item))
              .id(`${this.idPrefix}_source_${item}`)
              .fontSize(AppTheme.font.caption)
              .fontColor(this.sourceColor(item))
              .backgroundColor(this.sourceBackground(item))
              .padding(AppTheme.spacing.s8)
              .margin({ right: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
              .borderRadius(AppTheme.radius.sm)
              .onClick(() => {
                this.toggleSource(item);
              })
          }, (item: FailureSource) => item)
        }
        .width('100%')
        TextInput({ text: this.value.sourceNote, placeholder: '具体漏掉了什么' })
          .id(`${this.idPrefix}_source_note`)
          .fontSize(AppTheme.font.caption)
          .padding(AppTheme.spacing.s8)
          .backgroundColor(AppTheme.color.surfaceAlt)
          .borderRadius(AppTheme.radius.sm)
          .onChange((text: string) => {
            const next = this.copy();
            next.sourceNote = text;
            this.emit(next);
          })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      Column({ space: AppTheme.spacing.s6 }) {
        this.stepHeader(3, '保存仍有效的内容')
        if (this.variables.length === 0) {
          Text('这个模型还没有变量清单，先在模型卡里写下变量。')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
        }
        ForEach(this.variables, (item: ModelVariable) => {
          Column({ space: AppTheme.spacing.s4 }) {
            Row({ space: AppTheme.spacing.s8 }) {
              Text(item.statement)
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.text)
                .layoutWeight(1)
              Text(this.isPreserved(item.key) ? '保存' : '不保存')
                .id(`${this.idPrefix}_keep_${item.key}`)
                .fontSize(AppTheme.font.caption)
                .fontColor(this.isPreserved(item.key) ? AppTheme.color.primaryDeep : AppTheme.color.textMuted)
                .padding(AppTheme.spacing.s8)
                .onClick(() => {
                  this.togglePreserved(item.key);
                })
            }
            .width('100%')
            if (this.isPreserved(item.key)) {
              Row({ space: AppTheme.spacing.s6 }) {
                ForEach(REPOSITIONS, (place: Reposition) => {
                  Text(repositionText(place))
                    .id(`${this.idPrefix}_place_${item.key}_${place}`)
                    .fontSize(AppTheme.font.caption)
                    .fontColor(this.repositionOf(item.key) === place ?
                      AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
                    .backgroundColor(this.repositionOf(item.key) === place ?
                      AppTheme.color.tint : AppTheme.color.chip)
                    .padding(AppTheme.spacing.s6)
                    .borderRadius(AppTheme.radius.xs)
                    .onClick(() => {
                      this.setReposition(item.key, place);
                    })
                }, (place: Reposition) => place)
              }
              .width('100%')
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }, (item: ModelVariable) => item.key)
        Text('第 4 步「重新定位」就在每条保存项下面选择。')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      Column({ space: AppTheme.spacing.s6 }) {
        this.stepHeader(5, '新增解释力')
        Text('勾选旧版曾经解释成立的案例，再指出这次失效的那一条。')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
        ForEach(this.caseOptions, (item: CaseOption) => {
          Column({ space: AppTheme.spacing.s4 }) {
            Row({ space: AppTheme.spacing.s8 }) {
              Text(item.label)
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.text)
                .layoutWeight(1)
              Text(this.isKept(item.id) ? '旧版曾解释' : '未选')
                .id(`${this.idPrefix}_case_${item.id}`)
                .fontSize(AppTheme.font.caption)
                .fontColor(this.isKept(item.id) ? AppTheme.color.primaryDeep : AppTheme.color.textMuted)
                .padding(AppTheme.spacing.s8)
                .onClick(() => {
                  this.toggleKept(item.id);
                })
              Text(this.value.failingCase === item.id ? '本次失效' : '标为失效')
                .id(`${this.idPrefix}_fail_${item.id}`)
                .fontSize(AppTheme.font.caption)
                .fontColor(this.value.failingCase === item.id ?
                  AppTheme.color.warning : AppTheme.color.textMuted)
                .padding(AppTheme.spacing.s8)
                .onClick(() => {
                  const next = this.copy();
                  next.failingCase = item.id;
                  this.emit(next);
                })
            }
            .width('100%')
            if (this.isKept(item.id)) {
              Row({ space: AppTheme.spacing.s6 }) {
                ForEach(COVERAGE_STATES, (state: CoverageState) => {
                  Text(coverageStateText(state))
                    .id(`${this.idPrefix}_cov_${item.id}_${state}`)
                    .fontSize(AppTheme.font.caption)
                    .fontColor(this.coverageOf(item.id) === state ?
                      AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
                    .backgroundColor(this.coverageOf(item.id) === state ?
                      AppTheme.color.tint : AppTheme.color.chip)
                    .padding(AppTheme.spacing.s6)
                    .borderRadius(AppTheme.radius.xs)
                    .onClick(() => {
                      this.setCoverage(item.id, state);
                    })
                }, (state: CoverageState) => state)
              }
              .width('100%')
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }, (item: CaseOption) => item.id)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)

      if (this.verdict().regressions.length > 0) {
        Text('有案例标为「不再解释」但没写限定说明，存在退步风险。')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.warning)
          .width('100%')
      }
      Text(this.verdict().passes ? '五步已齐，可生成新版本。' :
        '五步未齐，内容会全部保留为草稿修订，暂不生成版本号。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}