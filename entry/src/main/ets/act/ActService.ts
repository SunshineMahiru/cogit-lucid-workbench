import { common } from '@kit.AbilityKit';
import { DbHelper } from '../db/DbHelper';
import { ActDao } from '../db/dao/ActDao';
import { Act, ActOutcome, ActSituation, createAct } from '../model/Act';
import { ThreeLayerCheck, Translation, createTranslation } from '../model/Expression';
import { Scale, ScaleView, createScaleView } from '../model/ScaleView';
import { ActVerdict, beneficiaryWarning, checkBeneficiary, checkBottomLines, checkWeights } from '../analysis/act/BottomLines';
import { PostureReport, postureOutcomes } from '../analysis/act/Posture';
import { ExpressionVerdict, LayerReport, checkLayers, checkPublicCopy } from '../analysis/act/Expression';
import { ScaleCoverage, ScaleThresholds, defaultScaleThresholds, scaleCoverage } from '../analysis/act/ScaleCoverage';

/** Acts with their bottom lines, paired consequences, two-column copies and scale views. */
export class ActService {
  private acts: ActDao;

  private constructor(acts: ActDao) {
    this.acts = acts;
  }

  static async open(context: common.Context): Promise<ActService> {
    const store = await DbHelper.init(context);
    return new ActService(new ActDao(store));
  }

  async create(situation: ActSituation, now: number = Date.now()): Promise<Act> {
    const act = createAct(situation, now);
    await this.acts.insert(act);
    return act;
  }

  async list(): Promise<Act[]> {
    return this.acts.queryAll();
  }

  async find(id: string): Promise<Act | null> {
    return this.acts.queryById(id);
  }

  /** The five lines, the weight reason and the beneficiary are conditions on saving. */
  async save(act: Act): Promise<ActVerdict> {
    const lines = checkBottomLines(act);
    if (!lines.accepted) {
      return lines;
    }
    const weights = checkWeights(act.weights, act.weightReason);
    if (!weights.accepted) {
      return weights;
    }
    const beneficiary = checkBeneficiary(act);
    if (!beneficiary.accepted) {
      return beneficiary;
    }
    await this.acts.update(act);
    return { accepted: true, reason: '', missing: [] };
  }

  /** The actual consequence and the author's own reading of it are stored as a pair. */
  async recordConsequence(act: Act, actual: string, outcome: ActOutcome | null): Promise<ActVerdict> {
    act.actualConsequence = actual.trim();
    act.outcome = outcome;
    return this.save(act);
  }

  async postureReport(): Promise<PostureReport> {
    return postureOutcomes(await this.acts.queryAll());
  }

  async layers(act: Act, layers: ThreeLayerCheck): Promise<LayerReport> {
    return checkLayers(act, layers);
  }

  async translations(actId: string): Promise<Translation[]> {
    return this.acts.translationsFor(actId);
  }

  async startTranslation(actId: string, sceneId: string, privateText: string,
    now: number = Date.now()): Promise<Translation> {
    const item = createTranslation(actId, sceneId, privateText, now);
    await this.acts.insertTranslation(item);
    return item;
  }

  /** Saves both columns and the return leg; the private original stays as first written. */
  async saveTranslation(item: Translation): Promise<void> {
    await this.acts.updateTranslation(item);
  }

  /** The public copy is released only after the four questions and the legal line. */
  async checkCopy(actId: string, item: Translation): Promise<ExpressionVerdict> {
    const act = actId.length === 0 ? null : await this.acts.queryById(actId);
    return checkPublicCopy(act, item);
  }

  async scaleViews(sceneId: string): Promise<ScaleView[]> {
    return this.acts.scaleViewsFor(sceneId);
  }

  async saveScaleView(sceneId: string, scale: Scale, text: string,
    now: number = Date.now()): Promise<ScaleView> {
    const view = createScaleView(sceneId, scale, text, now);
    await this.acts.saveScaleView(view);
    return view;
  }

  async coverage(thresholds: ScaleThresholds = defaultScaleThresholds(),
    now: number = Date.now()): Promise<ScaleCoverage> {
    const since = now - thresholds.windowDays * 86400000;
    const ids = await this.acts.sceneIdsSince(since);
    return scaleCoverage(await this.acts.allScaleViews(), ids, now, thresholds);
  }
}