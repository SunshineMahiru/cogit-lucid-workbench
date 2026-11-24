import { formatFileStamp } from './MarkdownText';

/** Prefix of exported figure images, kept apart from markdown documents. */
export const SHAPE_EXPORT_PREFIX = 'cogit-shape';

/** Level and kind of one item heading into the exported figure image. */
export interface ShapeExportItem {
  /** Security level of the source record; sealed never enters an image. */
  level?: string;
  /** Material kind; 'voice' marks another person's own statement. */
  kind?: string;
  /** Deleted sources never enter the image. */
  deleted?: boolean;
}

/**
 * What may enter the exported figure image. Sealed records and the other person's own
 * statements stay on the device whatever else changes; everything else may be captured.
 */
export function shapeExportFilter(item: ShapeExportItem): boolean {
  if (item.deleted === true) {
    return false;
  }
  if (item.kind === 'voice') {
    return false;
  }
  return (item.level ?? '').toUpperCase() !== 'SEALED';
}

/** State after an export attempt; the figure stays on screen whatever happened to the file. */
export interface ShapeExportState {
  figureKept: boolean;
  /** Empty when the export succeeded; otherwise a reason the author can read. */
  reason: string;
}

/** Wraps the outcome of a failed write into the state the figure shows. */
export function shapeExportState(errorMessage: string): ShapeExportState {
  return {
    figureKept: true,
    reason: errorMessage
  };
}

/** Builds the image file name from the export time, e.g. cogit-shape-20261125-0845.png. */
export function shapeExportFileName(timestamp: number): string {
  return `${SHAPE_EXPORT_PREFIX}-${formatFileStamp(timestamp)}.png`;
}
