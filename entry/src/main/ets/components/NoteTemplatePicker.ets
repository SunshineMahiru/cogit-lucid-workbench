import { NoteTemplate, NoteTemplateId, NOTE_TEMPLATES } from '../note';
import { OfficialTokens } from '../theme/OfficialTokens';

/** Horizontal template chips; the free-form chip stands for a null template. */
@ComponentV2
export struct NoteTemplatePicker {
  @Param selected: NoteTemplateId | null = null;
  @Event onSelect: (templateId: NoteTemplateId | null) => void = () => {};
  @Local activeId: NoteTemplateId | null = null;

  aboutToAppear(): void {
    this.activeId = this.selected;
  }

  @Monitor('selected')
  onSelectedChanged(): void {
    this.activeId = this.selected;
  }

  @Builder
  chip(label: string, templateId: NoteTemplateId | null) {
    Text(label)
      .fontSize(OfficialTokens.font.bodyS)
      .fontColor(this.activeId === templateId ? OfficialTokens.color.onBrand : OfficialTokens.color.textPrimary)
      .padding({
        left: OfficialTokens.size.gapL,
        right: OfficialTokens.size.gapL,
        top: OfficialTokens.size.gapS,
        bottom: OfficialTokens.size.gapS
      })
      .constraintSize({ minHeight: OfficialTokens.size.touch })
      .backgroundColor(this.activeId === templateId ? OfficialTokens.color.brand : OfficialTokens.color.secondary)
      .borderRadius(OfficialTokens.radius.button)
      .textAlign(TextAlign.Center)
      .onClick(() => {
        this.activeId = templateId;
        this.onSelect(templateId);
      })
  }

  build() {
    Scroll() {
      Row({ space: OfficialTokens.metric.gapVp }) {
        this.chip('自由', null)
        ForEach(NOTE_TEMPLATES, (template: NoteTemplate) => {
          this.chip(template.label, template.id)
        }, (template: NoteTemplate) => `${template.id}_${this.activeId === template.id ? 1 : 0}`)
      }
    }
    .scrollable(ScrollDirection.Horizontal)
    .scrollBar(BarState.Off)
    .width('100%')
  }
}
