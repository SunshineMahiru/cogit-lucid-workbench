import { toCostDimension, CostDraft } from '../model/CostNote';
import { DECISION_RECORD_TYPES, DecisionDraft, DecisionRecordType } from '../model/DecisionRecord';
import { CitationScope, InteractionLog, InteractionSource } from '../model/Relation';
import { SecurityLevel } from '../model/SecurityLevel';
import { EvidenceDraft, EvidenceEffect, EvidenceSource } from '../model/EvidenceItem';
import { AnchorCitation, MotivationKind, MOTIVATION_KINDS, ReviewPayload, ReviewStanding } from '../model/ReviewPayload';
import { WorkDepth } from '../model/WorkDepth';
import { RunExtension, RunPathStep } from '../model/Run';
import { Claim, ClaimStatus, toClaimStatus } from '../model/Claim';
import { toClaimScope } from '../model/ClaimScope';
import { toProbabilityBand } from '../model/ProbabilityBand';
import { ModelVariable } from '../model/ModelVersion';
import { CoverageItem, PreservedItem } from '../analysis/model/Negation';
import { BOTTOM_LINES, BottomLine, BottomLineKey, toBottomLineVerdict } from '../model/Act';

/** Field parse failures accumulated by the whole process, read by the home hint. */
let issueCount: number = 0;

/** Reads the accumulated count and resets it. */
export function consumeJsonIssues(): number {
  const total = issueCount;
  issueCount = 0;
  return total;
}

/** Reads a JSON text column; empty text is an empty column, a broken value counts one failure and returns null. */
function readJson(raw: string): Object | null {
  if (raw.trim().length === 0) {
    return null;
  }
  try {
    return JSON.parse(raw) as Object;
  } catch (error) {
    issueCount += 1;
    return null;
  }
}

/** Reads a string array column; skips values that are not arrays or carry non-string items. */
export function parseStringArray(raw: string): string[] {
  const value = readJson(raw);
  if (value === null) {
    return [];
  }
  if (!Array.isArray(value)) {
    issueCount += 1;
    return [];
  }
  const items: Object[] = value as Object[];
  const result: string[] = [];
  for (const item of items) {
    if (typeof item === 'string') {
      result.push(item);
    } else {
      issueCount += 1;
    }
  }
  return result;
}

/** Reads the interaction column; a record with missing fields is skipped on its own. */
export function parseInteractionLog(raw: string): InteractionLog[] {
  const value = readJson(raw);
  if (value === null) {
    return [];
  }
  if (!Array.isArray(value)) {
    issueCount += 1;
    return [];
  }
  const items: Object[] = value as Object[];
  const result: InteractionLog[] = [];
  for (const item of items) {
    const entry = item as Record<string, Object>;
    const timestamp = entry.timestamp;
    const content = entry.content;
    if (typeof timestamp === 'number' && typeof content === 'string') {
      const log: InteractionLog = { timestamp: timestamp, content: content };
      const source = entry.source;
      const citation = entry.citation;
      const allowContext = entry.allowContext;
      if (typeof source === 'string') {
        log.source = source as InteractionSource;
      }
      if (typeof citation === 'string') {
        log.citation = citation as CitationScope;
      }
      if (typeof allowContext === 'boolean') {
        log.allowContext = allowContext;
      }
      const level = entry.level;
      if (level === 'analyzable' || level === 'local_only' || level === 'sealed') {
        log.level = level as SecurityLevel;
      }
      result.push(log);
    } else {
      issueCount += 1;
    }
  }
  return result;
}

/** Reads the three meta-check answers; anything unreadable becomes three empty slots. */
export function parseMetaAnswers(raw: string): string[] {
  const value = readJson(raw);
  const empty: string[] = ['', '', ''];
  if (value === null || !Array.isArray(value)) {
    return empty;
  }
  const items: Object[] = value as Object[];
  const result: string[] = [];
  for (let index = 0; index < 3; index += 1) {
    const item = index < items.length ? items[index] : '';
    result.push(typeof item === 'string' ? item : '');
  }
  return result;
}

/** Reads the visit list of one run; a malformed entry is skipped and counted. */
export function parseRunPath(raw: string): RunPathStep[] {
  const value = readJson(raw);
  if (value === null) {
    return [];
  }
  if (!Array.isArray(value)) {
    issueCount += 1;
    return [];
  }
  const items: Object[] = value as Object[];
  const result: RunPathStep[] = [];
  for (const item of items) {
    const entry = item as Record<string, Object>;
    const step = entry.step;
    const enteredAt = entry.enteredAt;
    const leftAt = entry.leftAt;
    if (typeof step === 'number' && typeof enteredAt === 'number' && typeof leftAt === 'number') {
      result.push({ step: step, enteredAt: enteredAt, leftAt: leftAt });
    } else {
      issueCount += 1;
    }
  }
  return result;
}

/** Reads the budget extensions of one run; an entry without a reason is skipped. */
export function parseRunExtensions(raw: string): RunExtension[] {
  const value = readJson(raw);
  if (value === null) {
    return [];
  }
  if (!Array.isArray(value)) {
    issueCount += 1;
    return [];
  }
  const items: Object[] = value as Object[];
  const result: RunExtension[] = [];
  for (const item of items) {
    const entry = item as Record<string, Object>;
    const atSecond = entry.atSecond;
    const reason = entry.reason;
    if (typeof atSecond === 'number' && typeof reason === 'string') {
      result.push({ atSecond: atSecond, reason: reason });
    } else {
      issueCount += 1;
    }
  }
  return result;
}

/** Reads a model's variable list; an entry without a key is skipped and counted. */
export function parseModelVariables(raw: string): ModelVariable[] {
  const value = readJson(raw);
  if (value === null) {
    return [];
  }
  if (!Array.isArray(value)) {
    issueCount += 1;
    return [];
  }
  const result: ModelVariable[] = [];
  for (const item of value as Object[]) {
    const entry = item as Record<string, Object>;
    const key = entry.key;
    const statement = entry.statement;
    if (typeof key === 'string' && typeof statement === 'string') {
      result.push({ key: key, statement: statement });
    } else {
      issueCount += 1;
    }
  }
  return result;
}

/** Reads the preserved elements of a revision. */
export function parsePreservedItems(raw: string): PreservedItem[] {
  const value = readJson(raw);
  if (value === null) {
    return [];
  }
  if (!Array.isArray(value)) {
    issueCount += 1;
    return [];
  }
  const result: PreservedItem[] = [];
  for (const item of value as Object[]) {
    const entry = item as Record<string, Object>;
    const key = entry.variableKey;
    const reposition = entry.reposition;
    if (typeof key === 'string' && typeof reposition === 'string') {
      result.push({ variableKey: key, reposition: reposition as PreservedItem['reposition'] });
    } else {
      issueCount += 1;
    }
  }
  return result;
}

/** Reads the coverage regression list of a revision. */
export function parseCoverageItems(raw: string): CoverageItem[] {
  const value = readJson(raw);
  if (value === null) {
    return [];
  }
  if (!Array.isArray(value)) {
    issueCount += 1;
    return [];
  }
  const result: CoverageItem[] = [];
  for (const item of value as Object[]) {
    const entry = item as Record<string, Object>;
    const claimId = entry.claimId;
    const state = entry.state;
    const note = entry.note;
    if (typeof claimId === 'string' && typeof state === 'string' && typeof note === 'string') {
      result.push({ claimId: claimId, state: state as CoverageItem['state'], note: note });
    } else {
      issueCount += 1;
    }
  }
  return result;
}

/** Reads an optional string array field; a non-array or any non-string element falls back to []. */
function readStringFieldList(value: Object | undefined): string[] {
  if (!Array.isArray(value)) {
    if (value !== undefined) {
      issueCount += 1;
    }
    return [];
  }
  const items: Object[] = value as Object[];
  const result: string[] = [];
  for (const item of items) {
    if (typeof item !== 'string') {
      issueCount += 1;
      return [];
    }
    result.push(item as string);
  }
  return result;
}

/** Drops repeated ids, keeping each id at its first position. */
export function uniqueStrings(items: string[]): string[] {
  const seen: Set<string> = new Set<string>();
  const result: string[] = [];
  for (const item of items) {
    if (!seen.has(item)) {
      seen.add(item);
      result.push(item);
    }
  }
  return result;
}

/**
 * Reads the five bottom lines. Every key is always present: a missing or malformed entry
 * reads as unmarked, so a damaged column makes the checks refuse rather than pass.
 */
export function parseBottomLines(raw: string): BottomLine[] {
  const value = readJson(raw);
  const byKey: Map<string, BottomLine> = new Map<string, BottomLine>();
  if (value !== null) {
    if (Array.isArray(value)) {
      for (const item of value as Object[]) {
        const entry = item as Record<string, Object>;
        const key = entry.key;
        const verdict = entry.verdict;
        const note = entry.note;
        if (typeof key === 'string' && typeof verdict === 'string') {
          byKey.set(key, {
            key: key as BottomLineKey,
            verdict: toBottomLineVerdict(verdict),
            note: typeof note === 'string' ? note : ''
          });
        } else {
          issueCount += 1;
        }
      }
    } else {
      issueCount += 1;
    }
  }
  return BOTTOM_LINES.map((key: BottomLineKey): BottomLine => {
    const found = byKey.get(key);
    return found ?? { key: key, verdict: 'unmarked', note: '' };
  });
}

/** Reads the evidence drafts of a payload; a malformed entry is skipped and counted. */
function readEvidenceDrafts(value: Object | undefined): EvidenceDraft[] {
  if (!Array.isArray(value)) {
    if (value !== undefined) {
      issueCount += 1;
    }
    return [];
  }
  const items: Object[] = value as Object[];
  const result: EvidenceDraft[] = [];
  for (const item of items) {
    const entry = item as Record<string, Object>;
    const sourceType = entry.sourceType;
    const note = entry.note;
    const effect = entry.effect;
    if (typeof sourceType === 'string' && typeof note === 'string' && typeof effect === 'string') {
      const draft: EvidenceDraft = {
        sourceType: sourceType as EvidenceSource,
        note: note,
        effect: effect as EvidenceEffect
      };
      result.push(draft);
    } else {
      issueCount += 1;
    }
  }
  return result;
}

/** Reads the cost drafts of a payload; a malformed entry is skipped and counted. */
function readCostDrafts(value: Object | undefined): CostDraft[] {
  if (!Array.isArray(value)) {
    if (value !== undefined) {
      issueCount += 1;
    }
    return [];
  }
  const items: Object[] = value as Object[];
  const result: CostDraft[] = [];
  for (const item of items) {
    const entry = item as Record<string, Object>;
    const dimension = entry.dimension;
    const text = entry.text;
    const bearable = entry.bearable;
    if (typeof dimension === 'string' && typeof text === 'string' && typeof bearable === 'boolean') {
      const draft: CostDraft = {
        dimension: toCostDimension(dimension),
        text: text,
        bearable: bearable
      };
      result.push(draft);
    } else {
      issueCount += 1;
    }
  }
  return result;
}

/** Reads an optional text field; absent or non-text values read as empty. */
function readOptionalText(value: Object | undefined): string {
  return typeof value === 'string' ? value as string : '';
}

/** Reads the main decision draft; a malformed entry is dropped and counted. */
function readDecisionDraft(value: Object | undefined): DecisionDraft | undefined {
  if (value === undefined || value === null) {
    return undefined;
  }
  if (typeof value !== 'object') {
    issueCount += 1;
    return undefined;
  }
  const entry = value as Record<string, Object>;
  const type = entry.type;
  const reason = entry.reason;
  if (typeof type !== 'string' || DECISION_RECORD_TYPES.indexOf(type as DecisionRecordType) < 0 ||
    typeof reason !== 'string') {
    issueCount += 1;
    return undefined;
  }
  return {
    type: type as DecisionRecordType,
    reason: reason,
    action: readOptionalText(entry.action),
    commitment: readOptionalText(entry.commitment),
    relationId: readOptionalText(entry.relationId),
    planItemId: readOptionalText(entry.planItemId),
    outcome: readOptionalText(entry.outcome),
    reviewAt: readOptionalText(entry.reviewAt)
  };
}

/** Reads the motivation answer; an unknown value reads as not answered. */
function readMotivation(value: Object | undefined): MotivationKind | undefined {
  if (typeof value !== 'string' || MOTIVATION_KINDS.indexOf(value as MotivationKind) < 0) {
    return undefined;
  }
  return value as MotivationKind;
}

/** Reads anchor citations; entries without an id are dropped and repeated ids keep the first. */
function readAnchorCitations(value: Object | undefined): AnchorCitation[] {
  if (!Array.isArray(value)) {
    return [];
  }
  const items: Object[] = value as Object[];
  const result: AnchorCitation[] = [];
  for (const item of items) {
    const entry = item as Record<string, Object>;
    const anchorId = entry.anchorId;
    if (typeof anchorId !== 'string' || anchorId.length === 0) {
      continue;
    }
    let duplicate = false;
    for (const existing of result) {
      if (existing.anchorId === anchorId) {
        duplicate = true;
        break;
      }
    }
    if (duplicate) {
      continue;
    }
    result.push({
      anchorId: anchorId,
      reason: typeof entry.reason === 'string' ? (entry.reason as string).trim() : '',
      supports: typeof entry.supports === 'string' ? (entry.supports as string).trim() : '',
      limits: typeof entry.limits === 'string' ? (entry.limits as string).trim() : '',
      notApplicable: typeof entry.notApplicable === 'string' ? (entry.notApplicable as string).trim() : ''
    });
  }
  return result;
}

/** Reads the work depth; absent or unknown reads as not recorded. */
function readWorkDepth(value: Object | undefined): WorkDepth | undefined {
  if (value === 'quick' || value === 'normal' || value === 'deep') {
    return value as WorkDepth;
  }
  return undefined;
}

/** Reads the optional time budget; non-positive or non-numeric reads as absent. */
function readTimeBudget(value: Object | undefined): number | undefined {
  if (typeof value !== 'number' || !Number.isFinite(value) || value <= 0) {
    return undefined;
  }
  return Math.round(value);
}

/** Reads the six-zone payload; returns undefined for old records without one. */
export function parseReviewPayload(raw: string): ReviewPayload | undefined {
  const value = readJson(raw);
  if (value === null) {
    return undefined;
  }
  const entry = value as Record<string, Object>;
  const readZone = (key: string): string => {
    const field = entry[key];
    return typeof field === 'string' ? field as string : '';
  };
  return {
    scene: readZone('scene'),
    model: readZone('model'),
    relation: readZone('relation'),
    evidence: readZone('evidence'),
    cost: readZone('cost'),
    revision: readZone('revision'),
    materialIds: readStringFieldList(entry.materialIds),
    decisionIds: uniqueStrings(readStringFieldList(entry.decisionIds)),
    evidenceDrafts: readEvidenceDrafts(entry.evidenceDrafts),
    costDrafts: readCostDrafts(entry.costDrafts),
    decisionDraft: readDecisionDraft(entry.decisionDraft),
    motivation: readMotivation(entry.motivation),
    depth: readWorkDepth(entry.depth),
    timeBudget: readTimeBudget(entry.timeBudget),
    anchorCitations: readAnchorCitations(entry.anchorCitations),
    standing: readStanding(entry.standing),
    claimDraft: readClaimDraft(entry.claimDraft),
    precision: entry.precision === 'exact' ? 'exact' : undefined
  };
}

/** Reads the claim a session drafted; an absent or malformed field keeps the review readable. */
function readClaimDraft(value: Object | undefined): Claim | undefined {
  if (value === undefined || value === null || typeof value !== 'object') {
    return undefined;
  }
  const entry = value as Record<string, Object>;
  const readText = (key: string): string => {
    const field = entry[key];
    return typeof field === 'string' ? field as string : '';
  };
  if (readText('id').length === 0) {
    return undefined;
  }
  const probability = entry['probabilityValue'];
  const created = entry['createdAt'];
  return {
    id: readText('id'),
    text: readText('text'),
    scope: toClaimScope(readText('scope')),
    probabilityBand: toProbabilityBand(readText('probabilityBand')),
    probabilityValue: typeof probability === 'number' && Number.isFinite(probability) ? probability : null,
    downgradeReason: readText('downgradeReason'),
    testable: entry['testable'] === true,
    criterion: readText('criterion'),
    dueAt: readText('dueAt'),
    modelId: readText('modelId'),
    rootId: readText('rootId'),
    version: typeof entry['version'] === 'number' ? Number(entry['version']) : 1,
    status: toClaimStatus(readText('status')) as ClaimStatus,
    originId: readText('originId'),
    level: readText('level') as SecurityLevel,
    createdAt: typeof created === 'number' && Number.isFinite(created) ? created : 0
  };
}

/** Reads the optional closing state; unknown or absent values read as undefined. */
function readStanding(value: Object | undefined): ReviewStanding | undefined {
  if (value === 'decided' || value === 'no_action' || value === 'cannot_judge' ||
    value === 'stop_analysis') {
    return value as ReviewStanding;
  }
  return undefined;
}
