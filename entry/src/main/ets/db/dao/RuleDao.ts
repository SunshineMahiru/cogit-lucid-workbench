import { relationalStore } from '@kit.ArkData';
import {
  Rule,
  RulePositionChange,
  RuleTrial,
  toPowerKind,
  toRulePosition,
  toRuleStatus
} from '../../model/Rule';
import { SecurityLevel } from '../../model/SecurityLevel';
import { DB_TABLES, RULE_CHANGE_COLS, RULE_COLS, RULE_TRIAL_COLS } from '../DbConstants';

/** Rules, what was tried inside them, and the moves the author recorded. */
export class RuleDao {
  private store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async insert(rule: Rule): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [RULE_COLS.ID]: rule.id,
      [RULE_COLS.CREATED_AT]: rule.createdAt
    };
    this.writeRule(values, rule);
    return this.store.insert(DB_TABLES.RULE, values);
  }

  async update(rule: Rule): Promise<number> {
    const values: relationalStore.ValuesBucket = {};
    this.writeRule(values, rule);
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.RULE);
    predicates.equalTo(RULE_COLS.ID, rule.id);
    return this.store.update(values, predicates);
  }

  async queryAll(): Promise<Rule[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.RULE);
    predicates.notEqualTo(RULE_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByDesc(RULE_COLS.CREATED_AT);
    const resultSet = await this.store.query(predicates);
    const rows: Rule[] = [];
    while (resultSet.goToNextRow()) {
      rows.push({
        id: RuleDao.text(resultSet, RULE_COLS.ID),
        statement: RuleDao.text(resultSet, RULE_COLS.STATEMENT),
        maker: RuleDao.text(resultSet, RULE_COLS.MAKER),
        serves: RuleDao.text(resultSet, RULE_COLS.SERVES),
        myPosition: toRulePosition(RuleDao.text(resultSet, RULE_COLS.MY_POSITION)),
        powerKind: toPowerKind(RuleDao.text(resultSet, RULE_COLS.POWER_KIND)),
        effectOnMe: RuleDao.text(resultSet, RULE_COLS.EFFECT_ON_ME),
        effectOnOthers: RuleDao.text(resultSet, RULE_COLS.EFFECT_ON_OTHERS),
        status: toRuleStatus(RuleDao.text(resultSet, RULE_COLS.STATUS)),
        level: RuleDao.text(resultSet, RULE_COLS.LEVEL) as SecurityLevel,
        createdAt: RuleDao.long(resultSet, RULE_COLS.CREATED_AT)
      });
    }
    resultSet.close();
    return rows;
  }

  async insertTrial(trial: RuleTrial): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [RULE_TRIAL_COLS.ID]: trial.id,
      [RULE_TRIAL_COLS.RULE_ID]: trial.ruleId,
      [RULE_TRIAL_COLS.WHAT_I_DID]: trial.whatIDid,
      [RULE_TRIAL_COLS.OUTCOME]: trial.outcome,
      [RULE_TRIAL_COLS.TESTED_AT]: trial.testedAt
    };
    return this.store.insert(DB_TABLES.RULE_TRIAL, values);
  }

  async trialsFor(ruleId: string): Promise<RuleTrial[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.RULE_TRIAL);
    predicates.equalTo(RULE_TRIAL_COLS.RULE_ID, ruleId);
    predicates.orderByAsc(RULE_TRIAL_COLS.TESTED_AT);
    const resultSet = await this.store.query(predicates);
    const rows: RuleTrial[] = [];
    while (resultSet.goToNextRow()) {
      rows.push({
        id: RuleDao.text(resultSet, RULE_TRIAL_COLS.ID),
        ruleId: RuleDao.text(resultSet, RULE_TRIAL_COLS.RULE_ID),
        whatIDid: RuleDao.text(resultSet, RULE_TRIAL_COLS.WHAT_I_DID),
        outcome: RuleDao.text(resultSet, RULE_TRIAL_COLS.OUTCOME),
        testedAt: RuleDao.long(resultSet, RULE_TRIAL_COLS.TESTED_AT)
      });
    }
    resultSet.close();
    return rows;
  }

  async insertChange(change: RulePositionChange): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [RULE_CHANGE_COLS.ID]: change.id,
      [RULE_CHANGE_COLS.RULE_ID]: change.ruleId,
      [RULE_CHANGE_COLS.FROM_POSITION]: change.from,
      [RULE_CHANGE_COLS.TO_POSITION]: change.to,
      [RULE_CHANGE_COLS.REASON]: change.reason,
      [RULE_CHANGE_COLS.CHANGED_AT]: change.changedAt
    };
    return this.store.insert(DB_TABLES.RULE_POSITION_CHANGE, values);
  }

  async changesFor(ruleId: string): Promise<RulePositionChange[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.RULE_POSITION_CHANGE);
    predicates.equalTo(RULE_CHANGE_COLS.RULE_ID, ruleId);
    predicates.orderByAsc(RULE_CHANGE_COLS.CHANGED_AT);
    const resultSet = await this.store.query(predicates);
    const rows: RulePositionChange[] = [];
    while (resultSet.goToNextRow()) {
      rows.push({
        id: RuleDao.text(resultSet, RULE_CHANGE_COLS.ID),
        ruleId: RuleDao.text(resultSet, RULE_CHANGE_COLS.RULE_ID),
        from: toRulePosition(RuleDao.text(resultSet, RULE_CHANGE_COLS.FROM_POSITION)),
        to: toRulePosition(RuleDao.text(resultSet, RULE_CHANGE_COLS.TO_POSITION)),
        reason: RuleDao.text(resultSet, RULE_CHANGE_COLS.REASON),
        changedAt: RuleDao.long(resultSet, RULE_CHANGE_COLS.CHANGED_AT)
      });
    }
    resultSet.close();
    return rows;
  }

  private writeRule(values: relationalStore.ValuesBucket, rule: Rule): void {
    values[RULE_COLS.STATEMENT] = rule.statement;
    values[RULE_COLS.MAKER] = rule.maker;
    values[RULE_COLS.SERVES] = rule.serves;
    values[RULE_COLS.MY_POSITION] = rule.myPosition;
    values[RULE_COLS.POWER_KIND] = rule.powerKind;
    values[RULE_COLS.EFFECT_ON_ME] = rule.effectOnMe;
    values[RULE_COLS.EFFECT_ON_OTHERS] = rule.effectOnOthers;
    values[RULE_COLS.STATUS] = rule.status;
    values[RULE_COLS.LEVEL] = rule.level;
  }

  private static text(resultSet: relationalStore.ResultSet, column: string): string {
    const index = resultSet.getColumnIndex(column);
    return index < 0 ? '' : resultSet.getString(index);
  }

  private static long(resultSet: relationalStore.ResultSet, column: string): number {
    const index = resultSet.getColumnIndex(column);
    return index < 0 ? 0 : resultSet.getLong(index);
  }
}