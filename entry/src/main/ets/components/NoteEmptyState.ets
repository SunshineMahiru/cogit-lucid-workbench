import { AppTheme, LINE_HEIGHT } from '../theme/AppTheme';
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
          .fontSize(AppTheme.font.body)
          .fontWeight(FontWeight.Regular)
          .lineHeight(LINE_HEIGHT.body)
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
          .textAlign(TextAlign.Center)
      } else {
        Text(this.title)
          .fontSize(AppTheme.font.subtitle)
          .fontColor(AppTheme.color.textSecondary)
        Text(this.hint)
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.textMuted)
        if (this.actionLabel.length > 0) {
          Text(this.actionLabel)
            .fontSize(AppTheme.font.bodyStrong)
            .fontColor(AppTheme.color.primary)
            .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16, top: AppTheme.spacing.s8, bottom: AppTheme.spacing.s8 })
            .backgroundColor(AppTheme.color.tint)
            .borderRadius(AppTheme.radius.lg)
            .margin({ top: AppTheme.spacing.s4 })
            .onClick(() => {
              this.onAction();
            })
        }
      }
    }
    .width('100%')
    .padding(this.plain ? 0 : AppTheme.spacing.s24)
    .justifyContent(FlexAlign.Center)
    .border(this.dashed && !this.plain ? { width: 1, color: AppTheme.color.borderStrong, style: BorderStyle.Dashed } : { width: 0 })
    .borderRadius(this.dashed && !this.plain ? AppTheme.radius.md : 0)
  }
}
