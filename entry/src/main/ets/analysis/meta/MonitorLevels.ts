/** The three monitoring strengths the author can pick. */
export type MonitorChoiceLevel = 'full' | 'reduced' | 'silent';

/** The pair of stored values a strength change produces. */
export interface MonitorChoice {
  monitorLevel: MonitorChoiceLevel;
  noReasonMode: boolean;
}

/**
 * Picking a level also leaves no-reason mode: that mode hides every count on its own, so
 * keeping it would contradict the level the author just chose.
 */
export function monitorAfterSelect(level: string): MonitorChoice {
  const safe: MonitorChoiceLevel = level === 'reduced' ? 'reduced' : (level === 'silent' ? 'silent' : 'full');
  return { monitorLevel: safe, noReasonMode: false };
}
/** Leaving for the quiet room records that reasoning is off and lowers monitoring. */
export function noReasonTransition(): MonitorChoice {
  return { noReasonMode: true, monitorLevel: 'silent' };
}