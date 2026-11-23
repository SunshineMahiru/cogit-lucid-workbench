import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { MOCK_PREDICTIONS } from '../model/mockData';
import { PredictionStatus } from '../model/PredictionStatus';
import { Prediction } from '../model/Prediction';
import { PredictionOutcome } from '../model/PredictionOutcome';
import { DbHelper } from '../db/DbHelper';
import { PredictionDao } from '../db/dao/PredictionDao';
import { PredictionDetail, PredictionListItem, PredictionSummary } from './PredictionListItem';
import { summarizePredictions, toPredictionDetail, toPredictionListItems } from './PredictionListMapper';
import { PredictionStats, buildPredictionStats } from './PredictionStats';
import {
  PredictionDraft,
  hasPredictionErrors,
  todayDateString,
  validatePredictionDraft
} from './PredictionValidation';
import { createPrediction } from '../model/factories';
import { EvidenceItemDao } from '../db/dao/EvidenceItemDao';
import { EvidenceDraft, EvidenceItem } from '../model/EvidenceItem';
import { evidenceClassOf } from '../model/EvidenceClass';
import { ClaimScope } from '../model/ClaimScope';
import { SecurityLevel } from '../model/SecurityLevel';
import { ModelService } from '../claim/ModelService';
import { settlementVeto } from '../analysis/model/Veto';
import { ConversionDao } from '../db/dao/ConversionDao';
import { ClaimConversion, createConversion } from '../model/ClaimConversion';
import { ConversionVerdict, checkConversion, needsConversion } from '../analysis/claim/Conversion';
import { AnalysisResult } from '../analysis/types';
import {
  StrengthEvidence,
  StrengthInput,
  StrengthVerdict,
  computeStrength
} from '../analysis/evidence/StrengthMatrix';
import { longTermSpanDays } from '../analysis/evidence/Span';

/** Minimum days of record before long-term evidence counts. */
const MIN_SPAN_DAYS = 90;

/** Reads predictions for the list page. */
export class PredictionService {
  private store: relationalStore.RdbStore;
  private predictionDao: PredictionDao;
  private evidenceItemDao: EvidenceItemDao;
  private conversions: ConversionDao;

  private constructor(store: relationalStore.RdbStore) {
    this.store = store;
    this.predictionDao = new PredictionDao(store);
    this.evidenceItemDao = new EvidenceItemDao(store);
    this.conversions = new ConversionDao(store);
  }

  /** Opens the database and returns a service bound to it. */
  static async open(context: common.Context): Promise<PredictionService> {
    const store = await DbHelper.init(context);
    return new PredictionService(store);
  }

  /** Returns prediction rows, optionally filtered by status. */
  async list(status: PredictionStatus | null): Promise<PredictionListItem[]> {
    return this.listPage(status, 1000, 0);
  }

  /** Returns one page of prediction rows, optionally filtered by status. */
  async listPage(status: PredictionStatus | null, limit: number, offset: number): Promise<PredictionListItem[]> {
    const predictions = await this.predictionDao.queryPage(status, limit, offset);
    return toPredictionListItems(predictions);
  }

  /** Returns the counts and hit rate shown above the list. */
  async summary(): Promise<PredictionSummary> {
    const predictions = await this.predictionDao.queryAll();
    return summarizePredictions(predictions);
  }

  /** Returns one prediction for the detail page, or null when it is gone. */
  async find(id: string): Promise<PredictionDetail | null> {
    const prediction = await this.predictionDao.queryById(id);
    if (prediction === null) {
      return null;
    }
    return toPredictionDetail(prediction);
  }

  /** Returns the settled-only aggregate used by the statistics page. */
  async stats(now: number = Date.now()): Promise<PredictionStats> {
    const predictions = await this.predictionDao.queryAll();
    const converted = await this.conversions.queryConvertedIds();
    return buildPredictionStats(predictions, now, 6, converted);
  }

  /** Evidence rows recorded against one prediction. */
  async listEvidence(id: string): Promise<EvidenceItem[]> {
    return this.evidenceItemDao.queryByTarget('prediction', id);
  }

  /** Stores the reach and the downgrade reason the author wrote for this claim. */
  async saveClaimReach(id: string, scope: ClaimScope, reason: string): Promise<void> {
    await this.predictionDao.setClaimReach(id, scope, reason.trim());
  }

  /** Replaces the evidence of one prediction; empty notes are dropped rather than stored. */
  async replaceEvidence(id: string, drafts: EvidenceDraft[], level: SecurityLevel,
    now: number = Date.now()): Promise<void> {
    await this.evidenceItemDao.deleteByTarget('prediction', id);
    for (let index = 0; index < drafts.length; index += 1) {
      const draft = drafts[index];
      const note = draft.note.trim();
      if (note.length === 0) {
        continue;
      }
      const row: EvidenceItem = {
        id: `${id}_ev_${index}_${now}`,
        targetType: 'prediction',
        targetId: id,
        sourceType: draft.sourceType,
        note: note,
        effect: draft.effect,
        level: level,
        zone: 0,
        createdAt: now
      };
      await this.evidenceItemDao.insert(row);
    }
  }

  /**
   * Strength verdict for one prediction read as a claim of the given scope.
   * The observation span comes from the record itself, never from a self-report.
   */
  async strength(id: string, scope: ClaimScope,
    now: number = Date.now()): Promise<AnalysisResult<StrengthVerdict> | null> {
    const prediction = await this.predictionDao.queryById(id);
    if (prediction === null) {
      return null;
    }
    const rows = await this.listEvidence(id);
    const evidence: StrengthEvidence[] = rows.map((row: EvidenceItem): StrengthEvidence => {
      const item: StrengthEvidence = {
        source: evidenceClassOf(row.sourceType),
        effect: row.effect,
        form: row.form ?? ''
      };
      return item;
    });
    const input: StrengthInput = {
      scope: scope,
      evidence: evidence,
      blockedScopes: [],
      observedSpanDays: longTermSpanDays(rows),
      minSpanDays: MIN_SPAN_DAYS,
      hasTestableForm: (prediction.falsification ?? '').trim().length > 0,
      hasAlternative: false,
      requiresConversion: needsConversion(scope),
      converted: await this.isConverted(id)
    };
    return computeStrength(input, now);
  }

  /** True once the five-step conversion for this claim is complete. */
  async isConverted(id: string): Promise<boolean> {
    const conversion = await this.conversions.queryFor(id);
    return conversion !== null && conversion.status === 'converted';
  }

  async conversionFor(id: string): Promise<ClaimConversion | null> {
    return this.conversions.queryFor(id);
  }

  async startConversion(id: string, now: number = Date.now()): Promise<ClaimConversion> {
    const existing = await this.conversions.queryFor(id);
    if (existing !== null) {
      return existing;
    }
    const item = createConversion(id, now);
    await this.conversions.insert(item);
    return item;
  }

  /** The draft is always kept; only a complete one turns the assertion into a hypothesis. */
  async saveConversion(item: ClaimConversion): Promise<ConversionVerdict> {
    const verdict = checkConversion(item);
    item.status = verdict.accepted ? 'converted' : 'draft';
    await this.conversions.update(item);
    return verdict;
  }

  /** Type language is recorded as a lead; it takes no part in the strength input. */
  async setTypeLabel(id: string, label: string): Promise<void> {
    await this.predictionDao.setTypeLabel(id, label.trim());
  }

  /** Validates and inserts one prediction; returns the stored detail. */
  async create(draft: PredictionDraft, now: number = Date.now()): Promise<PredictionDetail> {
    if (hasPredictionErrors(validatePredictionDraft(draft, now))) {
      throw new Error('invalid prediction draft');
    }
    const prediction = createPrediction();
    fillFromDraft(prediction, draft);
    prediction.createdAt = now;
    await this.predictionDao.insert(prediction);
    return toPredictionDetail(prediction);
  }

  /** Returns every version of one prediction, oldest first; empty when it does not exist. */
  async versions(id: string): Promise<PredictionDetail[]> {
    const existing = await this.predictionDao.queryById(id);
    if (existing === null) {
      return [];
    }
    const rootId = existing.rootId !== undefined && existing.rootId.length > 0 ? existing.rootId : existing.id;
    const rows = await this.predictionDao.queryVersions(rootId);
    return rows.map((row: Prediction) => toPredictionDetail(row));
  }

  /** Creates and stores a new version of an existing prediction. */
  async revise(id: string, draft: PredictionDraft, now: number = Date.now()): Promise<PredictionDetail> {
    if (hasPredictionErrors(validatePredictionDraft(draft, now))) {
      throw new Error('invalid prediction draft');
    }
    if ((draft.revisionReason ?? '').trim().length === 0) {
      throw new Error('revision reason required');
    }
    const existing = await this.predictionDao.queryById(id);
    if (existing === null) {
      throw new Error('prediction not found');
    }
    const prediction = createPrediction();
    fillFromDraft(prediction, draft);
    prediction.version = existing.version + 1;
    prediction.rootId = existing.rootId !== undefined && existing.rootId.length > 0 ? existing.rootId : existing.id;
    prediction.createdAt = now;
    await this.predictionDao.insert(prediction);
    return toPredictionDetail(prediction);
  }

  /**
   * Settles a pending prediction once, after the event itself has happened.
   * Returns null when it is gone and throws when the event has not happened yet,
   * the record is already settled, or the result is empty.
   */
  async settle(id: string, actualResult: string, outcome: PredictionOutcome,
    evidenceLevel: string = '', now: number = Date.now(), occurredAt: string = ''): Promise<PredictionDetail | null> {
    const existing = await this.predictionDao.queryById(id);
    if (existing === null) {
      return null;
    }
    if (existing.status !== PredictionStatus.PENDING) {
      throw new Error('prediction already settled');
    }
    // The event date decides, not the day the author learned the result. An empty
    // occurrence reads as the date the claim itself names for the event.
    const eventDate = occurredAt.trim().length > 0 ? occurredAt.trim() : existing.settlementDate;
    if (eventDate.length === 0) {
      throw new Error('event date required');
    }
    if (todayDateString(now) < eventDate) {
      throw new Error('event not happened');
    }
    const result = actualResult.trim();
    if (result.length === 0) {
      throw new Error('actual result required');
    }
    if (outcome.length === 0) {
      throw new Error('outcome required');
    }
    await this.predictionDao.settle(id, result, outcome, evidenceLevel,
      existing.settlementDate.length > 0 ? existing.settlementDate : eventDate, eventDate);
    const veto = settlementVeto(existing.modelId ?? '', outcome);
    if (veto.raises) {
      const models = ModelService.fromStore(this.store);
      await models.challenge(existing.modelId ?? '', 'settlement', id, veto.reason, now);
    }
    const updated = await this.predictionDao.queryById(id);
    return updated === null ? null : toPredictionDetail(updated);
  }

  /**
   * Inserts the synthetic demo predictions when the table is empty.
   * Returns how many rows were added; existing data is never touched.
   */
  async seedDemoPredictions(): Promise<number> {
    const existing = await this.predictionDao.queryAll();
    if (existing.length > 0) {
      return 0;
    }
    for (const prediction of MOCK_PREDICTIONS) {
      await this.predictionDao.insert(prediction);
    }
    return MOCK_PREDICTIONS.length;
  }
}

function fillFromDraft(prediction: Prediction, draft: PredictionDraft): void {
  prediction.target = draft.target.trim();
  prediction.judgment = draft.judgment.trim();
  prediction.confidence = draft.confidence === null ? null : Math.round(draft.confidence);
  prediction.reason = draft.reason.trim();
  prediction.settlementDate = draft.settlementDate.trim();
  prediction.scope = (draft.scope ?? '').trim();
  prediction.falsification = (draft.falsification ?? '').trim();
  prediction.unknowns = (draft.unknowns ?? '').trim();
  prediction.evidenceLevel = (draft.evidenceLevel ?? '').trim();
  prediction.revisionReason = (draft.revisionReason ?? '').trim();
  prediction.invalidated = (draft.invalidated ?? '').trim();
  prediction.preserved = (draft.preserved ?? '').trim();
  prediction.repositioned = (draft.repositioned ?? '').trim();
  prediction.missing = (draft.missing ?? '').trim();
  prediction.explanatoryGain = (draft.explanatoryGain ?? '').trim();
}
