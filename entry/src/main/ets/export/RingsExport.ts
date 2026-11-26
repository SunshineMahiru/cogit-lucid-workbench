import { formatFileStamp } from './MarkdownText';

/** Prefix of exported year-ring images, kept apart from the shape figure. */
export const RINGS_EXPORT_PREFIX = 'cogit-rings';

/** Builds the year-ring image file name, e.g. cogit-rings-20261127-0845.png. */
export function ringsExportFileName(timestamp: number): string {
  return `${RINGS_EXPORT_PREFIX}-${formatFileStamp(timestamp)}.png`;
}

/** Wraps the outcome of a failed write into the state the page shows. */
export function ringsExportState(errorMessage: string): { figureKept: boolean; reason: string } {
  return { figureKept: true, reason: errorMessage };
}
