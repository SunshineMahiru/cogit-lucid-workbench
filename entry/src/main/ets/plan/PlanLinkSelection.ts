import { PlanLink } from '../model/PlanLink';
import { createPlanLink } from './PlanFactory';
import { LinkCandidate } from './PlanLinkCandidate';

/** Key of one link selection; module and record id together decide uniqueness. */
export function planLinkKey(module: string, targetId: string): string {
  return `${module}:${targetId}`;
}

/**
 * Turns the checked keys into the node's final link list. Links already on the node stay as
 * they are, including label and creation time; unchecked links are removed; newly checked
 * records take their title from the candidates and are appended. Old links missing from the
 * candidate list therefore survive a save.
 */
export function mergePlanLinks(planId: string, nodeId: string, existing: PlanLink[],
  candidates: LinkCandidate[], selectedKeys: string[]): PlanLink[] {
  const result: PlanLink[] = [];
  const taken: string[] = [];
  for (const link of existing) {
    const key = planLinkKey(link.module, link.targetId);
    if (selectedKeys.includes(key) && !taken.includes(key)) {
      result.push(link);
      taken.push(key);
    }
  }
  for (const key of selectedKeys) {
    if (taken.includes(key)) {
      continue;
    }
    const candidate = findCandidate(candidates, key);
    if (candidate !== null) {
      result.push(createPlanLink(planId, nodeId, candidate.module, candidate.targetId, candidate.title));
      taken.push(key);
    }
  }
  return result;
}

function findCandidate(candidates: LinkCandidate[], key: string): LinkCandidate | null {
  for (const item of candidates) {
    if (planLinkKey(item.module, item.targetId) === key) {
      return item;
    }
  }
  return null;
}
