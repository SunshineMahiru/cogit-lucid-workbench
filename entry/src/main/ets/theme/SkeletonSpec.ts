/**
 * Shape and colour spec for static skeleton placeholders.
 * Bars take the track colour and blocks the heat-empty colour; never brand colours,
 * never text, never animation.
 */

/** One list card row: title bar, summary bar and a time-chip shape. */
export interface SkeletonRow {
  titlePercent: number;
  summaryPercent: number;
  timePercent: number;
}

/** Colour keys resolved through AppTheme by the Skeleton component. */
export interface SkeletonColorKeys {
  bar: string;
  block: string;
}

/** Full spec for one skeleton surface. */
export interface SkeletonSpec {
  rows: SkeletonRow[];
  blocks: string[];
  colorKeys: SkeletonColorKeys;
  animated: boolean;
}

const CARD_ROW: SkeletonRow = { titlePercent: 60, summaryPercent: 90, timePercent: 20 };
const NEUTRAL_COLORS: SkeletonColorKeys = { bar: 'track', block: 'heatEmpty' };

/**
 * Builds the placeholder spec for one surface: three card rows for the note list,
 * three chart blocks for the remote section, or one card block for the dashboard.
 */
export function skeletonSpec(surface: string): SkeletonSpec {
  if (surface === 'remote') {
    return { rows: [], blocks: ['axis', 'bars', 'scatter'], colorKeys: NEUTRAL_COLORS, animated: false };
  }
  if (surface === 'block') {
    return { rows: [], blocks: ['card'], colorKeys: NEUTRAL_COLORS, animated: false };
  }
  return { rows: [CARD_ROW, CARD_ROW, CARD_ROW], blocks: [], colorKeys: NEUTRAL_COLORS, animated: false };
}