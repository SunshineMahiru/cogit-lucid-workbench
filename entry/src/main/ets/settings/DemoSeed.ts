import { Event } from '../model/Event';
import { ExperienceMaterial } from '../model/ExperienceMaterial';
import { Prediction } from '../model/Prediction';
import { PredictionStatus } from '../model/PredictionStatus';
import { SecurityLevel } from '../model/SecurityLevel';

/**
 * Synthetic rows for the first-run walk. Every row comes from demo-data.md:
 * one scene note (§三, demo_note_scene_001), two versions of one claim
 * (§四, demo_claim_review_001) and twelve settled claims (§8.1, demo_claim_c01..c12).
 * The empty-library seed writes 2 + 2 + 12 = 16 rows.
 */
export const DEMO_SEED_ROW_COUNT = 16;

export const DEMO_SEED_EVENT_ID = 'demo_note_scene_001';
export const DEMO_SEED_MATERIAL_ID = 'demo_material_scene_001';
export const DEMO_SEED_SCENE_TEXT = '讨论结束时，我说明天再答复。回到座位后，我把已经写好的文档又打开一次。';

/** One row of the settlement table in demo-data.md §8.1. */
interface DemoClaimSeed {
  id: string;
  target: string;
  judgment: string;
  confidence: number;
  hit: boolean;
  month: string;
}

const SETTLED_CLAIMS: DemoClaimSeed[] = [
  { id: 'demo_claim_c01', target: '初稿', judgment: '本周内完成初稿', confidence: 30, hit: true, month: '2026-01' },
  { id: 'demo_claim_c02', target: '复查', judgment: '本周完成两次复查', confidence: 50, hit: false, month: '2026-01' },
  { id: 'demo_claim_c03', target: '资料整理', judgment: '两天内整理完资料', confidence: 30, hit: false, month: '2026-02' },
  { id: 'demo_claim_c04', target: '当天记录', judgment: '讨论后当天补一条记录', confidence: 50, hit: true, month: '2026-02' },
  { id: 'demo_claim_c05', target: '公开试讲', judgment: '一周内完成一次公开试讲', confidence: 70, hit: true, month: '2026-03' },
  { id: 'demo_claim_c06', target: '修订', judgment: '周末前完成全部修订', confidence: 90, hit: false, month: '2026-03' },
  { id: 'demo_claim_c07', target: '校对', judgment: '两天内完成第一轮校对', confidence: 30, hit: false, month: '2026-04' },
  { id: 'demo_claim_c08', target: '阅读', judgment: '本周读完选定章节', confidence: 50, hit: false, month: '2026-05' },
  { id: 'demo_claim_c09', target: '回看', judgment: '一周内完成一次回看', confidence: 70, hit: true, month: '2026-06' },
  { id: 'demo_claim_c10', target: '留白', judgment: '本周保留一天不安排任务', confidence: 30, hit: true, month: '2026-07' },
  { id: 'demo_claim_c11', target: '归档', judgment: '两天内完成材料归档', confidence: 90, hit: true, month: '2026-08' },
  { id: 'demo_claim_c12', target: '短记录', judgment: '本周完成三次短记录', confidence: 70, hit: false, month: '2026-09' }
];

/** The plan for one seed call; a non-empty library receives nothing. */
export interface DemoSeedPlan {
  insert: number;
}

/** Idempotent seed plan: an empty library gets the whole subset, a non-empty one gets nothing. */
export function demoSeedPlan(existingCount: number): DemoSeedPlan {
  return { insert: existingCount > 0 ? 0 : DEMO_SEED_ROW_COUNT };
}

function sceneTime(): number {
  return new Date(2026, 10, 18, 20, 42).getTime();
}

function monthStart(month: string): number {
  const parts = month.split('-');
  return new Date(Number(parts[0]), Number(parts[1]) - 1, 1, 9, 0).getTime();
}

/** The synthetic scene shown in the first-run walk and stored once for later reading. */
export function demoSeedEvent(): Event {
  return {
    id: DEMO_SEED_EVENT_ID, title: '合成示例：一次讨论后的现场', content: DEMO_SEED_SCENE_TEXT,
    type: '速记', timestamp: sceneTime(), tags: ['合成示例'], level: SecurityLevel.ANALYZABLE,
    depth: 'normal', relatedDecisionIds: [], relatedRelationIds: [], revisionOf: '', version: 1
  };
}

export function demoSeedMaterial(): ExperienceMaterial {
  return {
    id: DEMO_SEED_MATERIAL_ID, eventId: DEMO_SEED_EVENT_ID, kind: 'scene', form: 'scene_account',
    text: DEMO_SEED_SCENE_TEXT, observedAt: sceneTime(), source: 'direct', sourceStance: '',
    interactionSource: '', claimEvidence: '', level: SecurityLevel.ANALYZABLE,
    revisionOf: '', deleted: false, createdAt: sceneTime() + 60000
  };
}

function claimVersion(version: number, id: string, judgment: string, revision: boolean): Prediction {
  return {
    id: id, rootId: 'demo_claim_review_001', version: version, target: '回复与表达',
    judgment: judgment, confidence: 50, reason: '合成示例：用于演示一条判断的版本树',
    settlementDate: '', status: PredictionStatus.PENDING, actualResult: '', hit: null,
    revisionReason: revision ? '把回复速度当成了表达质量的直接信号。' : '',
    invalidated: revision ? '没有立即回复等于表达有问题。' : '',
    preserved: revision ? '暂时没有回复这一可见事实。' : '',
    repositioned: revision ? '只把它当作信息不足，不当作表达有问题的证据。' : '',
    level: SecurityLevel.LOCAL_ONLY, createdAt: revision ? sceneTime() + 120000 : sceneTime()
  };
}

function settledPrediction(row: DemoClaimSeed): Prediction {
  return {
    id: row.id, rootId: row.id, target: row.target, judgment: row.judgment,
    confidence: row.confidence, reason: '合成示例：用于演示校准曲线',
    settlementDate: `${row.month}-28`, status: PredictionStatus.SETTLED,
    actualResult: row.hit ? '与事前命题一致' : '与事前命题不一致', hit: row.hit,
    outcome: row.hit ? 'hold' : 'fail', version: 1, level: SecurityLevel.LOCAL_ONLY,
    createdAt: monthStart(row.month)
  };
}

/** The two claim versions plus twelve settled claims behind one calibration curve. */
export function demoSeedPredictions(): Prediction[] {
  const rows: Prediction[] = [
    claimVersion(1, 'demo_claim_review_001_v1',
      '只要没有马上得到回复，我就应该收回原来的表达。', false),
    claimVersion(2, 'demo_claim_review_001',
      '暂时没有回复，不能单独说明我的表达有问题。', true)
  ];
  for (const row of SETTLED_CLAIMS) {
    rows.push(settledPrediction(row));
  }
  return rows;
}