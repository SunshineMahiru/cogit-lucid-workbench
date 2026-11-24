import { relationalStore } from '@kit.ArkData';
import { ClaimEvidence, createClaimEvidence } from '../../model/ClaimEvidence';
import { SecurityLevel } from '../../model/SecurityLevel';
import { CLAIM_EVIDENCE_COLS, DB_TABLES } from '../DbConstants';

/** Data access for the link between a claim and the evidence bearing on it. */
export class ClaimEvidenceDao {
  private store: relationalStore.RdbStore;

  constructor(store: relationalStore.RdbStore) {
    this.store = store;
  }

  /** Links one evidence row to one claim; re-linking the same pair writes the same row id. */
  async link(claimId: string, evidenceId: string, level: SecurityLevel, now: number): Promise<number> {
    const item: ClaimEvidence = createClaimEvidence(claimId, evidenceId, level, now);
    const values: relationalStore.ValuesBucket = {
      [CLAIM_EVIDENCE_COLS.ID]: item.id,
      [CLAIM_EVIDENCE_COLS.CLAIM_ID]: item.claimId,
      [CLAIM_EVIDENCE_COLS.EVIDENCE_ID]: item.evidenceId,
      [CLAIM_EVIDENCE_COLS.LEVEL]: item.level,
      [CLAIM_EVIDENCE_COLS.CREATED_AT]: item.createdAt
    };
    return this.store.insert(DB_TABLES.CLAIM_EVIDENCE, values);
  }

  /** Evidence ids attached to one claim, oldest first. */
  async evidenceIdsFor(claimId: string): Promise<string[]> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.CLAIM_EVIDENCE);
    predicates.equalTo(CLAIM_EVIDENCE_COLS.CLAIM_ID, claimId);
    predicates.notEqualTo(CLAIM_EVIDENCE_COLS.LEVEL, SecurityLevel.SEALED);
    predicates.orderByAsc(CLAIM_EVIDENCE_COLS.CREATED_AT);
    const resultSet = await this.store.query(predicates);
    try {
      const ids: string[] = [];
      const index = resultSet.getColumnIndex(CLAIM_EVIDENCE_COLS.EVIDENCE_ID);
      while (resultSet.goToNextRow()) {
        ids.push(resultSet.getString(index));
      }
      return ids;
    } finally {
      resultSet.close();
    }
  }

  /** True when this evidence row is already attached to this claim. */
  async hasLink(claimId: string, evidenceId: string): Promise<boolean> {
    const predicates = new relationalStore.RdbPredicates(DB_TABLES.CLAIM_EVIDENCE);
    predicates.equalTo(CLAIM_EVIDENCE_COLS.CLAIM_ID, claimId);
    predicates.equalTo(CLAIM_EVIDENCE_COLS.EVIDENCE_ID, evidenceId);
    const resultSet = await this.store.query(predicates);
    try {
      return resultSet.goToNextRow();
    } finally {
      resultSet.close();
    }
  }
}
