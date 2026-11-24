import { NoteListItem, securityLevelText } from '../note';
import { SecurityLevel } from '../model/SecurityLevel';
import { AppTheme, FONT_WEIGHT, LINE_HEIGHT } from '../theme/AppTheme';
import { SurfaceFace } from '../theme/Surface';
import { TagChip } from './TagChip';

/**
 * Displays one note in the trace list. A sealed note is a sealed face: lock, level and day only,
 * its title and summary never enter the tree. Every other note is an open face.
 */
@ComponentV2
export struct NoteCard {
  @Param note: NoteListItem = {
    id: '', title: '', summary: '', type: '', tags: [], level: SecurityLevel.LOCAL_ONLY, timestamp: 0, timeLabel: ''
  };
  @Event onTap: () => void = () => {
  };
  /** How long ago this was written; shown only when the hit is an old one. */
  @Param echo: string = '';

  build() {
    Column() {
      if (this.note.level === SecurityLevel.SEALED) {
        SurfaceFace({ form: 'sealed', nodeId: 'trace.item.sealed' }) {
          Row({ space: AppTheme.spacing.s8 }) {
            SymbolGlyph($r('sys.symbol.lock'))
              .id('trace.item.sealed.lock')
              .fontSize(16)
              .fontColor([AppTheme.color.inkQuiet])
            Text(securityLevelText(this.note.level))
              .fontSize(AppTheme.font.body)
              .fontWeight(FONT_WEIGHT.body)
              .lineHeight(LINE_HEIGHT.body)
              .fontColor(AppTheme.color.ink)
            Blank()
            Text(this.note.timeLabel)
              .fontSize(AppTheme.font.caption)
              .fontWeight(FONT_WEIGHT.caption)
              .fontColor(AppTheme.color.inkQuiet)
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
        }
      } else {
        SurfaceFace({ form: 'open', nodeId: 'trace.item.open' }) {
          Row({ space: AppTheme.spacing.s10 }) {
            Column({ space: AppTheme.spacing.s4 }) {
              Row({ space: AppTheme.spacing.s6 }) {
                TagChip({
                  label: this.note.type,
                  tone: AppTheme.color.evBook,
                  surface: AppTheme.color.evBookSurface,
                  selected: true
                })
                Text(this.note.title)
                  .fontSize(AppTheme.font.bodyStrong)
                  .fontWeight(FONT_WEIGHT.bodyStrong)
                  .fontColor(AppTheme.color.ink)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .layoutWeight(1)
              }
              .width('100%')
              Text(this.note.summary)
                .fontSize(AppTheme.font.body)
                .fontWeight(FONT_WEIGHT.body)
                .fontColor(AppTheme.color.inkQuiet)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')
              Text(securityLevelText(this.note.level))
                .fontSize(AppTheme.font.caption)
                .fontWeight(FONT_WEIGHT.caption)
                .fontColor(AppTheme.color.inkQuiet)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Column({ space: AppTheme.spacing.s2 }) {
              Text(this.note.timeLabel)
                .fontSize(AppTheme.font.caption)
                .fontWeight(FONT_WEIGHT.caption)
                .fontColor(AppTheme.color.inkQuiet)
              if (this.echo.length > 0) {
                Text(this.echo)
                  .fontSize(AppTheme.font.caption)
                  .fontWeight(FONT_WEIGHT.caption)
                  .fontColor(AppTheme.color.ink)
              }
            }
            .alignItems(HorizontalAlign.End)
          }
          .width('100%')
          .alignItems(VerticalAlign.Top)
        }
      }
    }
    .width('100%')
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
    .onClick(() => {
      this.onTap();
    })
  }
}
