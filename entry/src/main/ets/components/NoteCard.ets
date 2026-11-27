import { NoteListItem, securityLevelText } from '../note';
import { materialsOfKind } from '../note/TrackMaterials';
import { ExperienceMaterial } from '../model/ExperienceMaterial';
import { SecurityLevel } from '../model/SecurityLevel';
import { AppTheme, FONT_WEIGHT, LINE_HEIGHT } from '../theme/AppTheme';
import { SurfaceFace, ROLE_LINE_HEIGHT } from '../theme/Surface';
import { traceFaceTracks } from '../theme/Breakpoints';
import { formatMonthDayTime } from '../analysis/time/DateTime';
import { actionReasonGap } from '../analysis/note/ActionReason';

/**
 * Displays one note in the trace list. A sealed note is a sealed face: lock, level and day only,
 * its title and summary never enter the tree. Every other note is an open face whose materials
 * take the measure of their track: fact leads with its time, feeling breathes, body reads at the
 * right edge, and an existing action stands before its reason.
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

  private materials(kind: string): ExperienceMaterial[] {
    return materialsOfKind(this.note.materials, kind);
  }

  @Builder
  trackLine(kind: string, material: ExperienceMaterial) {
    if (material.level === SecurityLevel.SEALED) {
      Row({ space: AppTheme.spacing.s6 }) {
        SymbolGlyph($r('sys.symbol.lock')).fontSize(14).fontColor([AppTheme.color.inkQuiet])
        Text(securityLevelText(material.level))
          .fontSize(AppTheme.font.caption)
          .fontWeight(FONT_WEIGHT.caption)
          .lineHeight(ROLE_LINE_HEIGHT.label)
          .fontColor(AppTheme.color.inkQuiet)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    } else if (kind === 'scene') {
      Column({ space: AppTheme.spacing.s2 }) {
        Text(formatMonthDayTime(material.observedAt))
          .fontSize(AppTheme.font.caption)
          .fontWeight(FONT_WEIGHT.caption)
          .lineHeight(ROLE_LINE_HEIGHT.label)
          .fontColor(AppTheme.color.inkQuiet)
        Text(material.text)
          .fontSize(AppTheme.font.body)
          .lineHeight(ROLE_LINE_HEIGHT.fact)
          .fontColor(AppTheme.color.ink)
          .width('100%')
      }
      .width('100%')
      .padding({ bottom: AppTheme.spacing.s6 })
      .border({ width: { bottom: 0.5 }, color: AppTheme.color.border })
      .alignItems(HorizontalAlign.Start)
    } else if (kind === 'feeling') {
      Text(material.text)
        .fontSize(AppTheme.font.bodyStrong)
        .fontWeight(FONT_WEIGHT.bodyStrong)
        .lineHeight(ROLE_LINE_HEIGHT.feeling)
        .fontColor(AppTheme.color.ink)
        .width('100%')
        .padding({ left: AppTheme.spacing.s8, right: AppTheme.spacing.s8 })
    } else if (kind === 'body') {
      Text(material.text)
        .fontSize(AppTheme.font.reading)
        .fontWeight(FONT_WEIGHT.reading)
        .lineHeight(LINE_HEIGHT.reading)
        .fontColor(AppTheme.color.ink)
        .width('100%')
        .textAlign(TextAlign.End)
    } else {
      Column({ space: AppTheme.spacing.s2 }) {
        Text(material.text)
          .fontSize(AppTheme.font.body)
          .lineHeight(LINE_HEIGHT.body)
          .fontColor(AppTheme.color.ink)
          .width('100%')
        if ((material.reasonText ?? '').trim().length > 0) {
          Text(material.reasonText ?? '')
            .fontSize(AppTheme.font.body)
            .lineHeight(LINE_HEIGHT.body)
            .fontColor(AppTheme.color.ink)
            .width('100%')
        }
        if (actionReasonGap(material).length > 0) {
          Text(actionReasonGap(material))
            .fontSize(AppTheme.font.note)
            .lineHeight(LINE_HEIGHT.note)
            .fontColor(AppTheme.color.inkQuiet)
            .width('100%')
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  headerRow() {
    Row({ space: AppTheme.spacing.s6 }) {
      Text(this.note.type)
        .fontSize(AppTheme.font.caption)
        .fontWeight(FONT_WEIGHT.caption)
        .lineHeight(ROLE_LINE_HEIGHT.label)
        .fontColor(AppTheme.color.inkQuiet)
      Blank()
      Text(this.note.timeLabel)
        .fontSize(AppTheme.font.caption)
        .fontWeight(FONT_WEIGHT.caption)
        .lineHeight(ROLE_LINE_HEIGHT.label)
        .fontColor(AppTheme.color.inkQuiet)
      Text(securityLevelText(this.note.level))
        .fontSize(AppTheme.font.caption)
        .fontWeight(FONT_WEIGHT.caption)
        .lineHeight(ROLE_LINE_HEIGHT.label)
        .fontColor(AppTheme.color.inkQuiet)
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }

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
              .fontColor(AppTheme.color.inkQuiet)
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
        }
      } else {
        SurfaceFace({ form: 'open', nodeId: 'trace.item.open', contentPadding: AppTheme.spacing.s16 }) {
          Column({ space: AppTheme.spacing.s8 }) {
            this.headerRow()
            if (this.note.materials !== undefined && this.note.materials.length > 0) {
              ForEach(traceFaceTracks(), (kind: string) => {
                ForEach(this.materials(kind), (material: ExperienceMaterial) => {
                  this.trackLine(kind, material)
                }, (material: ExperienceMaterial) => `${this.note.id}_${material.id}`)
              }, (kind: string) => `${this.note.id}_${kind}`)
            } else {
              Column({ space: AppTheme.spacing.s4 }) {
                if (this.note.title.length > 0) {
                  Text(this.note.title)
                    .fontSize(AppTheme.font.bodyStrong)
                    .fontWeight(FONT_WEIGHT.bodyStrong)
                    .fontColor(AppTheme.color.ink)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .width('100%')
                }
                Text(this.note.summary)
                  .fontSize(AppTheme.font.body)
                  .lineHeight(LINE_HEIGHT.body)
                  .fontColor(AppTheme.color.inkQuiet)
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
            if (this.echo.length > 0) {
              Text(this.echo)
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.ink)
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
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
