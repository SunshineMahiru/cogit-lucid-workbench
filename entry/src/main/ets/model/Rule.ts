import { SecurityLevel } from './SecurityLevel';

/** Where the author stands relative to a rule, in the order the original text lists them. */
export type RulePosition = 'dominated' | 'adapting' | 'recognizing' | 'using' | 'making';

/** Which kind of power the rule exercises. */
export type PowerKind = 'entry' | 'distribution' | 'rule' | 'data';

export type RuleStatus = 'active' | 'changed' | 'exited';

export const RULE_POSITIONS: RulePosition[] = ['dominated', 'adapting', 'recognizing', 'using', 'making'];
export const RULE_POSITION_LABELS: string[] = ['支配', '适应', '识别', '运用', '制定'];

export const POWER_KINDS: PowerKind[] = ['entry', 'distribution', 'rule', 'data'];
export const POWER_KIND_LABELS: string[] = ['入口', '分发', '规则', '数据'];

export interface Rule {
  id: string;
  statement: string;
  /** Who made it. */
  maker: string;
  /** Whom it serves. */
  serves: string;
  myPosition: RulePosition;
  powerKind: PowerKind;
  effectOnMe: string;
  effectOnOthers: string;
  status: RuleStatus;
  level: SecurityLevel;
  createdAt: number;
}

/** One thing the author did inside the rule, and what came of it. */
export interface RuleTrial {
  id: string;
  ruleId: string;
  whatIDid: string;
  outcome: string;
  testedAt: number;
}

/** A move along the ladder, with the reason the author gives for it. */
export interface RulePositionChange {
  id: string;
  ruleId: string;
  from: RulePosition;
  to: RulePosition;
  reason: string;
  changedAt: number;
}

export function createRule(statement: string, now: number): Rule {
  return {
    id: `rule_${now}`,
    statement: statement.trim(),
    maker: '',
    serves: '',
    myPosition: 'dominated',
    powerKind: 'rule',
    effectOnMe: '',
    effectOnOthers: '',
    status: 'active',
    level: SecurityLevel.LOCAL_ONLY,
    createdAt: now
  };
}

export function createTrial(ruleId: string, whatIDid: string, outcome: string, now: number): RuleTrial {
  return {
    id: `rt_${now}`,
    ruleId: ruleId,
    whatIDid: whatIDid.trim(),
    outcome: outcome.trim(),
    testedAt: now
  };
}

export function createPositionChange(ruleId: string, from: RulePosition, to: RulePosition,
  reason: string, now: number): RulePositionChange {
  return {
    id: `rpc_${now}`,
    ruleId: ruleId,
    from: from,
    to: to,
    reason: reason.trim(),
    changedAt: now
  };
}

function labelOf(values: string[], labels: string[], value: string): string {
  const index = values.indexOf(value);
  return index < 0 ? labels[0] : labels[index];
}

export function rulePositionLabel(value: RulePosition): string {
  return labelOf(RULE_POSITIONS, RULE_POSITION_LABELS, value);
}

export function powerKindLabel(value: PowerKind): string {
  return labelOf(POWER_KINDS, POWER_KIND_LABELS, value);
}

export function toRulePosition(value: string): RulePosition {
  const index = RULE_POSITIONS.indexOf(value as RulePosition);
  return index < 0 ? 'dominated' : RULE_POSITIONS[index];
}

export function toPowerKind(value: string): PowerKind {
  const index = POWER_KINDS.indexOf(value as PowerKind);
  return index < 0 ? 'rule' : POWER_KINDS[index];
}

export function toRuleStatus(value: string): RuleStatus {
  if (value === 'changed' || value === 'exited') {
    return value;
  }
  return 'active';
}