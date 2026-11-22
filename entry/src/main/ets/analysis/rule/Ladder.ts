import { RULE_POSITIONS, Rule, RulePosition, RulePositionChange } from '../../model/Rule';

export interface RuleVerdict {
  accepted: boolean;
  reason: string;
}

/** A rule needs its statement and its maker; without them there is nothing to stand against. */
export function checkRule(rule: Rule): RuleVerdict {
  if (rule.statement.trim().length === 0) {
    return { accepted: false, reason: '先写下这条规则是什么。' };
  }
  if (rule.maker.trim().length === 0) {
    return { accepted: false, reason: '写下它是谁定的。' };
  }
  return { accepted: true, reason: '' };
}

/** A move along the ladder carries the author's reason; the app never infers a move. */
export function checkPositionChange(from: RulePosition, to: RulePosition, reason: string): RuleVerdict {
  if (from === to) {
    return { accepted: false, reason: '位置没有变化，不记一次变化。' };
  }
  if (reason.trim().length === 0) {
    return { accepted: false, reason: '写下位置为什么变了。' };
  }
  return { accepted: true, reason: '' };
}

export interface LadderRung {
  position: RulePosition;
  count: number;
}

export interface RuleLadder {
  rungs: LadderRung[];
  total: number;
  /** Rules the author took part in making; a count, never an achievement. */
  making: number;
  cannotSay: string[];
}

/**
 * The factual distribution of where the author's rules sit. No score, no ranking, and no
 * announcement that a level has been reached: the position is the author's own judgement.
 */
export function ruleLadder(rules: Rule[]): RuleLadder {
  const rungs: LadderRung[] = RULE_POSITIONS.map((position: RulePosition): LadderRung => {
    return { position: position, count: 0 };
  });
  let making = 0;
  for (const rule of rules) {
    if (rule.status === 'exited') {
      continue;
    }
    const rung = rungs.find((item: LadderRung): boolean => item.position === rule.myPosition);
    if (rung !== undefined) {
      rung.count += 1;
    }
    if (rule.myPosition === 'making') {
      making += 1;
    }
  }
  const total = rungs.reduce((sum: number, item: LadderRung): number => sum + item.count, 0);
  return {
    rungs: rungs,
    total: total,
    making: making,
    cannotSay: [
      '这是事实分布，不是评分，也不是等级',
      '位置由本人判定，应用不推断',
      '走到制定不表示共同规则已经形成'
    ]
  };
}

/** Moves are shown oldest first so the timeline reads as a history. */
export function positionTimeline(changes: RulePositionChange[]): RulePositionChange[] {
  return changes.slice().sort((left: RulePositionChange, right: RulePositionChange): number =>
    left.changedAt - right.changedAt);
}