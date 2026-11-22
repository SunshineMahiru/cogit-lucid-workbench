import { common } from '@kit.AbilityKit';
import { DbHelper } from '../db/DbHelper';
import { RuleDao } from '../db/dao/RuleDao';
import {
  Rule,
  RulePosition,
  RulePositionChange,
  RuleTrial,
  createPositionChange,
  createRule,
  createTrial
} from '../model/Rule';
import { RuleLadder, RuleVerdict, checkPositionChange, checkRule, positionTimeline, ruleLadder } from '../analysis/rule/Ladder';

/** The five steps from recognising a rule to taking part in making one, all recordable alone. */
export class RuleService {
  private rules: RuleDao;

  private constructor(rules: RuleDao) {
    this.rules = rules;
  }

  static async open(context: common.Context): Promise<RuleService> {
    const store = await DbHelper.init(context);
    return new RuleService(new RuleDao(store));
  }

  async create(statement: string, now: number = Date.now()): Promise<Rule> {
    const rule = createRule(statement, now);
    await this.rules.insert(rule);
    return rule;
  }

  async list(): Promise<Rule[]> {
    return this.rules.queryAll();
  }

  async save(rule: Rule): Promise<RuleVerdict> {
    const verdict = checkRule(rule);
    if (!verdict.accepted) {
      return verdict;
    }
    await this.rules.update(rule);
    return verdict;
  }

  async ladder(): Promise<RuleLadder> {
    return ruleLadder(await this.rules.queryAll());
  }

  /** Step three: what was tried inside the rule, and what came of it. */
  async trial(ruleId: string, whatIDid: string, outcome: string,
    now: number = Date.now()): Promise<RuleTrial> {
    const item = createTrial(ruleId, whatIDid, outcome, now);
    await this.rules.insertTrial(item);
    return item;
  }

  async trials(ruleId: string): Promise<RuleTrial[]> {
    return this.rules.trialsFor(ruleId);
  }

  /** A move is written by the author with a reason; the app never moves a rule by itself. */
  async move(rule: Rule, to: RulePosition, reason: string,
    now: number = Date.now()): Promise<RuleVerdict> {
    const verdict = checkPositionChange(rule.myPosition, to, reason);
    if (!verdict.accepted) {
      return verdict;
    }
    const change: RulePositionChange = createPositionChange(rule.id, rule.myPosition, to, reason, now);
    await this.rules.insertChange(change);
    rule.myPosition = to;
    await this.rules.update(rule);
    return verdict;
  }

  async timeline(ruleId: string): Promise<RulePositionChange[]> {
    return positionTimeline(await this.rules.changesFor(ruleId));
  }
}