import { TrackSwitch } from '../../model/TrackSwitch';

export interface TrackRatioThresholds {
  /** Moves needed before the notice may appear. */
  minMoves: number;
  /** At or above this ratio the notice appears. */
  highRatio: number;
}

/** Synthetic defaults shipped in the repo; the author's own values live in local settings. */
export function defaultTrackThresholds(): TrackRatioThresholds {
  return { minMoves: 6, highRatio: 3 };
}

export interface TrackRatio {
  feltToInterpretation: number;
  interpretationToFelt: number;
  /** Null when nothing came back the other way; a ratio is never invented from a zero. */
  ratio: number | null;
  notice: string;
  cannotSay: string[];
}

/**
 * Whether feeling was allowed to develop before it became a cognitive resource. The
 * four tracks staying separate is the structural guard; this ratio is the behavioural
 * observation of the same thing.
 */
export function trackRatio(switches: TrackSwitch[],
  thresholds: TrackRatioThresholds = defaultTrackThresholds()): TrackRatio {
  let forward = 0;
  let backward = 0;
  for (const item of switches) {
    if (item.from === item.to) {
      continue;
    }
    if (item.from === 'felt' && item.to === 'interpretation') {
      forward += 1;
    } else if (item.from === 'interpretation' && item.to === 'felt') {
      backward += 1;
    }
  }
  const total = forward + backward;
  const ratio = backward === 0 ? null : forward / backward;
  const high = ratio !== null && total >= thresholds.minMoves && ratio >= thresholds.highRatio;
  const neverReturned = backward === 0 && forward >= thresholds.minMoves;
  return {
    feltToInterpretation: forward,
    interpretationToFelt: backward,
    ratio: ratio,
    notice: high || neverReturned ? '感受尚未展开就已成为认知资源。' : '',
    cannotSay: [
      '这个比值不说明感受是否充分',
      '它观察的是写作时的注意力走向，不评价内容'
    ]
  };
}