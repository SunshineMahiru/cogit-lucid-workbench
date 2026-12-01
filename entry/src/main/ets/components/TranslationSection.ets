import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from './Feedback';
import { OfficialListCard } from './OfficialBlocks';
import { ActService } from '../act/ActService';
import { OtherService } from '../other/OtherService';
import { Act } from '../model/Act';
import { Other } from '../model/Other';
import { LAYER_CONTENT, LAYER_LABELS, MEASURE_LABELS, Translation } from '../model/Expression';
import { LayerReport } from '../analysis/act/Expression';
import { term } from '../settings/Terms';

/** Two columns, the four questions and the three layers, all kept beside the private original. */
@ComponentV2
export struct TranslationSection {
  @Require @Param actId: string;
  @Require @Param act: Act | null;
  @Local copies: Translation[] = [];
  @Local selected: Translation | null = null;
  @Local privateText: string = '';
  @Local notice: string = '';
  @Local released: boolean = false;
  @Local others: Other[] = [];
  @Local report: LayerReport | null = null;

  aboutToAppear(): void {
    this.load();
  }

  @Monitor('actId')
  onActChange(): void {
    this.selected = null;
    this.privateText = '';
    this.notice = '';
    this.released = false;
    this.report = null;
    this.load();
  }

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.actId.length === 0) {
      this.copies = [];
      return;
    }
    try {
      const service = await ActService.open(hostContext);
      this.copies = await service.translations(this.actId);
      const otherService = await OtherService.open(hostContext);
      this.others = await otherService.list();
    } catch (error) {
      this.copies = [];
    }
  }

  private async start(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.privateText.trim().length === 0) {
      this.notice = '先写下自我语言那一栏。';
      return;
    }
    try {
      const service = await ActService.open(hostContext);
      const item = await service.startTranslation(this.actId, '', this.privateText);
      this.privateText = '';
      this.notice = '';
      await this.load();
      this.selected = item;
    } catch (error) {
      showFeedback(this.getUIContext(), '建立双栏失败');
    }
  }

  private async save(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selected === null) {
      return;
    }
    try {
      const service = await ActService.open(hostContext);
      await service.saveTranslation(this.selected);
      this.copies = await service.translations(this.actId);
      this.notice = '';
      showFeedback(this.getUIContext(), '两栏已保存，私人原文不变');
    } catch (error) {
      showFeedback(this.getUIContext(), '保存失败');
    }
  }

  private async release(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selected === null) {
      return;
    }
    try {
      const service = await ActService.open(hostContext);
      const verdict = await service.checkCopy(this.actId, this.selected);
      this.released = verdict.accepted;
      this.notice = verdict.accepted ? '四问已答齐，公共副本可以带走。' : verdict.reason;
    } catch (error) {
      showFeedback(this.getUIContext(), '检查失败');
    }
  }

  private async checkLayers(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selected === null || this.act === null) {
      return;
    }
    try {
      const service = await ActService.open(hostContext);
      this.report = await service.layers(this.act, this.selected.layers);
    } catch (error) {
      this.report = null;
    }
  }

  private pickOther(other: Other): void {
    if (this.selected === null) {
      return;
    }
    this.selected.layers.otherId = other.id;
    this.checkLayers();
  }

  @Builder
  copyRow(item: Translation) {
    Column({ space: OfficialTokens.metric.tightGapVp }) {
      Text(item.privateText)
        .fontSize(OfficialTokens.font.bodyM)
        .fontColor(OfficialTokens.color.textPrimary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
      Text(item.publicText.length === 0 ? '公共语言一栏空着' : '两栏都有')
        .fontSize(OfficialTokens.font.bodyS)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')
    }
    .id(`translation_row_${item.id}`)
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(OfficialTokens.size.gapS)
    .backgroundColor(OfficialTokens.color.secondary)
    .borderRadius(OfficialTokens.radius.small)
    .onClick(() => {
      this.selected = item;
      this.notice = '';
      this.released = false;
      this.report = null;
    })
  }

  @Builder
  editor() {
    if (this.selected !== null) {
      Row({ space: OfficialTokens.metric.gapVp }) {
        Column({ space: OfficialTokens.metric.tightGapVp }) {
          Text('自我语言')
            .fontSize(OfficialTokens.font.bodyS)
            .fontColor(OfficialTokens.color.textTertiary)
          Text(this.selected.privateText)
            .fontSize(OfficialTokens.font.bodyS)
            .fontColor(OfficialTokens.color.textPrimary)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        Column({ space: OfficialTokens.metric.tightGapVp }) {
          Text('公共语言')
            .fontSize(OfficialTokens.font.bodyS)
            .fontColor(OfficialTokens.color.textTertiary)
          TextArea({ text: this.selected.publicText, placeholder: '换成公共语言' })
            .id('translation_public')
            .fontSize(OfficialTokens.font.bodyM)
            .height(OfficialTokens.metric.lineBody * 4 + OfficialTokens.metric.gapVp)
            .padding(OfficialTokens.size.gapS)
            .backgroundColor(OfficialTokens.color.secondary)
            .borderRadius(OfficialTokens.radius.small)
            .onChange((value: string) => {
              if (this.selected !== null) {
                this.selected.publicText = value;
              }
            })
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)
      Text('左栏是原文，写入后不再改动。私有概念可以标不翻译。')
        .fontSize(OfficialTokens.font.bodyS)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')

      TextInput({ text: this.selected.untranslatable.join('、'), placeholder: '不翻译的私有概念，用、分隔' })
        .id('translation_untranslatable')
        .fontSize(OfficialTokens.font.bodyM)
        .padding(OfficialTokens.size.gapS)
        .backgroundColor(OfficialTokens.color.secondary)
        .borderRadius(OfficialTokens.radius.small)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.untranslatable = value.split('、')
              .map((part: string): string => part.trim())
              .filter((part: string): boolean => part.length > 0);
          }
        })
      TextArea({ text: this.selected.afterTranslation, placeholder: '翻译之后我自己怎么看（可空）' })
        .id('translation_after')
        .fontSize(OfficialTokens.font.bodyM)
        .height(OfficialTokens.metric.lineBody * 4 - OfficialTokens.metric.gapLVp)
        .padding(OfficialTokens.size.gapS)
        .backgroundColor(OfficialTokens.color.secondary)
        .borderRadius(OfficialTokens.radius.small)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.afterTranslation = value;
          }
        })

      Text('分寸四项')
        .fontSize(OfficialTokens.font.bodyL)
        .fontWeight(FontWeight.Medium)
        .fontColor(OfficialTokens.color.textPrimary)
        .width('100%')
      TextInput({ text: this.selected.measure.audience, placeholder: MEASURE_LABELS[0] })
        .id('measure_audience')
        .fontSize(OfficialTokens.font.bodyM)
        .padding(OfficialTokens.size.gapS)
        .backgroundColor(OfficialTokens.color.secondary)
        .borderRadius(OfficialTokens.radius.small)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.measure.audience = value;
          }
        })
      TextInput({ text: this.selected.measure.angle, placeholder: MEASURE_LABELS[1] })
        .id('measure_angle')
        .fontSize(OfficialTokens.font.bodyM)
        .padding(OfficialTokens.size.gapS)
        .backgroundColor(OfficialTokens.color.secondary)
        .borderRadius(OfficialTokens.radius.small)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.measure.angle = value;
          }
        })
      TextInput({ text: this.selected.measure.consequence, placeholder: MEASURE_LABELS[2] })
        .id('measure_consequence')
        .fontSize(OfficialTokens.font.bodyM)
        .padding(OfficialTokens.size.gapS)
        .backgroundColor(OfficialTokens.color.secondary)
        .borderRadius(OfficialTokens.radius.small)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.measure.consequence = value;
          }
        })
      TextInput({ text: this.selected.measure.honesty, placeholder: MEASURE_LABELS[3] })
        .id('measure_honesty')
        .fontSize(OfficialTokens.font.bodyM)
        .padding(OfficialTokens.size.gapS)
        .backgroundColor(OfficialTokens.color.secondary)
        .borderRadius(OfficialTokens.radius.small)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.measure.honesty = value;
          }
        })

      this.layersBlock()

      Row({ space: OfficialTokens.metric.gapVp }) {
        Text('保存两栏')
          .id('translation_save')
          .fontSize(OfficialTokens.font.bodyM)
          .fontColor(OfficialTokens.color.brand)
          .constraintSize({ minHeight: OfficialTokens.size.touch })
          .padding({ left: OfficialTokens.size.gapS, right: OfficialTokens.size.gapS })
          .onClick(() => {
            this.save();
          })
        Text('确认公共副本')
          .id('translation_release')
          .fontSize(OfficialTokens.font.bodyM)
          .fontColor(this.released ? OfficialTokens.color.brand : OfficialTokens.color.textSecondary)
          .constraintSize({ minHeight: OfficialTokens.size.touch })
          .padding({ left: OfficialTokens.size.gapS, right: OfficialTokens.size.gapS })
          .onClick(() => {
            this.release();
          })
      }
      .width('100%')
      if (this.notice.length > 0) {
        Text(this.notice)
          .id('translation_notice')
          .fontSize(OfficialTokens.font.bodyS)
          .fontColor(this.released ? OfficialTokens.color.brand : OfficialTokens.color.warning)
          .width('100%')
      }
    }
  }

  @Builder
  layersBlock() {
    if (this.selected !== null) {
      Text('情理法三栏')
        .fontSize(OfficialTokens.font.bodyL)
        .fontWeight(FontWeight.Medium)
        .fontColor(OfficialTokens.color.textPrimary)
        .width('100%')
      Text(`${LAYER_LABELS[0]}：${LAYER_CONTENT[0]}`)
        .fontSize(OfficialTokens.font.bodyS)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')
      TextInput({ text: this.selected.layers.law, placeholder: '不可越过的边界' })
        .id('layer_law')
        .fontSize(OfficialTokens.font.bodyM)
        .padding(OfficialTokens.size.gapS)
        .backgroundColor(OfficialTokens.color.secondary)
        .borderRadius(OfficialTokens.radius.small)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.layers.law = value;
          }
        })
      Text(`${LAYER_LABELS[1]}：${LAYER_CONTENT[1]}`)
        .fontSize(OfficialTokens.font.bodyS)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')
      TextInput({ text: this.selected.layers.reason, placeholder: '关系分析、行动约束、后果检查' })
        .id('layer_reason')
        .fontSize(OfficialTokens.font.bodyM)
        .padding(OfficialTokens.size.gapS)
        .backgroundColor(OfficialTokens.color.secondary)
        .borderRadius(OfficialTokens.radius.small)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.layers.reason = value;
          }
        })
      Text(`${LAYER_LABELS[2]}：${LAYER_CONTENT[2]}`)
        .fontSize(OfficialTokens.font.bodyS)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')
      TextInput({ text: this.selected.layers.feeling, placeholder: '具体的人是谁、他的处境、互惠是什么' })
        .id('layer_feeling')
        .fontSize(OfficialTokens.font.bodyM)
        .padding(OfficialTokens.size.gapS)
        .backgroundColor(OfficialTokens.color.secondary)
        .borderRadius(OfficialTokens.radius.small)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.layers.feeling = value;
          }
        })
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(this.others, (item: Other) => {
          Text(item.alias)
            .id(`layer_other_${item.id}`)
            .fontSize(OfficialTokens.font.bodyS)
            .fontColor(this.selected?.layers.otherId === item.id ?
              OfficialTokens.color.onEmphasize : OfficialTokens.color.textSecondary)
            .backgroundColor(this.selected?.layers.otherId === item.id ?
              OfficialTokens.color.emphasize : OfficialTokens.color.secondary)
            .padding(OfficialTokens.size.gapS)
            .margin({ right: OfficialTokens.metric.gapVp, bottom: OfficialTokens.metric.gapVp })
            .borderRadius(OfficialTokens.radius.small)
            .onClick(() => {
              this.pickOther(item);
            })
        }, (item: Other) => `${item.id}_${this.selected?.layers.otherId === item.id ? 1 : 0}`)
      }
      .width('100%')
      Text('检查三栏')
        .id('layer_check')
        .fontSize(OfficialTokens.font.bodyM)
        .fontColor(OfficialTokens.color.brand)
        .constraintSize({ minHeight: OfficialTokens.size.touch })
        .padding({ left: OfficialTokens.size.gapS, right: OfficialTokens.size.gapS })
        .onClick(() => {
          this.checkLayers();
        })
      if (this.report !== null) {
        ForEach(this.report.hints, (line: string) => {
          Text(`· ${line}`)
            .fontSize(OfficialTokens.font.bodyS)
            .fontColor(OfficialTokens.color.warning)
            .width('100%')
        }, (line: string) => line)
        if (this.report.abstractWarning.length > 0) {
          Text(this.report.abstractWarning)
            .id('layer_abstract_warning')
            .fontSize(OfficialTokens.font.bodyS)
            .fontColor(OfficialTokens.color.warning)
            .width('100%')
        }
        if (this.report.reason.length > 0) {
          Text(this.report.reason)
            .id('layer_reason_notice')
            .fontSize(OfficialTokens.font.bodyS)
            .fontColor(OfficialTokens.color.warning)
            .width('100%')
        }
      }
    }
  }

  build() {
    OfficialListCard() {
      Column({ space: OfficialTokens.metric.gapVp }) {
        Text(term('translation'))
          .fontSize(OfficialTokens.font.bodyL)
          .fontWeight(FontWeight.Medium)
          .fontColor(OfficialTokens.color.textPrimary)
          .width('100%')
        ForEach(this.copies, (item: Translation) => {
          this.copyRow(item)
        }, (item: Translation) => `${item.id}_${item.publicText.length}`)
        TextArea({ text: this.privateText, placeholder: '自我语言那一栏' })
          .id('translation_private')
          .fontSize(OfficialTokens.font.bodyM)
          .height(OfficialTokens.metric.lineBody * 4 - OfficialTokens.metric.gapLVp)
          .padding(OfficialTokens.size.gapS)
          .backgroundColor(OfficialTokens.color.secondary)
          .borderRadius(OfficialTokens.radius.small)
          .onChange((value: string) => {
            this.privateText = value;
          })
        Text('建立双栏')
          .id('translation_start')
          .fontSize(OfficialTokens.font.bodyM)
          .fontColor(OfficialTokens.color.brand)
          .constraintSize({ minHeight: OfficialTokens.size.touch })
          .padding({ left: OfficialTokens.size.gapS, right: OfficialTokens.size.gapS })
          .onClick(() => {
            this.start();
          })
        this.editor()
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(OfficialTokens.size.gapL)
    }
  }
}
