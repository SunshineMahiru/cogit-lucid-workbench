/**
 * The reduce-motion switch as shared state. It is written in exactly two places: the root page's
 * startup load, and the settings page after it persists the switch.
 */
let reduceMotion: boolean = false;

export function setReduceMotion(on: boolean): void {
  reduceMotion = on;
}

export function reduceMotionOn(): boolean {
  return reduceMotion;
}
