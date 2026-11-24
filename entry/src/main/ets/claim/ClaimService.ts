import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { DbHelper } from '../db/DbHelper';
import { ClaimDao } from '../db/dao/ClaimDao';
import { ClaimEvidenceDao } from '../db/dao/ClaimEvidenceDao';
import { EvidenceItemDao } from '../db/dao/EvidenceItemDao';
import { Claim, createClaim } from '../model/Claim';
import { EvidenceItem } from '../model/EvidenceItem';
import { SecurityLevel } from '../model/SecurityLevel';
import { backfillClaims } from './ClaimBackfill';

const DOMAIN = 0x0000;
const TAG = 'ClaimService';

/** Reads and writes claims, the objects every judgment in the app is stated as. */
export class ClaimService {
  private store: relationalStore.RdbStore;
  private claimDao: ClaimDao;
  private links: ClaimEvidenceDao;
  private evidenceDao: EvidenceItemDao;

  private constructor(store: relationalStore.RdbStore) {
    this.store = store;
    this.claimDao = new ClaimDao(store);
    this.links = new ClaimEvidenceDao(store);
    this.evidenceDao = new EvidenceItemDao(store);
  }

  static async open(context: common.Context): Promise<ClaimService> {
    const store = await DbHelper.init(context);
    return new ClaimService(store);
  }

  /**
   * Writes the claim as-is and returns it, creating the row when it is new. A store that
   * refuses the write yields null so the caller keeps saving the record itself; the claim
   * is an addition, never a gate.
   */
  async saveOrNull(claim: Claim): Promise<Claim | null> {
    try {
      const existing = await this.claimDao.queryById(claim.id);
      if (existing !== null) {
        await this.claimDao.update(claim);
      } else {
        await this.claimDao.insert(claim);
      }
      return claim;
    } catch (error) {
      hilog.warn(DOMAIN, TAG, 'claim write skipped: %{public}s', (error as Error).message);
      return null;
    }
  }

  /** Writes a fresh claim and returns it. */
  async createOrNull(text: string, now: number = Date.now()): Promise<Claim | null> {
    const claim = createClaim(text, now);
    return this.saveOrNull(claim);
  }

  /** Stores the fields the author changed on an existing claim. */
  async save(claim: Claim): Promise<number> {
    return this.claimDao.update(claim);
  }

  async find(id: string): Promise<Claim | null> {
    return this.claimDao.queryById(id);
  }

  /** Claims made under one model version, newest first. */
  async listByModel(modelId: string): Promise<Claim[]> {
    return this.claimDao.queryByModel(modelId);
  }

  /** The claim projected from one prediction, or null when it has none. */
  async findProjected(predictionId: string): Promise<Claim | null> {
    return this.claimDao.queryByOrigin(predictionId);
  }

  /**
   * The evidence rows attached to one claim, oldest first. A projected claim keeps its
   * rows on the prediction and is reached through the link table; a claim written inside
   * a review stores its rows against the claim directly. Both kinds read back here.
   */
  async evidenceFor(claimId: string): Promise<EvidenceItem[]> {
    const ids = await this.links.evidenceIdsFor(claimId);
    const linked = await this.evidenceDao.queryByIds(ids);
    const direct = await this.evidenceDao.queryByTarget('claim', claimId);
    const seen: Set<string> = new Set(linked.map((row: EvidenceItem): string => row.id));
    const merged: EvidenceItem[] = linked.slice();
    for (const row of direct) {
      if (!seen.has(row.id)) {
        merged.push(row);
      }
    }
    merged.sort((left: EvidenceItem, right: EvidenceItem): number => left.createdAt - right.createdAt);
    return merged;
  }

  /** Attaches one evidence row to one claim; the same pair is never linked twice. */
  async attachEvidence(claimId: string, evidenceId: string, level: SecurityLevel,
    now: number = Date.now()): Promise<void> {
    if (await this.links.hasLink(claimId, evidenceId)) {
      return;
    }
    await this.links.link(claimId, evidenceId, level, now);
  }

  /** Projects every prediction without a claim; returns how many claims were written. */
  async projectPredictions(): Promise<number> {
    return backfillClaims(this.store);
  }
}
