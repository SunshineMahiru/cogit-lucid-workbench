import { vibrator } from '@kit.SensorServiceKit';

/** Short preset feedback for a deliberate act; the platform's own touch effect. */
const SEAL_EFFECT = 'haptic.effect.soft';

/**
 * One touch of feedback, only where an act has a body-sized boundary: sealing a letter,
 * saving a run, terminating it. Unsupported devices stay silent instead of failing.
 */
export async function sealFeedback(enabled: boolean): Promise<void> {
  if (!enabled) {
    return;
  }
  try {
    if (!vibrator.isSupportEffectSync(SEAL_EFFECT)) {
      return;
    }
    await vibrator.startVibration({
      type: 'preset',
      effectId: SEAL_EFFECT,
      count: 1
    }, { usage: 'touch' });
  } catch (error) {
  }
}