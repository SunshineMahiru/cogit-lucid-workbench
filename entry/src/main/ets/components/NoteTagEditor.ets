import { OfficialTokens } from '../theme/OfficialTokens';

/** Tag chips with a separate input row for adding a custom tag. */
@ComponentV2
export struct NoteTagEditor {
  @Param tags: string[] = [];
  /** Tags used on earlier notes; picking one appends it to the note. */
  @Param recentTags: string[] = [];
  @Event onAdd: (tag: string) => void = () => {};
  @Event onRemove: (tag: string) => void = () => {};
  @Event onPickRecent: (tag: string) => void = () => {};
  @Local draftTag: string = '';

  private submit(): void {
    const value = this.draftTag.trim();
    if (value.length === 0) {
      return;
    }
    this.onAdd(value);
    this.draftTag = '';
  }

  private canSubmit(): boolean {
    return this.draftTag.trim().length > 0;
  }

  /** Recent tags not already on this note. */
  private pickableRecent(): string[] {
    const items: string[] = [];
    for (const tag of this.recentTags) {
      if (!this.tags.includes(tag) && !items.includes(tag)) {
        items.push(tag);
      }
    }
    return items;
  }

  build() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Text('添加标签')
        .fontSize(OfficialTokens.font.bodyL)
        .fontColor(OfficialTokens.color.textSecondary)
        .width('100%')

      if (this.tags.length > 0) {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.tags, (tag: string) => {
            Text(`${tag} ×`)
              .fontSize(OfficialTokens.font.bodyM)
              .fontColor(OfficialTokens.color.brand)
              .padding({ left: OfficialTokens.size.gapL, right: OfficialTokens.size.gapL,
                top: OfficialTokens.size.gapS, bottom: OfficialTokens.size.gapS })
              .backgroundColor(OfficialTokens.color.emphasize)
              .borderRadius(OfficialTokens.radius.small)
              .margin({ right: OfficialTokens.size.gapM, bottom: OfficialTokens.size.gapS })
              .onClick(() => {
                this.onRemove(tag);
              })
          }, (tag: string) => tag)
        }
        .width('100%')
      }

      Row({ space: OfficialTokens.metric.gapVp }) {
        TextInput({ text: this.draftTag, placeholder: '输入标签，回车添加' })
          .layoutWeight(1)
          .height(OfficialTokens.size.touch)
          .fontSize(OfficialTokens.font.bodyL)
          .padding({ left: OfficialTokens.size.gapM, right: OfficialTokens.size.gapM })
          .backgroundColor(OfficialTokens.color.secondary)
          .borderRadius(OfficialTokens.radius.small)
          .border({ width: OfficialTokens.metric.hairlineVp, color: OfficialTokens.color.divider })
          .maxLength(12)
          .accessibilityText('输入新标签')
          .onChange((value: string) => {
            this.draftTag = value;
          })
          .onSubmit(() => {
            this.submit();
          })
        Text('添加')
          .fontSize(OfficialTokens.font.bodyL)
          .fontWeight(FontWeight.Medium)
          .fontColor(OfficialTokens.color.onBrand)
          .opacity(this.canSubmit() ? 1 : 0.4)
          .height(OfficialTokens.metric.captureActionVp)
          .padding({ left: OfficialTokens.size.gapL, right: OfficialTokens.size.gapL })
          .backgroundColor(OfficialTokens.color.brand)
          .borderRadius(OfficialTokens.metric.captureActionVp / 2)
          .textAlign(TextAlign.Center)
          .accessibilityText('添加标签')
          .onClick(() => {
            this.submit();
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (this.pickableRecent().length > 0) {
        Column({ space: OfficialTokens.metric.gapSVp }) {
          Text('最近用过')
            .fontSize(OfficialTokens.font.captionL)
            .fontColor(OfficialTokens.color.textFourth)
            .width('100%')
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.pickableRecent(), (tag: string) => {
              Text(tag)
                .fontSize(OfficialTokens.font.captionL)
                .fontColor(OfficialTokens.color.brand)
                .padding({ left: OfficialTokens.size.gapL, right: OfficialTokens.size.gapL,
                  top: OfficialTokens.size.gapS, bottom: OfficialTokens.size.gapS })
                .backgroundColor(OfficialTokens.color.emphasize)
                .borderRadius(OfficialTokens.radius.small)
                .margin({ right: OfficialTokens.size.gapM, bottom: OfficialTokens.size.gapS })
                .id(`tag_recent_${tag}`)
                .onClick(() => {
                  this.onPickRecent(tag);
                })
            }, (tag: string) => tag)
          }
          .width('100%')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}
