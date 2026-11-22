import { AppTheme } from '../theme/AppTheme';
import { ModelService } from '../claim/ModelService';
import { ModelVersion } from '../model/ModelVersion';
import { ChoiceChip } from './ChoiceChip';

/** Names the model version a record tests; nothing is linked until the author picks one. */
@ComponentV2
export struct ModelPicker {
  @Param selectedId: string = '';
  @Param idPrefix: string = 'model_pick';
  @Event onPick: (modelId: string) => void = () => {
  };
  @Local models: ModelVersion[] = [];

  aboutToAppear(): void {
    this.load();
  }

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.models = [];
      return;
    }
    try {
      const service = await ModelService.open(hostContext);
      this.models = await service.recent(20);
    } catch (error) {
      this.models = [];
    }
  }

  build() {
    Column({ space: AppTheme.spacing.s6 }) {
      Text('它检验哪个模型')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
      if (this.models.length === 0) {
        Text('还没有模型，先去模型页写一个可失效的假设。')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      } else {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.models, (item: ModelVersion) => {
            ChoiceChip({
              label: `v${item.version} ${item.title}`,
              chipId: `${this.idPrefix}_${item.id}`,
              selected: this.selectedId === item.id,
              onTap: () => {
                this.onPick(item.id);
              }
            })
          }, (item: ModelVersion) => `${item.id}_${this.selectedId === item.id ? 1 : 0}`)
        }
        .width('100%')
      }
      Text('未指定模型时，结算、回应与结论都不会触及任何模型。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}