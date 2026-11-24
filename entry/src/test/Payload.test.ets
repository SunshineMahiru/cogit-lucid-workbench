import { describe, expect, it } from '@ohos/hypium';
import { parseInteractionLog, parseReviewPayload } from '../main/ets/db/SafeJson';
import { ReviewPayload } from '../main/ets/model/ReviewPayload';

const ZONES = '"scene": "现场", "model": "", "relation": "", "evidence": "", "cost": "", "revision": ""';

function reviewJson(extra: string): string {
  return extra.length === 0 ? `{${ZONES}}` : `{${ZONES}, ${extra}}`;
}

function parsedPayload(extra: string): ReviewPayload {
  const payload = parseReviewPayload(reviewJson(extra));
  expect(payload !== undefined).assertTrue();
  if (payload === undefined) {
    throw new Error('review payload did not parse');
  }
  return payload;
}

export default function payloadTest() {
  describe('Payload', () => {
    it('载荷解析把旧成本维度归一为其他', 0, () => {
      const payload = parsedPayload('"costDrafts": [{"dimension": "money", "text": "花费", "bearable": true}]');
      expect(payload.costDrafts?.length).assertEqual(1);
      expect(payload.costDrafts?.[0].dimension).assertEqual('other');
    });

    it('载荷解析读取动机', 0, () => {
      const payload = parsedPayload('"motivation": "external"');
      expect(payload.motivation).assertEqual('external');
    });

    it('未知动机读作未填写', 0, () => {
      const payload = parsedPayload('"motivation": "other"');
      expect(payload.motivation).assertUndefined();
    });

    it('载荷解析读取深度与预算', 0, () => {
      const payload = parsedPayload('"depth": "deep", "timeBudget": 45');
      expect(payload.depth).assertEqual('deep');
      expect(payload.timeBudget).assertEqual(45);
    });

    it('非法深度与预算读作未记录', 0, () => {
      const payload = parsedPayload('"depth": "slow", "timeBudget": -5');
      expect(payload.depth).assertUndefined();
      expect(payload.timeBudget).assertUndefined();
    });

    it('载荷解析读取一等结果与锚点三问', 0, () => {
      const payload = parsedPayload('"standing": "cannot_judge", "anchorCitations": [{"anchorId": "an_1", ' +
        '"reason": "旧理由", "supports": "支持判断", "limits": "限制范围", "notApplicable": "不适用于工作"}]');
      expect(payload.standing).assertEqual('cannot_judge');
      expect(payload.anchorCitations?.[0].reason).assertEqual('旧理由');
      expect(payload.anchorCitations?.[0].supports).assertEqual('支持判断');
      expect(payload.anchorCitations?.[0].limits).assertEqual('限制范围');
      expect(payload.anchorCitations?.[0].notApplicable).assertEqual('不适用于工作');
    });

    it('未知结果状态读作未记录', 0, () => {
      const payload = parsedPayload('"standing": "done"');
      expect(payload.standing).assertUndefined();
    });

    it('载荷解析锚点理由并去重', 0, () => {
      const payload = parsedPayload('"anchorCitations": [{"anchorId": "a1", "reason": "对应睡眠记录"}, ' +
        '{"anchorId": "a1", "reason": "重复"}, {"anchorId": "", "reason": "坏项"}]');
      expect(payload.anchorCitations?.length).assertEqual(1);
      expect(payload.anchorCitations?.[0].anchorId).assertEqual('a1');
      expect(payload.anchorCitations?.[0].reason).assertEqual('对应睡眠记录');
    });

    it('旧载荷没有锚点理由时读作空数组', 0, () => {
      const payload = parsedPayload('');
      expect(payload.anchorCitations).assertDeepEquals([]);
    });

    it('互动条目密级缺省时保持未标注', 0, () => {
      const logs = parseInteractionLog('[{"timestamp": 1, "content": "已封存互动", "level": "sealed"}, ' +
        '{"timestamp": 2, "content": "旧条目没有密级"}, ' +
        '{"timestamp": 3, "content": "非法密级", "level": "unknown"}]');
      expect(logs.length).assertEqual(3);
      expect(logs[0].level).assertEqual('sealed');
      expect(logs[1].level).assertUndefined();
      expect(logs[2].level).assertUndefined();
    });
  });
}
