/**
 * Seven verbal probability bands with deliberate gaps between them, so a band never
 * implies a precision the author did state. A numeric value stays optional alongside.
 */
export type ProbabilityBand =
  | 'remote'
  | 'highly_unlikely'
  | 'unlikely'
  | 'realistic'
  | 'likely'
  | 'highly_likely'
  | 'almost_certain';

export const PROBABILITY_BANDS: ProbabilityBand[] = [
  'remote',
  'highly_unlikely',
  'unlikely',
  'realistic',
  'likely',
  'highly_likely',
  'almost_certain'
];

/** Band edges as percentages; the gaps between bands are intentional. */
export interface BandRange {
  min: number;
  max: number;
}

export function bandRange(band: ProbabilityBand): BandRange {
  if (band === 'remote') {
    return { min: 0, max: 5 };
  }
  if (band === 'highly_unlikely') {
    return { min: 10, max: 20 };
  }
  if (band === 'unlikely') {
    return { min: 25, max: 35 };
  }
  if (band === 'realistic') {
    return { min: 40, max: 50 };
  }
  if (band === 'likely') {
    return { min: 55, max: 75 };
  }
  if (band === 'highly_likely') {
    return { min: 80, max: 90 };
  }
  return { min: 95, max: 100 };
}

export function bandText(band: ProbabilityBand): string {
  if (band === 'remote') {
    return '极小可能';
  }
  if (band === 'highly_unlikely') {
    return '很不可能';
  }
  if (band === 'unlikely') {
    return '不太可能';
  }
  if (band === 'realistic') {
    return '有可能';
  }
  if (band === 'likely') {
    return '较可能';
  }
  if (band === 'highly_likely') {
    return '很可能';
  }
  return '几乎确定';
}

/** Label with its range, shown wherever a band is picked or displayed. */
export function bandLabel(band: ProbabilityBand): string {
  const range = bandRange(band);
  return `${bandText(band)} ${range.min}–${range.max}%`;
}

/** Midpoint as a fraction in 0..1, used when a band feeds calibration. */
export function bandMidpoint(band: ProbabilityBand): number {
  const range = bandRange(band);
  return (range.min + range.max) / 200;
}

/** Narrows a stored value; empty and unknown read as not stated. */
export function toProbabilityBand(value: string): ProbabilityBand | '' {
  for (const band of PROBABILITY_BANDS) {
    if (band === value) {
      return band;
    }
  }
  return '';
}