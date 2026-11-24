import { describe, expect, it } from '@ohos/hypium';
import { decisionLevelFor } from '../main/ets/review/ReviewService';
import { toReviewHistoryItem } from '../main/ets/review/ReviewHistory';
import { ReviewPeriod } from '../main/ets/model/ReviewPeriod';
import { ReviewResult } from '../main/ets/model/ReviewResult';
import { SecurityLevel } from '../main/ets/model/SecurityLevel';

export default function reviewLogicTest() {
  describe('ReviewLogic', () => {
    it('决定密级跟随复盘且不宽于仅本地', 0, () => {
      expect(decisionLevelFor(SecurityLevel.SEALED)).assertEqual(SecurityLevel.SEALED);
      expect(decisionLevelFor(SecurityLevel.ANALYZABLE)).assertEqual(SecurityLevel.LOCAL_ONLY);
      expect(decisionLevelFor(SecurityLevel.LOCAL_ONLY)).assertEqual(SecurityLevel.LOCAL_ONLY);
      expect(decisionLevelFor(undefined)).assertEqual(SecurityLevel.LOCAL_ONLY);
    });

    it('历史条目统计引用材料与证据数', 0, () => {
      const result: ReviewResult = {
        id: 'rv_hist', period: ReviewPeriod.WEEK, rangeLabel: '11-16 ~ 11-22',
        facts: '', interpretation: '', contradiction: '', action: '', createdAt: 1000, anchorIds: [],
        payload: {
          scene: '现场', model: '', relation: '', evidence: '', cost: '', revision: '',
          materialIds: ['m1', 'm2'],
          evidenceDrafts: [
            { sourceType: 'practice', note: '证据', effect: 'supports' }
          ]
        }
      };
      const item = toReviewHistoryItem(result);
      expect(item.materialCount).assertEqual(2);
      expect(item.evidenceCount).assertEqual(1);
    });
  });
}
