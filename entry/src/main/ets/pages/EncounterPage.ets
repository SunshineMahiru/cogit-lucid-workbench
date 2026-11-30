import { OfficialTokens } from '../theme/OfficialTokens';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard } from '../components/OfficialBlocks';
import { OfficialPrimaryButton } from '../components/OfficialButtons';
import { ChoiceChip } from '../components/ChoiceChip';
import { TextButton } from '../components/TextButton';
import { DbHelper } from '../db/DbHelper';
import { ExperienceMaterialDao } from '../db/dao/ExperienceMaterialDao';
import { ModelService } from '../claim/ModelService';
import { ModelVersion } from '../model/ModelVersion';
import { ExperienceMaterial } from '../model/ExperienceMaterial';
import { ENCOUNTER_CANNOT_SAY, Encounter, pickEncounter } from '../analysis/note/Encounter';

/** Two old traces meeting by chance; the author decides whether they share a relation. */
@ComponentV2
export struct EncounterPage {
  @Local materials: ExperienceMaterial[] = [];
  @Local models: ModelVersion[] = [];
  @Local pair: Encounter | null = null;
  @Local seed: number = 0;
  @Local linking: boolean = false;
  @Local modelId: string = '';
  @Local statement: string = '';
  @Local notice: string = '';
  @Local isLoading: boolean = true;
  private navStack: NavPathStack | null = null;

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
      const store = await DbHelper.init(hostContext);
      this.materials = await new ExperienceMaterialDao(store).queryOldestVisible(200);
      const service = await ModelService.open(hostContext);
      this.models = await service.recent(20);
      this.pair = pickEncounter(this.materials, this.seed);
    } catch (error) {
      this.pair = null;
    } finally {
      this.isLoading = false;
    }
  }

  private nextPair(): void {
    this.seed += 1;
    this.linking = false;
    this.statement = '';
    this.notice = '';
    this.pair = pickEncounter(this.materials, this.seed);
  }

  private async link(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.pair === null) {
      return;
    }
    if (this.modelId.length === 0) {
      this.notice = '选一个模型，这句关系才有变量清单可进。';
      return;
    }
    if (this.statement.trim().length === 0) {
      this.notice = '写下重复出现的那句关系；应用不替你抽取。';
      return;
    }
    try {
      const service = await ModelService.open(hostContext);
      const verdict = await service.addAbstraction(
        [this.pair.left.id, this.pair.right.id], this.statement, this.modelId);
      this.notice = verdict.accepted ? '已记为变量候选，取用时走五步门。' : verdict.reason;
      if (verdict.accepted) {
        this.linking = false;
        this.statement = '';
      }
    } catch (error) {
      this.notice = '保存失败。';
    }
  }

  private leave(): void {
    if (this.navStack !== null) {
      this.navStack.pop();
    }
  }

  @Builder
  traceColumn(item: ExperienceMaterial, label: string) {
    Column({ space: OfficialTokens.metric.tightGapVp }) {
      Text(label)
        .fontSize(OfficialTokens.font.captionL)
        .lineHeight(OfficialTokens.metric.lineCaption)
        .fontColor(OfficialTokens.color.textTertiary)
      Text(item.text)
        .fontSize(OfficialTokens.font.bodyM)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textPrimary)
        .width('100%')
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  linkEditor() {
    if (this.linking) {
      Text('这句关系进哪个模型')
        .fontSize(OfficialTokens.font.captionL)
        .lineHeight(OfficialTokens.metric.lineCaption)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')
      if (this.models.length === 0) {
        Text('还没有模型，先去模型页写一个可失效的假设。')
          .fontSize(OfficialTokens.font.captionL)
          .lineHeight(OfficialTokens.metric.lineCaption)
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
      } else {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.models, (item: ModelVersion) => {
            ChoiceChip({
              label: `v${item.version} ${item.title}`,
              chipId: `encounter_model_${item.id}`,
              selected: this.modelId === item.id,
              onTap: () => {
                this.modelId = item.id;
                this.notice = '';
              }
            })
          }, (item: ModelVersion) => `${item.id}_${this.modelId === item.id ? 1 : 0}`)
        }
        .width('100%')
      }
      TextInput({ text: this.statement, placeholder: '重复出现的那句关系' })
        .id('encounter_statement')
        .fontSize(OfficialTokens.font.bodyM)
        .padding(OfficialTokens.size.gapS)
        .backgroundColor(OfficialTokens.color.secondary)
        .borderRadius(OfficialTokens.radius.small)
        .onChange((value: string) => {
          this.statement = value;
        })
      OfficialPrimaryButton({
        label: '记为变量候选',
        buttonId: 'encounter_link_save',
        onTap: () => {
          this.link();
        }
      })
    }
  }

  @Builder
  body() {
    Scroll() {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        OfficialListCard() {
          Column({ space: OfficialTokens.metric.gapMVp }) {
            Text('偶然相遇')
              .fontSize(OfficialTokens.font.subtitleM)
              .fontWeight(FontWeight.Medium)
              .lineHeight(OfficialTokens.metric.lineSubtitle)
              .fontColor(OfficialTokens.color.textPrimary)
              .width('100%')
            if (this.isLoading) {
              LoadingProgress()
                .width(OfficialTokens.size.tabIcon)
                .height(OfficialTokens.size.tabIcon)
                .color(OfficialTokens.color.brand)
            } else if (this.pair === null) {
              Text('还没有相隔够远的两条痕迹。')
                .fontSize(OfficialTokens.font.captionL)
                .lineHeight(OfficialTokens.metric.lineCaption)
                .fontColor(OfficialTokens.color.textTertiary)
                .width('100%')
            } else {
              Text(`相隔 ${this.pair.gapDays} 天`)
                .fontSize(OfficialTokens.font.captionL)
                .lineHeight(OfficialTokens.metric.lineCaption)
                .fontColor(OfficialTokens.color.textSecondary)
                .width('100%')
              Row({ space: OfficialTokens.metric.gapMVp }) {
                this.traceColumn(this.pair.left, '那时')
                this.traceColumn(this.pair.right, '后来')
              }
              .width('100%')
              .alignItems(VerticalAlign.Top)
              Text('它们有关系吗？')
                .id('encounter_question')
                .fontSize(OfficialTokens.font.subtitleM)
                .lineHeight(OfficialTokens.metric.lineSubtitle)
                .fontColor(OfficialTokens.color.textPrimary)
                .width('100%')
              Row({ space: OfficialTokens.metric.gapVp }) {
                OfficialPrimaryButton({
                  label: '连一条关系',
                  buttonId: 'encounter_link',
                  onTap: () => {
                    this.linking = true;
                    this.notice = '';
                  }
                })
                TextButton({
                  label: '换一对',
                  buttonId: 'encounter_next',
                  muted: true,
                  onTap: () => {
                    this.nextPair();
                  }
                })
                TextButton({
                  label: '今天不想',
                  buttonId: 'encounter_leave',
                  muted: true,
                  onTap: () => {
                    this.leave();
                  }
                })
              }
              .width('100%')
              this.linkEditor()
            }
            if (this.notice.length > 0) {
              Text(this.notice)
                .id('encounter_notice')
                .fontSize(OfficialTokens.font.captionL)
                .lineHeight(OfficialTokens.metric.lineCaption)
                .fontColor(OfficialTokens.color.warning)
                .width('100%')
            }
            ForEach(ENCOUNTER_CANNOT_SAY, (line: string) => {
              Text(`· ${line}`)
                .fontSize(OfficialTokens.font.captionL)
                .lineHeight(OfficialTokens.metric.lineCaption)
                .fontColor(OfficialTokens.color.textTertiary)
                .width('100%')
            }, (line: string) => line)
          }
          .width('100%')
          .padding(OfficialTokens.size.gapL)
          .alignItems(HorizontalAlign.Start)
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
      route: 'encounter',
      title: '偶然相遇',
      content: () => {
        this.body();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
      }
    })
  }
}