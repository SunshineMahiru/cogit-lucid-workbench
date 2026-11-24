/**
 * Layout and role specs of the mine composite figure: the ring thumbnail with the year in
 * its centre, the three picked lines around it and the three renamed words along its lower
 * edge. Pure keys and measures only; the theme resolves the keys against the live palette.
 */

/** Fixed diameter of the ring thumbnail in vp; the full-page ring shares the same grain. */
const THUMB_DIAMETER = 104;

/** Least distance between a line and the ring, and between the lines, in vp. */
const SENTENCE_GAP = 8;

/** Distance between the words, in vp. */
const WORD_GAP = 8;

export interface ShapeLayout {
  /** Ring thumbnail diameter in vp. */
  thumbDiameter: number;
  /** Smallest canvas the figure may take; the ring never shrinks below its diameter. */
  minCanvas: number;
  /** Gap between a line and the ring, and between the lines, in vp. */
  sentenceGap: number;
  /** Gap between the words, in vp. */
  wordGap: number;
  /** Room one side line may take at this window width, in vp. */
  sideLineMaxWidth: number;
}

export interface ShapeSentenceSpec {
  maxLines: number;
  overflow: string;
  fontKey: string;
  colorKey: string;
  lineHeight: number;
}

export interface ShapeWordSpec {
  fontKey: string;
  colorKey: string;
  lineHeight: number;
  chip: boolean;
}

export interface RingStrokeKeys {
  recorded: string;
  empty: string;
}

export interface ShapeYearSpec {
  fontKey: string;
  weight: string;
  colorKey: string;
  lineHeight: number;
}

/**
 * Measures of the composite figure. The ring keeps its fixed diameter however narrow the
 * window is, so the canvas floor equals that diameter; the side lines take the room the
 * window leaves beside the ring.
 */
export function shapeLayout(windowWidthVp: number = 360): ShapeLayout {
  const sideRoom = Math.max(0, Math.floor((windowWidthVp - THUMB_DIAMETER) / 2) - SENTENCE_GAP);
  return {
    thumbDiameter: THUMB_DIAMETER,
    minCanvas: THUMB_DIAMETER,
    sentenceGap: SENTENCE_GAP,
    wordGap: WORD_GAP,
    sideLineMaxWidth: sideRoom
  };
}

/** The picked lines: body size, ink colour, at most two lines, then an ellipsis. */
export function shapeSentenceSpec(): ShapeSentenceSpec {
  return {
    maxLines: 2,
    overflow: 'ellipsis',
    fontKey: 'body',
    colorKey: 'ink',
    lineHeight: 22
  };
}

/** The renamed words: label size in quiet ink, no chip background, no brand colour. */
export function shapeWordSpec(): ShapeWordSpec {
  return {
    fontKey: 'label',
    colorKey: 'inkQuiet',
    lineHeight: 16,
    chip: false
  };
}

/** Ring stroke keys: recorded weeks carry the author's colour, empty weeks stay pale. */
export function ringStrokeKeys(): RingStrokeKeys {
  return {
    recorded: 'primary',
    empty: 'heatEmpty'
  };
}

/** The year in the centre: display size, Lighter weight, the author's colour. */
export function shapeYearSpec(): ShapeYearSpec {
  return {
    fontKey: 'display',
    weight: 'Lighter',
    colorKey: 'primary',
    lineHeight: 44
  };
}
