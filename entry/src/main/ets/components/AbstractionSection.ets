import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from './Feedback';
import { OfficialListCard } from './OfficialBlocks';
import { ChoiceChip } from './ChoiceChip';
import { TextButton } from './TextButton';
import { ModelService } from '../claim/ModelService';
import { GateService } from '../gate/GateService';
import { ExperienceMaterial } from '../model/ExperienceMaterial';
import { RelationAbstraction } from '../model/RelationAbstraction';
import { ABSTRACTION_CANNOT_SAY } from '../analysis/model/Abstraction';

/** Scenes placed side by side, and the relation sentence the author writes across them. */
@ComponentV2
export struct AbstractionSection {
  @Require @Param modelId: string;
  @Local scenes: ExperienceMaterial[] = [];
  @Local picked: string[] = [];
  @Local statement: string = '';
  @Local candidates: RelationAbstraction[] = [];
  @Local notice: string = '';

  aboutToAppear(): void {
    this.load();
  }

  @Monitor('modelId')
  onModelChange(): void {
    this.picked = [];
    this.statement = '';
    this.notice = '';
    this.load();
  }

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.modelId.length === 0) {
      this.candidates = [];
      return;
    }
    try {
      const service = await ModelService.open(hostContext);
      this.candidates = await service.abstractionsFor(this.modelId);
      const gates = await GateService.open(hostContext);
      this.scenes = await gates.sceneTargets(40);
    } catch (error) {
      this.candidates = [];
    }
  }

  private toggle(sceneId: string): void {
    if (this.picked.includes(sceneId)) {
      this.picked = this.picked.filter((item: string): boolean => item !== sceneId);
    } else {
      this.picked = this.picked.concat([sceneId]);
    }
    this.notice = '';
  }

  private async save(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await ModelService.open(hostContext);
      const verdict = await service.addAbstraction(this.picked, this.statement, this.modelId);
      this.notice = verdict.accepted ? '已记为候选。' : verdict.reason;
      if (verdict.accepted) {
        this.statement = '';
        this.picked = [];
        this.candidates = await service.abstractionsFor(this.modelId);
      }
    } catch (error) {
      showFeedback(this.getUIContext(), '保存失败');
    }
  }

  private async promote(item: RelationAbstraction): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await ModelService.open(hostContext);
      const revised = await service.promoteAbstraction(item.id);
      this.notice = revised === null ? '这条已经取用过了。' :
        '已并入一条草稿修订，五步齐备后才生成新版本。';
      this.candidates = await service.abstractionsFor(this.modelId);
    } catch (error) {
      showFeedback(this.getUIContext(), '取用失败');
    }
  }

  private candidateState(item: RelationAbstraction): string {
    return item.status === 'promoted' ? `已并入 ${item.promotedTo}` :
      `并置 ${item.sceneIds.length} 条现场 · 候选`;
  }

  build() {
    OfficialListCard() {
      Column({ space: OfficialTokens.metric.gapVp }) {
        Text('从现场里提取重复出现的关系')
          .fontSize(OfficialTokens.font.bodyL)
          .fontWeight(FontWeight.Medium)
          .fontColor(OfficialTokens.color.textPrimary)
          .width('100%')
        Text('选两条以上现场并置，自己写那句关系。应用只并置，不替你抽取。')
          .fontSize(OfficialTokens.font.bodyS)
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
        if (this.scenes.length === 0) {
          Text('还没有现场记录可供并置。')
            .fontSize(OfficialTokens.font.bodyS)
            .fontColor(OfficialTokens.color.textTertiary)
            .width('100%')
        } else {
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.scenes, (item: ExperienceMaterial) => {
              ChoiceChip({
                label: item.text.length > 12 ? `${item.text.substring(0, 12)}…` : item.text,
                chipId: `abstraction_scene_${item.id}`,
                selected: this.picked.includes(item.id),
                onTap: () => {
                  this.toggle(item.id);
                }
              })
            }, (item: ExperienceMaterial) => `${item.id}_${this.picked.includes(item.id) ? 1 : 0}`)
          }
          .width('100%')
        }
        TextInput({ text: this.statement, placeholder: '重复出现的那句关系' })
          .id('abstraction_statement')
          .fontSize(OfficialTokens.font.bodyM)
          .padding(OfficialTokens.size.gapS)
          .backgroundColor(OfficialTokens.color.secondary)
          .borderRadius(OfficialTokens.radius.small)
          .onChange((value: string) => {
            this.statement = value;
          })
        TextButton({
          label: '记为变量候选',
          buttonId: 'abstraction_save',
          emphasized: true,
          onTap: () => {
            this.save();
          }
        })
        ForEach(this.candidates, (item: RelationAbstraction) => {
          Column({ space: OfficialTokens.metric.tightGapVp }) {
            Text(item.statement)
              .fontSize(OfficialTokens.font.bodyM)
              .fontColor(OfficialTokens.color.textPrimary)
              .width('100%')
            Text(this.candidateState(item))
              .fontSize(OfficialTokens.font.bodyS)
              .fontColor(OfficialTokens.color.textTertiary)
              .width('100%')
            if (item.status === 'candidate') {
              TextButton({
                label: '取用进修订',
                buttonId: `abstraction_promote_${item.id}`,
                onTap: () => {
                  this.promote(item);
                }
              })
            }
          }
          .id(`abstraction_row_${item.id}`)
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding(OfficialTokens.size.gapS)
          .backgroundColor(OfficialTokens.color.secondary)
          .borderRadius(OfficialTokens.radius.small)
        }, (item: RelationAbstraction) => `${item.id}_${item.status}`)
        if (this.notice.length > 0) {
          Text(this.notice)
            .id('abstraction_notice')
            .fontSize(OfficialTokens.font.bodyS)
            .fontColor(OfficialTokens.color.warning)
            .width('100%')
        }
        ForEach(ABSTRACTION_CANNOT_SAY, (line: string) => {
          Text(`· ${line}`)
            .fontSize(OfficialTokens.font.bodyS)
            .fontColor(OfficialTokens.color.textTertiary)
            .width('100%')
        }, (line: string) => line)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(OfficialTokens.size.gapL)
    }
  }
}
