import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from './Feedback';
import { ActService } from '../act/ActService';
import { SCALES, Scale, ScaleView, scaleLabel, scaleQuestion } from '../model/ScaleView';
import { ScaleCoverage } from '../analysis/act/ScaleCoverage';
import { term } from '../settings/Terms';

/** Five projections of one scene, one column at a time; any of them may stay empty. */
@ComponentV2
export struct ScalePanel {
  @Require @Param sceneId: string;
  @Local expanded: boolean = false;
  @Local views: ScaleView[] = [];
  @Local activeScale: Scale = 'individual';
  @Local text: string = '';
  @Local coverage: ScaleCoverage | null = null;

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.sceneId.length === 0) {
      this.views = [];
      return;
    }
    try {
      const service = await ActService.open(hostContext);
      this.views = await service.scaleViews(this.sceneId);
      this.coverage = await service.coverage();
      this.text = this.textFor(this.activeScale);
    } catch (error) {
      this.views = [];
    }
  }

  private textFor(scale: Scale): string {
    const found = this.views.find((item: ScaleView): boolean => item.scale === scale);
    return found === undefined ? '' : found.text;
  }

  private written(scale: Scale): boolean {
    return this.textFor(scale).trim().length > 0;
  }

  private async toggle(): Promise<void> {
    this.expanded = !this.expanded;
    if (this.expanded) {
      await this.load();
    }
  }

  private async pick(scale: Scale): Promise<void> {
    this.activeScale = scale;
    this.text = this.textFor(scale);
  }

  private async save(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await ActService.open(hostContext);
      await service.saveScaleView(this.sceneId, this.activeScale, this.text);
      this.views = await service.scaleViews(this.sceneId);
      this.coverage = await service.coverage();
    } catch (error) {
      showFeedback(this.getUIContext(), '尺度保存失败');
    }
  }

  private coverageText(): string {
    if (this.coverage === null || this.coverage.ratio === null) {
      return '近三十天还没有现场，覆盖度留空。';
    }
    const percent = Math.round(this.coverage.ratio * 100);
    return `近三十天 ${this.coverage.scenes} 个现场里，${this.coverage.multiScaleScenes} 个写过两个以上尺度（${percent}%）。`;
  }

  build() {
    Column({ space: OfficialTokens.metric.gapMVp }) {
      Text(this.expanded ? `收起${term('scale')}` : `换个${term('scale')}看`)
        .id(`scale_toggle_${this.sceneId}`)
        .fontSize(OfficialTokens.font.captionL)
        .fontColor(OfficialTokens.color.brand)
        .padding(OfficialTokens.size.gapM)
        .onClick(() => {
          this.toggle();
        })
      if (this.expanded) {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(SCALES, (value: Scale) => {
            Text(this.written(value) ? `${scaleLabel(value)}·已写` : scaleLabel(value))
              .id(`scale_chip_${this.sceneId}_${value}`)
              .fontSize(OfficialTokens.font.captionL)
              .fontColor(this.activeScale === value ? OfficialTokens.color.onEmphasize : OfficialTokens.color.textSecondary)
              .backgroundColor(this.activeScale === value ? OfficialTokens.color.emphasize : OfficialTokens.color.page)
              .padding(OfficialTokens.size.gapL)
              .margin({ right: OfficialTokens.size.gapM, bottom: OfficialTokens.size.gapM })
              .borderRadius(OfficialTokens.radius.small)
              .onClick(() => {
                this.pick(value);
              })
          }, (value: Scale) =>
            `${value}_${this.activeScale === value ? 1 : 0}_${this.written(value) ? 1 : 0}`)
        }
        .width('100%')
        Text(scaleQuestion(this.activeScale))
          .fontSize(OfficialTokens.font.captionL)
          .fontColor(OfficialTokens.color.textFourth)
          .width('100%')
        TextArea({ text: this.text, placeholder: '这一尺度上看到的（可留空）' })
          .id(`scale_text_${this.sceneId}`)
          .fontSize(OfficialTokens.font.captionL)
          .height(80)
          .padding(OfficialTokens.size.gapL)
          .backgroundColor(OfficialTokens.color.page)
          .borderRadius(OfficialTokens.radius.small)
          .onChange((value: string) => {
            this.text = value;
          })
        Text('写完即存')
          .id(`scale_save_${this.sceneId}`)
          .fontSize(OfficialTokens.font.captionL)
          .fontColor(OfficialTokens.color.brand)
          .padding(OfficialTokens.size.gapL)
          .onClick(() => {
            this.save();
          })
        Text(this.coverageText())
          .fontSize(OfficialTokens.font.captionL)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
        if (this.coverage !== null && this.coverage.notice.length > 0) {
          Text(this.coverage.notice)
            .id(`scale_notice_${this.sceneId}`)
            .fontSize(OfficialTokens.font.captionL)
            .fontColor(OfficialTokens.color.warning)
            .width('100%')
        }
        if (this.coverage !== null) {
          ForEach(this.coverage.cannotSay, (line: string) => {
            Text(`· ${line}`)
              .fontSize(OfficialTokens.font.captionL)
              .fontColor(OfficialTokens.color.textFourth)
              .width('100%')
          }, (line: string) => line)
        }
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}