import { ExperienceMaterial } from '../model/ExperienceMaterial';
import { SecurityLevel } from '../model/SecurityLevel';

/** Row model rendered by the note list. */
export interface NoteListItem {
  id: string;
  title: string;
  /** Single-line preview of the stored content */
  summary: string;
  /** Typed materials kept with this note, grouped by kind where the row shows its four tracks */
  materials?: ExperienceMaterial[];
  /** Event type, matching the template label or the free-form type */
  type: string;
  tags: string[];
  /** Relation ids referenced by the note; used by plan link suggestions */
  relatedRelationIds?: string[];
  level: SecurityLevel;
  timestamp: number;
  /** Revision number of the note, 1 for an original */
  version?: number;
  /** Short display time: HH:mm for today, MM-DD HH:mm otherwise */
  timeLabel: string;
}
