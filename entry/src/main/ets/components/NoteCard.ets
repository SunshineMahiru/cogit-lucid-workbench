import { NoteListItem, securityLevelText } from '../note';
import { SecurityLevel } from '../model/SecurityLevel';
import { OfficialListRow } from './OfficialBlocks';

/**
 * One row of a trace list. Every note keeps the same official list-item shape: the summary line
 * over its time; a sealed note keeps only the lock, its level and the time, and never its text.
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

  private isSealed(): boolean {
    return this.note.level === SecurityLevel.SEALED;
  }

  /** Main line: the summary, or the sealed note's level; never the text of a sealed note. */
  private primaryLine(): string {
    if (this.isSealed()) {
      return securityLevelText(this.note.level);
    }
    return this.note.summary.length > 0 ? this.note.summary : this.note.title;
  }

  /** Second line: the written time, with the search echo appended for an old hit. */
  private secondaryLine(): string {
    if (this.echo.length > 0) {
      return `${this.note.timeLabel} · ${this.echo}`;
    }
    return this.note.timeLabel;
  }

  /** Screen readers get the visible sentence of the row, sealed or open. */
  private rowAccessibility(): string {
    if (this.isSealed()) {
      return securityLevelText(this.note.level);
    }
    return this.primaryLine();
  }

  build() {
    OfficialListRow({
      rowId: this.isSealed() ? 'trace.item.sealed' : 'trace.item.open',
      primaryText: this.primaryLine(),
      secondaryText: this.secondaryLine(),
      symbolIcon: this.isSealed() ? $r('sys.symbol.lock') : undefined,
      a11yText: this.rowAccessibility(),
      onTap: () => {
        this.onTap();
      }
    })
  }
}
