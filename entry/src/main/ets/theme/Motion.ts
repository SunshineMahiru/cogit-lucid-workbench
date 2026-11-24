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
