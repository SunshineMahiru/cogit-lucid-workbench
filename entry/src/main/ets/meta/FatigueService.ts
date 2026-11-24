import { common } from '@kit.AbilityKit';
import { Anchor } from '../model/Anchor';
import { AnchorService } from '../anchor/AnchorService';
import { VowService } from '../vow/VowService';
import { MetaStateStore } from '../settings/MetaStateStore';
import {
  FatigueSignal,
  FatigueThresholds,
  REDUCTION_NOTICE_FAILED,
  ReductionDecision,
  decideReduction,
  pickReductionAnchor
} from '../analysis/meta/Fatigue';
import { requestActiveTabRefresh } from '../app/TabRefreshBus';

/** What one evaluation of the fatigue signal left behind on this launch. */
export interface FatigueReduction {
  /** Level after any write that succeeded; a failed write keeps the previous level. */
  monitorLevel: string;
  thresholds: FatigueThresholds;
  signal: FatigueSignal;
  decision: ReductionDecision;
  /** Newest anchor the author wrote themselves, or null when none exists. */
  anchor: Anchor | null;
}

/**
 * Evaluates the author's own records and lowers the monitor once per new set of fired
 * conditions. The same function serves startup, the limit page and the vow round, so every
 * entry path reaches the same idempotent decision.
 */
export class FatigueService {
  static async reduceIfTriggered(context: common.Context,
    now: number = Date.now()): Promise<FatigueReduction> {
    const store = await MetaStateStore.open(context);
    const meta = await store.load();
    const vows = await VowService.open(context);
    const signal = await vows.signal(meta.thresholds, undefined, now);
    try {
      await store.recordFatigueSample({ at: now, firedCount: signal.firedCount });
    } catch (error) {
      // A missed snapshot only thins the weekly series; the decision below still runs.
    }
    const decision = decideReduction(meta.monitorLevel, signal, { conditions: meta.autoReducedConditions });
    let level = meta.monitorLevel;
    if (decision.apply) {
      try {
        await store.setMonitorLevel('reduced');
        await store.markAutoReduction(now, decision.conditions);
        level = 'reduced';
        requestActiveTabRefresh();
      } catch (error) {
        decision.apply = false;
        decision.monitorLevel = meta.monitorLevel;
        decision.notice = REDUCTION_NOTICE_FAILED;
      }
    }
    let anchor: Anchor | null = null;
    try {
      const anchors = await AnchorService.open(context);
      anchor = pickReductionAnchor(await anchors.list());
    } catch (error) {
      anchor = null;
    }
    return {
      monitorLevel: level,
      thresholds: meta.thresholds,
      signal: signal,
      decision: decision,
      anchor: anchor
    };
  }
}
