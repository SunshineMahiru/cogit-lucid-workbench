import { describe, expect, it } from '@ohos/hypium';
import { buildNodeProgress, carryRatePercent, carrySeries, NodeProgress } from '../main/ets/plan/PlanInsights';
import { PlanItem } from '../main/ets/model/PlanItem';
import { PlanNode } from '../main/ets/model/PlanNode';
import { PlanNodeStatus } from '../main/ets/model/PlanStatus';

export default function planInsightsTest() {
  describe('PlanInsights', () => {
    it('清单处理四类计数可核对', 0, () => {
      const node: PlanNode = {
        id: 'pn_1', planId: 'pl_1', weekIndex: 1,
        startDate: '2026-11-02', endDate: '2026-11-08', status: PlanNodeStatus.CLOSED
      };
      const items: PlanItem[] = [
        { id: 'pi_1', nodeId: 'pn_1', text: '完成项', done: true, sortOrder: 0 },
        { id: 'pi_2', nodeId: 'pn_1', text: '延续项', done: false, carriedFrom: 'pi_old', sortOrder: 1 },
        { id: 'pi_3', nodeId: 'pn_1', text: '暂停项', done: false, disposition: 'paused', sortOrder: 2 },
        { id: 'pi_4', nodeId: 'pn_1', text: '舍弃项', done: false, disposition: 'discarded', sortOrder: 3 },
        { id: 'pi_5', nodeId: 'pn_1', text: '新开项', done: false, sortOrder: 4 }
      ];
      const rows = buildNodeProgress([node], items);
      expect(rows.length).assertEqual(1);
      expect(rows[0].done).assertEqual(1);
      expect(rows[0].openCarried).assertEqual(1);
      expect(rows[0].paused).assertEqual(1);
      expect(rows[0].discarded).assertEqual(1);
      expect(rows[0].total).assertEqual(5);
    });

    it('延续率排除暂停与舍弃项', 0, () => {
      const row: NodeProgress = {
        nodeId: 'pn_1', weekIndex: 1, startDate: '', endDate: '', status: PlanNodeStatus.CLOSED,
        done: 0, openCarried: 1, openNew: 1, paused: 1, discarded: 1, total: 4
      };
      expect(carryRatePercent(row)).assertEqual(50);
    });

    it('清单走势跳过没有清单的周', 0, () => {
      const rows: NodeProgress[] = [
        {
          nodeId: 'pn_1', weekIndex: 1, startDate: '', endDate: '', status: PlanNodeStatus.CLOSED,
          done: 1, openCarried: 0, openNew: 0, paused: 0, discarded: 0, total: 1
        },
        {
          nodeId: 'pn_2', weekIndex: 2, startDate: '', endDate: '', status: PlanNodeStatus.CLOSED,
          done: 0, openCarried: 0, openNew: 0, paused: 0, discarded: 0, total: 0
        }
      ];
      const points = carrySeries(rows);
      expect(points.length).assertEqual(1);
      expect(points[0].label).assertEqual('第1周');
    });
  });
}
