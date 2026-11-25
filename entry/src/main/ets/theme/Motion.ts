/** The six rituals whose motion the total switch can remove. */
export type Ritual = 'enter' | 'seal' | 'close' | 'leaf' | 'echo' | 'quiet';

export const RITUALS: Ritual[] = ['enter', 'seal', 'close', 'leaf', 'echo', 'quiet'];

export interface RitualMotion {
  durationMs: number;
  haptics: boolean;
}

/**
 * How long one ritual plays. The switch only removes motion and haptics; the state change the
 * ritual marks still happens either way.
 */
export function ritualMotion(reduceMotion: boolean, ritual: Ritual): RitualMotion {
  if (reduceMotion) {
    return { durationMs: 0, haptics: false };
  }
  if (ritual === 'enter') {
    return { durationMs: 200, haptics: false };
  }
  if (ritual === 'seal') {
    return { durationMs: 250, haptics: true };
  }
  if (ritual === 'close') {
    return { durationMs: 200, haptics: true };
  }
  if (ritual === 'leaf') {
    return { durationMs: 350, haptics: false };
  }
  return { durationMs: 250, haptics: false };
}

/** Fade and small rise of the content layer when a root position changes. */
export interface RootSwitchMotion {
  durationMs: number;
  /** Cubic-bezier control points: x1, y1, x2, y2. */
  curve: number[];
  translateVp: number;
  opacityFrom: number;
}

export function rootSwitchMotion(reduceMotion: boolean): RootSwitchMotion {
  return {
    durationMs: reduceMotion ? 0 : 150,
    curve: [0.4, 0, 0.2, 1],
    translateVp: 8,
    opacityFrom: 0
  };
}

/** Colours and breath threshold of the main run timer bar; the last fifth only changes opacity. */
export interface TimerBarSpec {
  lineKey: string;
  trackKey: string;
  breathBelow: number;
  breathColorUnchanged: boolean;
}

export function timerBarSpec(): TimerBarSpec {
  return {
    lineKey: 'ink',
    trackKey: 'heatEmpty',
    breathBelow: 0.2,
    breathColorUnchanged: true
  };
}

export function timerBreath(remaining: number, reduceMotion: boolean): boolean {
  return !reduceMotion && remaining < timerBarSpec().breathBelow;
}

export interface RunKeyShadowOptions {
  radius: number;
  offsetX: number;
  offsetY: number;
  color: string;
}

export interface RunKeyShadow {
  /** System level to prefer when the platform provides it. */
  preferredStyle: string;
  /** Frozen fallback, in vp before conversion. */
  options: RunKeyShadowOptions;
}

export function runKeyShadow(): RunKeyShadow {
  return {
    preferredStyle: 'FLOATING_SM',
    options: { radius: 12, offsetX: 0, offsetY: 4, color: 'rgba(0,0,0,0.08)' }
  };
}

export interface DeleteMotion {
  durationMs: number;
}

export function deleteMotion(reduceMotion: boolean): DeleteMotion {
  return { durationMs: reduceMotion ? 0 : 200 };
}
/** Screens that pair a list row with its detail title inside the same destination. */
export interface SharedElementPair {
  screen: string;
  sharedIdPrefix: string;
}

/** Only same-destination pairs; a cross-destination pair stays outside this contract. */
export function sharedElementPairs(): SharedElementPair[] {
  return [
    { screen: 'gate', sharedIdPrefix: 'gate_shared_' },
    { screen: 'other', sharedIdPrefix: 'other_shared_' }
  ];
}

export interface SharedElementMotion {
  durationMs: number;
  /** Cubic-bezier control points: x1, y1, x2, y2. */
  curve: number[];
}

export function sharedElementMotion(reduceMotion: boolean): SharedElementMotion {
  return {
    durationMs: reduceMotion ? 0 : 250,
    curve: [0.4, 0, 0.2, 1]
  };
}
