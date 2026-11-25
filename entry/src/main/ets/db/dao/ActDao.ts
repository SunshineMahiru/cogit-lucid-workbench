import { relationalStore } from '@kit.ArkData';
import {
  Act,
  ActBearer,
  ActMotivation,
  ActWeights,
  toActSituation,
  toActOutcome,
  toPosture
} from '../../model/Act';
import { MeasureFour, ThreeLayerCheck, Translation } from '../../model/Expression';
import { ScaleView, toScale } from '../../model/ScaleView';
import { SecurityLevel } from '../../model/SecurityLevel';
import { ACT_COLS, DB_TABLES, MATERIAL_COLS, SCALE_VIEW_COLS, TRANSLATION_COLS } from '../DbConstants';
import { parseBottomLines, parseStringArray } from '../SafeJson';

/** Acts, their two-column copies and the five scale projections of a scene. */
export class ActDao {
  private store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  async insert(act: Act): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [ACT_COLS.ID]: act.id,
      [ACT_COLS.SITUATION]: act.situation,
      [ACT_COLS.CREATED_AT]: act.createdAt,
      [ACT_COLS.LEVEL]: act.level
    };
    this.writeActFields(values, act);
    return this.store.insert(DB_TABLES.ACT, values);
  }

  async update(act: Act): Promise<number> {
    const values: relationalStore.ValuesBucket = {};
    this.writeActFields(values, act);
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.ACT);
    predicates.equalTo(ACT_COLS.ID, act.id);
    return this.store.update(values, predicates);
  }

  async queryAll(): Promise<Act[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.ACT);
    predicates.notEqualTo(ACT_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByDesc(ACT_COLS.CREATED_AT);
    const resultSet = await this.store.query(predicates);
    const rows: Act[] = [];
    while (resultSet.goToNextRow()) {
      rows.push(this.readAct(resultSet));
    }
    resultSet.close();
    return rows;
  }

  async queryById(id: string): Promise<Act | null> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.ACT);
    predicates.equalTo(ACT_COLS.ID, id);
    const resultSet = await this.store.query(predicates);
    let act: Act | null = null;
    if (resultSet.goToNextRow()) {
      act = this.readAct(resultSet);
    }
    resultSet.close();
    return act;
  }

  async insertTranslation(item: Translation): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [TRANSLATION_COLS.ID]: item.id,
      [TRANSLATION_COLS.ACT_ID]: item.actId,
      [TRANSLATION_COLS.SCENE_ID]: item.sceneId,
      [TRANSLATION_COLS.PRIVATE_TEXT]: item.privateText,
      [TRANSLATION_COLS.CREATED_AT]: item.createdAt,
      [TRANSLATION_COLS.LEVEL]: item.level
    };
    this.writeTranslationFields(values, item);
    return this.store.insert(DB_TABLES.TRANSLATION, values);
  }

  /** Everything except the private original, which is written once and never again. */
  async updateTranslation(item: Translation): Promise<number> {
    const values: relationalStore.ValuesBucket = {};
    this.writeTranslationFields(values, item);
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.TRANSLATION);
    predicates.equalTo(TRANSLATION_COLS.ID, item.id);
    return this.store.update(values, predicates);
  }

  async translationsFor(actId: string): Promise<Translation[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.TRANSLATION);
    predicates.equalTo(TRANSLATION_COLS.ACT_ID, actId);
    predicates.notEqualTo(TRANSLATION_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByDesc(TRANSLATION_COLS.CREATED_AT);
    return this.readTranslations(predicates);
  }

  async translationForScene(sceneId: string): Promise<Translation | null> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.TRANSLATION);
    predicates.equalTo(TRANSLATION_COLS.SCENE_ID, sceneId);
    predicates.notEqualTo(TRANSLATION_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByDesc(TRANSLATION_COLS.CREATED_AT);
    const rows = await this.readTranslations(predicates);
    return rows.length === 0 ? null : rows[0];
  }

  /** One row per scene and scale; writing the same pair again replaces its text. */
  async saveScaleView(view: ScaleView): Promise<number> {
    const values: relationalStore.ValuesBucket = {
      [SCALE_VIEW_COLS.TEXT]: view.text,
      [SCALE_VIEW_COLS.WRITTEN_AT]: view.writtenAt,
      [SCALE_VIEW_COLS.LEVEL]: view.level
    };
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.SCALE_VIEW);
    predicates.equalTo(SCALE_VIEW_COLS.ID, view.id);
    const changed = await this.store.update(values, predicates);
    if (changed > 0) {
      return changed;
    }
    const full: relationalStore.ValuesBucket = {
      [SCALE_VIEW_COLS.ID]: view.id,
      [SCALE_VIEW_COLS.SCENE_ID]: view.sceneId,
      [SCALE_VIEW_COLS.SCALE]: view.scale,
      [SCALE_VIEW_COLS.TEXT]: view.text,
      [SCALE_VIEW_COLS.WRITTEN_AT]: view.writtenAt,
      [SCALE_VIEW_COLS.LEVEL]: view.level
    };
    return this.store.insert(DB_TABLES.SCALE_VIEW, full);
  }

  async scaleViewsFor(sceneId: string): Promise<ScaleView[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.SCALE_VIEW);
    predicates.equalTo(SCALE_VIEW_COLS.SCENE_ID, sceneId);
    predicates.notEqualTo(SCALE_VIEW_COLS.LEVEL, SecurityLevel.SEALED);
    return this.readScaleViews(predicates);
  }

  async allScaleViews(): Promise<ScaleView[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.SCALE_VIEW);
    predicates.notEqualTo(SCALE_VIEW_COLS.LEVEL, SecurityLevel.SEALED);
    return this.readScaleViews(predicates);
  }

  /** Scenes observed inside the window; they are the denominator of scale coverage. */
  async sceneIdsSince(since: number): Promise<string[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.EXPERIENCE_MATERIAL);
    predicates.equalTo(MATERIAL_COLS.KIND, 'scene');
    predicates.equalTo(MATERIAL_COLS.DELETED, 0);
    predicates.notEqualTo(MATERIAL_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.greaterThanOrEqualTo(MATERIAL_COLS.OBSERVED_AT, since);
    const resultSet = await this.store.query(predicates);
    const ids: string[] = [];
    while (resultSet.goToNextRow()) {
      ids.push(ActDao.text(resultSet, MATERIAL_COLS.ID));
    }
    resultSet.close();
    return ids;
  }

  /** Source plan item ids already projected; ordinary acts never count as sources. */
  async sourceIds(): Promise<string[]> {
    const resultSet = await this.store.querySql(
      `SELECT ${ACT_COLS.SOURCE_PLAN_ITEM_ID} AS source FROM ${DB_TABLES.ACT} WHERE ${ACT_COLS.SOURCE_PLAN_ITEM_ID} <> ''`);
    const ids: string[] = [];
    try {
      while (resultSet.goToNextRow()) {
        ids.push(ActDao.text(resultSet, 'source'));
      }
    } finally {
      resultSet.close();
    }
    return ids;
  }

  private writeActFields(values: relationalStore.ValuesBucket, act: Act): void {
    values[ACT_COLS.SOURCE_PLAN_ITEM_ID] = act.sourcePlanItemId;
    values[ACT_COLS.SITUATION] = act.situation;
    values[ACT_COLS.W_EFFICIENCY] = act.weights.efficiency;
    values[ACT_COLS.W_MEANING] = act.weights.meaning;
    values[ACT_COLS.W_SINCERITY] = act.weights.sincerity;
    values[ACT_COLS.W_STRATEGY] = act.weights.strategy;
    values[ACT_COLS.W_SELF] = act.weights.self;
    values[ACT_COLS.W_OTHER] = act.weights.other;
    values[ACT_COLS.WEIGHT_REASON] = act.weightReason;
    values[ACT_COLS.BOTTOM_LINES] = JSON.stringify(act.bottomLines);
    values[ACT_COLS.POSTURE] = act.posture;
    values[ACT_COLS.BEARER] = act.bearer;
    values[ACT_COLS.BENEFICIARY] = act.beneficiary;
    values[ACT_COLS.WHO_WHAT_WHEN] = act.whoWhatWhen;
    values[ACT_COLS.RESOLUTION_EVIDENCE] = act.resolutionEvidence;
    values[ACT_COLS.EXPECTED_CONSEQUENCE] = act.expectedConsequence;
    values[ACT_COLS.ACTUAL_CONSEQUENCE] = act.actualConsequence;
    values[ACT_COLS.OUTCOME] = act.outcome ?? '';
    values[ACT_COLS.REJECTED_ALTERNATIVES] = act.rejectedAlternatives;
    values[ACT_COLS.OUTCOME_RANGE] = act.outcomeRange;
    values[ACT_COLS.WORST_CASE_ACCEPTABLE] = act.worstCaseAcceptable;
    values[ACT_COLS.OPPORTUNITY_COST] = act.opportunityCost;
    values[ACT_COLS.BODY_STATE_AT_DECISION] = act.bodyStateAtDecision;
    values[ACT_COLS.MOTIVATION] = act.motivation;
    values[ACT_COLS.DUE_AT] = act.dueAt;
    values[ACT_COLS.REVIEW_AT] = act.reviewAt;
    values[ACT_COLS.PUBLIC_FACING] = act.publicFacing ? 1 : 0;
    values[ACT_COLS.LEVEL] = act.level;
  }

  private readAct(resultSet: relationalStore.ResultSet): Act {
    const weights: ActWeights = {
      efficiency: ActDao.long(resultSet, ACT_COLS.W_EFFICIENCY),
      meaning: ActDao.long(resultSet, ACT_COLS.W_MEANING),
      sincerity: ActDao.long(resultSet, ACT_COLS.W_SINCERITY),
      strategy: ActDao.long(resultSet, ACT_COLS.W_STRATEGY),
      self: ActDao.long(resultSet, ACT_COLS.W_SELF),
      other: ActDao.long(resultSet, ACT_COLS.W_OTHER)
    };
    return {
      id: ActDao.text(resultSet, ACT_COLS.ID),
      sourcePlanItemId: ActDao.text(resultSet, ACT_COLS.SOURCE_PLAN_ITEM_ID),
      situation: toActSituation(ActDao.text(resultSet, ACT_COLS.SITUATION)),
      weights: weights,
      weightReason: ActDao.text(resultSet, ACT_COLS.WEIGHT_REASON),
      bottomLines: parseBottomLines(ActDao.text(resultSet, ACT_COLS.BOTTOM_LINES)),
      posture: toPosture(ActDao.text(resultSet, ACT_COLS.POSTURE)),
      bearer: ActDao.text(resultSet, ACT_COLS.BEARER) as ActBearer,
      beneficiary: ActDao.text(resultSet, ACT_COLS.BENEFICIARY),
      whoWhatWhen: ActDao.text(resultSet, ACT_COLS.WHO_WHAT_WHEN),
      resolutionEvidence: ActDao.text(resultSet, ACT_COLS.RESOLUTION_EVIDENCE),
      expectedConsequence: ActDao.text(resultSet, ACT_COLS.EXPECTED_CONSEQUENCE),
      actualConsequence: ActDao.text(resultSet, ACT_COLS.ACTUAL_CONSEQUENCE),
      outcome: toActOutcome(ActDao.text(resultSet, ACT_COLS.OUTCOME)),
      rejectedAlternatives: ActDao.text(resultSet, ACT_COLS.REJECTED_ALTERNATIVES),
      outcomeRange: ActDao.text(resultSet, ACT_COLS.OUTCOME_RANGE),
      worstCaseAcceptable: ActDao.text(resultSet, ACT_COLS.WORST_CASE_ACCEPTABLE),
      opportunityCost: ActDao.text(resultSet, ACT_COLS.OPPORTUNITY_COST),
      bodyStateAtDecision: ActDao.text(resultSet, ACT_COLS.BODY_STATE_AT_DECISION),
      motivation: ActDao.text(resultSet, ACT_COLS.MOTIVATION) as ActMotivation,
      dueAt: ActDao.long(resultSet, ACT_COLS.DUE_AT),
      reviewAt: ActDao.long(resultSet, ACT_COLS.REVIEW_AT),
      publicFacing: ActDao.long(resultSet, ACT_COLS.PUBLIC_FACING) === 1,
      level: ActDao.text(resultSet, ACT_COLS.LEVEL) as SecurityLevel,
      createdAt: ActDao.long(resultSet, ACT_COLS.CREATED_AT)
    };
  }

  private writeTranslationFields(values: relationalStore.ValuesBucket, item: Translation): void {
    values[TRANSLATION_COLS.PUBLIC_TEXT] = item.publicText;
    values[TRANSLATION_COLS.UNTRANSLATABLE] = JSON.stringify(item.untranslatable);
    values[TRANSLATION_COLS.AFTER_TRANSLATION] = item.afterTranslation;
    values[TRANSLATION_COLS.M_AUDIENCE] = item.measure.audience;
    values[TRANSLATION_COLS.M_ANGLE] = item.measure.angle;
    values[TRANSLATION_COLS.M_CONSEQUENCE] = item.measure.consequence;
    values[TRANSLATION_COLS.M_HONESTY] = item.measure.honesty;
    values[TRANSLATION_COLS.L_LAW] = item.layers.law;
    values[TRANSLATION_COLS.L_REASON] = item.layers.reason;
    values[TRANSLATION_COLS.L_FEELING] = item.layers.feeling;
    values[TRANSLATION_COLS.L_OTHER_ID] = item.layers.otherId;
    values[TRANSLATION_COLS.LEVEL] = item.level;
  }

  private async readTranslations(predicates: relationalStore.RdbPredicates): Promise<Translation[]> {
    const resultSet = await this.store.query(predicates);
    const rows: Translation[] = [];
    while (resultSet.goToNextRow()) {
      const measure: MeasureFour = {
        audience: ActDao.text(resultSet, TRANSLATION_COLS.M_AUDIENCE),
        angle: ActDao.text(resultSet, TRANSLATION_COLS.M_ANGLE),
        consequence: ActDao.text(resultSet, TRANSLATION_COLS.M_CONSEQUENCE),
        honesty: ActDao.text(resultSet, TRANSLATION_COLS.M_HONESTY)
      };
      const layers: ThreeLayerCheck = {
        law: ActDao.text(resultSet, TRANSLATION_COLS.L_LAW),
        reason: ActDao.text(resultSet, TRANSLATION_COLS.L_REASON),
        feeling: ActDao.text(resultSet, TRANSLATION_COLS.L_FEELING),
        otherId: ActDao.text(resultSet, TRANSLATION_COLS.L_OTHER_ID)
      };
      rows.push({
        id: ActDao.text(resultSet, TRANSLATION_COLS.ID),
        actId: ActDao.text(resultSet, TRANSLATION_COLS.ACT_ID),
        sceneId: ActDao.text(resultSet, TRANSLATION_COLS.SCENE_ID),
        privateText: ActDao.text(resultSet, TRANSLATION_COLS.PRIVATE_TEXT),
        publicText: ActDao.text(resultSet, TRANSLATION_COLS.PUBLIC_TEXT),
        untranslatable: parseStringArray(ActDao.text(resultSet, TRANSLATION_COLS.UNTRANSLATABLE)),
        afterTranslation: ActDao.text(resultSet, TRANSLATION_COLS.AFTER_TRANSLATION),
        measure: measure,
        layers: layers,
        createdAt: ActDao.long(resultSet, TRANSLATION_COLS.CREATED_AT),
        level: ActDao.text(resultSet, TRANSLATION_COLS.LEVEL) as SecurityLevel
      });
    }
    resultSet.close();
    return rows;
  }

  private async readScaleViews(predicates: relationalStore.RdbPredicates): Promise<ScaleView[]> {
    const resultSet = await this.store.query(predicates);
    const rows: ScaleView[] = [];
    while (resultSet.goToNextRow()) {
      rows.push({
        id: ActDao.text(resultSet, SCALE_VIEW_COLS.ID),
        sceneId: ActDao.text(resultSet, SCALE_VIEW_COLS.SCENE_ID),
        scale: toScale(ActDao.text(resultSet, SCALE_VIEW_COLS.SCALE)),
        text: ActDao.text(resultSet, SCALE_VIEW_COLS.TEXT),
        writtenAt: ActDao.long(resultSet, SCALE_VIEW_COLS.WRITTEN_AT),
        level: ActDao.text(resultSet, SCALE_VIEW_COLS.LEVEL) as SecurityLevel
      });
    }
    resultSet.close();
    return rows;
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