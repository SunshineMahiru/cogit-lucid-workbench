import { Event } from '../model/Event';
import { CostDimension, CostNote } from '../model/CostNote';
import { ExperienceMaterial, InteractionSource, MaterialForm, MaterialKind } from '../model/ExperienceMaterial';
import { Gate, Inscription } from '../model/Gate';
import { InferenceZone, MyInference, Other, OtherReply, OtherVoice, RecognitionCheck } from '../model/Other';
import { Prediction } from '../model/Prediction';
import { PredictionStatus } from '../model/PredictionStatus';
import { ReviewPayload } from '../model/ReviewPayload';
import { ReviewPeriod } from '../model/ReviewPeriod';
import { ReviewResult } from '../model/ReviewResult';
import { SecurityLevel } from '../model/SecurityLevel';
import { StatusRecord } from '../model/StatusRecord';
import { TrustLevel } from '../model/TrustLevel';

/**
 * Synthetic rows for the demo library. Every row comes from demo-data.md and is written with
 * a demo_ prefix, so a second run finds the rows already there and writes nothing.
 */
export const DEMO_SEED_ROW_COUNT = 16;

export const DEMO_SEED_EVENT_ID = 'demo_note_scene_001';
export const DEMO_SEED_MATERIAL_ID = 'demo_material_scene_001';
export const DEMO_SEED_SCENE_TEXT = '讨论结束时，我说明天再答复。回到座位后，我把已经写好的文档又打开一次。';

export const DEMO_OTHER_ID = 'demo_other_001';
export const DEMO_OTHER_ALIAS = '同伴甲';
export const DEMO_WAITING_GATE_ID = 'demo_gate_waiting_001';
export const DEMO_DUE_GATE_ID = 'demo_gate_due_001';
export const DEMO_REVIEW_ID = 'demo_review_001';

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

interface DemoMaterialSeed {
  id: string;
  kind: MaterialKind;
  form: MaterialForm;
  text: string;
  level?: SecurityLevel;
  reasonText?: string;
  interactionSource?: InteractionSource;
}

interface CostSeed {
  id: string;
  dimension: CostDimension;
  text: string;
}

interface DemoEventSeed {
  id: string;
  title: string;
  type: string;
  month: number;
  day: number;
  hour: number;
  minute: number;
  materials: DemoMaterialSeed[];
}

function localTime(month: number, day: number, hour: number, minute: number): number {
  return new Date(2026, month - 1, day, hour, minute).getTime();
}

function scene(id: string, text: string): DemoMaterialSeed {
  return { id: id, kind: 'scene', form: 'scene_account', text: text };
}

function feeling(id: string, text: string): DemoMaterialSeed {
  return { id: id, kind: 'feeling', form: 'declaration', text: text };
}

function body(id: string, text: string): DemoMaterialSeed {
  return { id: id, kind: 'body', form: 'declaration', text: text, level: SecurityLevel.LOCAL_ONLY };
}

function action(id: string, text: string, reason: string): DemoMaterialSeed {
  return { id: id, kind: 'existing_action', form: 'scene_account', text: text, reasonText: reason };
}

/** Weeks that give the ring different grains: balanced, action, field, feeling, then a recent group. */
const TIMELINE_EVENTS: DemoEventSeed[] = [
  {
    id: 'demo_note_w14a', title: '早会前的十分钟', type: '工作',
    month: 4, day: 2, hour: 9, minute: 10,
    materials: [
      scene('demo_material_w14a_scene', '早会开始前，我把昨天留下的两页材料重新排了顺序。'),
      feeling('demo_material_w14a_feeling', '排到第二页时有些不耐烦，想快点结束。'),
      body('demo_material_w14a_body', '睡眠 7 小时 10 分；早上走路上班 25 分钟。')
    ]
  },
  {
    id: 'demo_note_w14b', title: '改到第三版', type: '工作',
    month: 4, day: 5, hour: 19, minute: 40,
    materials: [
      scene('demo_material_w14b_scene', '晚上把同一段说明改到第三版，最后保留了第二版的开头。'),
      feeling('demo_material_w14b_feeling', '改完以后轻了一些，也有一点空。'),
      action('demo_material_w14b_action', '先关掉文档，去厨房洗了杯子。', '想让手先离开键盘。')
    ]
  },
  {
    id: 'demo_note_w17a', title: '出门前先写两句', type: '工作',
    month: 4, day: 23, hour: 8, minute: 50,
    materials: [
      action('demo_material_w17a_action', '出门前先写下今天要问的两句，再打开消息。', '怕到了现场又只想快点结束。')
    ]
  },
  {
    id: 'demo_note_w17b', title: '把屏幕转过去', type: '工作',
    month: 4, day: 25, hour: 14, minute: 20,
    materials: [
      action('demo_material_w17b_action', '讨论卡住时，我把屏幕转向对面，让对方先看材料。', '继续说下去只会重复上一轮。')
    ]
  },
  {
    id: 'demo_note_w17c', title: '手机放到桌角', type: '生活',
    month: 4, day: 28, hour: 21, minute: 5,
    materials: [
      action('demo_material_w17c_action', '临睡前把手机放到书桌另一侧，只留纸和笔。', '想让晚上的最后十分钟慢下来。')
    ]
  },
  {
    id: 'demo_note_w19a', title: '按日期排开', type: '工作',
    month: 5, day: 7, hour: 9, minute: 5,
    materials: [
      scene('demo_material_w19a_scene', '上午把上周的五份材料按日期排开，先看最早的一份。')
    ]
  },
  {
    id: 'demo_note_w19b', title: '桌上的便签', type: '工作',
    month: 5, day: 8, hour: 13, minute: 30,
    materials: [
      scene('demo_material_w19b_scene', '午饭后回来，桌上多了一张便签，上面写着改期。')
    ]
  },
  {
    id: 'demo_note_w19c', title: '删掉原来的提醒', type: '工作',
    month: 5, day: 9, hour: 10, minute: 15,
    materials: [
      scene('demo_material_w19c_scene', '把改期后的时间写进日历，又把原来的提醒删掉。')
    ]
  },
  {
    id: 'demo_note_w19d', title: '书里的那张纸', type: '生活',
    month: 5, day: 10, hour: 20, minute: 40,
    materials: [
      scene('demo_material_w19d_scene', '晚上整理书架，翻到去年夹在书里的那张纸。')
    ]
  },
  {
    id: 'demo_note_w19e', title: '同一个站名', type: '生活',
    month: 5, day: 11, hour: 8, minute: 55,
    materials: [
      scene('demo_material_w19e_scene', '早上第一班车上，我听见广播报了两次同一个站名。')
    ]
  },
  {
    id: 'demo_note_w19f', title: '复印两份', type: '工作',
    month: 5, day: 12, hour: 16, minute: 10,
    materials: [
      scene('demo_material_w19f_scene', '下午把一份旧稿复印了两份，一份留在手边。')
    ]
  },
  {
    id: 'demo_note_w19g', title: '只写动词', type: '生活',
    month: 5, day: 13, hour: 22, minute: 5,
    materials: [
      scene('demo_material_w19g_scene', '睡前把明天的三件事写在纸上，只写了动词。')
    ]
  },
  {
    id: 'demo_note_w29a', title: '醒来时发紧', type: '情绪',
    month: 7, day: 16, hour: 9, minute: 20,
    materials: [
      feeling('demo_material_w29a_feeling', '早上醒来时心里发紧，说不清在担心什么。')
    ]
  },
  {
    id: 'demo_note_w29b', title: '像被按了快进', type: '情绪',
    month: 7, day: 17, hour: 18, minute: 45,
    materials: [
      feeling('demo_material_w29b_feeling', '傍晚收工，觉得一天像被谁按了快进。')
    ]
  },
  {
    id: 'demo_note_w29c', title: '先松了一口气', type: '情绪',
    month: 7, day: 18, hour: 20, minute: 10,
    materials: [
      feeling('demo_material_w29c_feeling', '听到那句话说出口，我先松了一口气。')
    ]
  },
  {
    id: 'demo_note_w29d', title: '太阳底下', type: '情绪',
    month: 7, day: 19, hour: 11, minute: 35,
    materials: [
      feeling('demo_material_w29d_feeling', '中午晒到太阳，忽然觉得这件事没有那么重。')
    ]
  },
  {
    id: 'demo_note_w29e', title: '关灯以后', type: '情绪',
    month: 7, day: 20, hour: 21, minute: 25,
    materials: [
      feeling('demo_material_w29e_feeling', '晚上关灯以后，脑子里还在重放下午的那段对话。')
    ]
  },
  {
    id: 'demo_note_w29f', title: '周末提前结束', type: '情绪',
    month: 7, day: 21, hour: 7, minute: 50,
    materials: [
      feeling('demo_material_w29f_feeling', '起床时有点空，像周末提前结束了。')
    ]
  },
  {
    id: 'demo_note_w29g', title: '把窗户打开', type: '情绪',
    month: 7, day: 22, hour: 19, minute: 5,
    materials: [
      feeling('demo_material_w29g_feeling', '把窗户打开以后，心里安静下来一点。')
    ]
  },
  {
    id: DEMO_SEED_EVENT_ID, title: '合成示例：一次讨论后的现场', type: '工作',
    month: 11, day: 18, hour: 20, minute: 42,
    materials: [
      scene(DEMO_SEED_MATERIAL_ID, DEMO_SEED_SCENE_TEXT),
      feeling('demo_material_feeling_001', '心里一沉，像话说到一半停在门口。'),
      action('demo_material_action_001', '我先离开桌面两分钟，再回来写下准备问的那一句。', '等情绪退一点再写。'),
      body('demo_material_body_001', '功能 3；愉悦 2；睡眠 6 小时 50 分；运动 20 分钟。')
    ]
  },
  {
    id: 'demo_note_fact_002', title: '第二天的讨论', type: '工作',
    month: 11, day: 19, hour: 9, minute: 16,
    materials: [
      scene('demo_material_fact_002', '第二天讨论继续，对方接着昨天的文档补了两条意见。')
    ]
  },
  {
    id: 'demo_note_dialogue_001', title: '关于时间的对话', type: '人际',
    month: 11, day: 20, hour: 10, minute: 20,
    materials: [
      {
        id: 'demo_material_dialogue_001', kind: 'scene', form: 'dialogue',
        text: '我说这周先不约，对方回了一句：那就把材料先看完，时间周日再定。',
        interactionSource: 'observed'
      }
    ]
  }
];

function eventOf(seed: DemoEventSeed): Event {
  return {
    id: seed.id, title: seed.title, type: seed.type,
    content: seed.materials.length > 0 ? seed.materials[0].text : seed.title,
    timestamp: localTime(seed.month, seed.day, seed.hour, seed.minute),
    tags: ['合成示例'], level: SecurityLevel.ANALYZABLE, depth: 'normal',
    relatedDecisionIds: [], relatedRelationIds: [], revisionOf: '', version: 1
  };
}

function materialsOf(seed: DemoEventSeed): ExperienceMaterial[] {
  const rows: ExperienceMaterial[] = [];
  const at = localTime(seed.month, seed.day, seed.hour, seed.minute);
  for (let index = 0; index < seed.materials.length; index += 1) {
    const item = seed.materials[index];
    rows.push({
      id: item.id, eventId: seed.id, kind: item.kind, form: item.form, text: item.text,
      observedAt: at + index * 60000, source: 'direct', sourceStance: '',
      interactionSource: item.interactionSource ?? '', claimEvidence: '',
      reasonText: item.reasonText ?? '', reasonAddedAt: item.reasonText === undefined ? 0 : at + 300000,
      level: item.level ?? SecurityLevel.ANALYZABLE, revisionOf: '', deleted: false,
      createdAt: at + index * 60000 + 30000
    });
  }
  return rows;
}

export interface DemoSeedPlan {
  insert: number;
}

/** Idempotent plan for the first-run walk: an empty library gets 16 rows, a non-empty one nothing. */
export function demoSeedPlan(existingCount: number): DemoSeedPlan {
  return { insert: existingCount > 0 ? 0 : DEMO_SEED_ROW_COUNT };
}

function sceneTime(): number {
  return localTime(11, 18, 20, 42);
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

/** Every synthetic trace of the demo library, including the scene shown in the first-run walk. */
export function demoTimelineEvents(): Event[] {
  const rows: Event[] = [];
  for (const seed of TIMELINE_EVENTS) {
    rows.push(eventOf(seed));
  }
  return rows;
}

export function demoTimelineMaterials(): ExperienceMaterial[] {
  const rows: ExperienceMaterial[] = [];
  for (const seed of TIMELINE_EVENTS) {
    for (const item of materialsOf(seed)) {
      rows.push(item);
    }
  }
  return rows;
}

/** The three lines the figure starts with, in demo-data.md §7.2 order. */
export const DEMO_SHAPE_SENTENCE_IDS: string[] = [
  DEMO_SEED_MATERIAL_ID, 'demo_material_feeling_001', 'demo_material_action_001'
];

/** The three words the figure starts with: the demo renames three concepts in its own lexicon. */
export const DEMO_SHAPE_WORD_KEYS: string[] = ['trace', 'review', 'act'];

function claimVersion(version: number, id: string, judgment: string, revision: boolean): Prediction {
  return {
    id: id, rootId: 'demo_claim_review_001', version: version, target: '回复与表达',
    judgment: judgment, confidence: 50, reason: '还缺一次后续结果的核对。',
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

/** One synthetic person with a disclosure tier and two zones where inference is refused. */
export function demoOther(): Other {
  return {
    id: DEMO_OTHER_ID, alias: DEMO_OTHER_ALIAS, disclosure: TrustLevel.FRIENDLY,
    noInferenceZones: ['motive', 'personality'] as InferenceZone[],
    lookBackAt: localTime(11, 24, 9, 0), level: SecurityLevel.LOCAL_ONLY
  };
}

/** Two statements the other person made in their own words; both stay local. */
export function demoOtherVoices(): OtherVoice[] {
  return [
    {
      id: 'demo_other_voice_001', otherId: DEMO_OTHER_ID,
      text: '这周需要少开一次会，具体时间周日再定。',
      saidAt: localTime(11, 17, 18, 20), quoteScope: 'hidden', allowContext: false,
      level: SecurityLevel.LOCAL_ONLY
    },
    {
      id: 'demo_other_voice_002', otherId: DEMO_OTHER_ID,
      text: '材料我先看前两节，剩下的下周再补。',
      saidAt: localTime(11, 21, 17, 45), quoteScope: 'hidden', allowContext: false,
      level: SecurityLevel.LOCAL_ONLY
    }
  ];
}

/** The author's own account about this person; it is never rendered as the other's words. */
export function demoOtherInference(): MyInference {
  return {
    id: 'demo_other_inference_001', otherId: DEMO_OTHER_ID,
    text: '这段合作接下来会慢下来，先停在材料这一层。',
    zone: 'course', claimId: '', awaitingReply: false, replyId: 'demo_other_reply_001',
    origin: 'inference', createdAt: localTime(11, 17, 18, 26), level: SecurityLevel.ANALYZABLE
  };
}

export function demoOtherReply(): OtherReply {
  return {
    id: 'demo_other_reply_001', inferenceId: 'demo_other_inference_001',
    text: '不是不想讨论，是这周时间排不开。',
    repliedAt: localTime(11, 19, 9, 16), level: SecurityLevel.LOCAL_ONLY
  };
}

/** The recognition check recorded after the reply, with its two cost ratings. */
export function demoOtherRecognition(): RecognitionCheck {
  return {
    id: 'demo_other_recognition_001', inferenceId: 'demo_other_inference_001', consistent: true,
    restatement: '我可以先确认时间，不先解释原因。',
    costBefore: 3, costAfter: 2, createdAt: localTime(11, 19, 21, 10)
  };
}

/** A gate still kept by time; the question is visible, the letters below stay sealed. */
export function demoWaitingGate(): Gate {
  return {
    id: DEMO_WAITING_GATE_ID,
    question: '如果一天没有产出，我会怎样描述这一天？',
    askedAt: localTime(11, 10, 22, 10),
    earliestConclusionAt: new Date(2027, 2, 1, 22, 10).getTime(),
    conclusion: '', concludedAt: 0, modelId: '', status: 'outside', level: SecurityLevel.LOCAL_ONLY
  };
}

/** A gate whose day has passed, so the conclusion entry is open. */
export function demoDueGate(): Gate {
  return {
    id: DEMO_DUE_GATE_ID,
    question: '如果回复慢下来，我还能把哪些东西当作事实？',
    askedAt: localTime(8, 15, 20, 30),
    earliestConclusionAt: localTime(10, 15, 20, 30),
    conclusion: '', concludedAt: 0, modelId: '', status: 'outside', level: SecurityLevel.LOCAL_ONLY
  };
}

/** One letter waits for its own day; the other was written before the demo day and can be read. */
export function demoInscriptions(): Inscription[] {
  return [
    {
      id: 'demo_inscription_waiting_001', gateId: DEMO_WAITING_GATE_ID,
      title: '先不写答案',
      text: '先不写答案。等一段时间后，看看自己记住的是完成了什么，还是度过了什么。',
      writtenAt: localTime(11, 10, 22, 20), sealedAt: localTime(11, 10, 22, 20),
      sealShape: 'notched', unlockAt: new Date(2027, 5, 1, 22, 20).getTime(),
      replyTo: '', recordType: '', recordId: '', level: SecurityLevel.LOCAL_ONLY
    },
    {
      id: 'demo_inscription_due_001', gateId: DEMO_DUE_GATE_ID,
      title: '给三个月后的自己',
      text: '那天我把没有信息当成了负面信息。三个月后再看，讨论还在继续，回复间隔也变过几次。',
      writtenAt: localTime(8, 15, 20, 40), sealedAt: localTime(8, 15, 20, 40),
      sealShape: 'round', unlockAt: localTime(11, 1, 9, 0),
      replyTo: '', recordType: '', recordId: '', level: SecurityLevel.LOCAL_ONLY
    }
  ];
}

/** Three synthetic body readings so the limit page shows one crossed line on its latest day. */
export function demoStatusRecords(): StatusRecord[] {
  return [
    {
      id: 'demo_status_001', date: '2026-11-17', sleepHours: 5.6, exerciseCount: 1, alertCount: 0,
      note: '合成读数：睡得少，走了一段路。', bodySignals: '', functionState: '', emotion: '',
      environment: '', capacity: '', functionGain: '', costPaid: '', unknownReadings: '',
      functionScore: 3, pleasureScore: 2, correctedAt: 0, revisions: '',
      level: SecurityLevel.LOCAL_ONLY, deleted: false
    },
    {
      id: 'demo_status_002', date: '2026-11-18', sleepHours: 6.0, exerciseCount: 0, alertCount: 0,
      note: '合成读数：讨论延长，没有出门。', bodySignals: '', functionState: '', emotion: '',
      environment: '', capacity: '', functionGain: '', costPaid: '', unknownReadings: '',
      functionScore: 3, pleasureScore: 2, correctedAt: 0, revisions: '',
      level: SecurityLevel.LOCAL_ONLY, deleted: false
    },
    {
      id: 'demo_status_003', date: '2026-11-19', sleepHours: 5.8, exerciseCount: 1, alertCount: 0,
      note: '合成读数：夜里醒过，白天走了一段路。', bodySignals: '', functionState: '', emotion: '',
      environment: '', capacity: '', functionGain: '', costPaid: '', unknownReadings: '',
      functionScore: 3, pleasureScore: 2, correctedAt: 0, revisions: '',
      level: SecurityLevel.LOCAL_ONLY, deleted: false
    }
  ];
}

/** A second gate still kept by time, so the limit card can show two waiting doors. */
export function demoSecondWaitingGate(): Gate {
  return {
    id: 'demo_gate_waiting_002',
    question: '如果这一周没有任何进展，我会怎么对自己说话？',
    askedAt: localTime(11, 24, 20, 10),
    earliestConclusionAt: localTime(12, 18, 20, 30),
    conclusion: '', concludedAt: 0, modelId: '', status: 'outside', level: SecurityLevel.LOCAL_ONLY
  };
}

/** Six synthetic cost rows inside the last week: cognition twice, the other five once each. */
export function demoCostNotes(now: number): CostNote[] {
  const day = 24 * 60 * 60 * 1000;
  const seeds: CostSeed[] = [
    { id: 'demo_cost_001', dimension: 'cognition', text: '准备汇报时反复回看同一段材料。' },
    { id: 'demo_cost_002', dimension: 'cognition', text: '想把一句解释说清楚，错过了午饭。' },
    { id: 'demo_cost_003', dimension: 'emotion', text: '等回复的时候心里发紧。' },
    { id: 'demo_cost_004', dimension: 'body', text: '连着两晚没睡够。' },
    { id: 'demo_cost_005', dimension: 'relationship', text: '把话说短，先挂了电话。' },
    { id: 'demo_cost_006', dimension: 'time', text: '一个下午只推进了一小段。' }
  ];
  const rows: CostNote[] = [];
  for (let index = 0; index < seeds.length; index += 1) {
    const seed = seeds[index];
    rows.push({
      id: seed.id,
      reviewId: DEMO_REVIEW_ID,
      dimension: seed.dimension,
      text: seed.text,
      bearable: true,
      magnitude: 1,
      bearer: '',
      reversibility: '',
      createdAt: now - (index + 1) * day
    });
  }
  return rows;
}

/** The sentence the rings page starts with; it lives in the note store under the year tag. */
export const DEMO_YEAR_SENTENCE = '这一年，我更常停下来辨认事实。';
export const DEMO_YEAR = 2026;

/** The six working zones of demo-data.md section four, saved once so the review history has a readable record. */
export function demoReview(): ReviewResult {
  const payload: ReviewPayload = {
    scene: '我说明天再答复。对方没有立即补充。我回到座位后又打开文档一次。',
    relation: '我想把话说清楚，也想避免在信息不足时继续改写。冲突发生在我的两个需要之间。',
    model: '只要没有马上得到回复，我就应该收回原来的表达。',
    evidence: '第二天讨论继续，并接着原文档补充意见。本次仍没有对方对迟延原因的说明。',
    cost: '认知 2；情绪 2；身体 1；关系 0；时间 1；公共生活 0。',
    revision: '想立即收回时，先离开桌面两分钟，只写事实和想问的一句。未来四次类似讨论中，记录回复间隔与讨论是否继续。',
    materialIds: [DEMO_SEED_MATERIAL_ID, 'demo_material_feeling_001',
      'demo_material_action_001', 'demo_material_fact_002'],
    standing: 'decided'
  };
  return {
    id: DEMO_REVIEW_ID,
    period: ReviewPeriod.WEEK,
    rangeLabel: '2026-11-16 至 2026-11-22',
    facts: payload.scene,
    interpretation: payload.model,
    contradiction: payload.relation,
    action: payload.revision,
    payload: payload,
    anchorIds: [],
    level: SecurityLevel.ANALYZABLE,
    createdAt: localTime(11, 18, 21, 23)
  };
}
