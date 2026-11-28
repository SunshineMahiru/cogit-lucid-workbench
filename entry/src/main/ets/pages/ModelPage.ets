import { AppTheme } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { SectionCard } from '../components/SectionCard';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { NegationGate, CaseOption } from '../components/NegationGate';
import { CritiqueSection } from '../components/CritiqueSection';
import { AbstractionSection } from '../components/AbstractionSection';
import { ModelVersionTree } from '../components/charts/ModelVersionTree';
import { ModelService } from '../claim/ModelService';
import { ModelVersion, ModelVariable, createModelVersion, modelStatusText } from '../model/ModelVersion';
import { ModelChallenge, vetoSourceLabel } from '../model/ModelChallenge';
import { CHALLENGE_CANNOT_SAY } from '../analysis/model/Veto';
import { ClaimScope, CLAIM_SCOPES, claimScopeText } from '../model/ClaimScope';
import { COVERAGE_CANNOT_SAY, NegationInput } from '../analysis/model/Negation';
import { PredictionService } from '../prediction/PredictionService';
import { PredictionStatus } from '../model/PredictionStatus';
import { PredictionListItem } from '../prediction/PredictionListItem';
import { previewStore } from '../preview/PreviewStore';
import { ReviewEntryParams } from '../review/StepEntry';
import { term } from '../settings/Terms';

/** Models with their versions; a revision goes through the five steps before it counts. */
@ComponentV2
export struct ModelPage {
  @Local models: ModelVersion[] = [];
  @Local selected: ModelVersion | null = null;
  @Local versions: ModelVersion[] = [];
  @Local treeNow: number = Date.now();
  @Local challenges: ModelChallenge[] = [];
  @Local cases: CaseOption[] = [];
  @Local isLoading: boolean = true;
  @Local isPreview: boolean = false;
  @Local revising: boolean = false;
  @Local newTitle: string = '';
  /** Model a step entry asked for; it opens selected, not as one row in the full list. */
  private requestedModelId: string = '';
  @Local draft: ModelVersion | null = null;
  @Local negation: NegationInput = {
    target: '', sources: [], sourceNote: '', preserved: [],
    keptCases: [], failingCase: '', coverage: []
  };

  aboutToAppear(): void {
    this.load();
  }

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.isPreview = true;
      this.isLoading = false;
      return;
    }
    try {
      const service = await ModelService.open(hostContext);
      this.models = await service.recent(30);
      if (this.requestedModelId.length > 0) {
        const wanted = await service.find(this.requestedModelId);
        this.requestedModelId = '';
        if (wanted !== null) {
          await this.openModel(wanted);
        }
      }
      const predictionService = await PredictionService.open(hostContext);
      const rows = await predictionService.list(PredictionStatus.SETTLED);
      this.cases = rows.slice(0, 20).map((item: PredictionListItem): CaseOption => {
        const option: CaseOption = { id: item.id, label: item.target };
        return option;
      });
    } catch (error) {
      this.models = [];
    } finally {
      this.isLoading = false;
    }
  }

  private async openModel(model: ModelVersion): Promise<void> {
    this.selected = model;
    this.revising = false;
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.versions = [model];
      this.challenges = [];
      return;
    }
    try {
      const service = await ModelService.open(hostContext);
      this.versions = await service.versions(model.rootId);
      this.challenges = await service.challengesFor(model.id);
    } catch (error) {
      this.versions = [model];
      this.challenges = [];
    }
  }

  private async createModel(): Promise<void> {
    const title = this.newTitle.trim();
    if (title.length === 0) {
      showFeedback(this.getUIContext(), '先写一句这个模型叫什么');
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      const local = createModelVersion(title, Date.now());
      this.models = [local].concat(this.models);
      this.newTitle = '';
      return;
    }
    try {
      const service = await ModelService.open(hostContext);
      const created = await service.create(title);
      this.models = [created].concat(this.models);
      this.newTitle = '';
      await this.openModel(created);
    } catch (error) {
      showFeedback(this.getUIContext(), '模型保存失败，请重试');
    }
  }

  private startRevision(): void {
    if (this.selected === null) {
      return;
    }
    const base = createModelVersion(this.selected.title, Date.now());
    base.statement = this.selected.statement;
    base.variables = this.selected.variables.slice();
    base.scope = this.selected.scope;
    base.falsification = this.selected.falsification;
    base.unknowns = this.selected.unknowns;
    base.level = this.selected.level;
    this.draft = base;
    this.negation = {
      target: '', sources: [], sourceNote: '', preserved: [],
      keptCases: [], failingCase: '', coverage: []
    };
    this.revising = true;
  }

  private async saveRevision(): Promise<void> {
    if (this.selected === null || this.draft === null) {
      return;
    }
    const next = this.draft;
    next.failureTarget = this.negation.target;
    next.failureSources = this.negation.sources.slice();
    next.failureNote = this.negation.sourceNote;
    next.preserved = this.negation.preserved.slice();
    next.keptCases = this.negation.keptCases.slice();
    next.failingCase = this.negation.failingCase;
    next.coverage = this.negation.coverage.slice();
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      showFeedback(this.getUIContext(), '演示模式：修订未写入数据库');
      return;
    }
    try {
      const service = await ModelService.open(hostContext);
      const saved = await service.revise(this.selected.id, next);
      if (saved === null) {
        showFeedback(this.getUIContext(), '原版本已不存在');
        return;
      }
      this.revising = false;
      this.draft = null;
      await this.openModel(saved);
      await this.load();
      showFeedback(this.getUIContext(), saved.status === 'active' ? '五步已齐，已生成新版本' : '已存为草稿修订，未生成版本号');
    } catch (error) {
      showFeedback(this.getUIContext(), '修订保存失败，请重试');
    }
  }

  private variableText(): string {
    if (this.selected === null) {
      return '';
    }
    const parts: string[] = [];
    for (const item of this.selected.variables) {
      parts.push(item.statement);
    }
    return parts.join('；');
  }

  private setVariables(text: string): void {
    if (this.selected === null) {
      return;
    }
    const parts = text.split('；');
    const next: ModelVariable[] = [];
    for (let index = 0; index < parts.length; index += 1) {
      const statement = parts[index].trim();
      if (statement.length > 0) {
        next.push({ key: `v${index + 1}`, statement: statement });
      }
    }
    this.selected.variables = next;
  }

  @Builder
  modelRow(model: ModelVersion) {
    Row({ space: AppTheme.spacing.s8 }) {
      Column({ space: AppTheme.spacing.s2 }) {
        Text(model.title)
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.text)
          .width('100%')
        Text(`v${model.version} · ${modelStatusText(model.status)} · ${claimScopeText(model.scope)}`)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      Text('打开')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.primary)
        .padding(AppTheme.spacing.s8)
    }
    .width('100%')
    .id(`model_row_${model.id}`)
    .padding(AppTheme.spacing.s10)
    .backgroundColor(AppTheme.color.surfaceAlt)
    .borderRadius(AppTheme.radius.sm)
    .onClick(() => {
      this.openModel(model);
    })
  }

  @Builder
  challengeCard() {
    if (this.selected !== null && this.challenges.length > 0) {
      SectionCard() {
        Column({ space: AppTheme.spacing.s8 }) {
          Text('三类否决权留下的挑战')
            .fontSize(AppTheme.font.bodyStrong)
            .fontColor(AppTheme.color.text)
            .width('100%')
          ForEach(this.challenges, (item: ModelChallenge) => {
            Column({ space: AppTheme.spacing.s2 }) {
              Text(vetoSourceLabel(item.source))
                .fontSize(AppTheme.font.body)
                .fontColor(AppTheme.color.warning)
                .width('100%')
              Text(item.note)
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.textSecondary)
                .width('100%')
            }
            .id(`model_challenge_${item.id}`)
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .padding(AppTheme.spacing.s8)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
          }, (item: ModelChallenge) => item.id)
          ForEach(CHALLENGE_CANNOT_SAY, (line: string) => {
            Text(`· ${line}`)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
          }, (line: string) => line)
          Text('去修订')
            .id('model_start_revision')
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.primary)
            .padding(AppTheme.spacing.s10)
            .onClick(() => {
              this.startRevision();
            })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
  }

  @Builder
  detailCard() {
    if (this.selected !== null) {
      SectionCard() {
        Column({ space: AppTheme.spacing.s8 }) {
          Text(this.selected.title)
            .fontSize(AppTheme.font.subtitle)
            .fontColor(AppTheme.color.text)
            .width('100%')
          Text('它解释什么')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
          TextArea({ text: this.selected.statement, placeholder: '这个模型怎样解释经验' })
            .height(80)
            .fontSize(AppTheme.font.body)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
            .onChange((value: string) => {
              if (this.selected !== null) {
                this.selected.statement = value;
              }
            })
          Text('什么结果会削弱它')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
          TextInput({ text: this.selected.falsification, placeholder: '写出可核对的失效条件' })
            .fontSize(AppTheme.font.caption)
            .padding(AppTheme.spacing.s8)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
            .onChange((value: string) => {
              if (this.selected !== null) {
                this.selected.falsification = value;
              }
            })
          Text('变量清单（用；分隔）')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
          TextInput({ text: this.variableText(), placeholder: '例如：对方的评价口径；我的时间压力' })
            .fontSize(AppTheme.font.caption)
            .padding(AppTheme.spacing.s8)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
            .onChange((value: string) => {
              this.setVariables(value);
            })
          Text('主张范围')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(CLAIM_SCOPES, (scope: ClaimScope) => {
              Text(claimScopeText(scope))
                .id(`model_scope_${scope}`)
                .fontSize(AppTheme.font.caption)
                .fontColor(this.selected !== null && this.selected.scope === scope ?
                  AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
                .backgroundColor(this.selected !== null && this.selected.scope === scope ?
                  AppTheme.color.tint : AppTheme.color.chip)
                .padding(AppTheme.spacing.s8)
                .margin({ right: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
                .borderRadius(AppTheme.radius.sm)
                .onClick(() => {
                  if (this.selected !== null) {
                    this.selected.scope = scope;
                  }
                })
            }, (scope: ClaimScope) => scope)
          }
          .width('100%')

          Text(`版本 ${this.versions.length} 个`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
          ModelVersionTree({ versions: this.versions, idPrefix: 'model_tree', now: this.treeNow })
          ForEach(COVERAGE_CANNOT_SAY, (line: string) => {
            Text(`· ${line}`)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
          }, (line: string) => line)
          Text('实心节点是正式版本，空心是草稿修订；连线上标的是这次失效来源。')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')

          if (!this.revising) {
            Text('写一次修订')
              .id('model_revise_start')
              .fontSize(AppTheme.font.body)
              .fontColor(AppTheme.color.primary)
              .padding(AppTheme.spacing.s10)
              .onClick(() => {
                this.startRevision();
              })
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
  }

  @Builder
  revisionCard() {
    if (this.revising && this.selected !== null) {
      SectionCard() {
        Column({ space: AppTheme.spacing.s8 }) {
          Text('规定性否定')
            .fontSize(AppTheme.font.subtitle)
            .fontColor(AppTheme.color.text)
            .width('100%')
          TextInput({ text: this.draft === null ? '' : this.draft.revisionReason,
            placeholder: '这次为什么要改' })
            .id('model_revision_reason')
            .fontSize(AppTheme.font.caption)
            .padding(AppTheme.spacing.s8)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
            .onChange((value: string) => {
              if (this.draft !== null) {
                this.draft.revisionReason = value;
              }
            })
          NegationGate({
            value: this.negation,
            variables: this.selected.variables,
            caseOptions: this.cases,
            idPrefix: 'model_negation',
            onChange: (value: NegationInput) => {
              this.negation = value;
            }
          })
          Row({ space: AppTheme.spacing.s10 }) {
            Text('保存修订')
              .id('model_revision_save')
              .fontSize(AppTheme.font.body)
              .fontColor(AppTheme.color.primary)
              .padding(AppTheme.spacing.s10)
              .onClick(() => {
                this.saveRevision();
              })
            Text('取消')
              .fontSize(AppTheme.font.body)
              .fontColor(AppTheme.color.textSecondary)
              .padding(AppTheme.spacing.s10)
              .onClick(() => {
                this.revising = false;
                this.draft = null;
              })
          }
          .width('100%')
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
            Text('模型是可失效的假设')
              .fontSize(AppTheme.font.bodyStrong)
              .fontColor(AppTheme.color.text)
              .width('100%')
            Text('写下它解释什么、预测什么、适用在哪、什么会削弱它。只增加术语不算重建。')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
            TextInput({ text: this.newTitle, placeholder: '这个模型叫什么' })
              .id('model_new_title')
              .fontSize(AppTheme.font.caption)
              .padding(AppTheme.spacing.s8)
              .backgroundColor(AppTheme.color.surfaceAlt)
              .borderRadius(AppTheme.radius.sm)
              .onChange((value: string) => {
                this.newTitle = value;
              })
            Text('新建模型')
              .id('model_create')
              .fontSize(AppTheme.font.body)
              .fontColor(AppTheme.color.primary)
              .padding(AppTheme.spacing.s10)
              .onClick(() => {
                this.createModel();
              })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        if (this.isLoading) {
          LoadingProgress().width(OfficialTokens.size.tabIcon).height(OfficialTokens.size.tabIcon).color(AppTheme.color.primary)
        } else if (this.models.length === 0) {
          NoteEmptyState({
            title: '还没有模型',
            hint: '把一段反复用到的解释写成模型，它才能被检验和修订。',
            dashed: true
          })
        } else {
          SectionCard() {
            Column({ space: AppTheme.spacing.s8 }) {
              ForEach(this.models, (item: ModelVersion) => {
                this.modelRow(item)
              }, (item: ModelVersion) => `${item.id}_${item.status}`)
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
        }

        this.detailCard()
        this.challengeCard()
        if (this.selected !== null) {
          CritiqueSection({ modelId: this.selected.id })
          AbstractionSection({ modelId: this.selected.id })
        }
        this.revisionCard()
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
      route: 'model',
      title: term('model'),
      content: () => {
        this.body();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        const params = context.pathInfo.param as ReviewEntryParams | undefined;
        this.requestedModelId = params?.modelId ?? '';
      }
    })
  }
}