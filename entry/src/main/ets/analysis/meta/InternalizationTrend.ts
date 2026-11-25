/** One window of the three quantities the app produces about its own behaviour. */
export interface InternalizationWindow {
  mandatorySteps: number;
  repeatedPrompts: number;
  metaShare: number | null;
}

/** Which way the latest window moved against the one before it. */
export interface InternalizationTrend {
  allDown: boolean;
  anyUp: boolean;
  mixed: boolean;
}

/** Advice only: the app never raises its own monitoring level from these quantities. */
export interface InternalizationAdvice {
  autoRaise: boolean;
  suggestLower: boolean;
}

/** What a run starts with when the app reduces its own defaults. */
export interface ReducedDefaults {
  promptVisible: boolean;
  openSteps: number[];
}

/**
 * Compares each quantity against the previous window. A null meta share on either side
 * takes that quantity out of the comparison: it is neither a fall nor a rise.
 */
export function internalizationTrend(current: InternalizationWindow,
  previous: InternalizationWindow): InternalizationTrend {
  const moves: number[] = [];
  moves.push(compare(current.mandatorySteps, previous.mandatorySteps));
  moves.push(compare(current.repeatedPrompts, previous.repeatedPrompts));
  if (current.metaShare !== null && previous.metaShare !== null) {
    moves.push(compare(current.metaShare, previous.metaShare));
  }
  const anyUp = moves.some((move: number): boolean => move > 0);
  const allDown = !anyUp && moves.every((move: number): boolean => move < 0);
  return {
    allDown: allDown,
    anyUp: anyUp,
    mixed: !allDown && !anyUp
  };
}

/**
 * Reduced defaults need both a fall on every comparable quantity and a live revision
 * loop; a fall with no revisions may mean the author stopped using the app instead.
 */
export function shouldReduceDefaults(trend: InternalizationTrend, revisionProduced: boolean): boolean {
  return trend.allDown && revisionProduced;
}

export function trendAdvice(trend: InternalizationTrend): InternalizationAdvice {
  return {
    autoRaise: false,
    suggestLower: trend.anyUp
  };
}

/** The next run opens on the scene alone; no prompt panel and no other zone. */
export function reducedDefaults(): ReducedDefaults {
  return {
    promptVisible: false,
    openSteps: [0]
  };
}

/** An explicit tap on a closed zone opens it, so reduced defaults never block writing. */
export function openZone(openSteps: number[], zone: number): number[] {
  if (openSteps.includes(zone)) {
    return openSteps.slice();
  }
  return openSteps.concat([zone]).sort((left: number, right: number): number => left - right);
}

function compare(current: number, previous: number): number {
  if (current < previous) {
    return -1;
  }
  if (current > previous) {
    return 1;
  }
  return 0;
}