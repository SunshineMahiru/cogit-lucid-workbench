import { MyInference, OtherReply, OtherVoice } from '../../model/Other';
import { JointPractice } from '../../model/JointPractice';
import { formatDate } from '../time/DateTime';

/** The four kinds of moment one person's page shows, kept apart by source. */
export type OtherTimelineKind = 'voice' | 'fact' | 'held' | 'reply';

export interface OtherTimelineEntry {
  id: string;
  kind: OtherTimelineKind;
  at: number;
}

export interface OtherTimelineDay {
  date: string;
  entries: OtherTimelineEntry[];
}

/** Newest first; each kind keeps its own date field (saidAt, createdAt, repliedAt). */
export function mergeOtherTimeline(voices: OtherVoice[], inferences: MyInference[],
  joints: JointPractice[], replies: OtherReply[]): OtherTimelineEntry[] {
  const entries: OtherTimelineEntry[] = [];
  for (const voice of voices) {
    entries.push({ id: voice.id, kind: 'voice', at: voice.saidAt });
  }
  for (const inference of inferences) {
    entries.push({ id: inference.id, kind: 'held', at: inference.createdAt });
  }
  for (const joint of joints) {
    entries.push({ id: joint.id, kind: 'fact', at: joint.createdAt });
  }
  for (const reply of replies) {
    entries.push({ id: reply.id, kind: 'reply', at: reply.repliedAt });
  }
  entries.sort((left: OtherTimelineEntry, right: OtherTimelineEntry): number => right.at - left.at);
  return entries;
}

/** The one grouping pass; callers never walk dates themselves. */
export function groupOtherTimeline(entries: OtherTimelineEntry[]): OtherTimelineDay[] {
  const days: OtherTimelineDay[] = [];
  for (const entry of entries) {
    const date = formatDate(entry.at);
    const last = days.length === 0 ? null : days[days.length - 1];
    if (last !== null && last.date === date) {
      last.entries.push(entry);
    } else {
      days.push({ date: date, entries: [entry] });
    }
  }
  return days;
}

export function otherTimeline(voices: OtherVoice[], inferences: MyInference[],
  joints: JointPractice[], replies: OtherReply[]): OtherTimelineDay[] {
  return groupOtherTimeline(mergeOtherTimeline(voices, inferences, joints, replies));
}
