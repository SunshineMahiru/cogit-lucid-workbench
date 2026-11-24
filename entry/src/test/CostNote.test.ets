import { describe, expect, it } from '@ohos/hypium';
import { toCostDimension } from '../main/ets/model/CostNote';

export default function costNoteTest() {
  describe('CostNote', () => {
    it('成本维度保留六个新值', 0, () => {
      const values: string[] = ['meaning', 'body', 'relationship', 'time', 'public', 'other'];
      for (const value of values) {
        expect(toCostDimension(value)).assertEqual(value);
      }
    });

    it('旧成本维度归一为其他', 0, () => {
      const values: string[] = ['attention', 'money', 'unknown', ''];
      for (const value of values) {
        expect(toCostDimension(value)).assertEqual('other');
      }
    });
  });
}
