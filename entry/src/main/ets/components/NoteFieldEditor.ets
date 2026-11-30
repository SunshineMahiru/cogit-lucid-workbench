import { NoteFieldKey, NoteTemplateField } from '../note';
import { OfficialTokens } from '../theme/OfficialTokens';

/** One labelled template field with inline validation feedback. */
@ComponentV2
export struct NoteFieldEditor {
  @Param field: NoteTemplateField = {
    key: NoteFieldKey.BACKGROUND,
    label: '',
    placeholder: '',
    required: false,
    multiline: true
  };
  @Param value: string = '';
  @Param error: string = '';
  @Event onValueChange: (value: string) => void = () => {};

  build() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Row({ space: OfficialTokens.metric.gapSVp }) {
        Text(this.field.label)
          .fontSize(OfficialTokens.font.bodyM)
          .fontColor(OfficialTokens.color.textSecondary)
        if (this.field.required) {
          Text('*')
            .fontSize(OfficialTokens.font.bodyM)
            .fontColor(OfficialTokens.color.warning)
        }
      }
      .width('100%')

      if (this.field.multiline) {
        TextArea({ text: this.value, placeholder: this.field.placeholder })
          .fontSize(OfficialTokens.font.bodyL)
          .height(72)
          .padding(OfficialTokens.size.gapM)
          .backgroundColor(OfficialTokens.color.secondary)
          .borderRadius(OfficialTokens.radius.small)
          .border({ width: OfficialTokens.metric.hairlineVp,
            color: this.error.length > 0 ? OfficialTokens.color.warning : OfficialTokens.color.divider })
          .onChange((value: string) => {
            this.onValueChange(value);
          })
      } else {
        TextInput({ text: this.value, placeholder: this.field.placeholder })
          .fontSize(OfficialTokens.font.bodyM)
          .height(OfficialTokens.size.touch)
          .padding({ left: OfficialTokens.size.gapM, right: OfficialTokens.size.gapM })
          .backgroundColor(OfficialTokens.color.secondary)
          .borderRadius(OfficialTokens.radius.small)
          .border({ width: OfficialTokens.metric.hairlineVp,
            color: this.error.length > 0 ? OfficialTokens.color.warning : OfficialTokens.color.divider })
          .onChange((value: string) => {
            this.onValueChange(value);
          })
      }

      if (this.error.length > 0) {
        Text(this.error)
          .fontSize(OfficialTokens.font.bodyS)
          .fontColor(OfficialTokens.color.warning)
          .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}
