import { describe, expect, it } from '@ohos/hypium';
import { shouldEnterSubtraction, SubtractionInput, WriteSample } from '../main/ets/analysis/meta/SubtractionMode';

export default function subtractionModeTest() {
  describe('SubtractionMode', () => {
    it('减法模式：空输入不触发', 0, () => {
      const input: SubtractionInput = {
        writes: [],
        prompts: { shown: 0, refused: 0 }
      };
      expect(shouldEnterSubtraction(input)).assertFalse();
    });

    it('减法模式：仅现场多条不触发', 0, () => {
      const input: SubtractionInput = {
        writes: [
          { kind: 'scene', chars: 120, hour: 10 },
          { kind: 'scene', chars: 80, hour: 15 },
          { kind: 'scene', chars: 60, hour: 21 }
        ],
        prompts: { shown: 0, refused: 0 }
      };
      expect(shouldEnterSubtraction(input)).assertFalse();
    });

    it('减法模式：解释比例达阈值触发', 0, () => {
      const input: SubtractionInput = {
        writes: [
          { kind: 'scene', chars: 40, hour: 10 },
          { kind: 'feeling', chars: 20, hour: 11 },
          { kind: 'interpretation', chars: 90, hour: 12 }
        ],
        prompts: { shown: 0, refused: 0 }
      };
      expect(shouldEnterSubtraction(input)).assertTrue();
    });

    it('减法模式：拒绝率达到阈值触发', 0, () => {
      const input: SubtractionInput = {
        writes: [],
        prompts: { shown: 5, refused: 3 }
      };
      expect(shouldEnterSubtraction(input)).assertTrue();
    });

    it('减法模式：夜间比例达阈值触发', 0, () => {
      const input: SubtractionInput = {
        writes: [
          { kind: 'scene', chars: 30, hour: 23 },
          { kind: 'scene', chars: 30, hour: 4 },
          { kind: 'scene', chars: 30, hour: 10 },
          { kind: 'scene', chars: 30, hour: 15 }
        ],
        prompts: { shown: 0, refused: 0 }
      };
      expect(shouldEnterSubtraction(input)).assertTrue();
    });

    it('减法模式：三项均低于阈值不触发', 0, () => {
      const writes: WriteSample[] = [];
      for (let i = 0; i < 49; i += 1) {
        writes.push({ kind: 'scene', chars: 1, hour: 23 });
      }
      for (let i = 0; i < 51; i += 1) {
        writes.push({ kind: 'scene', chars: 1, hour: 12 });
      }
      writes.push({ kind: 'interpretation', chars: 149, hour: 12 });
      const input: SubtractionInput = {
        writes: writes,
        prompts: { shown: 100, refused: 59 }
      };
      expect(shouldEnterSubtraction(input)).assertFalse();
    });
  });
}
