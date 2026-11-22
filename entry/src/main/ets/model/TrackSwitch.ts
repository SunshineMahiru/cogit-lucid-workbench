import { SecurityLevel } from './SecurityLevel';

/** The two tracks whose back-and-forth is observed; the other tracks are not merged into them. */
export type Track = 'felt' | 'interpretation';

export const TRACKS: Track[] = ['felt', 'interpretation'];
export const TRACK_LABELS: string[] = ['感受', '解释'];

/** One move of attention from one track to the other while writing a scene. */
export interface TrackSwitch {
  id: string;
  sceneId: string;
  from: Track;
  to: Track;
  at: number;
  level: SecurityLevel;
}

export function createTrackSwitch(sceneId: string, from: Track, to: Track, now: number): TrackSwitch {
  return {
    id: `ts_${now}`,
    sceneId: sceneId,
    from: from,
    to: to,
    at: now,
    level: SecurityLevel.LOCAL_ONLY
  };
}

export function trackLabel(value: Track): string {
  return value === 'felt' ? TRACK_LABELS[0] : TRACK_LABELS[1];
}

export function toTrack(value: string): Track {
  return value === 'interpretation' ? 'interpretation' : 'felt';
}