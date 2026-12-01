import { LINE_HEIGHT } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { setPageEmpty } from '../settings/PageBackgroundBus';

/** Shared empty state for filtered or empty note lists. */
@ComponentV2
export struct NoteEmptyState {
  @Param title: string = '';
  @Param hint: string = '';
  @Param actionLabel: string = '';
  @Param dashed: boolean = false;
  /** One sentence set as body on the page, used by the timeline when nothing has been written. */
  @Param plain: boolean = false;
  /** False when the page still shows real content next to this state, e.g. an embedded dashboard. */
  @Param markPageEmpty: boolean = true;
  @Event onAction: () => void = () => {};
  private markedEmpty: boolean = false;

  aboutToAppear(): void {
    if (this.markPageEmpty) {
      this.markedEmpty = true;
      setPageEmpty(true);
    }
  }

  aboutToDisappear(): void {
    if (this.markedEmpty) {
      this.markedEmpty = false;
      setPageEmpty(false);
    }
  }

  build() {
    Column({ space: 8 }) {
      if (this.plain) {
        Text(this.hint)
          .fontSize(OfficialTokens.font.bodyM)
          .fontWeight(FontWeight.Regular)
          .lineHeight(LINE_HEIGHT.body)
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
          .textAlign(TextAlign.Center)
      } else {
        Text(this.title)
          .fontSize(OfficialTokens.font.bodyM)
          .fontColor(OfficialTokens.color.textPrimary)
        Text(this.hint)
          .fontSize(OfficialTokens.font.captionL)
          .fontColor(OfficialTokens.color.textTertiary)
        if (this.actionLabel.length > 0) {
          Text(this.actionLabel)
            .fontSize(OfficialTokens.font.bodyM)
            .fontColor(OfficialTokens.color.onEmphasize)
            .padding({ left: OfficialTokens.size.gapL, right: OfficialTokens.size.gapL })
            .constraintSize({ minHeight: OfficialTokens.metric.compactActionVp })
            .backgroundColor(OfficialTokens.color.emphasize)
            .borderRadius(OfficialTokens.metric.compactActionVp / 2)
            .margin({ top: OfficialTokens.size.gapS })
            .onClick(() => {
              this.onAction();
            })
        }
      }
    }
    .width('100%')
    .padding(this.plain ? 0 : OfficialTokens.size.gapL)
    .justifyContent(FlexAlign.Center)
    .border(this.dashed && !this.plain ? { width: 1, color: OfficialTokens.color.divider, style: BorderStyle.Dashed } : { width: 0 })
    .borderRadius(this.dashed && !this.plain ? OfficialTokens.metric.radiusCardVp : 0)
  }
}
