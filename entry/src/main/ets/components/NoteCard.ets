import { NoteListItem, securityLevelText } from '../note';
import { SecurityLevel } from '../model/SecurityLevel';
import { AppTheme } from '../theme/AppTheme';

/**
 * One row of a trace list. Every note keeps the same shape: a time and one line of summary;
 * a sealed note keeps only the lock, its level and the time, and never its text.
 */
@ComponentV2
export struct NoteCard {
  @Param note: NoteListItem = {
    id: '', title: '', summary: '', type: '', tags: [], level: SecurityLevel.LOCAL_ONLY,
    timestamp: 0, timeLabel: '', materials: []
  };
  @Event onTap: () => void = () => {
  };
  /** How long ago this was written; shown only when the hit is an old one. */
  @Param echo: string = '';

  @Builder
  sealedRow() {
    Row({ space: AppTheme.spacing.s8 }) {
      SymbolGlyph($r('sys.symbol.lock'))
        .id('trace.item.sealed.lock')
        .fontSize(14)
        .fontColor([AppTheme.color.inkQuiet])
      Text(securityLevelText(this.note.level))
        .fontSize(AppTheme.font.caption)
        .fontWeight(FontWeight.Medium)
        .lineHeight(18)
        .fontColor(AppTheme.color.inkQuiet)
      Blank()
      Text(this.note.timeLabel)
        .fontSize(AppTheme.font.note)
        .lineHeight(18)
        .fontColor(AppTheme.color.inkQuiet)
    }
    .id('trace.item.sealed')
    .width('100%')
    .height(AppTheme.spacing.touch)
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  openRow() {
    Row({ space: AppTheme.spacing.s8 }) {
      Text(this.note.timeLabel)
        .fontSize(AppTheme.font.note)
        .lineHeight(18)
        .fontColor(AppTheme.color.inkQuiet)
        .width(80)
        .maxLines(1)
      if (this.echo.length > 0) {
        Text(this.echo)
          .fontSize(AppTheme.font.note)
          .lineHeight(18)
          .fontColor(AppTheme.color.inkQuiet)
      }
      Text(this.note.summary.length > 0 ? this.note.summary : this.note.title)
        .fontSize(AppTheme.font.body)
        .lineHeight(22)
        .fontColor(AppTheme.color.ink)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
    }
    .id('trace.item.open')
    .width('100%')
    .height(AppTheme.spacing.touch)
    .alignItems(VerticalAlign.Center)
  }

  build() {
    Column() {
      if (this.note.level === SecurityLevel.SEALED) {
        this.sealedRow()
      } else {
        this.openRow()
      }
    }
    .width('100%')
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
    .onClick(() => {
      this.onTap();
    })
  }
}
