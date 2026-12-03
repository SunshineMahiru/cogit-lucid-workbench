'use strict';

const assert = require('assert');
const fs = require('fs');
const path = require('path');

const { NoteTemplateId } = require('./out2/note/NoteTemplateId');
const { DbStatus, appHealth, isDatabaseUnsupported } = require('./out2/app/AppHealth');
const { NoteFieldKey } = require('./out2/note/NoteFieldKey');
const { SecurityLevel, securityRank, strictestSecurityLevel } = require('./out2/model/SecurityLevel');
const { shouldEnterSubtraction } = require('./out2/analysis/meta/SubtractionMode');
const { computeStrength, STRENGTH_NONE, STRENGTH_HINT, STRENGTH_FULL } = require('./out2/analysis/evidence/StrengthMatrix');
const { evidenceClassOf } = require('./out2/model/EvidenceClass');
const { toClaimScope, needsStrongerEvidence } = require('./out2/model/ClaimScope');
const { PROBABILITY_BANDS, bandRange, bandMidpoint, toProbabilityBand } = require('./out2/model/ProbabilityBand');
const { createClaim, claimFromPrediction } = require('./out2/model/Claim');
const { NOTE_TEMPLATES, findNoteTemplate } = require('./out2/note/templates');
const { formatHitRate, formatNoteCount, hitRateCaption } = require('./out2/model/HomeModel');
const {
  filterPredictionItems,
  matchesPredictionQuickFilter,
  predictionExcerpt,
  predictionHitText,
  predictionLifecycleLabel,
  predictionResultLabel,
  predictionStatusLabel,
  predictionStatusText,
  summarizePredictions,
  toPredictionDetail,
  toPredictionListItems
} = require('./out2/prediction/PredictionListMapper');
const { rangeFor } = require('./out2/review/ReviewRange');
const { budgetAllows, estimateCostYuan, monthKey } = require('./out2/settings/LlmBudget');
const { defaultAppSettings, sanitizeAppSettings } = require('./out2/settings/AppSettings');
const { consumeJsonIssues, parseInteractionLog, parseStringArray } = require('./out2/db/SafeJson');
const {
  parseMaterialIds,
  buildRows,
  mergeExisting
} = require('./out2/review/ReviewMaterialSnapshot');
const {
  addDaysToDate,
  formatClock,
  formatDate,
  formatDateTime,
  formatMonthDayTime,
  isSameDay
} = require('./out2/analysis/time/DateTime');
const { hitRatePercent, buildPredictionMetrics, countReviewWindow } = require('./out2/analysis');
const {
  filterRelationItems,
  toRelationDetail,
  toRelationListItems,
  trustLevelText
} = require('./out2/relation/RelationListMapper');
const { ThresholdReadingRules } = require('./out2/analysis/status/ThresholdReadingRules');
const { sanitizeObservationRule } = require('./out2/analysis/status/ObservationRule');
const {
  isReadingUnknown,
  setReadingUnknown,
  unknownReadingText,
  unknownList
} = require('./out2/analysis/status/ReadingPresence');
const { toCapacityJudgment, capacityText, isCapacityJudgment } = require('./out2/model/CapacityJudgment');
const {
  parseStatusRevisions,
  stringifyStatusRevisions,
  statusRevisionOf
} = require('./out2/status/StatusRevisions');
const {
  contrastRatio,
  worstCaseContrastRatio,
  contrastHint,
  compositeOver,
  MIN_BODY_CONTRAST
} = require('./out2/theme/Contrast');
const { parseReviewPrompts } = require('./out2/network/ReviewPrompt');
const {
  disclosureBoundaryOf
} = require('./out2/relation/DisclosureBoundary');
const {
  normalizeInteractionLog,
  visibleInExport,
  allowedInContext,
  toInteractionSource,
  toCitationScope,
  sourceText,
  citationText,
  SOURCE_OPTIONS,
  CITATION_OPTIONS
} = require('./out2/relation/InteractionSource');
const { buildPredictionStats } = require('./out2/prediction/PredictionStats');
// Fixed clock: the aggregation layer never reads the system time.
const METRICS_NOW = new Date(2026, 10, 23, 12).getTime();
const {
  toReviewHistoryItem,
  toReviewDetailView
} = require('./out2/review/ReviewHistory');
const {
  validatePredictionDraft,
  hasPredictionErrors,
  todayDateString,
  dateAfterDays
} = require('./out2/prediction/PredictionValidation');
const {
  buildStatusOverview,
  summarizeStatus,
  toStatusDayRows
} = require('./out2/status/StatusMapper');
const { createNoteDraft, createFreeformNoteDraft } = require('./out2/note/NoteDraftFactory');
const { mergeDraftEntries } = require('./out2/note/NoteDraftMerger');
const { NoteDepth, readNoteEntry } = require('./out2/note/NoteDraft');
const { validateNoteDraft } = require('./out2/note/NoteValidation');
const { composeNoteContent, deriveNoteTitle, NOTE_TITLE_MAX_LENGTH } = require('./out2/note/NoteContentComposer');
const { buildDecisionFromNote, splitDecisionOptions } = require('./out2/note/NoteDecisionComposer');
const { toNoteListItem, toNoteListItems, formatNoteTime, NOTE_SUMMARY_MAX_LENGTH } = require('./out2/note/NoteListMapper');
const { securityLevelText } = require('./out2/note/NoteDetail');
const { planLegacyPredictionMerges } = require('./out2/prediction/PredictionLegacyMigration');
const { mergeWeeklyDraft } = require('./out2/review/ReviewDraftMerge');
const {
  reduceRunPath, closeRunPath, RUN_PATH_KINDS, nextOpenStep, previousOpenStep, isOpenStep
} = require('./out2/analysis/run/RunPath');
const { nextSheet } = require('./out2/analysis/run/RunSheet');
const {
  remoteHosts,
  remoteTimeoutMs,
  fetchWithFallback,
  backoffDelayMs,
  retryPlan
} = require('./out2/network/RemoteFallback');
const { skeletonSpec } = require('./out2/theme/SkeletonSpec');
const {
  remoteMonthsSummary,
  remoteActivitySummary,
  remoteReadingsSummary,
  remoteCoverageSummary,
  remoteCaveat
} = require('./out2/analysis/metrics/RemoteSummary');
const { parseExercises, exerciseOptions } = require('./out2/network/CalibrationExercises');
const {
  practiceBuckets,
  practiceCannotSay,
  practiceNotice,
  practiceLabels
} = require('./out2/analysis/calibration/PracticeStats');

let passed = 0;
let skipped = 0;
let asyncPending = 0;
let syncDone = false;
const failures = [];

// Batch runs skip the source-text checks; the milestone run leaves them on.
// A skipped case is counted and reported, never silently dropped.
const SKIP_SOURCE = process.env.SKIP_SOURCE_TESTS === '1';
const SKIP_SIGNAL = '__skip_source_test__';
const realReadFileSync = fs.readFileSync;
if (SKIP_SOURCE) {
  fs.readFileSync = function (target, options) {
    if (typeof target === 'string' && target.replace(/\\/g, '/').startsWith('entry/src/main/ets')) {
      throw new Error(SKIP_SIGNAL);
    }
    return realReadFileSync.call(fs, target, options);
  };
}

function recordFailure(name, error) {
  if (error.message === SKIP_SIGNAL) {
    skipped += 1;
    return;
  }
  failures.push(`${name}: ${error.message}`);
}

function test(name, fn) {
  try {
    const result = fn();
    if (result && typeof result.then === 'function') {
      asyncPending += 1;
      result.then(() => {
        passed += 1;
        asyncPending -= 1;
        finishIfIdle();
      }, (error) => {
        asyncPending -= 1;
        recordFailure(name, error);
        finishIfIdle();
      });
      return;
    }
    passed += 1;
  } catch (error) {
    recordFailure(name, error);
  }
}

function finishIfIdle() {
  if (!syncDone || asyncPending > 0) {
    return;
  }
  if (failures.length > 0) {
    console.error(`FAILED ${failures.length} / ${passed + failures.length} (skipped ${skipped})`);
    for (const failure of failures) {
      console.error(`  - ${failure}`);
    }
    process.exit(1);
  }
  console.log(`PASSED ${passed} / ${passed} (skipped ${skipped})`);
}

function relation(overrides) {
  return Object.assign({
    id: 'rl_1',
    name: '朋友 A',
    trustLevel: 'sincere',
    interactionLog: [],
    rawMaterialTest: false,
    forbidAnalysis: false,
    level: 'local_only',
    notes: ''
  }, overrides);
}

function prediction(overrides) {
  return Object.assign({
    id: 'pr_1',
    target: '本周作息',
    judgment: '日均睡眠 7 小时',
    confidence: 70,
    reason: '已调整',
    settlementDate: '2026-11-01',
    status: 'pending',
    actualResult: '',
    hit: null,
    version: 1,
    createdAt: 1
  }, overrides);
}

function fill(draft, key, value) {
  for (const entry of draft.entries) {
    if (entry.key === key) {
      entry.value = value;
      return;
    }
  }
  throw new Error(`missing entry ${key}`);
}

function event(overrides) {
  return Object.assign(
    {
      id: 'ev_test_1',
      title: '标题',
      content: '内容',
      type: '情绪',
      timestamp: Date.now(),
      tags: ['情绪'],
      level: 'local_only',
      relatedDecisionIds: [],
      relatedRelationIds: []
    },
    overrides
  );
}

test('四类模板按顺序注册', () => {
  assert.strictEqual(NOTE_TEMPLATES.length, 4);
  assert.deepStrictEqual(
    NOTE_TEMPLATES.map((template) => template.id),
    [NoteTemplateId.DECISION, NoteTemplateId.INTERPERSONAL, NoteTemplateId.EMOTION, NoteTemplateId.BODY]
  );
  assert.deepStrictEqual(
    NOTE_TEMPLATES.map((template) => template.label),
    ['决策', '人际', '情绪', '身体']
  );
});

test('每个模板都有字段、必填项与默认标签', () => {
  for (const template of NOTE_TEMPLATES) {
    assert.ok(template.fields.length > 0, `${template.id} has no fields`);
    assert.ok(template.fields.some((field) => field.required), `${template.id} has no required field`);
    assert.ok(template.defaultTags.length > 0, `${template.id} has no default tag`);
    assert.ok(template.hint.length > 0, `${template.id} has no hint`);
  }
});

test('只有决策模板会额外生成决策实体', () => {
  assert.strictEqual(findNoteTemplate(NoteTemplateId.DECISION).createsDecision, true);
  for (const id of [NoteTemplateId.INTERPERSONAL, NoteTemplateId.EMOTION, NoteTemplateId.BODY]) {
    assert.strictEqual(findNoteTemplate(id).createsDecision, false);
  }
});

test('未知模板 id 直接抛错', () => {
  assert.throws(() => findNoteTemplate('missing'), /Unknown note template/);
});

test('决策草稿按模板字段初始化', () => {
  const draft = createNoteDraft(NoteTemplateId.DECISION);
  assert.strictEqual(draft.templateId, NoteTemplateId.DECISION);
  assert.strictEqual(draft.entries.length, 6);
  assert.deepStrictEqual(draft.entries.map((entry) => entry.key), [
    NoteFieldKey.BACKGROUND,
    NoteFieldKey.DONE_ALREADY,
    NoteFieldKey.KNOWN_CONDITIONS,
    NoteFieldKey.OPTIONS,
    NoteFieldKey.CHOICE,
    NoteFieldKey.EXPECTED_OUTCOME
  ]);
  assert.ok(draft.entries.every((entry) => entry.value === ''));
  assert.deepStrictEqual(draft.tags, ['决策']);
  assert.strictEqual(draft.level, 'local_only');
  assert.ok(draft.timestamp > 0);
});

test('自由速记草稿没有模板字段', () => {
  const draft = createFreeformNoteDraft();
  assert.strictEqual(draft.templateId, null);
  assert.deepStrictEqual(draft.entries, []);
  assert.deepStrictEqual(draft.tags, []);
  assert.strictEqual(createNoteDraft(null).templateId, null);
});

test('读不到的回答返回空串', () => {
  const draft = createNoteDraft(NoteTemplateId.EMOTION);
  assert.strictEqual(readNoteEntry(draft, NoteFieldKey.EMOTION), '');
  assert.strictEqual(readNoteEntry(createFreeformNoteDraft(), NoteFieldKey.TRIGGER), '');
});

test('空决策草稿只报必填项错误', () => {
  const result = validateNoteDraft(createNoteDraft(NoteTemplateId.DECISION));
  assert.strictEqual(result.valid, false);
  assert.strictEqual(result.errors.length, 1);
  assert.strictEqual(result.errors[0].key, NoteFieldKey.BACKGROUND);
  assert.strictEqual(result.errors[0].message, '背景不能为空');
});

test('填了背景即可保存决策草稿', () => {
  const draft = createNoteDraft(NoteTemplateId.DECISION);
  fill(draft, NoteFieldKey.BACKGROUND, '最近精力不足');
  assert.deepStrictEqual(validateNoteDraft(draft), { valid: true, errors: [] });
});

test('快速档只校验正文，跳过模板必填', () => {
  const draft = createNoteDraft(NoteTemplateId.DECISION);
  draft.depth = NoteDepth.QUICK;
  draft.content = '一句现场';
  assert.deepStrictEqual(validateNoteDraft(draft), { valid: true, errors: [] });
  draft.depth = NoteDepth.NORMAL;
  assert.strictEqual(validateNoteDraft(draft).valid, false);
});

test('情绪草稿缺触发时报错，填了触发即可', () => {
  const draft = createNoteDraft(NoteTemplateId.EMOTION);
  assert.strictEqual(validateNoteDraft(draft).errors[0].key, NoteFieldKey.TRIGGER);
  fill(draft, NoteFieldKey.TRIGGER, '临时改期');
  assert.strictEqual(validateNoteDraft(draft).valid, true);
});

test('自由速记必须有正文', () => {
  const draft = createFreeformNoteDraft();
  assert.strictEqual(validateNoteDraft(draft).errors[0].message, '内容不能为空');
  draft.content = '  ';
  assert.strictEqual(validateNoteDraft(draft).valid, false);
  draft.content = '随手记一条';
  assert.strictEqual(validateNoteDraft(draft).valid, true);
});

test('正文按字段标签拼接并跳过空项', () => {
  const draft = createNoteDraft(NoteTemplateId.DECISION);
  fill(draft, NoteFieldKey.BACKGROUND, '连续几天精力不足');
  fill(draft, NoteFieldKey.OPTIONS, '早起\n减少晚间安排');
  draft.content = '先记一笔';
  const content = composeNoteContent(draft);
  assert.strictEqual(
    content,
    '先记一笔\n背景：连续几天精力不足\n选项：早起\n减少晚间安排'
  );
  assert.strictEqual(composeNoteContent(createFreeformNoteDraft()), '');
});

test('标题优先取显式标题', () => {
  const draft = createNoteDraft(NoteTemplateId.DECISION);
  fill(draft, NoteFieldKey.BACKGROUND, '背景内容');
  draft.title = '  自定义标题  ';
  assert.strictEqual(deriveNoteTitle(draft), '自定义标题');
});

test('标题取自正文首行', () => {
  const draft = createFreeformNoteDraft();
  draft.content = '\n  第一行内容  \n第二行';
  assert.strictEqual(deriveNoteTitle(draft), '第一行内容');
});

test('正文为空时标题取首个回答', () => {
  const draft = createNoteDraft(NoteTemplateId.INTERPERSONAL);
  fill(draft, NoteFieldKey.INTERACTION, '和朋友聊了近期节奏');
  assert.strictEqual(deriveNoteTitle(draft), '和朋友聊了近期节奏');
});

test('超长标题截断并加省略号', () => {
  const draft = createFreeformNoteDraft();
  draft.content = '一'.repeat(NOTE_TITLE_MAX_LENGTH + 10);
  const title = deriveNoteTitle(draft);
  assert.strictEqual(title.length, NOTE_TITLE_MAX_LENGTH + 1);
  assert.ok(title.endsWith('…'));
});

test('完全空白的草稿有兜底标题', () => {
  assert.strictEqual(deriveNoteTitle(createFreeformNoteDraft()), '未命名速记');
});

test('选项按行、顿号、逗号拆分并去重', () => {
  assert.deepStrictEqual(splitDecisionOptions('早起\n减少晚间安排、早起，保持现状'), [
    '早起',
    '减少晚间安排',
    '保持现状'
  ]);
  assert.deepStrictEqual(splitDecisionOptions('   \n  '), []);
  assert.deepStrictEqual(splitDecisionOptions('只有一个'), ['只有一个']);
});

test('决策草稿生成关联的决策实体', () => {
  const draft = createNoteDraft(NoteTemplateId.DECISION);
  fill(draft, NoteFieldKey.BACKGROUND, '精力不足');
  fill(draft, NoteFieldKey.OPTIONS, '早起\n减少晚间安排');
  fill(draft, NoteFieldKey.CHOICE, '减少晚间安排');
  fill(draft, NoteFieldKey.EXPECTED_OUTCOME, '睡眠回升');
  const decision = buildDecisionFromNote(draft, 'ev_1');
  assert.ok(decision !== null);
  assert.strictEqual(decision.background, '精力不足');
  assert.deepStrictEqual(decision.options, ['早起', '减少晚间安排']);
  assert.strictEqual(decision.choice, '减少晚间安排');
  assert.strictEqual(decision.expectedOutcome, '睡眠回升');
  assert.deepStrictEqual(decision.relatedEventIds, ['ev_1']);
  assert.strictEqual(decision.level, 'local_only');
  assert.strictEqual(decision.reviewed, false);
  assert.strictEqual(decision.timestamp, draft.timestamp);
  assert.ok(decision.id.length > 0);
});

test('决策草稿把已有行动与已知条件写入决策', () => {
  const draft = createNoteDraft(NoteTemplateId.DECISION);
  fill(draft, NoteFieldKey.BACKGROUND, '精力不足');
  fill(draft, NoteFieldKey.DONE_ALREADY, '  提前睡了两晚  ');
  fill(draft, NoteFieldKey.KNOWN_CONDITIONS, '  本周没有加班  ');
  const decision = buildDecisionFromNote(draft, 'ev_1');
  assert.ok(decision !== null);
  assert.strictEqual(decision.done, '提前睡了两晚');
  assert.strictEqual(decision.knownConditions, '本周没有加班');

  const empty = buildDecisionFromNote(createNoteDraft(NoteTemplateId.DECISION), 'ev_2');
  assert.ok(empty !== null);
  assert.strictEqual(empty.done, '');
  assert.strictEqual(empty.knownConditions, '');
});

test('非决策模板不生成决策实体', () => {
  assert.strictEqual(buildDecisionFromNote(createNoteDraft(NoteTemplateId.EMOTION), 'ev_1'), null);
  assert.strictEqual(buildDecisionFromNote(createFreeformNoteDraft(), 'ev_1'), null);
});

test('列表时间：当天只显示时分，跨天带日期', () => {
  const sameDay = new Date(2026, 9, 26, 9, 5).getTime();
  const now = new Date(2026, 9, 26, 20, 0).getTime();
  assert.strictEqual(formatNoteTime(sameDay, now), '09:05');
  const earlier = new Date(2026, 9, 25, 9, 5).getTime();
  assert.strictEqual(formatNoteTime(earlier, now), '10-25 09:05');
  const lastYear = new Date(2025, 0, 3, 18, 30).getTime();
  assert.strictEqual(formatNoteTime(lastYear, now), '01-03 18:30');
});

test('日期时间模块：同日与跨日的时钟文本', () => {
  const sameDay = new Date(2026, 9, 26, 9, 5).getTime();
  const now = new Date(2026, 9, 26, 20, 0).getTime();
  const earlier = new Date(2026, 9, 25, 9, 5).getTime();
  assert.strictEqual(formatClock(sameDay), '09:05');
  assert.strictEqual(formatMonthDayTime(sameDay), '10-26 09:05');
  assert.strictEqual(formatMonthDayTime(earlier), '10-25 09:05');
  assert.strictEqual(isSameDay(sameDay, now), true);
  assert.strictEqual(isSameDay(earlier, now), false);
});

test('日期时间模块：YYYY-MM-DD 与 YYYY-MM-DD HH:mm', () => {
  const timestamp = new Date(2026, 0, 3, 8, 7).getTime();
  assert.strictEqual(formatDate(timestamp), '2026-01-03');
  assert.strictEqual(formatDateTime(timestamp), '2026-01-03 08:07');
});

test('日期时间模块：加天数跨越月末', () => {
  const now = new Date(2026, 0, 28, 12, 0).getTime();
  assert.strictEqual(addDaysToDate(now, 7), '2026-02-04');
  assert.strictEqual(addDaysToDate(now, 0), '2026-01-28');
});

test('命中率百分比：零样本为 0，其余四舍五入', () => {
  assert.strictEqual(hitRatePercent(0, 0), 0);
  assert.strictEqual(hitRatePercent(1, 3), 33);
  assert.strictEqual(hitRatePercent(2, 3), 67);
  assert.strictEqual(buildPredictionMetrics([], 6, METRICS_NOW).hitRate, 0);
});

test('预测聚合：月度分组与未知月份', () => {
  const metrics = buildPredictionMetrics([
    { confidence: 70, hit: true, month: '2026-09' },
    { confidence: 60, hit: false, month: '2026-09' },
    { confidence: 80, hit: true, month: '2026-10' },
    { confidence: 50, hit: true, month: '未知' }
  ], 6, METRICS_NOW);
  assert.strictEqual(metrics.settled, 4);
  assert.strictEqual(metrics.hits, 3);
  assert.strictEqual(metrics.misses, 1);
  assert.strictEqual(metrics.hitRate, 75);
  assert.deepStrictEqual(metrics.months.map((month) => month.month), ['2026-09', '2026-10', '未知']);
  assert.deepStrictEqual(metrics.months[0], { month: '2026-09', settled: 2, hits: 1, hitRate: 50 });
});

test('预测聚合：monthLimit 保留最近的月份', () => {
  const samples = [];
  for (let index = 1; index <= 6; index += 1) {
    samples.push({ confidence: 60, hit: true, month: `2026-0${index}` });
  }
  const metrics = buildPredictionMetrics(samples, 3, METRICS_NOW);
  assert.deepStrictEqual(metrics.months.map((month) => month.month), ['2026-04', '2026-05', '2026-06']);
  assert.strictEqual(metrics.settled, 6);
  assert.strictEqual(metrics.hitRate, 100);
});

test('预测聚合：校准结果沿用置信度分档', () => {
  const metrics = buildPredictionMetrics([
    { confidence: 70, hit: true, month: '2026-09' },
    { confidence: 60, hit: false, month: '2026-09' },
    { confidence: 80, hit: true, month: '2026-10' }
  ], 6, METRICS_NOW);
  assert.strictEqual(metrics.calibration.settled, 3);
  assert.strictEqual(metrics.calibration.hits, 2);
  assert.strictEqual(metrics.calibration.hitRate, 67);
  assert.strictEqual(metrics.calibration.brierScore, 0.1633);
  assert.strictEqual(metrics.calibration.buckets.length, 4);
  assert.deepStrictEqual(metrics.calibration.buckets[1],
    { label: '50–69%', total: 1, hits: 0, hitRate: 0, meanPredicted: 0.6 });
  assert.deepStrictEqual(metrics.calibration.buckets[2],
    { label: '70–84%', total: 2, hits: 2, hitRate: 100, meanPredicted: 0.75 });
});

test('聚合层时钟显式传入，同一输入同一时钟结果可复现', () => {
  const samples = [
    { confidence: 70, hit: true, month: '2026-09' },
    { confidence: 60, hit: false, month: '2026-10' }
  ];
  const first = buildPredictionMetrics(samples, 6, METRICS_NOW);
  const second = buildPredictionMetrics(samples, 6, METRICS_NOW);
  assert.deepStrictEqual(first, second);
  assert.strictEqual(first.calibration.computedAt, METRICS_NOW);
  // 分析层内部不取系统时间：时钟只从参数进来。
  const metricsSource = fs.readFileSync('entry/src/main/ets/analysis/metrics/PredictionMetrics.ts', 'utf8');
  const statsSource = fs.readFileSync('entry/src/main/ets/prediction/PredictionStats.ts', 'utf8');
  assert.strictEqual(metricsSource.includes('Date.now()'), false);
  assert.strictEqual(statsSource.includes('Date.now()'), false);
  assert.ok(metricsSource.includes('analyzer.analyze(outcomes, { now: now })'));
});

test('复盘窗口：速记与决策按半开区间统计', () => {
  const start = new Date(2026, 9, 26).getTime();
  const end = new Date(2026, 10, 2).getTime();
  const counts = countReviewWindow(
    [event({ timestamp: start }), event({ timestamp: end }), event({ timestamp: start - 1 })],
    [{ timestamp: start + 1 }, { timestamp: end }, { timestamp: start - 1 }],
    [],
    start,
    end
  );
  assert.strictEqual(counts.noteCount, 1);
  assert.strictEqual(counts.decisionCount, 1);
  assert.strictEqual(counts.settledPredictions, 0);
  assert.strictEqual(counts.hitRate, 0);
});

test('复盘窗口：待结算不按窗口过滤，已结算按创建时间', () => {
  const start = new Date(2026, 9, 26).getTime();
  const end = new Date(2026, 10, 2).getTime();
  const counts = countReviewWindow(
    [],
    [],
    [
      prediction({ id: 'p_old_pending', status: 'pending', createdAt: 1 }),
      prediction({ id: 'p_hit', status: 'settled', hit: true, createdAt: start + 100 }),
      prediction({ id: 'p_miss', status: 'settled', hit: false, createdAt: start + 200 }),
      prediction({ id: 'p_out', status: 'settled', hit: true, createdAt: end })
    ],
    start,
    end
  );
  assert.strictEqual(counts.pendingPredictions, 1);
  assert.strictEqual(counts.settledPredictions, 2);
  assert.strictEqual(counts.hits, 1);
  assert.strictEqual(counts.hitRate, 50);
});

test('密级文案覆盖三档', () => {
  assert.strictEqual(securityLevelText('analyzable'), '可分析');
  assert.strictEqual(securityLevelText('sealed'), '已封存');
  assert.strictEqual(securityLevelText('local_only'), '仅本地');
});

test('旧预测迁移只合并连续版本，重复版本不合并', () => {
  assert.deepStrictEqual(planLegacyPredictionMerges([
    { id: 'p2', target: '作息', version: 2, rootId: 'p2', createdAt: 2 },
    { id: 'p1', target: '作息', version: 1, rootId: 'p1', createdAt: 1 }
  ]), [{ rootId: 'p1', ids: ['p1', 'p2'] }]);

  assert.deepStrictEqual(planLegacyPredictionMerges([
    { id: 'q1', target: '阅读', version: 1, rootId: 'q1', createdAt: 1 },
    { id: 'q1b', target: '阅读', version: 1, rootId: 'q1b', createdAt: 2 },
    { id: 'q2', target: '阅读', version: 2, rootId: 'q2', createdAt: 3 }
  ]), []);
});

test('周草稿合并：空草稿直接采用事实', () => {
  const draft = mergeWeeklyDraft(null, '本周有三天晚睡', 'plan_1', 'node_1');
  assert.strictEqual(draft.facts, '本周有三天晚睡');
  assert.strictEqual(draft.interpretation, '');
  assert.deepStrictEqual(draft.anchorIds, []);
  assert.strictEqual(draft.planId, 'plan_1');
  assert.strictEqual(draft.planNodeId, 'node_1');
});

test('周草稿合并：空白事实被替换，重复事实不追加，追加时用空行分隔', () => {
  const blank = mergeWeeklyDraft(
    { facts: '   ', interpretation: '', contradiction: '', action: '', anchorIds: [] },
    '新的观察', '', ''
  );
  assert.strictEqual(blank.facts, '新的观察');

  const repeated = mergeWeeklyDraft(
    { facts: '已有事实', interpretation: '', contradiction: '', action: '', anchorIds: [] },
    '已有事实', 'plan_1', 'node_1'
  );
  assert.strictEqual(repeated.facts, '已有事实');

  const appended = mergeWeeklyDraft(
    { facts: '已有事实', interpretation: '', contradiction: '', action: '', anchorIds: [] },
    '补充事实', 'plan_1', 'node_1'
  );
  assert.strictEqual(appended.facts, '已有事实\n\n补充事实');
  assert.strictEqual(appended.planId, 'plan_1');
});

test('列表行压缩正文并限制摘要长度', () => {
  const now = new Date(2026, 9, 26, 20, 0).getTime();
  const timestamp = new Date(2026, 9, 26, 8, 0).getTime();
  const item = toNoteListItem(event({ content: '  第一行\n\n 第二行   ', timestamp }), now);
  assert.strictEqual(item.summary, '第一行 第二行');
  assert.strictEqual(item.timeLabel, '08:00');
  assert.strictEqual(item.title, '标题');
  assert.strictEqual(item.type, '情绪');
  assert.strictEqual(item.level, 'local_only');
  assert.notStrictEqual(item.tags, undefined);

  const longItem = toNoteListItem(event({ content: '字'.repeat(60) }), now);
  assert.strictEqual(longItem.summary.length, NOTE_SUMMARY_MAX_LENGTH + 1);
  assert.ok(longItem.summary.endsWith('…'));
});

test('列表标签是副本，改动不污染原事件', () => {
  const source = event({ tags: ['情绪', '复盘'] });
  const item = toNoteListItem(source);
  item.tags.push('新增');
  assert.deepStrictEqual(source.tags, ['情绪', '复盘']);
});

test('批量投影保持查询顺序', () => {
  const items = toNoteListItems([event({ id: 'a' }), event({ id: 'b' })].map((e, index) =>
    Object.assign(e, { timestamp: 1000 + index })
  ));
  assert.deepStrictEqual(items.map((item) => item.id), ['a', 'b']);
});

test('切换模板保留同名字段', () => {
  const draft = createNoteDraft(NoteTemplateId.DECISION);
  fill(draft, NoteFieldKey.BACKGROUND, '精力不足');
  fill(draft, NoteFieldKey.CHOICE, '减少晚间安排');
  draft.content = '先记一句';
  draft.tags.push('自定义');
  const merged = mergeDraftEntries(draft, NoteTemplateId.DECISION);
  assert.strictEqual(readNoteEntry(merged, NoteFieldKey.BACKGROUND), '精力不足');
  assert.strictEqual(readNoteEntry(merged, NoteFieldKey.CHOICE), '减少晚间安排');
  assert.strictEqual(merged.content, '先记一句');
  assert.deepStrictEqual(merged.tags, ['决策']);
  assert.notStrictEqual(merged, draft);
});

test('切换到字段不重叠的模板会清空答案并重置标签', () => {
  const draft = createNoteDraft(NoteTemplateId.DECISION);
  fill(draft, NoteFieldKey.BACKGROUND, '精力不足');
  const merged = mergeDraftEntries(draft, NoteTemplateId.EMOTION);
  assert.strictEqual(merged.templateId, NoteTemplateId.EMOTION);
  assert.strictEqual(merged.entries.length, 3);
  assert.ok(merged.entries.every((entry) => entry.value === ''));
  assert.deepStrictEqual(merged.tags, ['情绪']);
});

test('切换到自由模式清空模板字段与标签', () => {
  const draft = createNoteDraft(NoteTemplateId.BODY);
  fill(draft, NoteFieldKey.BODY_SIGNAL, '早起头沉');
  draft.content = '正文保留';
  const merged = mergeDraftEntries(draft, null);
  assert.strictEqual(merged.templateId, null);
  assert.deepStrictEqual(merged.entries, []);
  assert.deepStrictEqual(merged.tags, []);
  assert.strictEqual(merged.content, '正文保留');
});

test('没有已结算预测时命中率显示占位符', () => {
  assert.strictEqual(formatHitRate(0, 0), '—');
  assert.strictEqual(formatHitRate(67, 3), '67%');
  assert.strictEqual(hitRateCaption(0), '命中率');
  assert.strictEqual(hitRateCaption(3), '命中率 · 3 条');
});

test('速记卡联动今日与总数', () => {
  assert.strictEqual(formatNoteCount(3, 12), '今日 3 · 共 12');
  assert.strictEqual(formatNoteCount(0, 0), '今日 0 · 共 0');
});

test('预测列表排序：待结算在前按到期日，已结算按创建时间倒序', () => {
  const rows = toPredictionListItems([
    prediction({ id: 'settled_old', status: 'settled', hit: true, createdAt: 3 }),
    prediction({ id: 'pending_late', settlementDate: '2026-11-01', createdAt: 2 }),
    prediction({ id: 'settled_new', status: 'settled', hit: false, createdAt: 4 }),
    prediction({ id: 'pending_soon', settlementDate: '2026-10-30', createdAt: 1 })
  ]);
  assert.deepStrictEqual(rows.map((row) => row.id), [
    'pending_soon',
    'pending_late',
    'settled_new',
    'settled_old'
  ]);
});

test('预测摘要统计待结算、已结算与命中率', () => {
  const summary = summarizePredictions([
    prediction({ status: 'pending' }),
    prediction({ status: 'pending' }),
    prediction({ status: 'settled', hit: true }),
    prediction({ status: 'settled', hit: false })
  ]);
  assert.deepStrictEqual(summary,
    { total: 4, pending: 2, settled: 2, nonBinarySettled: 0, hits: 1, hitRate: 50 });
  assert.deepStrictEqual(summarizePredictions([]),
    { total: 0, pending: 0, settled: 0, nonBinarySettled: 0, hits: 0, hitRate: 0 });
});

test('非二值结算不进二值分母，单列为已结算非二值', () => {
  const summary = summarizePredictions([
    prediction({ id: 'a', status: 'settled', outcome: 'hold', hit: true }),
    prediction({ id: 'b', status: 'settled', outcome: 'fail', hit: false }),
    prediction({ id: 'c', status: 'settled', outcome: 'partial', hit: null }),
    prediction({ id: 'd', status: 'settled', outcome: 'insufficient', hit: null }),
    prediction({ id: 'e', status: 'settled', outcome: 'undecidable', hit: null })
  ]);
  assert.strictEqual(summary.settled, 2);
  assert.strictEqual(summary.nonBinarySettled, 3);
  assert.strictEqual(summary.hits, 1);
  assert.strictEqual(summary.hitRate, 50);
});

test('旧记录缺 outcome 时标签与分母按 hit 回退', () => {
  const summary = summarizePredictions([
    prediction({ id: 'a', status: 'settled', hit: true }),
    prediction({ id: 'b', status: 'settled', hit: false }),
    prediction({ id: 'c', status: 'settled', hit: null })
  ]);
  assert.strictEqual(summary.settled, 2);
  assert.strictEqual(summary.nonBinarySettled, 0);
  assert.strictEqual(summary.hitRate, 50);
  assert.strictEqual(predictionStatusLabel({ status: 'settled', hit: true }), '成立');
  assert.strictEqual(predictionStatusLabel({ status: 'settled', hit: false }), '未成立');
  assert.strictEqual(predictionStatusText('settled', 'hold'), '成立');
  assert.strictEqual(predictionHitText('fail'), '未成立');
});

test('预测列表行带摘要、版本与最近修订时间', () => {
  const row = toPredictionListItems([prediction({
    id: 'revised',
    judgment: `  日均睡眠\n7 小时  ${'甲'.repeat(40)}`,
    version: 3,
    createdAt: 1761000000000
  })])[0];
  assert.strictEqual(row.version, 3);
  assert.strictEqual(row.revisedAt, 1761000000000);
  assert.strictEqual(row.hypothesisExcerpt, predictionExcerpt(row.judgment));
  assert.strictEqual(row.hypothesisExcerpt.length, 40);
  assert.strictEqual(row.hypothesisExcerpt.endsWith('…'), true);
  assert.strictEqual(predictionExcerpt('  日均睡眠\n7 小时  '), '日均睡眠 7 小时');
});

test('已结算结果标签给出命中与未命中', () => {
  assert.deepStrictEqual(predictionResultLabel(prediction({ status: 'pending' })),
    { label: '进行中', tone: 'warning' });
  assert.deepStrictEqual(predictionResultLabel(prediction({ status: 'settled', hit: true, outcome: 'hold' })),
    { label: '命中', tone: 'success' });
  assert.deepStrictEqual(predictionResultLabel(prediction({ status: 'settled', hit: false, outcome: 'fail' })),
    { label: '未命中', tone: 'danger' });
  assert.deepStrictEqual(predictionResultLabel(prediction({ status: 'settled', hit: null, outcome: 'partial' })),
    { label: '部分命中', tone: 'warning' });
  assert.deepStrictEqual(predictionResultLabel(prediction({ status: 'settled', hit: null, outcome: 'insufficient' })),
    { label: '样本不足', tone: 'warning' });
  assert.deepStrictEqual(predictionResultLabel(prediction({ status: 'settled', hit: null, outcome: 'undecidable' })),
    { label: '不可判定', tone: 'muted' });
  assert.deepStrictEqual(predictionResultLabel(prediction({ status: 'settled', hit: null, outcome: '' })),
    { label: '未结算', tone: 'muted' });
  assert.strictEqual(predictionLifecycleLabel('pending'), '待结算');
  assert.strictEqual(predictionLifecycleLabel('settled'), '已结算');
});

test('快捷过滤按到期日与修订版本挑出待办', () => {
  const rows = [
    prediction({ id: 'due', settlementDate: '2026-11-10' }),
    prediction({ id: 'later', settlementDate: '2026-12-01' }),
    prediction({ id: 'revised', settlementDate: '2026-12-01', version: 2 }),
    prediction({ id: 'settled', status: 'settled', hit: true, settlementDate: '2026-11-01' })
  ];
  const today = '2026-11-17';
  assert.deepStrictEqual(filterPredictionItems(rows, 'all', today).map((row) => row.id),
    ['due', 'later', 'revised', 'settled']);
  assert.deepStrictEqual(filterPredictionItems(rows, 'due', today).map((row) => row.id), ['due']);
  assert.deepStrictEqual(filterPredictionItems(rows, 'revised', today).map((row) => row.id), ['revised']);
  assert.strictEqual(matchesPredictionQuickFilter(rows[3], 'due', today), false);
  assert.strictEqual(matchesPredictionQuickFilter(rows[0], 'due', today), true);
});

test('预测标签按五档结算结果输出', () => {
  assert.strictEqual(predictionStatusLabel({ status: 'pending', hit: null, outcome: '' }), '待结算');
  assert.strictEqual(predictionStatusLabel({ status: 'settled', hit: true, outcome: 'hold' }), '成立');
  assert.strictEqual(predictionStatusLabel({ status: 'settled', hit: false, outcome: 'fail' }), '未成立');
  assert.strictEqual(predictionStatusLabel({ status: 'settled', hit: null, outcome: 'partial' }), '部分成立');
  assert.strictEqual(predictionStatusLabel({ status: 'settled', hit: null, outcome: 'insufficient' }), '证据不足');
  assert.strictEqual(predictionStatusLabel({ status: 'settled', hit: null, outcome: 'undecidable' }), '无法判断');
  assert.strictEqual(predictionStatusText('pending', ''), '待结算');
  assert.strictEqual(predictionStatusText('settled', 'partial'), '部分成立');
  assert.notStrictEqual(predictionStatusText('settled', 'partial'), '未命中');
  assert.strictEqual(predictionHitText('insufficient'), '证据不足');
  assert.notStrictEqual(predictionHitText('undecidable'), '未结算');
});

test('预测详情投影带创建时间与版本', () => {
  const detail = toPredictionDetail(prediction({
    reason: '记录理由',
    version: 2,
    createdAt: new Date(2026, 9, 27, 9, 5).getTime()
  }));
  assert.strictEqual(detail.createdAtLabel, '2026-10-27 09:05');
  assert.strictEqual(detail.reason, '记录理由');
  assert.strictEqual(detail.version, 2);
  assert.strictEqual(detail.target, '本周作息');
});

test('周复盘范围从周一到下周一', () => {
  const range = rangeFor('week', new Date(2026, 9, 27, 15, 0).getTime());
  const start = new Date(range.start);
  assert.strictEqual(start.getDay(), 1);
  assert.strictEqual(start.getDate(), 26);
  assert.strictEqual(range.label, '2026-10-26 ~ 2026-11-01');
});

test('周日仍归属上一个周一', () => {
  const range = rangeFor('week', new Date(2026, 10, 1, 12, 0).getTime());
  assert.strictEqual(range.label, '2026-10-26 ~ 2026-11-01');
});

test('月复盘范围覆盖整月', () => {
  const range = rangeFor('month', new Date(2026, 9, 27).getTime());
  const start = new Date(range.start);
  assert.strictEqual(start.getDate(), 1);
  assert.strictEqual(range.label, '2026-10-01 ~ 2026-10-31');
});

test('关系按待回应、纠正时间与最近互动排序', () => {
  const items = toRelationListItems([
    relation({ id: 'friendly', trustLevel: 'friendly', interactionLog: [{ timestamp: 300, content: 'a' }] }),
    relation({ id: 'transparent', trustLevel: 'transparent', interactionLog: [{ timestamp: 100, content: 'b' }] }),
    relation({ id: 'sincere_new', trustLevel: 'sincere', interactionLog: [{ timestamp: 400, content: 'c' }] }),
    relation({ id: 'sincere_old', trustLevel: 'sincere', interactionLog: [{ timestamp: 200, content: 'd' }] }),
    relation({
      id: 'pending', trustLevel: 'friendly',
      interactionLog: [{ timestamp: 50, content: 'e' }],
      correction: '对方纠正了我的理解', correctionAt: 60
    })
  ]);
  assert.deepStrictEqual(items.map((item) => item.id), [
    'pending',
    'sincere_new',
    'friendly',
    'sincere_old',
    'transparent'
  ]);
  assert.strictEqual(items[0].pendingCorrections, 1);
  assert.strictEqual(items[0].latestCorrectionExcerpt, '对方纠正了我的理解');
  assert.strictEqual(items[0].interactionCount, 1);
  assert.ok(items[0].lastInteractionLabel.includes('1970'));

  const answered = toRelationListItems([relation({
    id: 'answered',
    interactionLog: [{ timestamp: 70, content: '我的观察', source: 'observation' }],
    correction: '对方纠正了我的理解', correctionAt: 60
  })]);
  assert.strictEqual(answered[0].pendingCorrections, 0);
});

test('关系筛选与详情日志倒序', () => {
  const list = toRelationListItems([
    relation({ id: 'a', trustLevel: 'sincere' }),
    relation({ id: 'b', trustLevel: 'friendly' })
  ]);
  assert.strictEqual(filterRelationItems(list, 'sincere').length, 1);
  assert.strictEqual(filterRelationItems(list, null).length, 2);

  const detail = toRelationDetail(relation({
    interactionLog: [{ timestamp: 100, content: '旧' }, { timestamp: 300, content: '新' }]
  }));
  assert.deepStrictEqual(detail.interactionLog.map((log) => log.content), ['新', '旧']);

  assert.strictEqual(trustLevelText('friendly'), '友好');
  assert.strictEqual(trustLevelText('sincere'), '真诚');
  assert.strictEqual(trustLevelText('transparent'), '透明');
});

test('读数阈值覆盖睡眠、运动与报警', () => {
  const rules = new ThresholdReadingRules();
  const flags = rules.evaluate({
    date: '2026-10-27',
    sleepHours: 5.8,
    exerciseCount: 0,
    alertCount: 2
  });
  assert.deepStrictEqual(flags.map((flag) => flag.code), ['sleep_low', 'exercise_none', 'alert_high']);
  assert.strictEqual(rules.evaluate({
    date: '2026-10-27',
    sleepHours: 6.6,
    exerciseCount: 1,
    alertCount: 0
  }).length, 0);
});

test('状态按日期倒序并汇总平均值与标记天数', () => {
  const rules = new ThresholdReadingRules();
  const records = [
    { id: 'a', date: '2026-10-25', sleepHours: 6, exerciseCount: 0, alertCount: 1, note: '' },
    { id: 'b', date: '2026-10-27', sleepHours: 8, exerciseCount: 2, alertCount: 0, note: '' }
  ];
  const rows = toStatusDayRows(records, rules);
  assert.deepStrictEqual(rows.map((row) => row.date), ['2026-10-27', '2026-10-25']);

  const summary = summarizeStatus(rows);
  assert.strictEqual(summary.days, 2);
  assert.strictEqual(summary.averageSleep, 7);
  assert.strictEqual(summary.totalExercise, 2);
  assert.strictEqual(summary.totalAlerts, 1);
  assert.strictEqual(summary.flaggedDays, 1);

  const overview = buildStatusOverview(records, rules, 1);
  assert.strictEqual(overview.latest.date, '2026-10-27');
  assert.strictEqual(overview.recent.length, 1);
});

test('未记录的读数不参与平均，也不触发提示', () => {
  const rules = new ThresholdReadingRules();
  const records = [
    {
      id: 'a',
      date: '2026-10-25',
      sleepHours: 0,
      exerciseCount: 0,
      alertCount: 0,
      note: '',
      unknownReadings: 'sleep,exercise,alert'
    },
    { id: 'b', date: '2026-10-26', sleepHours: 8, exerciseCount: 2, alertCount: 0, note: '' }
  ];
  const rows = toStatusDayRows(records, rules);
  assert.strictEqual(rows[1].flags.length, 0);
  assert.strictEqual(unknownReadingText(rows[1].unknownReadings), '睡眠、运动、凌晨报警未记录');

  const summary = summarizeStatus(rows);
  assert.strictEqual(summary.days, 2);
  assert.strictEqual(summary.sleepDays, 1);
  assert.strictEqual(summary.averageSleep, 8);
  assert.strictEqual(summary.totalExercise, 2);
  assert.strictEqual(summary.totalAlerts, 0);
  assert.strictEqual(summary.unknownDays, 1);
});

test('个人观察阈值与关闭提示生效', () => {
  const custom = new ThresholdReadingRules(sanitizeObservationRule({
    sleepMinHours: 7.5,
    alertWarnCount: 3,
    hintsEnabled: true
  }));
  const flags = custom.evaluate({ date: '2026-10-27', sleepHours: 7, exerciseCount: 1, alertCount: 2 });
  assert.deepStrictEqual(flags.map((flag) => flag.code), ['sleep_low']);

  const muted = new ThresholdReadingRules(sanitizeObservationRule({
    sleepMinHours: 6.5,
    alertWarnCount: 1,
    hintsEnabled: false
  }));
  assert.strictEqual(muted.evaluate({
    date: '2026-10-27',
    sleepHours: 4,
    exerciseCount: 0,
    alertCount: 4
  }).length, 0);

  const clamped = sanitizeObservationRule({ sleepMinHours: 99, alertWarnCount: 0, hintsEnabled: true });
  assert.strictEqual(clamped.sleepMinHours, 10);
  assert.strictEqual(clamped.alertWarnCount, 1);
});

test('未知读数标记可增删并保持顺序', () => {
  let marker = '';
  marker = setReadingUnknown(marker, 'alert', true);
  marker = setReadingUnknown(marker, 'sleep', true);
  assert.strictEqual(marker, 'sleep,alert');
  assert.deepStrictEqual(unknownList(marker), ['sleep', 'alert']);
  assert.strictEqual(isReadingUnknown(marker, 'exercise'), false);
  marker = setReadingUnknown(marker, 'sleep', false);
  assert.strictEqual(marker, 'alert');
  assert.strictEqual(unknownReadingText(marker), '凌晨报警未记录');
  assert.strictEqual(unknownReadingText(''), '');
});

test('更正保留原读数并可读回', () => {
  const revisions = [];
  revisions.push(statusRevisionOf(1763200000000, 5.5, 0, 2, '前一天补记', 'limited'));
  const stored = stringifyStatusRevisions(revisions);
  const parsed = parseStatusRevisions(stored);
  assert.strictEqual(parsed.length, 1);
  assert.strictEqual(parsed[0].at, 1763200000000);
  assert.strictEqual(parsed[0].sleepHours, 5.5);
  assert.strictEqual(parsed[0].capacity, 'limited');
  assert.strictEqual(parsed[0].note, '前一天补记');

  assert.deepStrictEqual(parseStatusRevisions(''), []);
  assert.deepStrictEqual(parseStatusRevisions('not json'), []);
  assert.deepStrictEqual(parseStatusRevisions('[{"sleepHours":6}]'), []);
});

test('承受判断只接受四个选项', () => {
  assert.strictEqual(isCapacityJudgment('pause'), true);
  assert.strictEqual(isCapacityJudgment('healthy'), false);
  assert.strictEqual(toCapacityJudgment('healthy'), '');
  assert.strictEqual(capacityText('bearable'), '可以承受');
  assert.strictEqual(capacityText('limited'), '需要限量');
  assert.strictEqual(capacityText('pause'), '需要暂停');
  assert.strictEqual(capacityText('unknown'), '无法判断');
  assert.strictEqual(capacityText(''), '未填写');
});

test('背景浓淡按最差情况给出对比度提示', () => {
  assert.ok(Math.abs(contrastRatio('#000000', '#FFFFFF') - 21) < 0.1);
  assert.strictEqual(compositeOver('#FFFFFF', '#000000', 1), '#FFFFFF');

  const lightSafe = worstCaseContrastRatio('#444441', '#F5F6F8', 0.9);
  assert.ok(lightSafe >= MIN_BODY_CONTRAST);
  assert.ok(contrastHint('#444441', '#F5F6F8', 0.9).indexOf('满足') >= 0);

  const darkSafe = worstCaseContrastRatio('#D5D8DC', '#121417', 0.9);
  assert.ok(darkSafe >= MIN_BODY_CONTRAST);

  const weak = worstCaseContrastRatio('#444441', '#F5F6F8', 0.05);
  assert.ok(weak < MIN_BODY_CONTRAST);
  assert.ok(contrastHint('#444441', '#F5F6F8', 0.05).indexOf('建议调淡') >= 0);
});

test('复盘提示解析：正常、空列表与坏数据', () => {
  const prompts = parseReviewPrompts(JSON.stringify({
    prompts: [{ id: 'p1', text: '哪件事最消耗你？', category: 'energy' }]
  }));
  assert.strictEqual(prompts.length, 1);
  assert.strictEqual(prompts[0].text, '哪件事最消耗你？');

  assert.deepStrictEqual(parseReviewPrompts(JSON.stringify({ prompts: [] })), []);

  assert.throws(() => parseReviewPrompts(JSON.stringify({ items: [] })));
  assert.throws(() => parseReviewPrompts(JSON.stringify({
    prompts: [{ id: 'p1', text: '   ', category: 'energy' }]
  })));
  assert.throws(() => parseReviewPrompts('not json'));
});

test('预测统计按结算月份分组并过滤待结算', () => {
  const predictions = [
    prediction({ id: 'a', status: 'settled', hit: true, settlementDate: '2026-08-15' }),
    prediction({ id: 'b', status: 'settled', hit: false, settlementDate: '2026-08-28' }),
    prediction({ id: 'c', status: 'settled', hit: true, settlementDate: '2026-09-10' }),
    prediction({ id: 'd', status: 'pending', hit: null, settlementDate: '2026-10-01' }),
    prediction({ id: 'e', status: 'settled', hit: true, settlementDate: '2026-10-20' })
  ];
  const stats = buildPredictionStats(predictions, METRICS_NOW);
  assert.strictEqual(stats.settled, 4);
  assert.strictEqual(stats.hits, 3);
  assert.strictEqual(stats.misses, 1);
  assert.strictEqual(stats.hitRate, 75);
  assert.deepStrictEqual(stats.months.map((point) => point.label), ['8月', '9月', '10月']);
  assert.deepStrictEqual(stats.months.map((point) => point.hitRate), [50, 100, 100]);

  const limited = buildPredictionStats(predictions, METRICS_NOW, 2);
  assert.deepStrictEqual(limited.months.map((point) => point.month), ['2026-09', '2026-10']);
  assert.strictEqual(limited.settled, 4);
});

test('已结算但缺命中结果只进总数，不进二值统计', () => {
  const stats = buildPredictionStats([
    prediction({ id: 'a', status: 'settled', hit: null, settlementDate: '2026-10-25' })
  ], METRICS_NOW);
  assert.strictEqual(stats.settled, 1);
  assert.strictEqual(stats.hits, 0);
  assert.strictEqual(stats.misses, 0);
  assert.strictEqual(stats.hitRate, 0);
  assert.strictEqual(stats.excluded, 0);
});

test('统计分母只收二值结果，outcome 与 hit 冲突的行计入排除', () => {
  const stats = buildPredictionStats([
    prediction({ id: 'a', status: 'settled', outcome: 'hold', hit: true, settlementDate: '2026-10-01' }),
    prediction({ id: 'b', status: 'settled', outcome: 'fail', hit: false, settlementDate: '2026-10-02' }),
    prediction({ id: 'c', status: 'settled', outcome: 'partial', hit: null, settlementDate: '2026-10-03' }),
    prediction({ id: 'd', status: 'settled', outcome: 'partial', hit: true, settlementDate: '2026-10-04' }),
    prediction({ id: 'e', status: 'settled', outcome: 'hold', hit: null, settlementDate: '2026-10-05' })
  ], METRICS_NOW);
  assert.strictEqual(stats.settled, 5);
  assert.strictEqual(stats.hits, 1);
  assert.strictEqual(stats.misses, 1);
  assert.strictEqual(stats.hitRate, 50);
  assert.strictEqual(stats.excluded, 2);
  assert.strictEqual(stats.outcomes.partial, 1);
  assert.deepStrictEqual(stats.months.map((point) => point.settled), [2]);
});

test('预测草稿校验覆盖必填、置信度与日期', () => {
  const now = new Date(2026, 9, 27, 12, 0).getTime();
  const valid = {
    target: '本周作息',
    judgment: '本周日均睡眠达到 7 小时',
    confidence: 70,
    reason: '',
    falsification: '若日均睡眠低于 6 小时',
    settlementDate: '2026-10-30'
  };
  assert.strictEqual(hasPredictionErrors(validatePredictionDraft(valid, now)), false);

  const invalid = validatePredictionDraft({
    target: '   ',
    judgment: '',
    confidence: -1,
    reason: '',
    falsification: '',
    settlementDate: '2026-10-20'
  }, now);
  assert.ok(invalid.target.length > 0);
  assert.ok(invalid.judgment.length > 0);
  assert.ok(invalid.confidence.length > 0);
  assert.ok(invalid.settlementDate.length > 0);
  assert.ok(invalid.falsification.length > 0);

  assert.strictEqual(todayDateString(now), '2026-10-27');
  assert.strictEqual(dateAfterDays(now, 7), '2026-11-03');
});

test('复盘历史投影保留锚点顺序并标注周月', () => {
  const result = {
    id: 'rv_1',
    period: 'week',
    rangeLabel: '10-21 ~ 10-27',
    facts: '事实',
    interpretation: '解释',
    contradiction: '矛盾',
    action: '行动',
    anchorIds: ['a2', 'a1', 'missing'],
    createdAt: new Date(2026, 9, 27, 20, 5).getTime()
  };
  const item = toReviewHistoryItem(result);
  assert.strictEqual(item.periodLabel, '周复盘');
  assert.strictEqual(item.anchorCount, 3);
  assert.ok(item.createdAtLabel.startsWith('2026-10-27'));

  const anchors = [
    { id: 'a1', text: '锚点一', source: '来源一', order: 1 },
    { id: 'a2', text: '锚点二', source: '来源二', order: 2 }
  ];
  const detail = toReviewDetailView(result, anchors);
  assert.deepStrictEqual(detail.anchors.map((anchor) => anchor.id), ['a2', 'a1']);
  assert.strictEqual(detail.periodLabel, '周复盘');
});

test('披露层级只说明可分享范围，不授予动机分析', () => {
  const friendly = disclosureBoundaryOf('friendly', false);
  assert.ok(friendly.shareable.indexOf('默认只留在本机') >= 0);
  assert.ok(friendly.rule.indexOf('不推断') >= 0);
  assert.strictEqual(friendly.rule.indexOf('允许'), -1);

  const transparent = disclosureBoundaryOf('transparent', false);
  assert.ok(transparent.shareable.indexOf('共同承担') >= 0);
  assert.strictEqual(transparent.tierText, '透明');

  const blocked = disclosureBoundaryOf('transparent', true);
  assert.ok(blocked.rule.indexOf('已禁止') >= 0);
});

test('互动来源与引用范围默认为观察、仅本机、不进上下文', () => {
  assert.deepStrictEqual(SOURCE_OPTIONS, ['observation', 'stated', 'joint', 'inference']);
  assert.deepStrictEqual(CITATION_OPTIONS, ['hidden', 'paraphrase', 'quote']);
  assert.strictEqual(sourceText('stated'), '对方明确陈述');
  assert.strictEqual(citationText('paraphrase'), '可转述');
  assert.strictEqual(toInteractionSource('unknown'), 'observation');
  assert.strictEqual(toCitationScope('unknown'), 'hidden');

  const normalized = normalizeInteractionLog({ timestamp: 1, content: '他说不用等' });
  assert.strictEqual(normalized.source, 'observation');
  assert.strictEqual(normalized.citation, 'hidden');
  assert.strictEqual(normalized.allowContext, false);
  assert.strictEqual(allowedInContext(normalized), false);
});

test('对方陈述默认不进导出，提高范围后才出现', () => {
  const statement = { timestamp: 1, content: '他说那天只是累了', source: 'stated', citation: 'hidden', allowContext: false };
  assert.strictEqual(visibleInExport(statement), false);
  assert.strictEqual(visibleInExport({ timestamp: 1, content: '我看到的', source: 'observation' }), true);
  assert.strictEqual(visibleInExport({
    timestamp: 1,
    content: '他说那天只是累了',
    source: 'stated',
    citation: 'paraphrase',
    allowContext: false
  }), true);
});

test('数据库状态与能力缺失码', () => {
  assert.strictEqual(appHealth.current(), DbStatus.CHECKING);
  appHealth.markFailed('open failed');
  assert.strictEqual(appHealth.current(), DbStatus.FAILED);
  assert.strictEqual(appHealth.message(), 'open failed');
  appHealth.markReady();
  assert.strictEqual(appHealth.current(), DbStatus.READY);
  assert.strictEqual(appHealth.message(), '');
  assert.strictEqual(isDatabaseUnsupported(801), true);
  assert.strictEqual(isDatabaseUnsupported(14800011), false);
  appHealth.reset();
  assert.strictEqual(appHealth.current(), DbStatus.CHECKING);
});

test('样本下限统一为十，五档结果分别计数', () => {
  const { SAMPLE_FLOOR, hasEnoughSamples } = require('./out2/analysis/metrics/SampleFloor');
  assert.strictEqual(SAMPLE_FLOOR, 10);
  assert.strictEqual(hasEnoughSamples(9), false);
  assert.strictEqual(hasEnoughSamples(10), true);

  const stats = buildPredictionStats([
    prediction({ id: 'a', status: 'settled', hit: true, settlementDate: '2026-10-20' }),
    prediction({ id: 'b', status: 'settled', hit: null, settlementDate: '2026-10-21' })
  ], METRICS_NOW);
  assert.strictEqual(stats.outcomes.hold, 1);
  assert.strictEqual(stats.outcomes.fail, 0);
  assert.strictEqual(stats.settled, 2);
  assert.strictEqual(stats.hits, 1);
});

test('五档结果：旧命中映射为成立与未成立，其余单列', () => {
  const { outcomeFromLegacy, isBinaryOutcome, isNonBinaryOutcome, NO_OUTCOME } =
    require('./out2/model/PredictionOutcome');
  assert.strictEqual(outcomeFromLegacy(true), 'hold');
  assert.strictEqual(outcomeFromLegacy(false), 'fail');
  assert.strictEqual(outcomeFromLegacy(null), NO_OUTCOME);
  assert.strictEqual(isBinaryOutcome('hold'), true);
  assert.strictEqual(isBinaryOutcome('partial'), false);
  assert.strictEqual(isNonBinaryOutcome('partial'), true);
  assert.strictEqual(isNonBinaryOutcome('insufficient'), true);
  assert.strictEqual(isNonBinaryOutcome('undecidable'), true);
  assert.strictEqual(isNonBinaryOutcome('fail'), false);
});

test('复盘六区：空内容合法，旧记录读不到 payload', () => {
  const { emptyReviewPayload, hasAnyZone } = require('./out2/model/ReviewPayload');
  const { parseReviewPayload, consumeJsonIssues } = require('./out2/db/SafeJson');
  const blank = emptyReviewPayload();
  assert.strictEqual(hasAnyZone(blank), false);
  assert.strictEqual(hasAnyZone(Object.assign({}, blank, { scene: '只写了现场' })), true);
  assert.strictEqual(parseReviewPayload(''), undefined);
  const parsed = parseReviewPayload('{"scene":"现场","model":"模型","relation":"","evidence":"","cost":"","revision":""}');
  assert.strictEqual(parsed.scene, '现场');
  assert.strictEqual(parsed.model, '模型');
  assert.strictEqual(parsed.cost, '');
  consumeJsonIssues();
  assert.strictEqual(parseReviewPayload('{坏数据'), undefined);
  assert.strictEqual(consumeJsonIssues(), 1);
});

test('复盘材料编号随 payload 保存并按原顺序读回', () => {
  const { emptyReviewPayload } = require('./out2/model/ReviewPayload');
  const { parseReviewPayload } = require('./out2/db/SafeJson');
  const payload = emptyReviewPayload();
  payload.materialIds = ['mt_2', 'mt_1'];
  const readBack = parseReviewPayload(JSON.stringify(payload));
  assert.deepStrictEqual(readBack.materialIds, ['mt_2', 'mt_1']);
  assert.deepStrictEqual(emptyReviewPayload().materialIds, []);
  const legacy = parseReviewPayload('{"scene":"现场","model":"","relation":"","evidence":"","cost":"","revision":""}');
  assert.deepStrictEqual(legacy.materialIds, []);
  const broken = parseReviewPayload('{"materialIds":[1,"mt_1"]}');
  assert.deepStrictEqual(broken.materialIds, []);
});

test('备份按行导出时排除封存与已删除行，恢复时保住本机封存', () => {
  const { isSealedRow, isDeletedRow, deleteSqlFor } = require('./out2/settings/BackupRows');
  assert.strictEqual(isSealedRow({ id: 'ev_1', level: 'sealed' }), true);
  assert.strictEqual(isSealedRow({ id: 'ev_2', level: 'local_only' }), false);
  assert.strictEqual(isSealedRow({ id: 'au_1', provider: 'model' }), false);
  assert.strictEqual(isDeletedRow({ id: 'ev_3', deleted: '1' }), true);
  assert.strictEqual(isDeletedRow({ id: 'ev_4', deleted: '0' }), false);
  assert.strictEqual(isDeletedRow({ id: 'ev_5' }), false);
  assert.strictEqual(isDeletedRow({ id: 'ev_6', deleted: null }), false);
  assert.strictEqual(deleteSqlFor('event', true), "DELETE FROM event WHERE level <> 'sealed'");
  assert.strictEqual(deleteSqlFor('plan_link', false), 'DELETE FROM plan_link');
});

test('清空数据覆盖全部表', () => {
  const { DB_TABLES, DB_TABLES_CHILD_FIRST } = require('./out2/db/DbConstants');
  const declared = Object.values(DB_TABLES).slice().sort();
  const cleared = DB_TABLES_CHILD_FIRST.slice().sort();
  assert.deepStrictEqual(cleared, declared);
  // 子表排在父表前面，将来加外键也不会因为删除顺序失败。
  assert.ok(DB_TABLES_CHILD_FIRST.indexOf(DB_TABLES.PLAN_LINK) <
    DB_TABLES_CHILD_FIRST.indexOf(DB_TABLES.PLAN));
});

test('导出保留窗口', () => {
  const { expiredExports } = require('./out2/export/ExportRetention');
  const names = [];
  for (let day = 1; day <= 12; day += 1) {
    names.push(`cogit-export-202601${String(day).padStart(2, '0')}-0900.md`);
  }
  names.push('notes.txt', 'archive.md');
  const latest = 'cogit-export-20260112-0900.md';
  // 除最新一份外还有 11 份，保留窗口 10 份，应删掉最早的两份。
  assert.deepStrictEqual(expiredExports(names, latest), [
    'cogit-export-20260101-0900.md',
    'cogit-export-20260102-0900.md'
  ]);
  // 窗口大于现有份数时不做删除。
  assert.deepStrictEqual(expiredExports(names, latest, 20), []);
  // 自定义窗口按同样规则计算。
  assert.strictEqual(expiredExports(names, latest, 3).length, 9);
});

test('成本估算按千字符计价并保留四位', () => {
  assert.strictEqual(estimateCostYuan(1000, 0), 0.002);
  assert.strictEqual(estimateCostYuan(0, 1000), 0.002);
  assert.strictEqual(estimateCostYuan(500, 500), 0.002);
  assert.strictEqual(estimateCostYuan(333, 0), 0.0007);
  assert.strictEqual(estimateCostYuan(0, 0), 0);
});

test('成本估算把负数按零处理', () => {
  assert.strictEqual(estimateCostYuan(-500, 1000), 0.002);
  assert.strictEqual(estimateCostYuan(-500, -500), 0);
});

test('预算判定在正好用满时放行', () => {
  assert.strictEqual(budgetAllows(10, 9.99, 0.01), true);
  assert.strictEqual(budgetAllows(10, 9.99, 0.02), false);
});

test('预算为零时不放行任何调用', () => {
  assert.strictEqual(budgetAllows(0, 0, 0), false);
  assert.strictEqual(budgetAllows(0, 0, 0.0001), false);
});

test('月度键按本地月份补零', () => {
  assert.strictEqual(monthKey(new Date(2026, 0, 15).getTime()), '2026-01');
  assert.strictEqual(monthKey(new Date(2026, 11, 31, 23, 59).getTime()), '2026-12');
});

test('未知档位按旧开关回落到模板或本地模拟', () => {
  const off = sanitizeAppSettings(Object.assign(defaultAppSettings(), {
    llmProvider: 'bogus',
    llmEnabled: false
  }));
  assert.strictEqual(off.llmProvider, 'template');
  assert.strictEqual(off.llmEnabled, false);
  const on = sanitizeAppSettings(Object.assign(defaultAppSettings(), {
    llmProvider: 'bogus',
    llmEnabled: true
  }));
  assert.strictEqual(on.llmProvider, 'mock');
  assert.strictEqual(on.llmEnabled, true);
});

test('预算取整后夹在零到上限之间', () => {
  const base = defaultAppSettings();
  assert.strictEqual(sanitizeAppSettings(Object.assign(base, { llmMonthlyBudget: 29.9 })).llmMonthlyBudget, 29);
  assert.strictEqual(sanitizeAppSettings(Object.assign(base, { llmMonthlyBudget: -8 })).llmMonthlyBudget, 0);
  assert.strictEqual(sanitizeAppSettings(Object.assign(base, { llmMonthlyBudget: 8000 })).llmMonthlyBudget, 500);
  assert.strictEqual(sanitizeAppSettings(Object.assign(base, { llmMonthlyBudget: Number.NaN })).llmMonthlyBudget, 30);
});

test('空地址与空模型回落默认值', () => {
  const cleaned = sanitizeAppSettings(Object.assign(defaultAppSettings(), {
    llmBaseUrl: '   ',
    llmModel: '  '
  }));
  assert.strictEqual(cleaned.llmBaseUrl, 'http://localhost:4523/v1');
  assert.strictEqual(cleaned.llmModel, 'glm-4.7-flash');
});

test('非法密级回落为仅本地', () => {
  const cleaned = sanitizeAppSettings(Object.assign(defaultAppSettings(), { defaultLevel: 'whatever' }));
  assert.strictEqual(cleaned.defaultLevel, 'local_only');
});

test('字符串数组解析跳过坏元素并计数', () => {
  consumeJsonIssues();
  assert.deepStrictEqual(parseStringArray('["a","b"]'), ['a', 'b']);
  assert.strictEqual(consumeJsonIssues(), 0);
  assert.deepStrictEqual(parseStringArray('["a",1,null]'), ['a']);
  assert.strictEqual(consumeJsonIssues(), 2);
});

test('空列不算异常，损坏与非数组各记一次', () => {
  consumeJsonIssues();
  assert.deepStrictEqual(parseStringArray('   '), []);
  assert.strictEqual(consumeJsonIssues(), 0);
  assert.deepStrictEqual(parseStringArray('not json'), []);
  assert.strictEqual(consumeJsonIssues(), 1);
  assert.deepStrictEqual(parseStringArray('{"a":1}'), []);
  assert.strictEqual(consumeJsonIssues(), 1);
});

test('互动记录只保留字段齐全的条目', () => {
  consumeJsonIssues();
  const ok = parseInteractionLog('[{"timestamp":1,"content":"x"}]');
  assert.strictEqual(ok.length, 1);
  assert.strictEqual(ok[0].content, 'x');
  const mixed = parseInteractionLog('[{"timestamp":1,"content":"x"},{"timestamp":2},{"content":"y"}]');
  assert.strictEqual(mixed.length, 1);
  assert.strictEqual(consumeJsonIssues(), 2);
});

test('复盘快照复制可引用材料的正文与来源', () => {
  const rows = buildRows('rv_1', 1000, ['mt_1'], (id) => (id === 'mt_1' ? {
    id: 'mt_1',
    text: '原文',
    source: 'direct',
    level: 'analyzable',
    deleted: false
  } : null));
  assert.strictEqual(rows.length, 1);
  assert.strictEqual(rows[0].reviewId, 'rv_1');
  assert.strictEqual(rows[0].textSnapshot, '原文');
  assert.strictEqual(rows[0].sourceSnapshot, 'direct');
  assert.strictEqual(rows[0].levelSnapshot, 'analyzable');
  assert.strictEqual(rows[0].snapshotMissing, false);
  assert.strictEqual(rows[0].zone, 0);
  assert.strictEqual(rows[0].citedAt, 1000);
});

test('已删除、封存与缺失材料只留空快照', () => {
  const rows = buildRows('rv_1', 1000, ['mt_del', 'mt_seal', 'mt_gone'], (id) => {
    if (id === 'mt_del') {
      return { id: 'mt_del', text: '已删除正文', source: 'direct', level: 'local_only', deleted: true };
    }
    if (id === 'mt_seal') {
      return { id: 'mt_seal', text: '封存正文', source: 'direct', level: 'sealed', deleted: false };
    }
    return null;
  });
  assert.strictEqual(rows.length, 3);
  assert.strictEqual(rows[0].textSnapshot, '');
  assert.strictEqual(rows[0].levelSnapshot, 'local_only');
  assert.strictEqual(rows[0].snapshotMissing, true);
  assert.strictEqual(rows[1].textSnapshot, '');
  assert.strictEqual(rows[1].levelSnapshot, 'sealed');
  assert.strictEqual(rows[1].snapshotMissing, true);
  assert.strictEqual(rows[2].textSnapshot, '');
  assert.strictEqual(rows[2].levelSnapshot, 'local_only');
  assert.strictEqual(rows[2].snapshotMissing, true);
});

test('重复编号只生成一行并跳过已有快照', () => {
  assert.deepStrictEqual(parseMaterialIds({ materialIds: ['mt_2', 'mt_1', 'mt_2', 3] }), ['mt_2', 'mt_1']);
  assert.deepStrictEqual(parseMaterialIds(undefined), []);
  assert.deepStrictEqual(parseMaterialIds({ materialIds: 'mt_1' }), []);
  const rows = buildRows('rv_1', 1000, ['mt_1', 'mt_2', 'mt_1'], () => null);
  assert.deepStrictEqual(rows.map((row) => row.materialId), ['mt_1', 'mt_2']);
  const pending = mergeExisting(rows, ['mt_1']);
  assert.strictEqual(pending.length, 1);
  assert.strictEqual(pending[0].materialId, 'mt_2');
});

const SCHEMA_FILE = path.resolve(__dirname, '../entry/src/main/ets/db/schemas.ts');
const DB_CONFIG_FILE = path.resolve(__dirname, '../entry/src/main/ets/db/DbConfig.ts');

function createTableBlock(source, tableConstant) {
  const marker = 'CREATE TABLE IF NOT EXISTS ${DB_TABLES.' + tableConstant + '} (';
  const start = source.indexOf(marker);
  assert.ok(start >= 0, `缺少建表语句 ${tableConstant}`);
  const end = source.indexOf(')`,', start);
  assert.ok(end > start, `建表语句未闭合 ${tableConstant}`);
  return source.substring(start, end);
}

test('建表语句包含迁移新增的列', () => {
  const source = fs.readFileSync(SCHEMA_FILE, 'utf8');
  const expectations = [
    { table: 'EVENT', columns: ['revision_of', 'version'] },
    { table: 'DECISION', columns: ['done', 'known_conditions'] },
    { table: 'EXPERIENCE_MATERIAL', columns: ['interaction_source'] },
    { table: 'EVIDENCE_ITEM', columns: ['zone'] },
    { table: 'REVIEW_MATERIAL', columns: ['kind_snapshot'] }
  ];
  for (const expectation of expectations) {
    const block = createTableBlock(source, expectation.table);
    for (const column of expectation.columns) {
      assert.ok(block.includes(column), `${expectation.table} 建表语句缺少列 ${column}`);
    }
  }
});

test('首页以今日议程聚合五类对象', () => {
  const source = fs.readFileSync('entry/src/main/ets/views/WorkbenchView.ets', 'utf8');
  const mapper = fs.readFileSync('entry/src/main/ets/home/AgendaMapper.ts', 'utf8');
  const agenda = fs.readFileSync('entry/src/main/ets/views/dashboard/AgendaCard.ets', 'utf8');
  const shell = fs.readFileSync('entry/src/main/ets/pages/WorkbenchShell.ets', 'utf8');
  const placement = fs.readFileSync('entry/src/main/ets/navigation/EntryPlacement.ts', 'utf8');
  assert.ok(source.includes('AgendaCard'));
  assert.ok(source.includes('buildAgenda'));
  assert.strictEqual(source.includes('home_todo_quiet'), false);
  assert.strictEqual(source.includes('ModuleGridCard'), false);
  assert.ok(agenda.includes('今日实践台'));
  for (const kind of ['PLAN_NODE', 'PREDICTION_SETTLE', 'RELATION_REPLY', 'PREDICTION_OPEN', 'NOTE_TODAY']) {
    assert.ok(mapper.includes(kind), `议程缺少来源 ${kind}`);
  }
  assert.ok(shell.includes('TabContent'));
  assert.ok(shell.includes('TAB_ITEMS'));
  assert.ok(placement.includes('ROUTES.PLAN'));
});

test('首页读数可关闭且复盘提示可忽略', () => {
  const dashboard = fs.readFileSync('entry/src/main/ets/views/WorkbenchView.ets', 'utf8');
  assert.ok(dashboard.includes('readingsBlock'));
  assert.ok(dashboard.includes('promptVisible'));
  const prompt = fs.readFileSync('entry/src/main/ets/components/ReviewPromptPanel.ets', 'utf8');
  assert.ok(prompt.includes('onDismiss'));
});

test('身份区头像缩到 48', () => {
  const source = fs.readFileSync('entry/src/main/ets/components/IdentityCard.ets', 'utf8');
  assert.ok(source.includes('this.avatar(48)'));
});

test('旧关系模块只读，不出现未加工测试', () => {
  const list = fs.readFileSync('entry/src/main/ets/pages/RelationListPage.ets', 'utf8');
  const detail = fs.readFileSync('entry/src/main/ets/pages/RelationDetailPage.ets', 'utf8');
  const index = fs.readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  assert.strictEqual(list.includes('未加工'), false);
  assert.strictEqual(detail.includes('未加工'), false);
  assert.strictEqual(detail.includes('rawMaterialTest: false'), true);
  // 两个页面都不再写入 relation 表，编辑页已删除。
  for (const source of [list, detail]) {
    assert.strictEqual(source.includes('addInteraction'), false);
    assert.strictEqual(source.includes('updateInteractionScope'), false);
    assert.strictEqual(source.includes('seedDemoRelations'), false);
    assert.strictEqual(source.includes('softDelete'), false);
    assert.strictEqual(source.includes('RELATION_EDIT'), false);
  }
  assert.strictEqual(index.includes('RelationEditPage'), false);
  assert.strictEqual(fs.existsSync('entry/src/main/ets/pages/RelationEditPage.ets'), false);
  assert.ok(list.includes('旧关系记录只读'));
  assert.ok(list.includes('this.openOther()'));
  assert.ok(detail.includes('旧关系记录，只读'));
  assert.ok(detail.includes('this.openOther()'));
});

test('计划图显示四类清单计数', () => {
  const source = fs.readFileSync('entry/src/main/ets/pages/PlanDetailPage.ets', 'utf8');
  assert.ok(source.includes('plan_disposition_counts'));
  assert.ok(source.includes('完成 ${this.totalDone()}'));
  assert.ok(source.includes('暂停 ${this.totalPaused()}'));
  assert.ok(source.includes('舍弃 ${this.totalDiscarded()}'));
});

test('计划图标注样本范围', () => {
  const source = fs.readFileSync('entry/src/main/ets/pages/PlanDetailPage.ets', 'utf8');
  assert.ok(source.includes('plan_sample_note'));
  assert.ok(source.includes('个周节点的清单记录'));
});

test('计划入口收缩为行动加方向', () => {
  const list = fs.readFileSync('entry/src/main/ets/pages/PlanListPage.ets', 'utf8');
  const node = fs.readFileSync('entry/src/main/ets/pages/PlanNodePage.ets', 'utf8');
  const detail = fs.readFileSync('entry/src/main/ets/pages/PlanDetailPage.ets', 'utf8');
  assert.ok(list.includes("id('direction.list')"));
  assert.ok(list.includes('id(`direction.row_${direction.id}`)'));
  assert.ok(list.includes('DirectionService'));
  const writeKeys = ['plan_create', 'plan_item_input', 'plan_item_add', 'plan_node_close',
    'plan_link_open', 'plan_project_input', 'plan_project_add', 'plan_detail_menu_edit'];
  for (const key of writeKeys) {
    assert.strictEqual(list.includes(key) || node.includes(key) || detail.includes(key), false,
      `${key} 仍是写入入口`);
  }
});

test('方向关联价值锚点', () => {
  const { createDirection, directionAnchorState } = require('./out2/model/Direction');
  const direction = createDirection('把注意力留给长期问题', 1000);
  assert.strictEqual(direction.anchorId, '');
  assert.strictEqual(directionAnchorState(direction, ['an_1']), 'unlinked');
  const linked = Object.assign({}, direction, { anchorId: 'an_1' });
  assert.strictEqual(directionAnchorState(linked, ['an_1']), 'linked');
  const missing = Object.assign({}, direction, { anchorId: 'an_404' });
  assert.strictEqual(directionAnchorState(missing, ['an_1']), 'unlinked');
});

test('清单项按确定映射投影为行动', () => {
  const { projectItemToAct } = require('./out2/plan/PlanContraction');
  const { emptyWeights } = require('./out2/model/Act');
  const item = { id: 'pi_1', nodeId: 'pn_1', text: '和一个人确认预算', done: true, sortOrder: 0, level: 'local_only' };
  const act = projectItemToAct(item);
  assert.strictEqual(act.whoWhatWhen, item.text);
  assert.strictEqual(act.situation, 'task');
  assert.strictEqual(act.outcome, null);
  assert.deepStrictEqual(act.weights, emptyWeights());
  assert.strictEqual(act.sourcePlanItemId, item.id);
  // A name in the old text never reclassifies the item from the fixed task default.
  const named = projectItemToAct(Object.assign({}, item, { text: '阿青确认预算' }));
  assert.strictEqual(named.situation, 'task');
});

test('周节点按确定映射投影为运行', () => {
  const { projectNodeToRun } = require('./out2/plan/PlanContraction');
  const node = { id: 'pn_1', planId: 'pl_1', weekIndex: 1, startDate: '2026-11-02', endDate: '2026-11-08', status: 'closed', reviewId: 'rv_1' };
  const run = projectNodeToRun(node);
  assert.strictEqual(run.reviewId, 'rv_1');
  assert.strictEqual(run.period, 'week');
  assert.strictEqual(run.elapsedSeconds, 0);
  assert.strictEqual(run.metaSeconds, 0);
  assert.strictEqual(run.sourcePlanNodeId, node.id);
  assert.strictEqual(run.createdAt, new Date(2026, 10, 2).getTime());
  const open = projectNodeToRun(Object.assign({}, node, { reviewId: undefined }));
  assert.strictEqual(open.reviewId, '');
});

test('计划投影为方向且分组不投影', () => {
  const contraction = require('./out2/plan/PlanContraction');
  const plan = { id: 'pl_1', title: '把长期问题写清楚', goal: '每周留下一次判断', startDate: '2026-11-02', status: 'active', isPrimary: false, level: 'local_only', createdAt: 5000 };
  const direction = contraction.projectPlanToDirection(plan);
  assert.strictEqual(direction.text, plan.title);
  assert.strictEqual(direction.goal, plan.goal);
  assert.strictEqual(direction.anchorId, '');
  assert.strictEqual(direction.sourcePlanId, plan.id);
  assert.strictEqual(typeof contraction.projectProjectToDirection, 'undefined');
});

test('计划收缩投影按来源幂等', () => {
  const { projectContraction } = require('./out2/plan/PlanContraction');
  const plan = { id: 'pl_1', title: '目标', goal: '说明', startDate: '2026-11-02', status: 'active', isPrimary: false, level: 'local_only', createdAt: 5000 };
  const node = { id: 'pn_1', planId: 'pl_1', weekIndex: 1, startDate: '2026-11-02', endDate: '2026-11-08', status: 'closed' };
  const item = { id: 'pi_1', nodeId: 'pn_1', text: '清单项', done: false, sortOrder: 0, level: 'local_only' };
  const input = { plans: [plan], nodes: [node], items: [item], existing: { acts: [], runs: [], directions: [] } };
  const first = projectContraction(input);
  assert.deepStrictEqual([first.acts.length, first.runs.length, first.directions.length], [1, 1, 1]);
  const second = projectContraction(Object.assign({}, input, {
    existing: { acts: [item.id], runs: [node.id], directions: [plan.id] }
  }));
  assert.deepStrictEqual([second.acts.length, second.runs.length, second.directions.length], [0, 0, 0]);
  assert.deepStrictEqual(second.skippedActs, [item.id]);
  assert.deepStrictEqual(second.skippedRuns, [node.id]);
  assert.deepStrictEqual(second.skippedDirections, [plan.id]);
});

test('复盘历史支持周期筛选', () => {
  const source = fs.readFileSync('entry/src/main/ets/pages/ReviewHistoryPage.ets', 'utf8');
  assert.ok(source.includes('history_period_week'));
  assert.ok(source.includes('history_period_month'));
  assert.ok(source.includes("this.periodChip('week'"));
});

test('分享前有内容预览', () => {
  const source = fs.readFileSync('entry/src/main/ets/pages/SettingsPage.ets', 'utf8');
  assert.ok(source.includes('公共副本预览'));
  assert.ok(source.includes('继续分享'));
  assert.ok(source.includes('分享后文件会离开本机'));
});

test('涉及他人时要求关系与分析边界', () => {
  const source = fs.readFileSync('entry/src/main/ets/components/ReviewAgentPanel.ets', 'utf8');
  assert.ok(source.includes('agent_relation_toggle'));
  assert.ok(source.includes('agent_relation_id'));
  assert.ok(source.includes('agent_relation_boundary'));
  assert.ok(source.includes('不会调用模型'));
});

test('首屏以书写主卡承载汇总', () => {
  const home = fs.readFileSync('entry/src/main/ets/views/WorkbenchView.ets', 'utf8');
  const capture = fs.readFileSync('entry/src/main/ets/components/QuickCaptureBar.ets', 'utf8');
  assert.ok(home.includes('QuickCaptureBar'));
  assert.ok(capture.includes('quick_capture_input'));
  assert.strictEqual(home.includes('总速记'), false);
  assert.strictEqual(capture.includes('总速记'), false);
});

test('关系材料接线到禁分析与关系前置', () => {
  const form = fs.readFileSync('entry/src/main/ets/components/ReviewForm.ets', 'utf8');
  const panel = fs.readFileSync('entry/src/main/ets/components/ReviewAgentPanel.ets', 'utf8');
  assert.ok(form.includes('relationForbidsAnalysis: this.relationForbids()'));
  assert.ok(form.includes('relationInvolvedByMaterial: this.hasRelationMaterial()'));
  assert.ok(form.includes('maxLevel: this.citedFloorLevel()'));
  assert.ok(form.includes('factsLevel: this.bodyLevel'));
  assert.ok(form.includes('interpretationLevel: this.bodyLevel'));
  assert.ok(panel.includes('agent_relation_forced'));
  assert.ok(panel.includes('由引用关系材料带入'));
});

test('出口密级按逐条材料聚合', () => {
  const form = fs.readFileSync('entry/src/main/ets/components/ReviewForm.ets', 'utf8');
  const page = fs.readFileSync('entry/src/main/ets/pages/ReviewAgentPage.ets', 'utf8');
  const panel = fs.readFileSync('entry/src/main/ets/components/ReviewAgentPanel.ets', 'utf8');
  assert.ok(form.includes('strictestSecurityLevel(levels, SecurityLevel.ANALYZABLE)'));
  assert.ok(form.includes("id.startsWith('relation:')"));
  assert.ok(form.includes('material.level'));
  assert.ok(page.includes('maxLevel: SecurityLevel.ANALYZABLE'));
  assert.ok(page.includes('factsLevel: this.bodyLevel'));
  assert.ok(panel.includes("@Monitor('maxLevel')"));
});

test('审计接线写入编号密级与剔除数', () => {
  const agent = fs.readFileSync('entry/src/main/ets/review/ReviewAgent.ts', 'utf8');
  const panel = fs.readFileSync('entry/src/main/ets/components/ReviewAgentPanel.ets', 'utf8');
  assert.ok(agent.includes('materialIds: meta.materialIds'));
  assert.ok(agent.includes('removedCount: meta.removedCount'));
  assert.ok(panel.includes('removedCount: Math.max(0, this.confirmInitialCount - this.confirmItems.length)'));
});

test('安全副本可逐份删除并提示恢复后果', () => {
  const settings = fs.readFileSync('entry/src/main/ets/pages/SettingsPage.ets', 'utf8');
  const inventory = fs.readFileSync('entry/src/main/ets/settings/BackupInventory.ts', 'utf8');
  assert.ok(settings.includes('confirmDeleteCopy'));
  assert.ok(settings.includes('恢复旧备份？'));
  assert.ok(settings.includes('可能带回已删除的记录'));
  assert.ok(inventory.includes('static async deleteOne'));
});

test('首页不再计算连续记录天数', () => {
  const home = fs.readFileSync('entry/src/main/ets/views/WorkbenchView.ets', 'utf8');
  const data = fs.readFileSync('entry/src/main/ets/data/HomeDataService.ts', 'utf8');
  const preview = fs.readFileSync('entry/src/main/ets/preview/PreviewStore.ts', 'utf8');
  assert.strictEqual(home.includes('streakDays'), false);
  assert.strictEqual(data.includes('streakDays'), false);
  assert.strictEqual(preview.includes('streakDays'), false);
});

test('公共分享副本默认剥离锚点理由', () => {
  const service = fs.readFileSync('entry/src/main/ets/export/ExportService.ts', 'utf8');
  const settings = fs.readFileSync('entry/src/main/ets/pages/SettingsPage.ets', 'utf8');
  assert.ok(service.includes('stripPublicShareLines'));
  assert.ok(service.includes("'锚点理由：'"));
  assert.ok(service.includes("'（对方陈述仅保存在本机）'"));
  assert.ok(settings.includes('公共副本预览'));
  assert.ok(settings.includes('分享公共副本'));
});

test('历史筛选与统计口径已接线', () => {
  const history = fs.readFileSync('entry/src/main/ets/pages/ReviewHistoryPage.ets', 'utf8');
  const analytics = fs.readFileSync('entry/src/main/ets/views/AnalyticsView.ets', 'utf8');
  assert.ok(history.includes('history_material_with'));
  assert.ok(history.includes('history_evidence_without'));
  assert.ok(history.includes('item.materialCount ?? 0'));
  assert.ok(analytics.includes('未记录按缺失留空'));
});

test('请求清单显示编号且候选可改写', () => {
  const sheet = fs.readFileSync('entry/src/main/ets/components/RequestConfirmSheet.ets', 'utf8');
  const panel = fs.readFileSync('entry/src/main/ets/components/ReviewAgentPanel.ets', 'utf8');
  assert.ok(sheet.includes('编号 ${item.id}'));
  assert.ok(panel.includes('agent_candidate_edit'));
  assert.ok(panel.includes('填入改写'));
  assert.ok(panel.includes('startEdit(candidate)'));
});

test('复盘一等结果与锚点三问已接线', () => {
  const form = fs.readFileSync('entry/src/main/ets/components/ReviewForm.ets', 'utf8');
  assert.ok(form.includes('review_standing_'));
  assert.ok(form.includes('review_anchor_supports_'));
  assert.ok(form.includes("this.updateAnchorField(anchor.id, 'notApplicable', value)"));
  assert.ok(form.includes("if (this.standing !== 'decided' || this.decisionType === null)"));
});

test('复盘一屏一步与六格步号轨已接线', () => {
  const form = fs.readFileSync('entry/src/main/ets/components/ReviewForm.ets', 'utf8');
  assert.ok(form.includes('this.zoneSection(this.activeZone)'));
  assert.ok(form.includes('this.stepRail()'));
  assert.ok(form.includes('.id(`zone_${index}`)'));
  assert.ok(form.includes('.id(`run.rail.${index}`)'));
  assert.ok(form.includes("id('run.step.question')"));
  assert.ok(form.includes("id('run.step.prev')"));
  assert.ok(form.includes("id('run.step.letgo')"));
  assert.ok(form.includes("id('run.step.next')"));
  assert.ok(form.includes("id('run.step.save')"));
  assert.strictEqual(form.includes("id('run.step.discard')"), false);
  assert.strictEqual(form.includes('ForEach(this.openSteps, (step: number) => {'), false);
  assert.strictEqual(form.includes('zoneTabs'), false);
  assert.strictEqual(form.includes('@Local step'), false);
});

test('数据库版本随批次递增且包含新增列', () => {
  const source = fs.readFileSync(DB_CONFIG_FILE, 'utf8');
  assert.ok(/export const DB_VERSION\s*=\s*51;/.test(source), 'DB_VERSION 不是 51');
  const schema = fs.readFileSync(SCHEMA_FILE, 'utf8');
  assert.ok(schema.includes('removed_count INTEGER NOT NULL DEFAULT 0'));
  assert.ok(schema.includes('depth TEXT'));
  assert.ok(schema.includes('time_budget INTEGER'));
  assert.ok(schema.includes('missing TEXT NOT NULL DEFAULT'));
  assert.ok(schema.includes('explanatory_gain TEXT NOT NULL DEFAULT'));
  assert.ok(schema.includes('participation_mode TEXT'));
  assert.ok(schema.includes('beneficiary TEXT NOT NULL DEFAULT'));
  assert.ok(schema.includes('cost_bearer TEXT NOT NULL DEFAULT'));
  assert.ok(schema.includes('claim_evidence TEXT NOT NULL DEFAULT'));
  assert.ok(schema.includes("claim_scope TEXT NOT NULL DEFAULT 'my_model'"));
  assert.ok(schema.includes('downgrade_reason TEXT NOT NULL DEFAULT'));
  const helper = fs.readFileSync('entry/src/main/ets/db/DbHelper.ts', 'utf8');
  assert.ok(helper.includes('ALTER TABLE prediction ADD COLUMN claim_scope'));
  assert.ok(helper.includes('ALTER TABLE prediction ADD COLUMN downgrade_reason'));
  assert.ok(schema.includes("scene_group TEXT NOT NULL DEFAULT ''"));
  assert.ok(schema.includes('unproductive INTEGER NOT NULL DEFAULT 0'));
  assert.ok(helper.includes('ALTER TABLE experience_material ADD COLUMN scene_group'));
  assert.ok(helper.includes('ALTER TABLE experience_material ADD COLUMN unproductive'));
});

test('现场详情按四轨并列且不合并', () => {
  const page = fs.readFileSync('entry/src/main/ets/pages/NoteDetailPage.ets', 'utf8');
  assert.ok(page.includes('四轨并列保存，不互相转写'));
  assert.ok(page.includes("this.trackBlock('scene', '事实')"));
  assert.ok(page.includes("this.trackBlock('feeling', '感受')"));
  assert.ok(page.includes("this.trackBlock('body', '身体')"));
  assert.ok(page.includes("this.trackBlock('existing_action', '既有行动')"));
  assert.ok(page.includes('写下时距现场'));
  // Line heights come from the role constants the frozen plan adds; the old 28/22 pair is retired.
  assert.ok(page.includes('return ROLE_LINE_HEIGHT.feeling;'));
  assert.ok(page.includes('return ROLE_LINE_HEIGHT.fact;'));
  assert.ok(page.includes('return LINE_HEIGHT.body;'));
});

test('密级严格度排序与取最严格值', () => {
  assert.strictEqual(securityRank(SecurityLevel.ANALYZABLE), 0);
  assert.strictEqual(securityRank(SecurityLevel.LOCAL_ONLY), 1);
  assert.strictEqual(securityRank(SecurityLevel.SEALED), 2);
  assert.strictEqual(strictestSecurityLevel([], SecurityLevel.ANALYZABLE), SecurityLevel.ANALYZABLE);
  assert.strictEqual(strictestSecurityLevel([], SecurityLevel.LOCAL_ONLY), SecurityLevel.LOCAL_ONLY);
  assert.strictEqual(
    strictestSecurityLevel([SecurityLevel.ANALYZABLE, SecurityLevel.LOCAL_ONLY], SecurityLevel.ANALYZABLE),
    SecurityLevel.LOCAL_ONLY);
  assert.strictEqual(
    strictestSecurityLevel([SecurityLevel.ANALYZABLE, SecurityLevel.SEALED], SecurityLevel.ANALYZABLE),
    SecurityLevel.SEALED);
  assert.strictEqual(
    strictestSecurityLevel([SecurityLevel.ANALYZABLE], SecurityLevel.SEALED),
    SecurityLevel.SEALED);
});

test('远端十节中的三节接入图表', () => {
  const view = fs.readFileSync('entry/src/main/ets/views/AnalyticsView.ets', 'utf8');
  const scatter = fs.readFileSync('entry/src/main/ets/components/charts/CalibrationScatter.ets', 'utf8');
  assert.ok(view.includes('this.remoteCalibrationBlock()'));
  assert.ok(view.includes('this.remoteActivityBlock()'));
  assert.ok(view.includes('this.remoteSleepBlock()'));
  assert.ok(view.includes('HeatmapGrid({ data: this.remoteHeatmap()'));
  assert.ok(view.includes('CalibrationScatter({ buckets: this.remoteScatter()'));
  assert.ok(view.includes('相关展示不构成因果证明'));
  assert.ok(scatter.includes('Canvas(this.context)'));
  assert.ok(scatter.includes('samples >= this.minSamples'));
});

test('减法判定读真实材料类别与独立提示计数', () => {
  const view = fs.readFileSync('entry/src/main/ets/views/WorkbenchView.ets', 'utf8');
  const panel = fs.readFileSync('entry/src/main/ets/components/ReviewPromptPanel.ets', 'utf8');
  const snap = fs.readFileSync('entry/src/main/ets/data/HomeSnapshotService.ts', 'utf8');
  assert.ok(view.includes('kind: item.kind'));
  assert.ok(view.includes('prompts: this.promptStats'));
  assert.strictEqual(view.includes('this.promptRefusals + 1'), false);
  assert.ok(panel.includes('this.onShown()'));
  assert.ok(snap.includes('reviewService.recentMaterials(50)'));
});

test('减法判定三条分支各自可触发', () => {
  const quiet = { writes: [{ kind: 'scene', chars: 100, hour: 10 }], prompts: { shown: 4, refused: 0 } };
  assert.strictEqual(shouldEnterSubtraction(quiet), false);
  const interpHeavy = {
    writes: [{ kind: 'scene', chars: 10, hour: 10 }, { kind: 'interpretation', chars: 40, hour: 11 }],
    prompts: { shown: 4, refused: 0 }
  };
  assert.strictEqual(shouldEnterSubtraction(interpHeavy), true);
  const refusals = { writes: [{ kind: 'scene', chars: 100, hour: 10 }], prompts: { shown: 5, refused: 3 } };
  assert.strictEqual(shouldEnterSubtraction(refusals), true);
  const night = {
    writes: [{ kind: 'scene', chars: 10, hour: 23 }, { kind: 'feeling', chars: 10, hour: 2 }],
    prompts: { shown: 4, refused: 0 }
  };
  assert.strictEqual(shouldEnterSubtraction(night), true);
  const unclassified = { writes: [{ kind: 'unclassified', chars: 500, hour: 10 }], prompts: { shown: 0, refused: 0 } };
  assert.strictEqual(shouldEnterSubtraction(unclassified), false);
});

test('远端其余七节接入并复用比率条组件', () => {
  const view = fs.readFileSync('entry/src/main/ets/views/AnalyticsView.ets', 'utf8');
  const bar = fs.readFileSync('entry/src/main/ets/components/charts/MetricBar.ets', 'utf8');
  const blocks = ['remoteHorizonBlock', 'remoteConfidenceBlock', 'remoteOutcomesBlock',
    'remoteReadingsBlock', 'remoteInteractionsBlock', 'remoteCoverageBlock', 'remoteMonthBlock'];
  for (const name of blocks) {
    assert.ok(view.includes(`this.${name}()`), `${name} 未接线`);
  }
  assert.ok(view.includes('只表示记录次数，不表示关系质量'));
  assert.ok(fs.readFileSync('entry/src/main/ets/components/charts/YearCalendar.ets', 'utf8')
    .includes('空白格是没有记录的日子'));
  assert.ok(view.includes('只有成立与未成立进入二值命中率'));
  assert.ok((view.match(/MetricBar\(\{/g) || []).length >= 4);
  assert.ok(bar.includes('private barWidth()'));
  assert.strictEqual(bar.includes('private width()'), false);
});

test('远端主机顺序本机优先再Gitee后GitHub', () => {
  assert.deepStrictEqual(remoteHosts(), [
    { key: 'mock', base: 'http://127.0.0.1:4523' },
    { key: 'gitee', base: 'https://gitee.com/theangelnextdoor/cogit-lucid-workbench/raw/main/docs/mock' },
    { key: 'github', base: 'https://raw.githubusercontent.com/SunshineMahiru/cogit-lucid-workbench/main/docs/mock' }
  ]);
});

test('远端请求超时六秒', async () => {
  assert.strictEqual(remoteTimeoutMs(), 6000);
  const timeouts = [];
  const request = async (url, timeoutMs) => {
    timeouts.push(timeoutMs);
    return '{}';
  };
  await fetchWithFallback([{ key: 'gitee', url: 'https://host/a' }], request, async () => {});
  assert.strictEqual(timeouts[0], 6000);
});

test('首主机成功不再请求第二主机', async () => {
  const calls = [];
  const request = async (url) => {
    calls.push(url);
    return '{"ok":true}';
  };
  const outcome = await fetchWithFallback(
    [{ key: 'gitee', url: 'gitee-u' }, { key: 'github', url: 'github-u' }],
    request, async () => {});
  assert.strictEqual(calls.length, 1);
  assert.strictEqual(outcome.source, 'gitee');
});

test('首主机失败按序取第二主机', async () => {
  const calls = [];
  const request = async (url) => {
    calls.push(url);
    if (url === 'gitee-u') {
      throw new Error('gitee down');
    }
    return '{}';
  };
  const outcome = await fetchWithFallback(
    [{ key: 'gitee', url: 'gitee-u' }, { key: 'github', url: 'github-u' }],
    request, async () => {});
  assert.deepStrictEqual(calls, ['gitee-u', 'github-u']);
  assert.strictEqual(outcome.source, 'github');
});

test('双主机都失败抛出末次原因', async () => {
  const calls = [];
  const request = async (url) => {
    calls.push(url);
    throw new Error(`fail ${url}`);
  };
  await assert.rejects(
    fetchWithFallback(
      [{ key: 'gitee', url: 'gitee-u' }, { key: 'github', url: 'github-u' }],
      request, async () => {}),
    (error) => error.message === 'fail github-u'
  );
  assert.strictEqual(calls.length, 4);
  // One round = both hosts exactly once, in order.
  assert.deepStrictEqual(calls.slice(0, 2), ['gitee-u', 'github-u']);
});

test('失败自动退避一轮即止', async () => {
  let requests = 0;
  const request = async () => {
    requests += 1;
    throw new Error('unreachable');
  };
  let sleeps = 0;
  const sleep = async () => {
    sleeps += 1;
  };
  await assert.rejects(
    fetchWithFallback([{ key: 'gitee', url: 'a' }, { key: 'github', url: 'b' }], request, sleep),
    /unreachable/
  );
  assert.strictEqual(requests, 4);
  assert.strictEqual(sleeps, 1);
});

test('退避延迟五百起翻倍封顶四千', () => {
  assert.strictEqual(backoffDelayMs(0), 500);
  assert.strictEqual(backoffDelayMs(1), 1000);
  assert.strictEqual(backoffDelayMs(2), 2000);
  assert.strictEqual(backoffDelayMs(5), 4000);
});

test('手动重试立即重走双主机', async () => {
  assert.deepStrictEqual(retryPlan(), { autoRounds: 1, firstDelayMs: 500 });
  const events = [];
  const request = async (url) => {
    events.push(`req:${url}`);
    throw new Error('down');
  };
  const sleep = async (ms) => {
    events.push(`sleep:${ms}`);
  };
  await assert.rejects(
    fetchWithFallback(
      [{ key: 'gitee', url: 'gitee-u' }, { key: 'github', url: 'github-u' }],
      request, sleep),
    /down/
  );
  // A manual retry starts a fresh round: the first round runs before any sleep,
  // the automatic round waits exactly firstDelayMs between the two rounds.
  assert.deepStrictEqual(events, [
    'req:gitee-u', 'req:github-u', 'sleep:500', 'req:gitee-u', 'req:github-u'
  ]);
});

test('骨架取中性色不含主色', () => {
  const spec = skeletonSpec('list');
  assert.deepStrictEqual(spec.colorKeys, { bar: 'track', block: 'heatEmpty' });
  assert.strictEqual(JSON.stringify(spec).includes('primary'), false);
});

test('列表骨架三行卡片形', () => {
  const spec = skeletonSpec('list');
  assert.strictEqual(spec.rows.length, 3);
  for (const row of spec.rows) {
    assert.deepStrictEqual(row, { titlePercent: 60, summaryPercent: 90, timePercent: 20 });
  }
});

test('骨架静态无动画', () => {
  assert.strictEqual(skeletonSpec('list').animated, false);
  assert.strictEqual(skeletonSpec('remote').animated, false);
});

test('远端骨架占位三块', () => {
  assert.deepStrictEqual(skeletonSpec('remote').blocks, ['axis', 'bars', 'scatter']);
});

function remoteStatsFixture() {
  return {
    generatedAt: '',
    range: '',
    months: [
      { label: 'm1', settled: 3, hit: 1, hitRate: 0.3 },
      { label: 'm2', settled: 4, hit: 2, hitRate: 0.5 }
    ],
    calibration: [],
    outcomes: { hit: 0, miss: 0, void: 0, superseded: 0 },
    confidence: [],
    horizon: [],
    readings: [{ date: 'd1', sleep: 7, exercise: 1, alert: 0 }],
    sleepBuckets: [],
    interactions: [],
    coverage: [
      { date: 'c1', recorded: true },
      { date: 'c2', recorded: false }
    ],
    activity: [
      { weekday: 1, hour: 9, count: 2 },
      { weekday: 2, hour: 10, count: 3 }
    ],
    monthly: []
  };
}

test('远端折线附总结算数', () => {
  const summary = remoteMonthsSummary(remoteStatsFixture());
  assert.strictEqual(summary.settled, 7);
  assert.strictEqual(summary.months, 2);
  assert.ok(summary.label.includes('共'));
  assert.ok(summary.label.includes('条已结算'));
});

test('时段热图附总记录次数', () => {
  const summary = remoteActivitySummary(remoteStatsFixture());
  assert.strictEqual(summary.total, 5);
  assert.ok(summary.label.includes('次记录'));
});

test('读数节附天数', () => {
  const stats = remoteStatsFixture();
  assert.strictEqual(remoteReadingsSummary(stats).days, 1);
  const many = remoteStatsFixture();
  many.readings = [];
  for (let i = 0; i < 12; i += 1) {
    many.readings.push({ date: `d${i}`, sleep: 7, exercise: 0, alert: 0 });
  }
  const summary = remoteReadingsSummary(many);
  assert.strictEqual(summary.days, 7);
  assert.ok(summary.label.includes('天读数'));
});

test('覆盖节附天数与有记录天数', () => {
  const summary = remoteCoverageSummary(remoteStatsFixture());
  assert.strictEqual(summary.span, 2);
  assert.strictEqual(summary.recorded, 1);
});

test('相关非因果四节逐节声明', () => {
  for (const kind of ['sleep', 'activity', 'readings', 'interactions']) {
    assert.ok(remoteCaveat(kind).includes('相关展示不构成因果证明'), kind);
  }
  assert.ok(remoteCaveat('activity').includes('不构成作息建议'));
  assert.ok(remoteCaveat('readings').includes('不作健康判断'));
  assert.ok(remoteCaveat('interactions').includes('不表示关系质量'));
});

test('练习题解析缺字段即拒绝', () => {
  const valid = [
    { id: 'ex_1', prompt: 'p1', options: [0.5, 0.6, 0.7, 0.8, 0.9], outcome: 1, explanation: 'e1' },
    { id: 'ex_2', prompt: 'p2', options: [0.5, 0.6, 0.7, 0.8, 0.9], outcome: 0, explanation: 'e2' }
  ];
  assert.strictEqual(parseExercises(valid).length, 2);
  const eight = [];
  for (let i = 0; i < 8; i += 1) {
    eight.push({ id: `ex_${i}`, prompt: `p${i}`, options: [0.5, 0.6, 0.7, 0.8, 0.9], outcome: i % 2, explanation: `e${i}` });
  }
  assert.strictEqual(parseExercises(eight).length, 8);
  for (const missing of ['id', 'prompt', 'options', 'outcome']) {
    const broken = Object.assign({}, eight[0]);
    delete broken[missing];
    assert.throws(() => parseExercises([broken]), undefined, missing);
  }
});

test('练习选项五档概率', () => {
  assert.deepStrictEqual(exerciseOptions(), [0.5, 0.6, 0.7, 0.8, 0.9]);
  for (const bad of [0.4, 1.0, 0]) {
    assert.throws(() => parseExercises([
      { id: 'ex_1', prompt: 'p', options: [0.5, 0.6, 0.7, 0.8, bad], outcome: 1, explanation: 'e' }
    ]), undefined, `${bad}`);
  }
});

test('练习曲线与真实校准分开', () => {
  const attempts = [
    { id: 'ex_1', choice: 0.7, outcome: 1 },
    { id: 'ex_2', choice: 0.7, outcome: 0 },
    { id: 'ex_3', choice: 0.9, outcome: 1 }
  ];
  const buckets = practiceBuckets(attempts);
  assert.deepStrictEqual(buckets, [
    { label: '0.7', predicted: 0.7, actual: 0.5, samples: 2 },
    { label: '0.9', predicted: 0.9, actual: 1, samples: 1 }
  ]);
  assert.ok(practiceCannotSay().includes('不计入真实判断命中率'));
  const mapper = fs.readFileSync('entry/src/main/ets/analytics/LocalStatsMapper.ts', 'utf8');
  assert.strictEqual(mapper.includes('attempts'), false);
});

test('练习块标合成练习', () => {
  assert.ok(practiceNotice().includes('合成练习'));
  assert.ok(practiceNotice().includes('不计入真实判断'));
});

test('练习无激励表述', () => {
  for (const label of practiceLabels()) {
    for (const banned of ['得分', '等级', '排行', '连续']) {
      assert.strictEqual(label.includes(banned), false, `${label}:${banned}`);
    }
  }
});

test('练习散点随完整档', () => {
  const { renderDensity } = require('./out2/analysis/meta/Density');
  assert.strictEqual(renderDensity('full', false).calibrationChart, true);
  assert.strictEqual(renderDensity('reduced', false).calibrationChart, false);
  assert.strictEqual(renderDensity('silent', false).calibrationChart, false);
});

test('共享元素同目的地成对', () => {
  const { sharedElementPairs } = require('./out2/theme/Motion');
  assert.deepStrictEqual(sharedElementPairs(), [
    { screen: 'gate', sharedIdPrefix: 'gate_shared_' },
    { screen: 'other', sharedIdPrefix: 'other_shared_' }
  ]);
});

test('共享元素二百五十毫秒标准曲线', () => {
  const { sharedElementMotion } = require('./out2/theme/Motion');
  assert.deepStrictEqual(sharedElementMotion(false), {
    durationMs: 250,
    curve: [0.4, 0, 0.2, 1]
  });
});

test('减少动效共享元素归零', () => {
  const { sharedElementMotion } = require('./out2/theme/Motion');
  assert.strictEqual(sharedElementMotion(true).durationMs, 0);
});

test('选中行收起详情承接标题', () => {
  const { visibleGateRows } = require('./out2/analysis/time/GateDue');
  const { visibleOtherRows } = require('./out2/model/Other');
  const gates = [{ id: 'g1' }, { id: 'g2' }];
  assert.deepStrictEqual(visibleGateRows(gates, 'g2'), [{ id: 'g1' }]);
  assert.strictEqual(visibleGateRows(gates, '').length, 2);
  const others = [{ id: 'o1' }, { id: 'o2' }];
  assert.deepStrictEqual(visibleOtherRows(others, 'o1'), [{ id: 'o2' }]);
  assert.strictEqual(visibleOtherRows(others, '').length, 2);
});

test('到期刻字行三档常驻', () => {
  const { renderDensity } = require('./out2/analysis/meta/Density');
  for (const level of ['full', 'reduced', 'silent']) {
    assert.strictEqual(renderDensity(level, false).inscriptionDue, true, level);
  }
});

test('到期刻字行取最早未回应一封', () => {
  const { firstDueLetter } = require('./out2/analysis/time/TimeGate');
  const letter = (overrides) => Object.assign({
    id: 'insc_1', gateId: 'gate_1', title: '标题', text: '正文', writtenAt: 10,
    sealedAt: 1, sealShape: 'round', unlockAt: 100, replyTo: '',
    recordType: '', recordId: '', level: 'local_only'
  }, overrides);
  const items = [
    letter({ id: 'a', unlockAt: 200 }),
    letter({ id: 'b', unlockAt: 100, writtenAt: 20 }),
    letter({ id: 'c', unlockAt: 50, writtenAt: 5 }),
    letter({ id: 'd', unlockAt: 300, replyTo: 'c' })
  ];
  assert.strictEqual(firstDueLetter(items, 150).id, 'b');
  const tied = [
    letter({ id: 'late', unlockAt: 100, writtenAt: 30 }),
    letter({ id: 'early', unlockAt: 100, writtenAt: 10 })
  ];
  assert.strictEqual(firstDueLetter(tied, 150).id, 'early');
  assert.strictEqual(firstDueLetter([letter({ unlockAt: 400 })], 150), null);
  assert.strictEqual(firstDueLetter([letter({ sealedAt: 0, unlockAt: 10 })], 150), null);
});

test('深链参数携带门与刻字', () => {
  const { inscriptionDueParams } = require('./out2/navigation/RouteParams');
  assert.deepStrictEqual(inscriptionDueParams({ gateId: 'gate_1', id: 'insc_1' }), {
    gateId: 'gate_1',
    inscriptionId: 'insc_1'
  });
});

test('未到期深链停在封存面', () => {
  const { inscriptionDeepLinkState } = require('./out2/analysis/time/TimeGate');
  const sealed = { sealedAt: 10, unlockAt: 100 };
  assert.strictEqual(inscriptionDeepLinkState(sealed, 99), 'sealed');
  assert.strictEqual(inscriptionDeepLinkState(sealed, 100), 'readable');
  assert.strictEqual(inscriptionDeepLinkState({ sealedAt: 0, unlockAt: 100 }, 0), 'readable');
});

test('回应行链接原文标题', () => {
  const { replyLinkLabel } = require('./out2/analysis/time/TimeGate');
  assert.strictEqual(replyLinkLabel({ title: '给一年后的自己' }), '原文：给一年后的自己');
});

test('原文缺失链接显示已不在', () => {
  const { replyLinkLabel } = require('./out2/analysis/time/TimeGate');
  assert.strictEqual(replyLinkLabel(null), '原文已不在');
});

test('痕迹分栏只在八百四十以上', () => {
  const { splitSpansFor } = require('./out2/theme/Breakpoints');
  assert.deepStrictEqual(splitSpansFor('trace'), {
    left: { xs: 12, sm: 12, md: 12, lg: 5 },
    right: { xs: 12, sm: 12, md: 12, lg: 7 }
  });
});

test('宽档点行改右栏窄档仍push', () => {
  const { traceRowAction } = require('./out2/theme/Breakpoints');
  assert.strictEqual(traceRowAction(839), 'push');
  assert.strictEqual(traceRowAction(840), 'inline');
});

test('右栏详情四轨并置不含解释', () => {
  const { traceFaceTracks } = require('./out2/theme/Breakpoints');
  assert.deepStrictEqual(traceFaceTracks(), ['scene', 'feeling', 'body', 'existing_action']);
});

test('右栏保留完整详情入口', () => {
  const { traceFaceOpenLabel } = require('./out2/theme/Breakpoints');
  assert.strictEqual(traceFaceOpenLabel(), '打开完整详情');
});

function strengthInput(scope, evidence, extra) {
  const base = {
    scope: scope,
    evidence: evidence,
    blockedScopes: [],
    observedSpanDays: 200,
    minSpanDays: 90,
    hasTestableForm: true,
    hasAlternative: true
  };
  return Object.assign(base, extra || {});
}

test('证据类别到六类的映射', () => {
  assert.strictEqual(evidenceClassOf('practice'), 'scene');
  assert.strictEqual(evidenceClassOf('body'), 'felt');
  assert.strictEqual(evidenceClassOf('other_person'), 'other');
  assert.strictEqual(evidenceClassOf('time'), 'long_term');
  assert.strictEqual(evidenceClassOf('book'), 'book');
  assert.strictEqual(evidenceClassOf('public'), 'book');
  assert.strictEqual(toClaimScope('nonsense'), 'my_model');
  assert.strictEqual(needsStrongerEvidence('other_inner'), true);
  assert.strictEqual(needsStrongerEvidence('scene_fact'), false);
});

test('单一自我模型对他者内部只到线索', () => {
  const result = computeStrength(
    strengthInput('other_inner', [{ source: 'self_model', effect: 'supports' }]), 1000);
  assert.strictEqual(result.value.cap, STRENGTH_HINT);
  assert.strictEqual(result.value.downgradeReasonRequired, true);
  assert.ok(result.cannotSay.length > 0);
  assert.strictEqual(result.computedAt, 1000);
});

test('组合上限取最大值不取和', () => {
  const two = computeStrength(strengthInput('relation_course', [
    { source: 'self_model', effect: 'supports' },
    { source: 'scene', effect: 'supports' }
  ]), 0);
  assert.strictEqual(two.value.cap, STRENGTH_HINT);
  const withOther = computeStrength(strengthInput('relation_course', [
    { source: 'self_model', effect: 'supports' },
    { source: 'other', effect: 'supports' }
  ]), 0);
  assert.strictEqual(withOther.value.cap, 2);
  const withTime = computeStrength(strengthInput('relation_course', [
    { source: 'long_term', effect: 'supports' }
  ]), 0);
  assert.strictEqual(withTime.value.cap, STRENGTH_FULL);
  assert.strictEqual(withTime.value.downgradeReasonRequired, false);
});

test('挑战与支持并列显示且稳健度不改上限', () => {
  const result = computeStrength(strengthInput('other_inner', [
    { source: 'other', effect: 'supports' },
    { source: 'scene', effect: 'challenges' },
    { source: 'felt', effect: 'unclear' }
  ]), 0);
  assert.strictEqual(result.value.cap, STRENGTH_FULL);
  assert.strictEqual(result.value.robustness, 0);
  assert.deepStrictEqual(result.value.challenging, ['scene']);
  assert.deepStrictEqual(result.value.unclear, ['felt']);
});

test('不得推断区域把上限压到零', () => {
  const result = computeStrength(strengthInput('other_inner',
    [{ source: 'other', effect: 'supports' }], { blockedScopes: ['other_inner'] }), 0);
  assert.strictEqual(result.value.cap, STRENGTH_NONE);
  assert.ok(result.excludeReasons.length > 0);
});

test('长期结果按真实跨度计入', () => {
  const short = computeStrength(strengthInput('relation_course',
    [{ source: 'long_term', effect: 'supports' }], { observedSpanDays: 10 }), 0);
  assert.strictEqual(short.value.cap, STRENGTH_NONE);
  assert.strictEqual(short.excluded, 1);
  assert.strictEqual(short.samples, 1);
});

test('公共规律缺可检验形式或替代解释时降级', () => {
  const noAlt = computeStrength(strengthInput('public_law',
    [{ source: 'book', effect: 'supports' }], { hasAlternative: false }), 0);
  assert.strictEqual(noAlt.value.cap, STRENGTH_HINT);
  const ready = computeStrength(strengthInput('public_law',
    [{ source: 'long_term', effect: 'supports' }]), 0);
  assert.strictEqual(ready.value.cap, 2);
});

test('空证据与未标注效果不产生结论', () => {
  const empty = computeStrength(strengthInput('scene_fact', []), 0);
  assert.strictEqual(empty.value.cap, STRENGTH_NONE);
  assert.ok(empty.cannotSay.length > 0);
  const unclearOnly = computeStrength(strengthInput('scene_fact',
    [{ source: 'scene', effect: 'unclear' }]), 0);
  assert.strictEqual(unclearOnly.value.cap, STRENGTH_NONE);
  assert.deepStrictEqual(unclearOnly.value.supporting, []);
});

test('概率七档区间互不重叠且留有空隙', () => {
  let previousMax = -1;
  for (const band of PROBABILITY_BANDS) {
    const range = bandRange(band);
    assert.ok(range.min > previousMax, `${band} 与前一档重叠或未留空隙`);
    assert.ok(range.max > range.min);
    previousMax = range.max;
  }
  assert.strictEqual(bandRange('remote').max, 5);
  assert.strictEqual(bandRange('almost_certain').min, 95);
  assert.strictEqual(bandMidpoint('likely'), 0.65);
  assert.strictEqual(toProbabilityBand('nonsense'), '');
  assert.strictEqual(toProbabilityBand('likely'), 'likely');
});

test('新判断默认只到我的模型且未量化', () => {
  const claim = createClaim('例：这段关系里我一直在承担', 1000);
  assert.strictEqual(claim.scope, 'my_model');
  assert.strictEqual(claim.downgradeReason, '');
  assert.strictEqual(claim.probabilityValue, null);
  assert.strictEqual(claim.probabilityBand, '');
  assert.strictEqual(claim.testable, false);
  assert.strictEqual(claim.status, 'open');
  assert.strictEqual(claim.level, 'local_only');
  assert.strictEqual(claim.originId, '');
});

test('预测投影为可检验判断且不猜测范围', () => {
  const pending = {
    id: 'p1', judgment: '例：下周三之前会收到回复', confidence: 70,
    settlementDate: '2026-12-01', status: 'pending', version: 2, rootId: 'p1',
    falsification: '到当日仍无回复', level: 'analyzable', createdAt: 500
  };
  const open = claimFromPrediction(pending);
  assert.strictEqual(open.testable, true);
  assert.strictEqual(open.status, 'open');
  assert.strictEqual(open.probabilityValue, 70);
  assert.strictEqual(open.criterion, '到当日仍无回复');
  assert.strictEqual(open.dueAt, '2026-12-01');
  assert.strictEqual(open.originId, 'p1');
  assert.strictEqual(open.scope, 'my_model');
  assert.strictEqual(open.level, 'analyzable');
  const settled = claimFromPrediction(Object.assign({}, pending, { status: 'settled', confidence: null }));
  assert.strictEqual(settled.status, 'settled');
  assert.strictEqual(settled.probabilityValue, null);
});

test('判断投影按确定映射带走范围与可检验形式', () => {
  const { planClaimProjection } = require('./out2/claim/ClaimProjection');
  const empty = planClaimProjection([], []);
  assert.strictEqual(empty.claims.length, 0);
  assert.strictEqual(empty.skipped, 0);

  const rows = [
    {
      id: 'p1', judgment: '例：到周四前会回复', confidence: 70, settlementDate: '2026-12-03',
      status: 'pending', version: 1, rootId: 'p1', claimScope: 'my_experience',
      downgradeReason: '只有两周记录', falsification: '周四当天仍未回复',
      level: 'local_only', createdAt: 1000
    },
    {
      id: 'p2', judgment: '例：到周四前会回复，最长一天', confidence: 70,
      settlementDate: '2026-12-03', status: 'pending', version: 2, rootId: 'p1',
      claimScope: 'relation_course', downgradeReason: '只有两次记录',
      falsification: '周四过后满一天仍未回复', level: 'local_only', createdAt: 1400
    },
    {
      id: 'p3', judgment: '', confidence: 50, settlementDate: '2026-12-01',
      status: 'pending', version: 1, rootId: 'p3', level: 'local_only', createdAt: 1200
    }
  ];
  const plan = planClaimProjection(rows, []);
  // 修订链只投影最新一版，空白判断不投影。
  assert.strictEqual(plan.claims.length, 1);
  assert.strictEqual(plan.skipped, 1);
  assert.strictEqual(plan.claims[0].predictionId, 'p2');
  assert.strictEqual(plan.claims[0].claim.text, '例：到周四前会回复，最长一天');
  assert.strictEqual(plan.claims[0].claim.scope, 'relation_course');
  assert.strictEqual(plan.claims[0].claim.testable, true);
  assert.strictEqual(plan.claims[0].claim.criterion, '周四过后满一天仍未回复');
  assert.strictEqual(plan.claims[0].claim.downgradeReason, '只有两次记录');

  const again = planClaimProjection(rows, ['p2']);
  assert.strictEqual(again.claims.length, 0);
});

test('三套旧库对照下投影只读取预测行', () => {
  const { planClaimProjection } = require('./out2/claim/ClaimProjection');
  // 空库与只有旧四步复盘的库都没有预测行，投影不写任何判断；旧复盘行不参与投影。
  const emptyStore = planClaimProjection([], []);
  const reviewOnlyStore = planClaimProjection([], []);
  assert.strictEqual(emptyStore.claims.length, 0);
  assert.strictEqual(reviewOnlyStore.claims.length, 0);
  const fullStore = planClaimProjection([
    { id: 'a1', judgment: '例：会延期', version: 1, rootId: 'a1', status: 'settled', createdAt: 10 },
    { id: 'b1', judgment: '例：会回复', version: 1, rootId: 'b1', status: 'pending', createdAt: 20 }
  ], []);
  assert.strictEqual(fullStore.claims.length, 2);
  assert.deepStrictEqual(
    fullStore.claims.map((item) => item.claim.status).sort(), ['open', 'settled']);
  // 重跑时已投影的起点全部跳过，库状态不变。
  assert.strictEqual(planClaimProjection([
    { id: 'a1', judgment: '例：会延期', version: 1, rootId: 'a1', status: 'settled', createdAt: 10 },
    { id: 'b1', judgment: '例：会回复', version: 1, rootId: 'b1', status: 'pending', createdAt: 20 }
  ], ['a1', 'b1']).claims.length, 0);
});

test('判断状态的读回窄化', () => {
  const { toClaimStatus } = require('./out2/model/Claim');
  assert.strictEqual(toClaimStatus('settled'), 'settled');
  assert.strictEqual(toClaimStatus('superseded'), 'superseded');
  assert.strictEqual(toClaimStatus('nonsense'), 'open');
});

test('判断主表与判断证据表登记齐全', () => {
  const { DB_TABLES, DB_TABLES_CHILD_FIRST, LEVELED_TABLES } = require('./out2/db/DbConstants');
  assert.strictEqual(DB_TABLES.CLAIM, 'claims');
  assert.strictEqual(DB_TABLES.CLAIM_EVIDENCE, 'claim_evidence');
  assert.ok(LEVELED_TABLES.includes(DB_TABLES.CLAIM));
  assert.ok(LEVELED_TABLES.includes(DB_TABLES.CLAIM_EVIDENCE));
  assert.ok(DB_TABLES_CHILD_FIRST.indexOf(DB_TABLES.CLAIM_EVIDENCE) <
    DB_TABLES_CHILD_FIRST.indexOf(DB_TABLES.CLAIM));
  const schema = fs.readFileSync('entry/src/main/ets/db/schemas.ts', 'utf8');
  assert.ok(schema.includes('CREATE TABLE IF NOT EXISTS ${DB_TABLES.CLAIM}'));
  assert.ok(schema.includes('CREATE TABLE IF NOT EXISTS ${DB_TABLES.CLAIM_EVIDENCE}'));
});

test('精度档决定数值输入形态', () => {
  const { precisionFields } = require('./out2/review/ClaimStrength');
  assert.deepStrictEqual(precisionFields('estimate'), { showExactField: false, allowApprox: true });
  assert.deepStrictEqual(precisionFields('exact'), { showExactField: true, allowApprox: false });
});

test('六个范围都有文字标签', () => {
  const { scopeLabel } = require('./out2/review/ClaimStrength');
  const { CLAIM_SCOPES } = require('./out2/model/ClaimScope');
  assert.strictEqual(CLAIM_SCOPES.length, 6);
  for (const scope of CLAIM_SCOPES) {
    assert.ok(scopeLabel(scope).length > 0, `${scope} 没有标签`);
  }
});

test('缺 scope 时按线索处理', () => {
  const { strengthOrLead, reviewStrength } = require('./out2/review/ClaimStrength');
  assert.strictEqual(strengthOrLead(undefined).cap, 1);
  const result = reviewStrength({
    scope: undefined, evidenceItems: [],
    modelFalsification: '', criterion: '', blockedScopes: [], observedSpanDays: 0, converted: false
  }, 1000);
  assert.strictEqual(result.value.cap, 1);
  assert.strictEqual(result.value.downgradeReasonRequired, true);
  assert.ok(result.cannotSay.length > 0);
});

test('省察与预测共用同一强度入口', () => {
  const { toStrengthInput, reviewStrength, REVIEW_MIN_SPAN_DAYS } = require('./out2/review/ClaimStrength');
  const { computeStrength } = require('./out2/analysis/evidence/StrengthMatrix');
  const { evidenceClassOf } = require('./out2/model/EvidenceClass');
  const { longTermSpanDays } = require('./out2/analysis/evidence/Span');
  const day = 86400000;
  const items = [
    { id: 'ev_1', sourceType: 'book', note: '例：依恋理论', effect: 'supports', createdAt: 1000 },
    { id: 'ev_2', sourceType: 'practice', note: '例：一次共同完成的行动', effect: 'challenges', createdAt: 1200 },
    { id: 'ev_3', sourceType: 'time', note: '例：第一天', effect: 'supports', createdAt: 1000 },
    { id: 'ev_4', sourceType: 'time', note: '例：第一百天', effect: 'supports', createdAt: 1000 + 100 * day }
  ];
  const draft = {
    scope: 'my_model', evidenceItems: items,
    modelFalsification: '', criterion: '', blockedScopes: [], observedSpanDays: longTermSpanDays(items),
    converted: false
  };
  const input = toStrengthInput(draft);
  // 预测侧的映射逐项相同：证据类别与文体走同一映射，跨度走同一函数，下限同值。
  assert.strictEqual(REVIEW_MIN_SPAN_DAYS, 90);
  assert.strictEqual(input.evidence[0].source, evidenceClassOf('book'));
  assert.strictEqual(input.evidence[0].form, '');
  assert.strictEqual(input.observedSpanDays, 100);
  assert.strictEqual(input.hasAlternative, true);
  const direct = computeStrength(input, 1000);
  assert.strictEqual(reviewStrength(draft, 1000).value.cap, direct.value.cap);
});

test('未转化时要求写降级理由', () => {
  const { reviewStrength } = require('./out2/review/ClaimStrength');
  const { needsConversion } = require('./out2/analysis/claim/Conversion');
  assert.strictEqual(needsConversion('other_inner'), true);
  const result = reviewStrength({
    scope: 'other_inner',
    evidenceItems: [{ id: 'ev_1', sourceType: 'practice', note: '例：一次对话', effect: 'supports', createdAt: 900 }],
    modelFalsification: '', criterion: '', blockedScopes: [], observedSpanDays: 0, converted: false
  }, 1000);
  assert.strictEqual(result.value.downgradeReasonRequired, true);
  assert.strictEqual(result.value.cap < 3, true);
});

test('跨度不足的长期证据被排除', () => {
  const { reviewStrength } = require('./out2/review/ClaimStrength');
  const day = 86400000;
  const result = reviewStrength({
    scope: 'relation_course',
    evidenceItems: [{ id: 'ev_1', sourceType: 'time', note: '例：两周的相处', effect: 'supports',
      createdAt: 1000 + 14 * day }],
    modelFalsification: '', criterion: '', blockedScopes: [], observedSpanDays: 14, converted: true
  }, 1000);
  assert.ok(result.excluded > 0);
  assert.ok(result.excludeReasons.length > 0);
  assert.ok(result.cannotSay.length > 0);
});

test('五个入口各自指向既有路由并带上下文键', () => {
  const { REVIEW_STEP_ENTRIES, entryParamsFor } = require('./out2/review/StepEntry');
  const { ROUTES } = require('./out2/navigation/Routes');
  const { STEP_RELATION, STEP_MODEL, STEP_COST, STEP_REGULATION } = require('./out2/analysis/run/Scheduler');
  const routes = REVIEW_STEP_ENTRIES.map((entry) => entry.route);
  assert.deepStrictEqual(routes.slice().sort(),
    [ROUTES.MODEL, ROUTES.TENSION, ROUTES.COST, ROUTES.OTHER, ROUTES.ACT].sort());
  assert.deepStrictEqual(new Set(REVIEW_STEP_ENTRIES.map((entry) => entry.step)),
    new Set([STEP_RELATION, STEP_MODEL, STEP_COST, STEP_REGULATION]));
  const byId = (id) => REVIEW_STEP_ENTRIES.find((entry) => entry.id === id);
  assert.strictEqual(byId('run.entry.tension').step, STEP_RELATION);
  assert.strictEqual(byId('run.entry.other').step, STEP_RELATION);
  assert.strictEqual(byId('run.entry.model').step, STEP_MODEL);
  assert.strictEqual(byId('run.entry.cost').step, STEP_COST);
  assert.strictEqual(byId('run.entry.act').step, STEP_REGULATION);
  for (const entry of REVIEW_STEP_ENTRIES) {
    assert.ok(entry.contextKey.length > 0, `${entry.id} 没有上下文键`);
  }
  const context = { modelId: 'mv_1', relationId: 'rl_1', otherId: 'ot_1', runId: 'run_1' };
  assert.deepStrictEqual(entryParamsFor(byId('run.entry.model'), context), { modelId: 'mv_1' });
  assert.deepStrictEqual(entryParamsFor(byId('run.entry.other'), context), { otherId: 'ot_1' });
  assert.deepStrictEqual(entryParamsFor(byId('run.entry.cost'), context), { runId: 'run_1' });
  assert.deepStrictEqual(entryParamsFor(byId('run.entry.tension'), context), { relationId: 'rl_1' });
  assert.deepStrictEqual(entryParamsFor(byId('run.entry.act'), context), { runId: 'run_1' });
});

test('入口上下文空值不带入目标页', () => {
  const { compactEntryParams } = require('./out2/review/StepEntry');
  assert.strictEqual(compactEntryParams({}), null);
  assert.strictEqual(compactEntryParams({ modelId: '', otherId: '' }), null);
  assert.deepStrictEqual(compactEntryParams({ modelId: 'mv_1', otherId: '' }), { modelId: 'mv_1' });
  assert.deepStrictEqual(compactEntryParams({ runId: 'run_1' }), { runId: 'run_1' });
});

test('判断草稿随复盘载荷往返', () => {
  const { parseReviewPayload } = require('./out2/db/SafeJson');
  const { createClaim } = require('./out2/model/Claim');
  const claim = createClaim('例：他这样做是在推开我', 1000);
  claim.scope = 'other_inner';
  claim.downgradeReason = '只有一次对话记录';
  claim.modelId = 'mv_1';
  claim.probabilityValue = 60;
  const raw = JSON.stringify({
    scene: '例：现场', model: '', relation: '', evidence: '', cost: '', revision: '',
    claimDraft: claim, precision: 'exact'
  });
  const parsed = parseReviewPayload(raw);
  assert.strictEqual(parsed.claimDraft.text, '例：他这样做是在推开我');
  assert.strictEqual(parsed.claimDraft.scope, 'other_inner');
  assert.strictEqual(parsed.claimDraft.downgradeReason, '只有一次对话记录');
  assert.strictEqual(parsed.claimDraft.modelId, 'mv_1');
  assert.strictEqual(parsed.claimDraft.probabilityValue, 60);
  assert.strictEqual(parsed.precision, 'exact');
  const legacy = parseReviewPayload('{"scene":"例：现场","model":"","relation":"","evidence":"","cost":"","revision":""}');
  assert.strictEqual(legacy.claimDraft, undefined);
  assert.strictEqual(legacy.precision, undefined);
});

test('强度决定承载节点后缀', () => {
  const { claimNodeId } = require('./out2/theme/ClaimInkSpec');
  assert.strictEqual(claimNodeId(3), 'review.evidence.claim.settled');
  assert.strictEqual(claimNodeId(2), 'review.evidence.claim.held');
  assert.strictEqual(claimNodeId(1), 'review.evidence.claim.lead');
  // 同一条判断只在一个后缀下出现。
  const ids = [1, 2, 3].map((s) => claimNodeId(s));
  assert.strictEqual(new Set(ids).size, 3);
});

test('只有三格不产出降级理由节点', () => {
  const { needsDowngradeReason } = require('./out2/theme/ClaimInkSpec');
  assert.strictEqual(needsDowngradeReason(3), false);
  assert.strictEqual(needsDowngradeReason(2), true);
  assert.strictEqual(needsDowngradeReason(1), true);
});

test('强度尺不取主色', () => {
  const { meterFillKey } = require('./out2/theme/ClaimInkSpec');
  assert.strictEqual(meterFillKey(1, 3), 'ink');
  assert.strictEqual(meterFillKey(3, 2), 'hairline');
});

test('判断三档的字号与墨色彼此不同', () => {
  const { claimInkSpec } = require('./out2/theme/ClaimInkSpec');
  const settled = claimInkSpec(3);
  const held = claimInkSpec(2);
  const lead = claimInkSpec(1);
  assert.strictEqual(settled.label, '已结论');
  assert.strictEqual(held.label, '有支持，未结论');
  assert.strictEqual(lead.label, '线索');
  // 三档分别落在 title/subtitle/body 三档字体上，对应 20/16/14fp。
  assert.strictEqual(settled.fontToken, 'title');
  assert.strictEqual(held.fontToken, 'subtitle');
  assert.strictEqual(lead.fontToken, 'body');
  assert.strictEqual(settled.fontWeight, 'Bold');
  assert.strictEqual(held.fontWeight, 'Medium');
  assert.strictEqual(lead.fontWeight, 'Regular');
  const colors = new Set([settled.inkToken, held.inkToken, lead.inkToken]);
  assert.strictEqual(colors.size, 3);
  assert.strictEqual(settled.scaleNodeId, 'review.evidence.claim.settled.scale');
  assert.strictEqual(held.reasonNodeId, 'review.evidence.claim.held.reason');
  assert.strictEqual(lead.labelNodeId, 'review.evidence.claim.lead.label');
});

test('墨色按解析后的页面色重算且三档互不重叠', () => {
  const spec = require('./out2/theme/ClaimInkSpec');
  assert.strictEqual(spec.LIGHT_INK, '#191919');
  assert.strictEqual(spec.DARK_INK, '#E5FFFFFF');
  assert.strictEqual(spec.LIGHT_STRAIN, '#E84026');
  assert.strictEqual(spec.DARK_STRAIN, '#D94838');
  const { mixHex } = require('./out2/theme/Contrast');
  const light = [spec.LIGHT_INK,
    mixHex(spec.LIGHT_INK, '#F1F3F5', spec.INK_QUIET_RATIO),
    mixHex(spec.LIGHT_INK, '#F1F3F5', spec.INK_FAINT_RATIO),
    mixHex(spec.LIGHT_INK, '#F1F3F5', spec.HATCH_RATIO)];
  assert.strictEqual(new Set(light).size, 4);
  // 深色模式下三档同样互不重叠。
  const dark = [spec.DARK_INK,
    mixHex(spec.DARK_INK, '#191A1C', spec.INK_QUIET_RATIO),
    mixHex(spec.DARK_INK, '#191A1C', spec.INK_FAINT_RATIO)];
  assert.strictEqual(new Set(dark).size, 3);
  assert.notStrictEqual(dark[2], light[2]);
});

test('敞开面取一级白底十六圆角无描边', () => {
  const { surfaceStyle } = require('./out2/theme/SurfaceSpec');
  assert.deepStrictEqual(surfaceStyle('open'),
    { backgroundKey: 'surface', radius: 16, borderWidth: 0, maxFontKey: 'title' });
});

test('未定面与敞开面同底同圆角', () => {
  const { surfaceStyle } = require('./out2/theme/SurfaceSpec');
  assert.deepStrictEqual(surfaceStyle('held'),
    { backgroundKey: 'surface', radius: 16, borderWidth: 0, maxFontKey: 'subtitle' });
});

test('封存面取页面底直角全描边且无正文字阶', () => {
  const { surfaceStyle } = require('./out2/theme/SurfaceSpec');
  assert.deepStrictEqual(surfaceStyle('sealed'),
    { backgroundKey: 'page', radius: 2, borderWidth: 1, maxFontKey: '' });
});

test('读数面无底无圆角无描边', () => {
  const { surfaceStyle } = require('./out2/theme/SurfaceSpec');
  assert.deepStrictEqual(surfaceStyle('reading'),
    { backgroundKey: '', radius: 0, borderWidth: 0, maxFontKey: 'reading' });
});

test('四种面的样式两两不全等', () => {
  const { surfaceStyle } = require('./out2/theme/SurfaceSpec');
  const forms = ['open', 'held', 'sealed', 'reading'];
  const distinct = new Set(forms.map((form) => JSON.stringify(surfaceStyle(form))));
  assert.strictEqual(distinct.size, 4);
});

test('角色行高按冻结计划取值', () => {
  const { ROLE_LINE_HEIGHT } = require('./out2/theme/SurfaceSpec');
  assert.strictEqual(ROLE_LINE_HEIGHT.feeling, 30);
  assert.strictEqual(ROLE_LINE_HEIGHT.fact, 20);
  assert.strictEqual(ROLE_LINE_HEIGHT.ringYear, 44);
});

test('十二角色行高按视觉方案取值', () => {
  const { roleLineHeight } = require('./out2/theme/SurfaceSpec');
  const roles = ['ringYear', 'stepQuestion', 'claimSettled', 'claimHeld', 'claimLead',
    'feeling', 'fact', 'reading', 'body', 'label', 'note', 'count'];
  assert.deepStrictEqual(roles.map((role) => roleLineHeight(role)),
    [44, 34, 30, 28, 22, 30, 20, 20, 22, 16, 18, 20]);
});

test('标签行高十六不改既有caption', () => {
  const { ROLE_LINE_HEIGHT } = require('./out2/theme/SurfaceSpec');
  assert.strictEqual(ROLE_LINE_HEIGHT.label, 16);
  const theme = fs.readFileSync('entry/src/main/ets/theme/AppTheme.ets', 'utf8');
  assert.ok(theme.includes('caption: 18'));
});

test('既有三角色行高不变', () => {
  const { ROLE_LINE_HEIGHT } = require('./out2/theme/SurfaceSpec');
  assert.strictEqual(ROLE_LINE_HEIGHT.feeling, 30);
  assert.strictEqual(ROLE_LINE_HEIGHT.fact, 20);
  assert.strictEqual(ROLE_LINE_HEIGHT.ringYear, 44);
});

test('可点控件最低四十推荐四十八', () => {
  const { touchTargetSpec } = require('./out2/theme/SurfaceSpec');
  assert.deepStrictEqual(touchTargetSpec('button'), { min: 40, recommended: 48 });
  assert.deepStrictEqual(touchTargetSpec('chip'), { min: 40, recommended: 48 });
});

test('标签紧凑行高四十八', () => {
  const { touchTargetSpec } = require('./out2/theme/SurfaceSpec');
  assert.deepStrictEqual(touchTargetSpec('labelRow'), { min: 40, recommended: 48, compactContent: true });
});

test('淡墨压张口底色不合格', () => {
  const { readableOn } = require('./out2/theme/ContrastRules');
  assert.strictEqual(readableOn('inkFaint', 'strainWash'), false);
});

test('满墨压张口底色合格', () => {
  const { readableOn } = require('./out2/theme/ContrastRules');
  assert.strictEqual(readableOn('ink', 'strainWash'), true);
});

test('负荷色压张口底色不承载正文', () => {
  const { readableOn } = require('./out2/theme/ContrastRules');
  assert.strictEqual(readableOn('strain', 'strainWash'), false);
});

test('淡墨压页面底不承载正文', () => {
  const { readableOn } = require('./out2/theme/ContrastRules');
  assert.strictEqual(readableOn('inkFaint', 'page'), false);
});

test('inkQuiet 压页面底承载正文合格', () => {
  const { readableOn } = require('./out2/theme/ContrastRules');
  assert.strictEqual(readableOn('inkQuiet', 'page'), true);
});

test('描边压一级白底远低于正文下限', () => {
  const { contrastOf } = require('./out2/theme/ContrastRules');
  assert.ok(contrastOf('hairline', 'surface') < 2.0);
});

test('斜纹色不得用于承载含义的图标', () => {
  const { readableOn } = require('./out2/theme/ContrastRules');
  assert.strictEqual(readableOn('hatch', 'page'), false);
});

test('深色下满墨、负荷色、页面底与斜纹的判定成立', () => {
  const { readableOn, contrastOf } = require('./out2/theme/ContrastRules');
  assert.strictEqual(readableOn('ink', 'strainWash', true), true);
  assert.strictEqual(readableOn('strain', 'strainWash', true), false);
  assert.strictEqual(readableOn('inkFaint', 'page', true), false);
  assert.strictEqual(readableOn('hatch', 'page', true), false);
  assert.ok(contrastOf('hairline', 'surface', true) < 2.0);
});

test('减弱与静默都收起计数', () => {
  const { quietIndicators } = require('./out2/analysis/meta/Fatigue');
  assert.strictEqual(quietIndicators('reduced', false), true);
  assert.strictEqual(quietIndicators('silent', false), true);
  assert.strictEqual(quietIndicators('full', false), false);
});

test('无理由模式一律收起计数', () => {
  const { quietIndicators } = require('./out2/analysis/meta/Fatigue');
  assert.strictEqual(quietIndicators('full', true), true);
});

test('只有静默停止追问', () => {
  const { asksQuestions } = require('./out2/analysis/meta/Fatigue');
  assert.strictEqual(asksQuestions('silent', false), false);
  assert.strictEqual(asksQuestions('full', false), true);
  assert.strictEqual(asksQuestions('reduced', false), true);
});

test('追问上限随强度降档', () => {
  const { promptCap } = require('./out2/analysis/meta/Density');
  assert.strictEqual(promptCap('full', false), 3);
  assert.strictEqual(promptCap('reduced', false), 1);
  assert.strictEqual(promptCap('silent', false), 0);
  assert.strictEqual(promptCap('full', true), 0);
});

test('疲惫门槛越界夹紧与百分比步进', () => {
  const { sanitizeThresholds, defaultThresholds } = require('./out2/analysis/meta/Fatigue');
  assert.deepStrictEqual(
    sanitizeThresholds({ minCycles: 0, internalCommandShare: 3, alertDays: 9, reduceAt: 0 }),
    { minCycles: 1, internalCommandShare: 1, alertDays: 7, reduceAt: 1 });
  assert.deepStrictEqual(
    sanitizeThresholds({
      minCycles: Number.NaN, internalCommandShare: Number.NaN,
      alertDays: Number.NaN, reduceAt: Number.NaN
    }),
    defaultThresholds());
  assert.strictEqual(
    sanitizeThresholds(Object.assign(defaultThresholds(), { internalCommandShare: 0.47 })).internalCommandShare,
    0.45);
  assert.deepStrictEqual(sanitizeThresholds(defaultThresholds()), defaultThresholds());
});

test('三档渲染块数严格递减', () => {
  const { renderDensity } = require('./out2/analysis/meta/Density');
  const blocks = (level) => Object.values(renderDensity(level, false)).filter(Boolean).length;
  assert.ok(blocks('full') > blocks('reduced'));
  assert.ok(blocks('reduced') > blocks('silent'));
  // No-reason mode never adds a block on top of its level.
  const noReason = Object.values(renderDensity('full', true)).filter(Boolean).length;
  assert.ok(noReason < blocks('full'));
});

test('越线与到期在三档都渲染', () => {
  const { renderDensity } = require('./out2/analysis/meta/Density');
  for (const level of ['full', 'reduced', 'silent']) {
    const density = renderDensity(level, false);
    assert.strictEqual(density.bodyAlert, true, level);
    assert.strictEqual(density.gateDue, true, level);
  }
});

test('身体警报逐条来自观察提示', () => {
  const { bodyAlertMessages } = require('./out2/status/BodyAlert');
  assert.deepStrictEqual(
    bodyAlertMessages({ latest: { flags: [{ code: 'a', message: '连续睡眠不足' }] } }),
    ['连续睡眠不足']);
});

test('三档都渲染身体警报', () => {
  const { renderDensity } = require('./out2/analysis/meta/Density');
  assert.strictEqual(renderDensity('full', false).bodyAlert, true);
  assert.strictEqual(renderDensity('reduced', false).bodyAlert, true);
  assert.strictEqual(renderDensity('silent', false).bodyAlert, true);
});

test('恢复条件在三档都渲染', () => {
  const { renderDensity } = require('./out2/analysis/meta/Density');
  for (const level of ['full', 'reduced', 'silent']) {
    assert.strictEqual(renderDensity(level, false).monitorRecover, true, level);
  }
});

test('只有减弱档渲染剪刀差入口', () => {
  const { renderDensity } = require('./out2/analysis/meta/Density');
  assert.strictEqual(renderDensity('reduced', false).scissorsEntry, true);
  assert.strictEqual(renderDensity('full', false).scissorsEntry, false);
  assert.strictEqual(renderDensity('silent', false).scissorsEntry, false);
});

test('流向四段来自已记录承担次数', () => {
  const { bearingSegments } = require('./out2/analysis/cost/CostLedger');
  assert.deepStrictEqual(
    bearingSegments({ me: 3, other: 1, both: 2, unclear: 1, imbalance: 0.5 }),
    [3, 1, 2, 1]);
});

test('未标注与共同承担单列', () => {
  const { bearerFlow } = require('./out2/analysis/cost/CostLedger');
  const cost = (bearer) => {
    return {
      dimension: 'time', magnitude: 1, bearer: bearer, reversibility: 'recoverable', bearable: true
    };
  };
  const result = bearerFlow([cost('unclear'), cost('both'), cost('me')], 1000);
  assert.strictEqual(result.value.me, 1);
  assert.strictEqual(result.value.other, 0);
  assert.strictEqual(result.value.both, 1);
  assert.strictEqual(result.value.unclear, 1);
  assert.strictEqual(result.excluded, 2);
});

test('只有完整档渲染流向', () => {
  const { renderDensity } = require('./out2/analysis/meta/Density');
  assert.strictEqual(renderDensity('full', false).bearing, true);
  assert.strictEqual(renderDensity('reduced', false).bearing, false);
  assert.strictEqual(renderDensity('silent', false).bearing, false);
});

test('只有减弱档渲染流向入口', () => {
  const { renderDensity } = require('./out2/analysis/meta/Density');
  assert.strictEqual(renderDensity('reduced', false).bearingEntry, true);
  assert.strictEqual(renderDensity('full', false).bearingEntry, false);
  assert.strictEqual(renderDensity('silent', false).bearingEntry, false);
});

test('承担计数文案区分已标与未标', () => {
  const { bearingCountText } = require('./out2/analysis/cost/CostLedger');
  assert.strictEqual(
    bearingCountText({ me: 2, other: 0, both: 1, unclear: 1, imbalance: 1 }),
    '已标承担 2 条；2 条共同或未明另列');
});

test('只有完整档渲染承担计数', () => {
  const { renderDensity } = require('./out2/analysis/meta/Density');
  assert.strictEqual(renderDensity('full', false).bearingCount, true);
  assert.strictEqual(renderDensity('reduced', false).bearingCount, false);
  assert.strictEqual(renderDensity('silent', false).bearingCount, false);
});

test('切回完整清掉无理由模式', () => {
  const { monitorAfterSelect } = require('./out2/analysis/meta/MonitorLevels');
  assert.deepStrictEqual(monitorAfterSelect('full'), { monitorLevel: 'full', noReasonMode: false });
});

test('切到减弱也清掉无理由模式', () => {
  const { monitorAfterSelect } = require('./out2/analysis/meta/MonitorLevels');
  assert.deepStrictEqual(monitorAfterSelect('reduced'), { monitorLevel: 'reduced', noReasonMode: false });
});

test('三档都渲染恢复条件', () => {
  const { renderDensity } = require('./out2/analysis/meta/Density');
  for (const level of ['full', 'reduced', 'silent']) {
    assert.strictEqual(renderDensity(level, false).monitorRecover, true, level);
  }
});

test('深色淡墨取值与冻结计划一致', () => {
  const { mixHex } = require('./out2/theme/Contrast');
  assert.strictEqual(mixHex('#E8EAED', '#101010', 0.37), '#98999B');
});

test('深色淡墨压张口底色达到正文下限', () => {
  const { contrastRatio } = require('./out2/theme/Contrast');
  assert.ok(contrastRatio('#98999B', '#322724') >= 5.0);
});

test('深色淡墨压记录面达到正文下限', () => {
  const { contrastRatio } = require('./out2/theme/Contrast');
  assert.ok(contrastRatio('#98999B', '#1A1A1A') >= 5.0);
});

test('深色淡墨压页面底达到正文下限', () => {
  const { contrastRatio } = require('./out2/theme/Contrast');
  assert.ok(contrastRatio('#98999B', '#101010') >= 5.0);
});

test('浅色禁用组合保持不合格', () => {
  const { contrastRatio } = require('./out2/theme/Contrast');
  assert.ok(contrastRatio('#63707F', '#F4E8E6') < 4.5);
});

test('计数文案带总数', () => {
  const { traceCountText } = require('./out2/analysis/note/TraceCount');
  assert.strictEqual(traceCountText(3), '共 3 条痕迹');
});

test('只有完整档渲染痕迹计数', () => {
  const { renderDensity } = require('./out2/analysis/meta/Density');
  assert.strictEqual(renderDensity('full', false).traceCount, true);
  assert.strictEqual(renderDensity('reduced', false).traceCount, false);
  assert.strictEqual(renderDensity('silent', false).traceCount, false);
});

test('只取最早可结论且未结论的门', () => {
  const { dueGate } = require('./out2/analysis/time/GateDue');
  const gate = (id, earliest, status) => {
    return {
      id: id, question: `问题${id}`, askedAt: 0, earliestConclusionAt: earliest,
      conclusion: '', concludedAt: 0, modelId: '', status: status, level: 'local_only'
    };
  };
  const now = 1000;
  const gates = [
    gate('a', now - 10, 'outside'),
    gate('b', now - 100, 'outside'),
    gate('c', now - 200, 'answered'),
    gate('d', now + 100, 'outside')
  ];
  assert.strictEqual(dueGate(gates, now).id, 'b');
});

test('无到期门返回空', () => {
  const { dueGate } = require('./out2/analysis/time/GateDue');
  const gate = {
    id: 'a', question: '问题', askedAt: 0, earliestConclusionAt: 1001,
    conclusion: '', concludedAt: 0, modelId: '', status: 'outside', level: 'local_only'
  };
  assert.strictEqual(dueGate([gate], 1000), null);
});

test('三档都渲染到期刻字', () => {
  const { renderDensity } = require('./out2/analysis/meta/Density');
  for (const level of ['full', 'reduced', 'silent']) {
    assert.strictEqual(renderDensity(level, false).gateDue, true, level);
  }
});

test('只有完整档渲染校准图', () => {
  const { renderDensity } = require('./out2/analysis/meta/Density');
  assert.strictEqual(renderDensity('full', false).calibrationChart, true);
  assert.strictEqual(renderDensity('reduced', false).calibrationChart, false);
  assert.strictEqual(renderDensity('silent', false).calibrationChart, false);
});

test('省察侧实例使用指定节点', () => {
  const { reviewCalibrationNodeId } = require('./out2/analysis/meta/CalibrationNode');
  assert.strictEqual(reviewCalibrationNodeId(), 'review.calibration.chart');
});

test('无理由入口同时切静默', () => {
  const { noReasonTransition } = require('./out2/analysis/meta/MonitorLevels');
  assert.deepStrictEqual(noReasonTransition(), { noReasonMode: true, monitorLevel: 'silent' });
});

test('三档都渲染无理由入口', () => {
  const { renderDensity } = require('./out2/analysis/meta/Density');
  for (const level of ['full', 'reduced', 'silent']) {
    assert.strictEqual(renderDensity(level, false).noReasonEntry, true, level);
  }
});

test('静默档未定面降到正文字号', () => {
  const { heldFontKey } = require('./out2/analysis/meta/Density');
  assert.strictEqual(heldFontKey('silent'), 'body');
  assert.strictEqual(heldFontKey('full'), 'subtitle');
  assert.strictEqual(heldFontKey('reduced'), 'subtitle');
});

test('文字标签在三档都保留', () => {
  const { renderDensity } = require('./out2/analysis/meta/Density');
  for (const level of ['full', 'reduced', 'silent']) {
    assert.strictEqual(renderDensity(level, false).claimLabel, true, level);
  }
});

test('月份轴标签不再被截断', () => {
  const chart = fs.readFileSync('entry/src/main/ets/components/charts/SimpleLineChart.ets', 'utf8');
  const view = fs.readFileSync('entry/src/main/ets/views/AnalyticsView.ets', 'utf8');
  assert.ok(chart.includes("axisLabelMode: string = 'full'"));
  assert.ok(chart.includes('Text(this.axisText(point))'));
  assert.ok((view.match(/axisLabelMode: 'month'/g) || []).length >= 2);
  assert.ok(view.includes('this.remoteMonthRange()'));
  assert.ok(view.includes('this.localMonthRange(report)'));
});

test('判断详情接入强度尺与范围选择', () => {
  const page = fs.readFileSync('entry/src/main/ets/pages/PredictionDetailPage.ets', 'utf8');
  const info = fs.readFileSync('entry/src/main/ets/pages/PredictionInfoPage.ets', 'utf8');
  const meter = fs.readFileSync('entry/src/main/ets/components/StrengthMeter.ets', 'utf8');
  const service = fs.readFileSync('entry/src/main/ets/prediction/PredictionService.ts', 'utf8');
  assert.ok(page.includes('this.claimBlock()'));
  assert.ok(page.includes('StrengthMeter({'));
  assert.ok(info.includes('ForEach(CLAIM_SCOPES'));
  assert.ok(page.includes('service.strength(detail.id, this.claimScope)'));
  assert.ok(info.includes('saveClaimReach'));
  assert.ok(meter.includes('downgradeReason') || meter.includes('reasonHint'));
  assert.ok(meter.includes('这个强度不能说明什么'));
  assert.ok(service.includes("queryByTarget('prediction', id)"));
  assert.ok(service.includes("deleteByTarget('prediction', id)"));
  assert.ok(service.includes('observedSpanDays'));
});

test('自我模型成为第七类证据来源并可录入', () => {
  const model = fs.readFileSync('entry/src/main/ets/model/EvidenceItem.ts', 'utf8');
  const klass = fs.readFileSync('entry/src/main/ets/model/EvidenceClass.ts', 'utf8');
  const lang = fs.readFileSync('entry/src/main/ets/theme/EvidenceLanguage.ets', 'utf8');
  const editor = fs.readFileSync('entry/src/main/ets/components/EvidenceEditor.ets', 'utf8');
  const page = fs.readFileSync('entry/src/main/ets/pages/PredictionInfoPage.ets', 'utf8');
  assert.ok(model.includes("'self_model'"));
  assert.ok(klass.includes("if (source === 'self_model')"));
  assert.ok(lang.includes("case 'self_model':"));
  assert.ok(editor.includes("'public', 'self_model'"));
  assert.ok(editor.includes('this.onChange(next)'));
  assert.ok(page.includes('this.evidenceCard()'));
  assert.ok(page.includes('EvidenceEditor({'));
  assert.ok(page.includes('service.replaceEvidence'));
  assert.strictEqual(evidenceClassOf('self_model'), 'self_model');
  const capped = computeStrength(strengthInput('other_inner',
    [{ source: 'self_model', effect: 'supports' }]), 0);
  assert.strictEqual(capped.value.cap, STRENGTH_HINT);
});

test('覆盖日历本机与远端共用一个组件', () => {
  const view = fs.readFileSync('entry/src/main/ets/views/AnalyticsView.ets', 'utf8');
  const mapper = fs.readFileSync('entry/src/main/ets/analytics/LocalStatsMapper.ts', 'utf8');
  const calendar = fs.readFileSync('entry/src/main/ets/components/charts/YearCalendar.ets', 'utf8');
  assert.ok((view.match(/YearCalendar\(\{/g) || []).length >= 2);
  assert.ok(view.includes('this.localCoverageCard(this.report)'));
  assert.ok(fs.readFileSync('entry/src/main/ets/analytics/Coverage.ts', 'utf8')
    .includes('export function buildCoverage'));
  assert.ok(mapper.includes('buildCoverage(input.materials, now, 60)'));
  assert.ok(calendar.includes('accessibilityText(this.spoken(day))'));
  const { buildCoverage } = require('./out2/analytics/Coverage');
  const day = 86400000;
  const now = Date.UTC(2026, 10, 22);
  const rows = buildCoverage([
    { observedAt: now, level: 'local_only', deleted: false },
    { observedAt: now, level: 'local_only', deleted: false },
    { observedAt: now - day, level: 'sealed', deleted: false }
  ], now, 3);
  assert.strictEqual(rows.length, 3);
  assert.strictEqual(rows[2].count, 2);
  assert.strictEqual(rows[1].count, 0);
});

test('运行调度按深度广度开步并按复盘惯例分配预算', () => {
  const { stepsFor, defaultBudget, allocateBudget, planFor, adjustForBody,
    budgetExhausted, budgetRemaining } = require('./out2/analysis/run/Scheduler');
  assert.deepStrictEqual(stepsFor('surface', 'local'), [0, 5]);
  assert.deepStrictEqual(stepsFor('surface', 'full'), [0, 1, 5]);
  assert.deepStrictEqual(stepsFor('deep', 'local'), [0, 2, 3]);
  assert.deepStrictEqual(stepsFor('deep', 'full'), [0, 1, 2, 3, 4, 5]);
  assert.strictEqual(defaultBudget('surface', 'local'), 120);
  assert.strictEqual(defaultBudget('deep', 'full'), 1200);

  const full = planFor('deep', 'full');
  const sum = full.perStepSeconds.reduce((a, b) => a + b, 0);
  assert.strictEqual(sum, full.budgetSeconds);
  assert.strictEqual(full.perStepSeconds[0], 300);
  assert.strictEqual(full.perStepSeconds[5], 600);

  const empty = allocateBudget([], 600);
  assert.deepStrictEqual(empty, []);
  const zero = allocateBudget([0, 5], 0);
  assert.deepStrictEqual(zero, [0, 0]);

  const strained = adjustForBody(full, 'pause', false);
  assert.strictEqual(strained.depth, 'surface');
  assert.strictEqual(strained.budgetSeconds, 600);
  assert.strictEqual(strained.loweredByBody, true);
  const calm = adjustForBody(full, 'ok', false);
  assert.strictEqual(calm.depth, 'deep');
  assert.strictEqual(calm.loweredByBody, false);

  assert.strictEqual(budgetExhausted(120, 120), true);
  assert.strictEqual(budgetExhausted(10, 0), false);
  assert.strictEqual(budgetRemaining(0, 0), 1);
  assert.strictEqual(budgetRemaining(60, 120), 0.5);
  assert.strictEqual(budgetRemaining(999, 120), 0);
});

test('复盘接入运行条与计时终止', () => {
  const form = fs.readFileSync('entry/src/main/ets/components/ReviewForm.ets', 'utf8');
  const header = fs.readFileSync('entry/src/main/ets/components/RunHeader.ets', 'utf8');
  const page = fs.readFileSync('entry/src/main/ets/pages/ReviewPage.ets', 'utf8');
  assert.ok(form.includes('this.runHeader()'));
  assert.ok(form.includes('RunHeader({'));
  assert.ok(form.includes('setInterval'));
  assert.ok(form.includes('clearInterval(this.runTimer)'));
  assert.ok(form.includes('budgetExhausted(this.runElapsed'));
  assert.ok(form.includes('planFor('));
  assert.ok(header.includes('未设预算'));
  // 终止与舍弃从运行条移进标题栏「更多」；命令经 monitored 参数到达表单。
  assert.strictEqual(header.includes('够了'), false);
  assert.ok(page.includes("'review.menu.terminate'"));
  assert.ok(page.includes("'review.menu.discard'"));
  assert.ok(form.includes("@Monitor('command')"));
  assert.ok(form.includes("kind === 'terminate'"));
});

test('分步预算按实际预算划分且停留可累加', () => {
  const { allocateBudget, stepDwellSeconds, stepRemainingSeconds, planFor } =
    require('./out2/analysis/run/Scheduler');
  const sum = (values) => values.reduce((total, value) => total + value, 0);
  assert.strictEqual(sum(allocateBudget([0, 1, 2, 3, 4, 5], 300)), 300);
  assert.strictEqual(sum(allocateBudget([0, 5], 120)), 120);
  const deep = planFor('deep', 'full');
  assert.strictEqual(deep.perStepSeconds[0], 300);
  assert.strictEqual(deep.perStepSeconds[5], 600);

  const path = [
    { step: 0, enteredAt: 10, leftAt: 20 },
    { step: 1, enteredAt: 20, leftAt: 20 }
  ];
  assert.strictEqual(stepDwellSeconds(path, 0, 45), 10);
  assert.strictEqual(stepDwellSeconds(path, 1, 45), 25);
  assert.strictEqual(stepDwellSeconds([], 0, 100), 0);
  assert.strictEqual(stepRemainingSeconds(60, 90), 0);
  assert.strictEqual(stepRemainingSeconds(60, 30), 30);
});

test('运行记录保存舍弃与路径', () => {
  const schema = fs.readFileSync(SCHEMA_FILE, 'utf8');
  assert.ok(schema.includes('end_kind TEXT NOT NULL DEFAULT'));
  assert.ok(schema.includes('discard_reason TEXT NOT NULL'));
  assert.ok(schema.includes('elapsed_seconds INTEGER NOT NULL DEFAULT 0'));
  const { createRun, runEndText, toRunEndKind, pathDwellSeconds, pathOrder } = require('./out2/model/Run');
  const run = createRun('week', 1000);
  assert.strictEqual(run.endKind, 'saved');
  assert.strictEqual(run.level, 'local_only');
  assert.deepStrictEqual(run.path, []);
  assert.strictEqual(runEndText('discarded'), '舍弃');
  assert.strictEqual(toRunEndKind('nonsense'), 'saved');
  const path = [
    { step: 5, enteredAt: 0, leftAt: 30 },
    { step: 0, enteredAt: 30, leftAt: 90 },
    { step: 5, enteredAt: 90, leftAt: 120 }
  ];
  assert.strictEqual(pathDwellSeconds(path), 120);
  assert.deepStrictEqual(pathOrder(path), [5, 0]);
  const { parseRunPath, parseRunExtensions } = require('./out2/db/SafeJson');
  assert.deepStrictEqual(parseRunPath('not json'), []);
  assert.strictEqual(parseRunPath(JSON.stringify(path)).length, 3);
  assert.strictEqual(parseRunPath(JSON.stringify([{ step: 'x' }])).length, 0);
  assert.strictEqual(parseRunExtensions(JSON.stringify([{ atSecond: 120, reason: '还差一条证据' }])).length, 1);
  assert.strictEqual(parseRunExtensions(JSON.stringify([{ atSecond: 120 }])).length, 0);
});

// 省察行为底片 A0-pre：这四个纯函数的期望值取自 ReviewForm.ets 抽取前的字面逻辑，
// 抽取之后这批断言必须仍然全绿，这是「行为不变」的主判据。
test('元检查跳过写零秒与三条空答案', () => {
  const { metaOutcome } = require('./out2/analysis/run/RunOutcome');
  const t0 = 1000;
  assert.deepStrictEqual(metaOutcome(true, t0, t0 + 90000, ['a', 'b', 'c']),
    { metaSkipped: true, metaSeconds: 0, metaAnswers: ['', '', ''] });
});

test('元检查记下写实测秒数', () => {
  const { metaOutcome } = require('./out2/analysis/run/RunOutcome');
  const t0 = 1000;
  assert.deepStrictEqual(metaOutcome(false, t0, t0 + 90000, ['a', 'b', 'c']),
    { metaSkipped: false, metaSeconds: 90, metaAnswers: ['a', 'b', 'c'] });
});

test('元检查秒数不为负', () => {
  const { metaOutcome } = require('./out2/analysis/run/RunOutcome');
  const t0 = 1000;
  assert.strictEqual(metaOutcome(false, t0, t0 - 5000, []).metaSeconds, 0);
});

test('空理由追加被拒绝且扩展不变', () => {
  const { runExtensionFor } = require('./out2/analysis/run/RunOutcome');
  const result = runExtensionFor([], 120, '   ');
  assert.strictEqual(result.accepted, false);
  assert.deepStrictEqual(result.extensions, []);
  assert.strictEqual(result.notice, '追加要写一句理由');
});

test('有理由追加推入一项', () => {
  const { runExtensionFor } = require('./out2/analysis/run/RunOutcome');
  const result = runExtensionFor([], 120, '再想五分钟');
  assert.strictEqual(result.accepted, true);
  assert.deepStrictEqual(result.extensions, [{ atSecond: 120, reason: '再想五分钟' }]);
});

test('六区全空且无材料时拒绝保存', () => {
  const { saveGate } = require('./out2/review/ReviewSaveGate');
  const { emptyReviewPayload } = require('./out2/model/ReviewPayload');
  const result = saveGate(emptyReviewPayload(), []);
  assert.strictEqual(result.allowed, false);
  assert.strictEqual(result.reason, '先写一句现场，或引用一条材料');
});

test('只有材料也能保存', () => {
  const { saveGate } = require('./out2/review/ReviewSaveGate');
  const { emptyReviewPayload } = require('./out2/model/ReviewPayload');
  assert.strictEqual(saveGate(emptyReviewPayload(), ['m1']).allowed, true);
});

// A0: behavior coverage on the four extracted pure functions. Assertion names and expected
// values are copied from the frozen contract, contracts-01.md clause 5, table "A0".
//
// Criterion E of contracts-02.md: the exit the author took and the reason the clock stopped
// together decide which of the four RunEndKind values the run writes, so an exhausted budget
// and a voluntary stop are distinguishable in the record.
// An extension writes no Run record, and that is correct: it lengthens the same run and only
// pushes { atSecond, reason } onto runExtensions. Of the three exits at the end of a budget,
// only saving what exists and discarding write a Run.

test('自愿保存写 saved', () => {
  const { runOutcomeFor, endKindFor } = require('./out2/analysis/run/RunOutcome');
  const path = [
    { step: 0, enteredAt: 0, leftAt: 60 },
    { step: 5, enteredAt: 60, leftAt: 120 }
  ];
  const run = runOutcomeFor('saved', 'r1', '', 120, path, [], 'decided', 'solo');
  assert.strictEqual(run.endKind, 'saved');
  assert.strictEqual(run.reviewId, 'r1');
  assert.strictEqual(endKindFor('save', 'none'), 'saved');
});

test('舍弃写 discarded 并带原因', () => {
  const { runOutcomeFor } = require('./out2/analysis/run/RunOutcome');
  const path = [
    { step: 0, enteredAt: 0, leftAt: 60 },
    { step: 5, enteredAt: 60, leftAt: 120 }
  ];
  const run = runOutcomeFor('discarded', '', '想不清楚', 120, path, [], 'stop_analysis', 'solo');
  assert.strictEqual(run.endKind, 'discarded');
  assert.strictEqual(run.discardReason, '想不清楚');
  assert.strictEqual(run.reviewId, '');
});

test('预算耗尽后保存写 terminated', () => {
  const { endKindFor } = require('./out2/analysis/run/RunOutcome');
  assert.strictEqual(endKindFor('save', 'budget'), 'terminated');
});

test('暂停后保存写 paused', () => {
  const { endKindFor } = require('./out2/analysis/run/RunOutcome');
  assert.strictEqual(endKindFor('save', 'pause'), 'paused');
});

test('舍弃一律写 discarded', () => {
  const { endKindFor } = require('./out2/analysis/run/RunOutcome');
  assert.strictEqual(endKindFor('discard', 'none'), 'discarded');
  assert.strictEqual(endKindFor('discard', 'budget'), 'discarded');
  assert.strictEqual(endKindFor('discard', 'pause'), 'discarded');
});

test('追加不产生结束方式', () => {
  const { endKindFor } = require('./out2/analysis/run/RunOutcome');
  assert.strictEqual(endKindFor('extend', 'budget'), null);
});

test('返回值都在既有四个取值之内', () => {
  const { endKindFor } = require('./out2/analysis/run/RunOutcome');
  const { RUN_END_KINDS } = require('./out2/model/Run');
  const exits = ['save', 'discard', 'extend'];
  const causes = ['none', 'budget', 'pause'];
  for (const exit of exits) {
    for (const cause of causes) {
      const kind = endKindFor(exit, cause);
      if (kind !== null) {
        assert.ok(RUN_END_KINDS.includes(kind), `${exit}/${cause} 给出 ${kind}`);
      }
    }
  }
});

test('terminated 透传到 Run', () => {
  const { runOutcomeFor } = require('./out2/analysis/run/RunOutcome');
  const run = runOutcomeFor('terminated', 'r1', '', 1200, [], [], 'decided', null);
  assert.strictEqual(run.endKind, 'terminated');
});

test('paused 透传到 Run', () => {
  const { runOutcomeFor } = require('./out2/analysis/run/RunOutcome');
  const run = runOutcomeFor('paused', 'r1', '', 300, [], [], 'no_action', null);
  assert.strictEqual(run.endKind, 'paused');
});

test('追加只增加一条扩展', () => {
  const { runExtensionFor } = require('./out2/analysis/run/RunOutcome');
  const result = runExtensionFor([], 1200, '再想五分钟');
  assert.strictEqual(result.extensions.length, 1);
  assert.deepStrictEqual(result.extensions, [{ atSecond: 1200, reason: '再想五分钟' }]);
  // No Run comes back: the outcome carries only the extension list, the verdict and a notice.
  assert.deepStrictEqual(Object.keys(result).sort(), ['accepted', 'extensions', 'notice']);
});

test('草稿序列化经真实解析函数往返一致', () => {
  const { emptyReviewPayload } = require('./out2/model/ReviewPayload');
  const { parseReviewPayload } = require('./out2/db/SafeJson');
  const p = emptyReviewPayload();
  p.scene = '周一的会上他没有回话';
  p.model = '我以为他在忙';
  p.relation = '主要矛盾是我在等一个回话';
  p.evidence = '他者说他当天在开会';
  p.cost = '认知上耗掉一个晚上';
  p.revision = '把预测改成两天内给回话';
  p.materialIds = ['mt_1', 'mt_2', 'mt_3'];
  p.evidenceDrafts = [
    { sourceType: 'other_person', note: '他当天在开会', effect: 'challenges' },
    { sourceType: 'time', note: '三天后仍然没有回话', effect: 'supports' }
  ];
  p.costDrafts = [{ dimension: 'cognition', text: '想了一个晚上', bearable: false }];
  p.anchorCitations = [
    {
      anchorId: 'an_1',
      reason: '当天记下的一句',
      supports: '支持我在等待',
      limits: '排除当面冲突',
      notApplicable: '不适用工作场合'
    },
    {
      anchorId: 'an_2',
      reason: '上周的一次回话',
      supports: '支持他会回话',
      limits: '排除长期沉默',
      notApplicable: '不适用陌生人'
    }
  ];
  // parseReviewPayload always emits every optional key. Declare the absent ones so both sides
  // carry the same key set: JSON.stringify drops keys whose value is undefined.
  p.decisionDraft = undefined;
  p.motivation = undefined;
  p.depth = undefined;
  p.timeBudget = undefined;
  p.standing = undefined;
  p.claimDraft = undefined;
  p.precision = undefined;
  assert.deepStrictEqual(parseReviewPayload(JSON.stringify(p)), p);
});

test('只有现场也能保存', () => {
  const { saveGate } = require('./out2/review/ReviewSaveGate');
  const { emptyReviewPayload } = require('./out2/model/ReviewPayload');
  const payload = Object.assign({}, emptyReviewPayload(), { scene: '只写了现场' });
  assert.strictEqual(saveGate(payload, []).allowed, true);
});

// EXPECTED RED. The judgment is right and the code is wrong; do not change these expected
// values to make it pass. Blueprint 5.3 and the frozen flow.md section 3 make the scene zone
// the lower bound for saving a review. Today hasAnyZone (model/ReviewPayload.ts:123) accepts
// text in any one of the six zones, so saveGate lets a model-only review through and the
// history gains a review with no scene. A later batch turns this green by fixing saveGate.
// Registered in contracts-01.md clause 5 and in the workflow spec, "允许预期红".
test('缺现场时拒绝保存并给理由', () => {
  const { saveGate } = require('./out2/review/ReviewSaveGate');
  const { emptyReviewPayload } = require('./out2/model/ReviewPayload');
  const payload = Object.assign({}, emptyReviewPayload(), { model: '我以为他在忙' });
  const result = saveGate(payload, []);
  assert.strictEqual(result.allowed, false);
  assert.ok(result.reason.includes('现场'));
});

// Only the step-number to zone-name correspondence lives here. The four stepsFor groups and
// the pathOrder fold-back ordering already have equivalent assertions above.
test('路径步号与六区顺序一致', () => {
  const { STEP_SCENE, STEP_RELATION, STEP_MODEL, STEP_EVIDENCE, STEP_COST, STEP_REGULATION } =
    require('./out2/analysis/run/Scheduler');
  assert.deepStrictEqual(
    [STEP_SCENE, STEP_RELATION, STEP_MODEL, STEP_EVIDENCE, STEP_COST, STEP_REGULATION],
    [0, 1, 2, 3, 4, 5]);
  const zoneName = {};
  zoneName[STEP_SCENE] = '现场';
  zoneName[STEP_RELATION] = '关系';
  zoneName[STEP_MODEL] = '模型';
  zoneName[STEP_EVIDENCE] = '证据';
  zoneName[STEP_COST] = '代价';
  zoneName[STEP_REGULATION] = '调节';
  assert.deepStrictEqual([0, 1, 2, 3, 4, 5].map((step) => zoneName[step]),
    ['现场', '关系', '模型', '证据', '代价', '调节']);
});

// contracts-05 五三：路径只由显式动作产生，判定值照抄冻结契约表格。
test('起手只记第一步', () => {
  const result = reduceRunPath([], { kind: 'start', step: 0, atSecond: 0, openSteps: [0, 1, 5] });
  assert.deepStrictEqual(result.path, [{ step: 0, enteredAt: 0, leftAt: 0 }]);
});

test('起手只对空路径生效', () => {
  const base = [{ step: 0, enteredAt: 0, leftAt: 0 }];
  const result = reduceRunPath(base, { kind: 'start', step: 5, atSecond: 10, openSteps: [0, 1, 5] });
  assert.deepStrictEqual(result.path, base);
});

test('显式切步关前开新', () => {
  const result = reduceRunPath([{ step: 0, enteredAt: 0, leftAt: 0 }],
    { kind: 'select', step: 2, atSecond: 30, openSteps: [0, 1, 2, 5] });
  assert.deepStrictEqual(result.path,
    [{ step: 0, enteredAt: 0, leftAt: 30 }, { step: 2, enteredAt: 30, leftAt: 30 }]);
});

test('连续点同一步不重复', () => {
  const first = reduceRunPath([{ step: 0, enteredAt: 0, leftAt: 0 }],
    { kind: 'select', step: 2, atSecond: 30, openSteps: [0, 1, 2, 5] });
  const again = reduceRunPath(first.path, { kind: 'select', step: 2, atSecond: 45, openSteps: [0, 1, 2, 5] });
  assert.strictEqual(again.path.length, first.path.length);
});

test('折返产生新访问', () => {
  const start = reduceRunPath([], { kind: 'start', step: 0, atSecond: 0, openSteps: [0, 1, 2, 5] });
  const to2 = reduceRunPath(start.path, { kind: 'select', step: 2, atSecond: 30, openSteps: [0, 1, 2, 5] });
  const back0 = reduceRunPath(to2.path, { kind: 'select', step: 0, atSecond: 60, openSteps: [0, 1, 2, 5] });
  assert.strictEqual(back0.path.length, 3);
});

test('关闭的步被拒绝', () => {
  const base = [{ step: 0, enteredAt: 0, leftAt: 0 }];
  const result = reduceRunPath(base, { kind: 'select', step: 2, atSecond: 10, openSteps: [0, 5] });
  assert.deepStrictEqual(result.path, base);
  assert.strictEqual(result.activeStep, 0);
});

test('校正只改界面不改路径', () => {
  const result = reduceRunPath([{ step: 0, enteredAt: 0, leftAt: 0 }],
    { kind: 'reveal', step: 5, atSecond: 10, openSteps: [0, 1, 5] });
  assert.strictEqual(result.activeStep, 5);
  assert.strictEqual(result.path.length, 1);
});

test('滚动不在事件类型里', () => {
  assert.deepStrictEqual(RUN_PATH_KINDS, ['start', 'select', 'reveal']);
});

test('关闭运行把最后一步的离开时间写成已投入秒数', () => {
  const closed = closeRunPath([{ step: 0, enteredAt: 0, leftAt: 0 }, { step: 5, enteredAt: 30, leftAt: 30 }], 120);
  assert.strictEqual(closed[closed.length - 1].leftAt, 120);
  assert.deepStrictEqual(closeRunPath([], 120), []);
});

// contracts-05 五一：步号格与三键的开放步判定，判定值照抄冻结契约表格。
test('下一步越过未填区', () => {
  assert.strictEqual(nextOpenStep([0, 1, 5], 1), 5);
});

test('最后一个开放步没有下一步', () => {
  assert.strictEqual(nextOpenStep([0, 1, 5], 5), null);
});

test('上一步回到上一开放步', () => {
  assert.strictEqual(previousOpenStep([0, 1, 5], 5), 1);
  assert.strictEqual(previousOpenStep([0, 1, 5], 0), null);
});

test('关闭的步不可作为目标', () => {
  assert.strictEqual(isOpenStep([0, 5], 2), false);
  assert.strictEqual(isOpenStep([0, 5], 5), true);
});

// contracts-05 五二：半模态一次只开一个，判定值照抄冻结契约表格。
test('半模态一次只开一个', () => {
  assert.strictEqual(nextSheet(null, 'evidence'), 'evidence');
  assert.strictEqual(nextSheet('evidence', 'cost'), 'cost');
  assert.strictEqual(nextSheet('cost', null), null);
});

test('终止三出口与路径记录已接线', () => {
  const form = fs.readFileSync('entry/src/main/ets/components/ReviewForm.ets', 'utf8');
  assert.ok(form.includes('this.terminatePanel()'));
  assert.ok(form.includes("id('review_run_save')"));
  assert.ok(form.includes("id('review_run_discard')"));
  assert.ok(form.includes("id('review_run_extend')"));
  assert.ok(form.includes('this.discardRun()'));
  assert.ok(form.includes('this.extendRun()'));
  assert.ok(fs.readFileSync('entry/src/main/ets/analysis/run/RunOutcome.ts', 'utf8')
    .includes('追加要写一句理由'));
  assert.ok(form.includes('舍弃不是失败'));
  assert.ok(form.includes('this.closedPath()'));
  assert.ok(form.includes("this.recordRun('save', savedId, '')"));
  assert.ok(form.includes("this.recordRun('discard', '', this.endReason.trim())"));
  assert.ok(form.includes('RunService.open(hostContext)'));
});

test('完成页展示路径回放', () => {
  const form = fs.readFileSync('entry/src/main/ets/components/ReviewForm.ets', 'utf8');
  const replay = fs.readFileSync('entry/src/main/ets/components/RunPathReplay.ets', 'utf8');
  assert.ok(form.includes('RunPathReplay({'));
  assert.ok(form.includes('this.lastRun = run'));
  assert.ok(replay.includes('pathOrder(this.path)'));
  assert.ok(replay.includes('路径只记录这次怎么走的，不评价哪条路线更好'));
  assert.ok(replay.includes('追加 ${this.extensions.length} 次'));
});

test('主色按钮文字在深浅两态都达到官方对比度', () => {
  const { contrastRatio, MIN_BODY_CONTRAST } = require('./out2/theme/Contrast');
  const theme = fs.readFileSync('entry/src/main/ets/theme/AppTheme.ets', 'utf8');
  assert.ok(theme.includes("onPrimary: $r('sys.color.font_on_primary')"));
  assert.ok(theme.includes("onPrimaryDisabled: $r('sys.color.font_secondary')"));
  assert.ok(theme.includes("onDanger: $r('sys.color.font_on_primary')"));
  // 浅色主色承白字按正文标准；深色主色按官方大号按钮的三比一。
  assert.ok(contrastRatio('#FFFFFF', '#0A59F7') >= MIN_BODY_CONTRAST);
  assert.ok(contrastRatio('#FFFFFF', '#317AF7') >= 3);
  const form = fs.readFileSync('entry/src/main/ets/components/ReviewForm.ets', 'utf8');
  const bar = fs.readFileSync('entry/src/main/ets/components/NoteSaveBar.ets', 'utf8');
  const quick = fs.readFileSync('entry/src/main/ets/components/QuickCaptureBar.ets', 'utf8');
  assert.ok(form.includes('fontColor(OfficialTokens.color.onBrand)'));
  assert.ok(form.includes('.opacity(this.saveAllowed() && !this.isSaving ? 1 : 0.4)'));
  assert.ok(bar.includes('backgroundColor(OfficialTokens.color.brand)'));
  assert.ok(bar.includes('.opacity(this.saving ? 0.4 : 1)'));
  assert.ok(quick.includes('.type(ButtonType.Capsule)'));
  assert.ok(quick.includes('.backgroundColor(OfficialTokens.color.brand)'));
  assert.ok(quick.includes('.fontColor(OfficialTokens.color.onBrand)'));
  assert.ok(quick.includes('.opacity(this.canSave() ? 1 : 0.4)'));
});

test('主色与危险色上的文字全量走语义色', () => {
  const { contrastRatio, MIN_BODY_CONTRAST } = require('./out2/theme/Contrast');
  const files = [];
  const walk = (dir) => {
    for (const name of fs.readdirSync(dir)) {
      const full = `${dir}/${name}`;
      if (fs.statSync(full).isDirectory()) {
        walk(full);
      } else if (name.endsWith('.ets')) {
        files.push(full);
      }
    }
  };
  walk('entry/src/main/ets');
  const offenders = files.filter((file) => fs.readFileSync(file, 'utf8').includes('Color.White'));
  assert.deepStrictEqual(offenders, [], '仍有硬编码白字');
  // 品牌与警示底上的文字对比度按官方两档。
  assert.ok(contrastRatio('#FFFFFF', '#0A59F7') >= MIN_BODY_CONTRAST);
  assert.ok(contrastRatio('#FFFFFF', '#E84026') >= 3);
  assert.ok(contrastRatio('#99FFFFFF', '#191A1C') >= MIN_BODY_CONTRAST);
  const anchor = fs.readFileSync('entry/src/main/ets/pages/AnchorPage.ets', 'utf8');
  assert.ok(anchor.includes('this.isRetiring ? AppTheme.color.onPrimaryDisabled : AppTheme.color.onDanger'));
});

test('规定性否定五步门按结构判定', () => {
  const { checkNegation, revisionStatusLabel, modelScopeOf,
    failureTargetText, repositionText, coverageStateText } = require('./out2/analysis/model/Negation');
  const empty = {
    target: '', sources: [], sourceNote: '', preserved: [],
    keptCases: [], failingCase: '', coverage: []
  };
  const none = checkNegation(empty);
  assert.strictEqual(none.passes, false);
  assert.deepStrictEqual(none.missingSteps, [1, 2, 3, 4, 5]);
  assert.ok(revisionStatusLabel(none).includes('草稿修订'));

  const full = {
    target: 'one_premise',
    sources: ['other_response'],
    sourceNote: '对方明确说了不同的理解',
    preserved: [{ variableKey: 'v1', reposition: 'narrow' }],
    keptCases: ['c1'],
    failingCase: 'c2',
    coverage: [{ claimId: 'c1', state: 'still', note: '' }]
  };
  const pass = checkNegation(full);
  assert.strictEqual(pass.passes, true);
  assert.deepStrictEqual(pass.missingSteps, []);
  assert.strictEqual(revisionStatusLabel(pass), '可生成新版本');

  const unplaced = checkNegation(Object.assign({}, full, {
    preserved: [{ variableKey: 'v1', reposition: '' }]
  }));
  assert.deepStrictEqual(unplaced.missingSteps, [4]);

  const noCase = checkNegation(Object.assign({}, full, { keptCases: ['  '] }));
  assert.deepStrictEqual(noCase.missingSteps, [5]);

  const noNote = checkNegation(Object.assign({}, full, { sourceNote: '  ' }));
  assert.deepStrictEqual(noNote.missingSteps, [2]);

  const regress = checkNegation(Object.assign({}, full, {
    coverage: [{ claimId: 'c3', state: 'no_longer', note: '' }]
  }));
  assert.deepStrictEqual(regress.regressions, ['c3']);
  const explained = checkNegation(Object.assign({}, full, {
    coverage: [{ claimId: 'c3', state: 'no_longer', note: '只在任务情境成立' }]
  }));
  assert.deepStrictEqual(explained.regressions, []);

  assert.strictEqual(failureTargetText('unbounded_use'), '无边界适用的主张');
  assert.strictEqual(repositionText('conditional'), '改为条件');
  assert.strictEqual(coverageStateText('narrowed'), '需限定');
  assert.strictEqual(modelScopeOf(['scene_fact', 'other_inner']), 'other_inner');
  assert.strictEqual(modelScopeOf([]), 'scene_fact');
});

test('模型版本按五步门决定是否为正式版本', () => {
  const schema = fs.readFileSync(SCHEMA_FILE, 'utf8');
  assert.ok(schema.includes('DB_TABLES.MODEL_VERSION'));
  assert.ok(schema.includes('failure_target TEXT NOT NULL'));
  assert.ok(schema.includes('kept_cases TEXT NOT NULL'));
  const { createModelVersion, hasModelBoundary, modelStatusText, toModelStatus } =
    require('./out2/model/ModelVersion');
  const model = createModelVersion('例：对方的评价体系', 1000);
  assert.strictEqual(model.version, 1);
  assert.strictEqual(model.rootId, model.id);
  assert.strictEqual(model.status, 'active');
  assert.strictEqual(hasModelBoundary(model), false);
  model.statement = '一段解释';
  model.falsification = '若对方主动回应则削弱';
  assert.strictEqual(hasModelBoundary(model), true);
  assert.strictEqual(modelStatusText('draft_revision'), '草稿修订');
  assert.strictEqual(toModelStatus('nonsense'), 'active');
  const { parseModelVariables, parsePreservedItems, parseCoverageItems } = require('./out2/db/SafeJson');
  assert.strictEqual(parseModelVariables('bad').length, 0);
  assert.strictEqual(parseModelVariables(JSON.stringify([{ key: 'v1', statement: 's' }])).length, 1);
  assert.strictEqual(parseModelVariables(JSON.stringify([{ key: 1 }])).length, 0);
  assert.strictEqual(parsePreservedItems(JSON.stringify([{ variableKey: 'v1', reposition: 'narrow' }])).length, 1);
  assert.strictEqual(parseCoverageItems(JSON.stringify([{ claimId: 'c1', state: 'still', note: '' }])).length, 1);
  assert.strictEqual(parseCoverageItems(JSON.stringify([{ claimId: 'c1' }])).length, 0);
  const service = fs.readFileSync('entry/src/main/ets/claim/ModelService.ts', 'utf8');
  assert.ok(service.includes("verdict.passes ? 'active' : 'draft_revision'"));
  assert.ok(service.includes('next.supersedes = previous.id'));
});

test('模型页与五步门已接入路由与入口', () => {
  const routes = fs.readFileSync('entry/src/main/ets/navigation/Routes.ts', 'utf8');
  const index = fs.readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  const placement = fs.readFileSync('entry/src/main/ets/navigation/EntryPlacement.ts', 'utf8');
  const page = fs.readFileSync('entry/src/main/ets/pages/ModelPage.ets', 'utf8');
  const gate = fs.readFileSync('entry/src/main/ets/components/NegationGate.ets', 'utf8');
  assert.ok(routes.includes("MODEL: 'model'"));
  assert.ok(index.includes('name === ROUTES.MODEL'));
  assert.ok(index.includes('ModelPage()'));
  assert.ok(placement.includes("id: 'drawer_model'"));
  assert.ok(page.includes('NegationGate({'));
  assert.ok(page.includes('service.revise(this.selected.id, next)'));
  assert.ok(page.includes('五步已齐，已生成新版本'));
  assert.ok(page.includes('已存为草稿修订，未生成版本号'));
  assert.ok(gate.includes('checkNegation(this.value)'));
  assert.ok(gate.includes('存在退步风险'));
  assert.ok(gate.includes('第 4 步「重新定位」'));
});

test('版本树与覆盖回归统计', () => {
  const { coverageSummary, edgeLabel, COVERAGE_CANNOT_SAY } = require('./out2/analysis/model/Negation');
  const empty = coverageSummary([], METRICS_NOW).value;
  assert.strictEqual(empty.still + empty.narrowed + empty.noLonger, 0);
  const mixedResult = coverageSummary([
    { claimId: 'a', state: 'still', note: '' },
    { claimId: 'b', state: 'narrowed', note: '只在任务情境' },
    { claimId: 'c', state: 'no_longer', note: '' },
    { claimId: 'd', state: 'no_longer', note: '已超出范围' }
  ], METRICS_NOW);
  const mixed = mixedResult.value;
  assert.strictEqual(mixed.still, 1);
  assert.strictEqual(mixed.narrowed, 1);
  assert.strictEqual(mixed.noLonger, 2);
  assert.strictEqual(mixed.unexplained, 1);
  assert.strictEqual(mixedResult.samples, 4);
  assert.strictEqual(mixedResult.computedAt, METRICS_NOW);
  assert.ok(mixedResult.cannotSay.length > 0);
  assert.ok(mixedResult.excludeReasons.some((line) => line.includes('未写限定说明')));
  assert.ok(COVERAGE_CANNOT_SAY.some((line) => line.includes('不自动判定新版本退步')));
  assert.strictEqual(edgeLabel([], true), '首次写下');
  assert.strictEqual(edgeLabel([], false), '未标失效来源');
  assert.strictEqual(edgeLabel(['other_response', 'time_factor'], false), '他者反应、时间因素');
  const page = fs.readFileSync('entry/src/main/ets/pages/ModelPage.ets', 'utf8');
  const tree = fs.readFileSync('entry/src/main/ets/components/charts/ModelVersionTree.ets', 'utf8');
  assert.ok(page.includes('ModelVersionTree({ versions: this.versions'));
  assert.ok(page.includes('now: this.treeNow'));
  assert.ok(page.includes('COVERAGE_CANNOT_SAY'));
  assert.ok(tree.includes('Canvas(this.context)'));
  assert.ok(tree.includes('coverageSummary(model.coverage, this.now).value'));
  assert.ok(page.includes('实心节点是正式版本，空心是草稿修订'));
});

test('校准三项分解与区间', () => {
  const { decompose, wilsonInterval, coverageWeight, rateWithInterval } =
    require('./out2/analysis/calibration/CalibrationStats');
  const bins = [
    { label: '低', predicted: 0.45, actual: 0.38, samples: 25 },
    { label: '中', predicted: 0.65, actual: 0.58, samples: 38 },
    { label: '高', predicted: 0.85, actual: 0.71, samples: 22 }
  ];
  const result = decompose(bins, 1000);
  assert.strictEqual(result.samples, 85);
  assert.strictEqual(result.computedAt, 1000);
  assert.ok(result.cannotSay.length > 0);
  const v = result.value;
  assert.ok(Math.abs(v.brier - (v.reliability - v.resolution + v.uncertainty)) < 1e-9);
  assert.ok(v.reliability > 0);
  assert.ok(v.resolution > 0);
  assert.ok(v.uncertainty > 0 && v.uncertainty <= 0.25);

  const empty = decompose([], 0);
  assert.strictEqual(empty.samples, 0);
  assert.ok(empty.cannotSay.length > 0);
  const withEmptyBin = decompose([{ label: 'x', predicted: 0.5, actual: 0.5, samples: 0 }], 0);
  assert.strictEqual(withEmptyBin.excluded, 1);
  assert.ok(withEmptyBin.excludeReasons.length > 0);

  const interval = wilsonInterval(8, 10);
  assert.strictEqual(Math.round(interval.low * 100), 49);
  assert.strictEqual(Math.round(interval.high * 100), 94);
  assert.ok(interval.center > 0.7 && interval.center < 0.75);
  const zero = wilsonInterval(0, 0);
  assert.strictEqual(zero.low, 0);
  assert.strictEqual(rateWithInterval(0, 0), '—（无样本）');
  assert.strictEqual(rateWithInterval(8, 10), '80%（区间 49%–94%，n=10）');

  assert.strictEqual(coverageWeight(0, 100), 0);
  assert.strictEqual(coverageWeight(50, 100), 0.5);
  assert.strictEqual(coverageWeight(200, 100), 1);
  assert.strictEqual(coverageWeight(10, 0), 0);
});

test('看板接入校准分解与区间', () => {
  const view = fs.readFileSync('entry/src/main/ets/views/AnalyticsView.ets', 'utf8');
  const mapper = fs.readFileSync('entry/src/main/ets/analytics/LocalStatsMapper.ts', 'utf8');
  const analyzer = fs.readFileSync('entry/src/main/ets/analysis/calibration/ThresholdCalibrationAnalyzer.ts', 'utf8');
  assert.ok(view.includes('this.decompositionCard(this.report)'));
  assert.ok(view.includes('decompose(this.calibrationBins(report)'));
  assert.ok(view.includes('rateWithInterval(hits, total)'));
  assert.ok(view.includes('可靠性（越低越好）'));
  assert.ok(view.includes('分辨率（越高越好）'));
  assert.ok(mapper.includes('row.meanPredicted = bucket.meanPredicted ?? mid / 100'));
  assert.ok(analyzer.includes('confidenceSums[index] += confidence'));
  assert.ok(analyzer.includes('bucket.meanPredicted = bucket.total > 0'));
});

test('页面底色与卡片底色分层', () => {
  const theme = fs.readFileSync('entry/src/main/ets/theme/AppTheme.ets', 'utf8');
  assert.ok(theme.includes("page: $r('sys.color.background_secondary')"));
  assert.ok(theme.includes("surface: $r('sys.color.comp_background_list_card')"));
  assert.strictEqual(theme.includes("page: $r('sys.color.background_primary')"), false);
});

test('分域校准与判断覆盖度', () => {
  const { ratesByScope, judgmentCoverage } = require('./out2/analysis/calibration/CalibrationStats');
  const rows = [
    { scope: 'my_model', confidence: 80, hit: true },
    { scope: 'my_model', confidence: 60, hit: false },
    { scope: 'other_inner', confidence: null, hit: true },
    { scope: 'other_inner', confidence: 90, hit: false }
  ];
  const result = ratesByScope(rows, 500);
  assert.strictEqual(result.samples, 4);
  assert.strictEqual(result.computedAt, 500);
  assert.ok(result.cannotSay.length > 0);
  assert.strictEqual(result.value.length, 2);
  const mine = result.value.find((d) => d.scope === 'my_model');
  const other = result.value.find((d) => d.scope === 'other_inner');
  assert.strictEqual(mine.total, 2);
  assert.strictEqual(mine.hits, 1);
  assert.strictEqual(mine.scored, 2);
  assert.ok(Math.abs(mine.brier - ((0.2 * 0.2 + 0.6 * 0.6) / 2)) < 1e-9);
  assert.strictEqual(other.total, 2);
  assert.strictEqual(other.scored, 1);
  assert.ok(Math.abs(other.brier - 0.81) < 1e-9);
  assert.ok(other.interval.high > other.interval.low);
  const empty = ratesByScope([], 0);
  assert.deepStrictEqual(empty.value, []);
  assert.ok(empty.cannotSay.length > 0);

  const day = 86400000;
  assert.strictEqual(judgmentCoverage(0, 0, 10 * day), 1);
  assert.strictEqual(judgmentCoverage(0, 8 * day, 10 * day), 0.2);
  assert.strictEqual(judgmentCoverage(0, 0, 0), 0);
  assert.strictEqual(judgmentCoverage(0, 20 * day, 10 * day), 0);
});

test('看板接入分域校准与持有覆盖度', () => {
  const view = fs.readFileSync('entry/src/main/ets/views/AnalyticsView.ets', 'utf8');
  const mapper = fs.readFileSync('entry/src/main/ets/analytics/LocalStatsMapper.ts', 'utf8');
  assert.ok(view.includes('this.domainCard(this.report)'));
  assert.ok(view.includes('report.domains'));
  assert.ok(view.includes('判断平均持有'));
  assert.ok(mapper.includes('ratesByScope(scopedOutcomes(analyzablePredictions), now).value'));
  assert.ok(mapper.includes('function meanHeldCoverage'));
  assert.ok(mapper.includes('judgmentCoverage(start, prediction.createdAt, due)'));
  assert.ok(mapper.includes("scope: prediction.claimScope ?? 'my_model'"));
});

test('底栏按手势条高度留出安全区', () => {
  const shell = fs.readFileSync('entry/src/main/ets/pages/WorkbenchShell.ets', 'utf8');
  assert.ok(shell.includes('window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR'));
  assert.ok(shell.includes('getWindowAvoidArea'));
  assert.ok(shell.includes('px2vp(area.bottomRect.top)'));
  assert.ok(shell.includes(".id('shell.bar')"));
  assert.ok(shell.includes('.height(this.bottomInset)'));
  assert.strictEqual(shell.includes('shell.runkey'), false);
});

test('矛盾决定度排序与主次识别命中率', () => {
  const { rankTensions, rankAccuracy, tooManyPrimary, primaryShare } =
    require('./out2/analysis/tension/Decisiveness');
  const day = 86400000;
  const now = 30 * day;
  const refs = [
    { tensionId: 'old', at: 0 },
    { tensionId: 'old', at: day },
    { tensionId: 'old', at: 2 * day },
    { tensionId: 'live', at: 29 * day }
  ];
  const rankedResult = rankTensions(refs, now, 14);
  const ranked = rankedResult.value;
  assert.strictEqual(ranked.length, 2);
  assert.strictEqual(ranked[0].tensionId, 'live');
  assert.strictEqual(ranked[1].refs, 3);
  assert.ok(ranked[0].decisiveness > ranked[1].decisiveness);
  assert.strictEqual(rankedResult.samples, refs.length);
  assert.strictEqual(rankedResult.computedAt, now);
  assert.ok(rankedResult.cannotSay.some((line) => line.includes('判定权在本人')));
  assert.deepStrictEqual(rankTensions([], now).value, []);
  assert.ok(rankTensions([], now).cannotSay.length > 0);
  const zeroHalf = rankTensions([{ tensionId: 'x', at: now }], now, 0).value;
  assert.strictEqual(zeroHalf[0].decisiveness, 1);

  const accuracy = rankAccuracy([
    { judgedPrimary: 'a', actualPrimary: 'a' },
    { judgedPrimary: 'b', actualPrimary: 'c' },
    { judgedPrimary: 'a', actualPrimary: 'a' }
  ]);
  assert.strictEqual(accuracy.hits, 2);
  assert.strictEqual(accuracy.total, 3);
  assert.ok(Math.abs(accuracy.rate - 2 / 3) < 1e-9);
  assert.deepStrictEqual(accuracy.missed, ['b']);
  const none = rankAccuracy([]);
  assert.strictEqual(none.rate, 0);
  assert.strictEqual(none.total, 0);

  assert.strictEqual(tooManyPrimary(2), false);
  assert.strictEqual(tooManyPrimary(3), true);
  assert.strictEqual(primaryShare(0), 0);
  assert.strictEqual(primaryShare(1), 1);
  assert.strictEqual(primaryShare(2), 0.5);
});

test('矛盾四张表与保留字规避', () => {
  const schema = fs.readFileSync(SCHEMA_FILE, 'utf8');
  const constants = fs.readFileSync('entry/src/main/ets/db/DbConstants.ts', 'utf8');
  assert.ok(schema.includes('DB_TABLES.TENSION'));
  assert.ok(schema.includes('DB_TABLES.TENSION_CONDITION'));
  assert.ok(schema.includes('DB_TABLES.TENSION_REVIEW'));
  assert.ok(schema.includes('DB_TABLES.TENSION_LINK'));
  assert.ok(schema.includes("tension_rank TEXT NOT NULL DEFAULT 'secondary'"));
  assert.strictEqual(schema.includes('    rank TEXT'), false);
  assert.ok(constants.includes("RANK: 'tension_rank'"));
  const { createTension, tensionLabel, tensionRankText, tensionNatureText, toTensionRank } =
    require('./out2/model/Tension');
  const tension = createTension('我的时间', '对方的期待', 1000);
  assert.strictEqual(tension.rank, 'secondary');
  assert.strictEqual(tension.nature, 'non_antagonistic');
  assert.strictEqual(tensionLabel(tension), '我的时间 ↔ 对方的期待');
  assert.strictEqual(tensionRankText('primary'), '主要');
  assert.strictEqual(tensionNatureText('antagonistic'), '对抗性');
  assert.strictEqual(toTensionRank('nonsense'), 'secondary');
  const service = fs.readFileSync('entry/src/main/ets/tension/TensionService.ts', 'utf8');
  assert.ok(service.includes('rankTensions(refs, now)'));
  assert.ok(service.includes('rankAccuracy(pairs)'));
  assert.ok(service.includes('judgedPrimary: row.tensionId'));
});

test('矛盾页接入路由与判定交互', () => {
  const routes = fs.readFileSync('entry/src/main/ets/navigation/Routes.ts', 'utf8');
  const index = fs.readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  const placement = fs.readFileSync('entry/src/main/ets/navigation/EntryPlacement.ts', 'utf8');
  const page = fs.readFileSync('entry/src/main/ets/pages/TensionPage.ets', 'utf8');
  assert.ok(routes.includes("TENSION: 'tension'"));
  assert.ok(index.includes('name === ROUTES.TENSION'));
  assert.ok(index.includes('TensionPage()'));
  assert.ok(placement.includes("id: 'drawer_tension'"));
  assert.ok(page.includes('当前起决定作用的是哪一条，由你判定'));
  assert.ok(page.includes('按决定度排序，判定权在你'));
  assert.ok(page.includes('把所有矛盾都当成主要矛盾，会让精力分散'));
  assert.ok(page.includes('service.judge(this.selected.id'));
  assert.ok(page.includes('service.review(this.selected.id'));
  assert.ok(page.includes('这条矛盾可能已转化'));
});

test('代价量纲与剪刀差', () => {
  const schema = fs.readFileSync(SCHEMA_FILE, 'utf8');
  const helper = fs.readFileSync('entry/src/main/ets/db/DbHelper.ts', 'utf8');
  assert.ok(schema.includes('magnitude INTEGER'));
  assert.ok(schema.includes("bearer TEXT NOT NULL DEFAULT 'unclear'"));
  assert.ok(schema.includes('function_score INTEGER'));
  assert.ok(schema.includes('pleasure_score INTEGER'));
  assert.ok(helper.includes('ALTER TABLE cost_note ADD COLUMN magnitude INTEGER'));
  assert.ok(helper.includes('ALTER TABLE status_record ADD COLUMN pleasure_score INTEGER'));
  const { sumByDimension, bearerFlow, scissorSeries, meanGap, magnitudeText, bearerText,
    toCostBearer, toCostReversibility } = require('./out2/analysis/cost/CostLedger');
  const { COST_DIMENSIONS, costDimensionText, toCostDimension } = require('./out2/model/CostNote');
  assert.ok(COST_DIMENSIONS.includes('cognition'));
  assert.ok(COST_DIMENSIONS.includes('emotion'));
  assert.strictEqual(costDimensionText('cognition'), '认知');
  assert.strictEqual(toCostDimension('meaning'), 'meaning');
  assert.strictEqual(toCostDimension('nonsense'), 'other');
  assert.strictEqual(magnitudeText(null), '未标注');
  assert.strictEqual(magnitudeText(4), '不可承受');
  assert.strictEqual(bearerText('both'), '双方共担');
  assert.strictEqual(toCostBearer('x'), 'unclear');
  assert.strictEqual(toCostReversibility('x'), 'recoverable');

  const costs = [
    { dimension: 'body', magnitude: 3, bearer: 'me', reversibility: 'needs_time', bearable: true },
    { dimension: 'body', magnitude: null, bearer: 'me', reversibility: 'irreversible', bearable: false },
    { dimension: 'emotion', magnitude: 4, bearer: 'other', reversibility: 'recoverable', bearable: true }
  ];
  const sums = sumByDimension(costs, ['body', 'emotion', 'time']);
  assert.strictEqual(sums[0].total, 3);
  assert.strictEqual(sums[0].rated, 1);
  assert.strictEqual(sums[0].unrated, 1);
  assert.strictEqual(sums[0].unbearable, 1);
  assert.strictEqual(sums[0].irreversible, 1);
  assert.strictEqual(sums[1].unbearable, 1);
  assert.strictEqual(sums[2].total, 0);

  const flowResult = bearerFlow(costs, METRICS_NOW);
  const flow = flowResult.value;
  assert.strictEqual(flow.me, 2);
  assert.strictEqual(flow.other, 1);
  assert.ok(Math.abs(flow.imbalance - 1 / 3) < 1e-9);
  assert.strictEqual(flowResult.samples, 3);
  assert.strictEqual(flowResult.computedAt, METRICS_NOW);
  assert.ok(flowResult.cannotSay.some((line) => line.includes('不表示关系质量')));
  assert.ok(flowResult.cannotSay.some((line) => line.includes('对方投入')));
  assert.strictEqual(bearerFlow([], METRICS_NOW).value.imbalance, 0);
  assert.ok(bearerFlow([], METRICS_NOW).cannotSay.length > 0);

  const points = scissorSeries([
    { label: 'd1', functionScore: 4, pleasureScore: 2 },
    { label: 'd2', functionScore: null, pleasureScore: 3 },
    { label: 'd3', functionScore: 3, pleasureScore: 1 }
  ]);
  // 每一点是七日均值，未评的日子不补零。
  assert.strictEqual(points.length, 3);
  assert.strictEqual(points[0].gap, 2);
  assert.strictEqual(points[1].functionSamples, 1);
  assert.strictEqual(points[1].pleasureSamples, 2);
  assert.strictEqual(points[1].functionScore, 4);
  assert.strictEqual(points[1].pleasureScore, 2.5);
  assert.strictEqual(points[2].functionScore, 3.5);
  assert.strictEqual(points[2].pleasureScore, 2);
  assert.ok(Math.abs(meanGap(points) - (2 + 1.5 + 1.5) / 3) < 1e-9);
  assert.strictEqual(meanGap([]), 0);
  // 一侧从未评过就不画点。
  assert.strictEqual(scissorSeries([
    { label: 'd1', functionScore: 4, pleasureScore: null }
  ]).length, 0);
  // 窗口只取最近七天。
  const long = [];
  for (let i = 0; i < 10; i += 1) {
    long.push({ label: `d${i}`, functionScore: i < 3 ? 0 : 4, pleasureScore: 2 });
  }
  const tail = scissorSeries(long);
  assert.strictEqual(tail[tail.length - 1].functionSamples, 7);
  assert.strictEqual(tail[tail.length - 1].functionScore, 4);
});

test('裁决三问按承受能力与依据给建议', () => {
  const { adjudicate, adviceText, capacityText } = require('./out2/analysis/cost/Adjudication');
  const base = {
    onlyByBreakingOther: false,
    myCapacity: 'can',
    otherCapacity: 'cannot',
    otherCapacityFromStatement: true,
    acceptableExchange: false
  };
  const breaking = adjudicate(Object.assign({}, base, { onlyByBreakingOther: true }));
  assert.strictEqual(breaking.advice, 'pause_or_exit');
  assert.ok(breaking.cannotSay.length > 0);
  assert.strictEqual(adjudicate(base).advice, 'i_carry');
  assert.strictEqual(adjudicate(Object.assign({}, base, {
    myCapacity: 'cannot', otherCapacity: 'can'
  })).advice, 'other_carries');
  assert.strictEqual(adjudicate(Object.assign({}, base, {
    myCapacity: 'cannot', otherCapacity: 'cannot'
  })).advice, 'exit');
  assert.strictEqual(adjudicate(Object.assign({}, base, { acceptableExchange: true })).advice, 'joint');
  const inferred = adjudicate(Object.assign({}, base, { otherCapacityFromStatement: false }));
  assert.strictEqual(inferred.advice, 'undecided');
  assert.ok(inferred.cannotSay.some((line) => line.includes('不得推断区域')));
  assert.strictEqual(adjudicate(Object.assign({}, base, { otherCapacity: 'unknown' })).advice, 'undecided');
  assert.strictEqual(adviceText('joint'), '共同承担');
  assert.strictEqual(capacityText('unknown'), '不清楚');
});

test('代价页接入账本、流向、剪刀差与裁决', () => {
  const routes = fs.readFileSync('entry/src/main/ets/navigation/Routes.ts', 'utf8');
  const index = fs.readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  const placement = fs.readFileSync('entry/src/main/ets/navigation/EntryPlacement.ts', 'utf8');
  const page = fs.readFileSync('entry/src/main/ets/pages/CostPage.ets', 'utf8');
  const chart = fs.readFileSync('entry/src/main/ets/components/charts/ScissorChart.ets', 'utf8');
  const service = fs.readFileSync('entry/src/main/ets/cost/CostService.ts', 'utf8');
  assert.ok(routes.includes("COST: 'cost'"));
  assert.ok(index.includes('name === ROUTES.COST'));
  assert.ok(index.includes('CostPage()'));
  assert.ok(placement.includes("id: 'drawer_cost'"));
  assert.ok(page.includes('ScissorChart({ points: this.report.scissor })'));
  assert.ok(page.includes('adjudicate(input)'));
  assert.ok(page.includes('this.report.flow.cannotSay'));
  assert.ok(page.includes('this.report.flow.excludeReasons'));
  assert.ok(page.includes('不可承受与不可逆单独计数'));
  assert.ok(page.includes('对方自述或共同确认'));
  assert.ok(chart.includes('不构成健康判断'));
  assert.ok(service.includes('sumByDimension(rated, COST_DIMENSIONS)'));
  assert.ok(service.includes('scissorSeries(window)'));
});

test('疲惫五条件各自可触发且不给合成分数', () => {
  const { fatigueSignal, defaultThresholds, monitorSelfReview, REDUCTION_ACTIONS } =
    require('./out2/analysis/meta/Fatigue');
  const thresholds = defaultThresholds();
  const empty = fatigueSignal({
    cycles: [], reasonCounts: [], pleasureTrend: [], motivations: [],
    bodyAlertDays: 0, thresholds: thresholds
  });
  assert.strictEqual(empty.firedCount, 0);
  assert.strictEqual(empty.suggestReduction, false);
  assert.strictEqual(empty.conditions.length, 5);
  assert.ok(empty.cannotSay.length > 0);
  assert.ok(empty.cannotSay.some((line) => line.includes('不是量表')));
  assert.strictEqual(Object.prototype.hasOwnProperty.call(empty, 'score'), false);

  const cycles = [
    { complete: true, pleasure: 3 },
    { complete: true, pleasure: 2 },
    { complete: true, pleasure: 1 }
  ];
  const motivations = ['internal_command', 'internal_command', 'internal_command',
    'internal_command', 'autonomous', 'autonomous', 'autonomous', 'autonomous',
    'external', 'autonomous'];
  const full = fatigueSignal({
    cycles: cycles,
    reasonCounts: [1, 4],
    pleasureTrend: [3, 1],
    motivations: motivations,
    bodyAlertDays: 3,
    thresholds: thresholds
  });
  assert.strictEqual(full.firedCount, 5);
  assert.strictEqual(full.suggestReduction, true);
  for (const condition of full.conditions) {
    assert.strictEqual(condition.fired, true, `${condition.key} 未触发`);
    assert.ok(condition.detail.length > 0);
  }
  assert.ok(REDUCTION_ACTIONS.length >= 5);
  assert.ok(REDUCTION_ACTIONS.some((line) => line.includes('不询问意义')));

  const partial = fatigueSignal({
    cycles: [{ complete: true, pleasure: 3 }, { complete: false, pleasure: 1 }],
    reasonCounts: [4, 1],
    pleasureTrend: [1, 3],
    motivations: ['autonomous'],
    bodyAlertDays: 0,
    thresholds: thresholds
  });
  assert.strictEqual(partial.firedCount, 0);
  assert.strictEqual(partial.suggestReduction, false);

  assert.strictEqual(monitorSelfReview([1, 5], [4, 4]), true);
  assert.strictEqual(monitorSelfReview([1, 5], [4, 1]), false);
  assert.strictEqual(monitorSelfReview([5, 1], [4, 4]), false);
  assert.strictEqual(monitorSelfReview([1], [2]), false);

  const { createVow, isCompleteCycle, vowOriginText, VOW_STEP_LABELS, READY_NARRATIVES } =
    require('./out2/model/Vow');
  const vow = createVow('例：每周写一次', 1000);
  assert.strictEqual(vow.step, 1);
  assert.strictEqual(vow.origin, 'unmarked');
  assert.strictEqual(vowOriginText('unmarked'), '暂不判断');
  assert.strictEqual(VOW_STEP_LABELS.length, 6);
  assert.strictEqual(READY_NARRATIVES.length, 4);
  assert.strictEqual(isCompleteCycle({ builtAt: 1, lostAt: 0, rebuiltAt: 3 }), false);
  assert.strictEqual(isCompleteCycle({ builtAt: 1, lostAt: 2, rebuiltAt: 3 }), true);
});

test('承诺三表与元状态存储', () => {
  const schema = fs.readFileSync(SCHEMA_FILE, 'utf8');
  assert.ok(schema.includes('DB_TABLES.VOW'));
  assert.ok(schema.includes('DB_TABLES.VOW_CYCLE'));
  assert.ok(schema.includes('DB_TABLES.VOW_TRACE'));
  assert.ok(schema.includes('pleasure INTEGER'));
  assert.ok(schema.includes("origin TEXT NOT NULL DEFAULT 'unmarked'"));
  const store = fs.readFileSync('entry/src/main/ets/settings/MetaStateStore.ts', 'utf8');
  assert.ok(store.includes("export type MonitorLevel = 'full' | 'reduced' | 'silent'"));
  assert.ok(store.includes('noReasonMode'));
  assert.ok(store.includes('setThresholds'));
  assert.ok(store.includes('defaultThresholds()'));
  const service = fs.readFileSync('entry/src/main/ets/vow/VowService.ts', 'utf8');
  assert.ok(service.includes('record.payload.motivation'));
  assert.strictEqual(service.includes("'internal_command' : 'autonomous'"), false);
  assert.ok(service.includes('rules.evaluate(day)'));
  assert.ok(service.includes('isCompleteCycle(cycle)'));
  assert.ok(store.includes("return '静默'"));
  assert.ok(store.includes("return 'full'"));
});

test('承诺页接入六步、循环与无理由模式', () => {
  const routes = fs.readFileSync('entry/src/main/ets/navigation/Routes.ts', 'utf8');
  const index = fs.readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  const placement = fs.readFileSync('entry/src/main/ets/navigation/EntryPlacement.ts', 'utf8');
  const page = fs.readFileSync('entry/src/main/ets/pages/VowPage.ets', 'utf8');
  assert.ok(routes.includes("VOW: 'vow'"));
  assert.ok(index.includes('name === ROUTES.VOW'));
  assert.ok(index.includes('VowPage()'));
  assert.ok(placement.includes("id: 'drawer_vow'"));
  assert.ok(page.includes('都不适用'));
  assert.ok(page.includes('系统不提供逆袭或成功模板'));
  assert.ok(page.includes('今天不讲道理'));
  assert.ok(page.includes('不询问意义、不要求理由、不显示评分'));
  assert.ok(page.includes('不显示合成分数'));
  assert.ok(page.includes('limit.fatigue.notice'));
  assert.ok(page.includes('store.setNoReasonMode(on)'));
  assert.ok(page.includes("store.setMonitorLevel(on ? 'silent' : 'full')"));
  assert.ok(page.includes('ForEach(VOW_STEPS'));
  assert.ok(page.includes('愉悦未评就是未评，不按零计入'));
});

test('疲惫触发后应用自动降档且只降不升', () => {
  const { decideReduction, pickReductionAnchor, REDUCTION_ACTIONS } =
    require('./out2/analysis/meta/Fatigue');
  const signal = (firedKeys) => {
    const keys = ['cycles', 'delight', 'reasons', 'command', 'body'];
    const conditions = keys.map((key) => {
      return { key: key, label: key, fired: firedKeys.includes(key), detail: '' };
    });
    return {
      conditions: conditions, firedCount: firedKeys.length,
      suggestReduction: firedKeys.length >= 3, cannotSay: []
    };
  };
  const first = decideReduction('full', signal(['cycles', 'command', 'body']), { conditions: [] });
  assert.deepStrictEqual(
    { apply: first.apply, monitorLevel: first.monitorLevel, conditions: first.conditions },
    { apply: true, monitorLevel: 'reduced', conditions: ['cycles', 'command', 'body'] });
  assert.ok(first.notice.includes('已减少自己'));

  for (const level of ['full', 'reduced', 'silent']) {
    const quiet = decideReduction(level, signal([]), { conditions: [] });
    assert.strictEqual(quiet.apply, false, level);
    assert.strictEqual(quiet.monitorLevel, level, level);
  }
  const held = decideReduction('full', signal(['cycles', 'command', 'body']),
    { conditions: ['body', 'command', 'cycles'] });
  assert.strictEqual(held.apply, false);
  assert.strictEqual(held.monitorLevel, 'full');
  assert.ok(held.notice.includes('保持完整'));

  const again = decideReduction('full', signal(['cycles', 'command', 'body']),
    { conditions: ['cycles', 'command'] });
  assert.strictEqual(again.apply, true);

  for (const level of ['reduced', 'silent']) {
    const keep = decideReduction(level, signal(['cycles', 'command', 'body']), { conditions: [] });
    assert.strictEqual(keep.apply, false, level);
    assert.strictEqual(keep.monitorLevel, level, level);
  }

  assert.strictEqual(REDUCTION_ACTIONS.length, 6);
  assert.ok(REDUCTION_ACTIONS[4].includes('锚'));
  assert.ok(REDUCTION_ACTIONS[5].includes('不发通知'));

  const anchor = (id, synthetic, createdAt, text) => {
    return { id: id, text: text, source: '', order: 0, synthetic: synthetic, createdAt: createdAt };
  };
  assert.strictEqual(pickReductionAnchor([]), null);
  assert.strictEqual(pickReductionAnchor([anchor('demo', true, 500, '示例')]), null);
  const picked = pickReductionAnchor([
    anchor('old', false, 100, '旧'),
    anchor('demo', true, 900, '示例'),
    anchor('blank', false, 700, '  '),
    anchor('new', false, 500, '新')
  ]);
  assert.strictEqual(picked.id, 'new');
  const tie = pickReductionAnchor([
    anchor('a', false, 300, '甲'),
    anchor('b', false, 300, '乙')
  ]);
  assert.strictEqual(tie.id, 'b');
});

test('监控自审读取应用自己的四周记录', () => {
  const { selfReview, weeklyRunCounts, weeklyFiredCounts, appendFatigueSample } =
    require('./out2/analysis/meta/SelfReview');
  const now = new Date(2026, 10, 23, 12).getTime();
  const up = selfReview([1, 1, 2, 5], [2, 2, 2, 2], 0, now);
  assert.strictEqual(up.triggered, true);
  assert.ok(up.notice.includes('建议降低监控强度'));
  assert.ok(up.pauseText.startsWith('暂停监控一次'));
  assert.ok(up.pauseText.includes('一周监控 1 次'));
  assert.ok(up.pauseText.includes('最近一周 5 次'));
  assert.ok(up.pauseText.includes('条件命中 2 条'));

  assert.strictEqual(selfReview([1, 5], [4, 1], 0, now).triggered, false);
  assert.strictEqual(selfReview([2, 2], [3, 3], 0, now).triggered, false);
  const short = selfReview([1], [2, null], 0, now);
  assert.strictEqual(short.triggered, false);
  assert.ok(short.reason.includes('样本'));
  const recent = selfReview([1, 5], [4, 4], now - 2 * 86400000, now);
  assert.strictEqual(recent.triggered, false);
  assert.ok(recent.reason.includes('七天'));

  const sunday = new Date(2026, 10, 22, 23, 59).getTime();
  const monday = new Date(2026, 10, 23, 0, 1).getTime();
  assert.deepStrictEqual(weeklyRunCounts([sunday, monday], now), [0, 0, 1, 1]);
  assert.deepStrictEqual(
    weeklyFiredCounts([{ at: sunday, firedCount: 2 }, { at: monday, firedCount: 4 }], now),
    [null, null, 2, 4]);

  const sample = (at) => {
    return { at: at, firedCount: 1 };
  };
  assert.strictEqual(appendFatigueSample([sample(now - 3 * 86400000)], sample(now)).length, 2);
  assert.strictEqual(appendFatigueSample([sample(now)], sample(now)).length, 1);
  const full = [];
  for (let index = 1; index <= 12; index += 1) {
    full.push(sample(now - (20 - index) * 86400000));
  }
  const capped = appendFatigueSample(full, sample(now));
  assert.strictEqual(capped.length, 12);
  assert.strictEqual(capped[capped.length - 1].at, now);
  assert.strictEqual(capped.includes(full[0]), false);
});

test('五个装饰开关默认全开且只关自己的入口', () => {
  const { defaultAppSettings, sanitizeAppSettings } = require('./out2/settings/AppSettings');
  const { tracePageTabs, decorationVisibility } = require('./out2/settings/Decoration');
  const defaults = defaultAppSettings();
  assert.deepStrictEqual(
    [defaults.ringsEnabled, defaults.encounterEnabled, defaults.freeThinkEnabled,
      defaults.quietRoomEnabled, defaults.shapeEnabled],
    [true, true, true, true, true]);
  const missing = sanitizeAppSettings(Object.assign(defaultAppSettings(), { ringsEnabled: undefined }));
  assert.strictEqual(missing.ringsEnabled, true);
  const off = sanitizeAppSettings(Object.assign(defaultAppSettings(), { ringsEnabled: false }));
  const visibility = decorationVisibility(off);
  assert.strictEqual(visibility.rings, false);
  assert.strictEqual(visibility.encounter, true);
  assert.strictEqual(visibility.freeThink, true);
  assert.strictEqual(visibility.quietRoom, true);
  assert.strictEqual(visibility.shape, true);
  assert.deepStrictEqual(tracePageTabs(true), ['时间线', '年历', '年轮']);
  assert.strictEqual(tracePageTabs(false).length, 2);
  assert.strictEqual(tracePageTabs(false).includes('年轮'), false);
});

test('六项仪式的时长表与减少动效总开关', () => {
  const { RITUALS, ritualMotion } = require('./out2/theme/Motion');
  assert.deepStrictEqual(RITUALS, ['enter', 'seal', 'close', 'leaf', 'echo', 'quiet']);
  const expected = [
    { durationMs: 200, haptics: false },
    { durationMs: 250, haptics: true },
    { durationMs: 200, haptics: true },
    { durationMs: 350, haptics: false },
    { durationMs: 250, haptics: false },
    { durationMs: 250, haptics: false }
  ];
  for (let index = 0; index < RITUALS.length; index += 1) {
    assert.deepStrictEqual(ritualMotion(false, RITUALS[index]), expected[index], RITUALS[index]);
    assert.deepStrictEqual(ritualMotion(true, RITUALS[index]), { durationMs: 0, haptics: false }, RITUALS[index]);
  }
});

test('根切换取标准曲线且减少动效归零', () => {
  const { rootSwitchMotion } = require('./out2/theme/Motion');
  assert.deepStrictEqual(rootSwitchMotion(false), {
    durationMs: 150,
    curve: [0.4, 0, 0.2, 1],
    translateVp: 8,
    opacityFrom: 0
  });
  assert.strictEqual(rootSwitchMotion(true).durationMs, 0);
});

test('计时条取墨色与热空且只在剩余不足两成呼吸', () => {
  const { timerBarSpec, timerBreath } = require('./out2/theme/Motion');
  assert.deepStrictEqual(timerBarSpec(), {
    lineKey: 'ink',
    trackKey: 'heatEmpty',
    breathBelow: 0.2,
    breathColorUnchanged: true
  });
  assert.strictEqual(timerBreath(0.19, false), true);
  assert.strictEqual(timerBreath(0.2, false), false);
  assert.strictEqual(timerBreath(0.1, true), false);
});

test('删除过渡二百毫秒且减少动效归零', () => {
  const { deleteMotion } = require('./out2/theme/Motion');
  assert.strictEqual(deleteMotion(false).durationMs, 200);
  assert.strictEqual(deleteMotion(true).durationMs, 0);
});

test('保存收束取既有仪式时长', () => {
  const { ritualMotion } = require('./out2/theme/Motion');
  assert.deepStrictEqual(ritualMotion(false, 'close'), { durationMs: 200, haptics: true });
  assert.deepStrictEqual(ritualMotion(true, 'close'), { durationMs: 0, haptics: false });
});

test('时间闸在到期前拒绝结论且等待只能延长', () => {
  const { createGate, gateStatusText, toGateStatus } = require('./out2/model/Gate');
  const { gateState, checkConclusion, checkWaitChange } = require('./out2/analysis/time/TimeGate');
  const day = 86400000;
  const asked = Date.UTC(2026, 0, 1);
  const gate = createGate('例：这件事要不要现在下结论', asked, 30);
  assert.strictEqual(gate.status, 'outside');
  assert.strictEqual(gate.earliestConclusionAt, asked + 30 * day);
  assert.strictEqual(gateStatusText('outside'), '门外');
  assert.strictEqual(toGateStatus('whatever'), 'outside');

  const early = gateState(gate, asked + 10 * day, 4, 6);
  assert.strictEqual(early.open, false);
  assert.strictEqual(early.remainingDays, 20);
  assert.ok(early.refusal.includes('只能由时间打开'));
  assert.strictEqual(early.allowed.includes('写下结论'), false);
  assert.ok(early.accumulation.some((line) => line.includes('4 条现场记录')));
  assert.ok(early.cannotSay.length > 0);
  assert.ok(early.cannotSay.some((line) => line.includes('不能换取提前结论')));

  const refused = checkConclusion(gate, '例：现在就下结论', asked + 10 * day);
  assert.strictEqual(refused.accepted, false);
  assert.ok(refused.reason.includes('还要等 20 天'));

  const due = gateState(gate, asked + 30 * day, 9, 12);
  assert.strictEqual(due.open, true);
  assert.strictEqual(due.remainingDays, 0);
  assert.strictEqual(due.refusal, '');
  assert.ok(due.allowed.includes('写下结论'));
  assert.strictEqual(checkConclusion(gate, '例：结论正文', asked + 30 * day).accepted, true);
  assert.strictEqual(checkConclusion(gate, '   ', asked + 30 * day).accepted, false);

  const answered = createGate('例：已结论的门', asked, 1);
  answered.status = 'answered';
  assert.strictEqual(checkConclusion(answered, '例：再写一次', asked + 90 * day).accepted, false);

  assert.strictEqual(checkWaitChange(gate, asked + 20 * day).accepted, false);
  assert.strictEqual(checkWaitChange(gate, asked + 60 * day).accepted, true);
  assert.strictEqual(checkWaitChange(gate, gate.earliestConclusionAt).accepted, true);
  const shortest = createGate('例：最少等待', asked, 0);
  assert.strictEqual(shortest.earliestConclusionAt, asked + day);
});

test('刻字封后不可改，到期前正文不可读', () => {
  const { createInscription } = require('./out2/model/Gate');
  const { inscriptionState, dueInscriptions } = require('./out2/analysis/time/TimeGate');
  const day = 86400000;
  const written = Date.UTC(2026, 0, 1);
  const letter = createInscription('gate_1', '例：给两年后的自己', '例：正文', written, written + 60 * day);
  assert.strictEqual(letter.sealedAt, 0);
  const draft = inscriptionState(letter, written + day);
  assert.strictEqual(draft.editable, true);
  assert.strictEqual(draft.readable, true);
  assert.strictEqual(draft.unlocked, false);
  assert.ok(draft.waitText.includes('还有 59 天到期'));

  letter.sealedAt = written + day;
  const sealed = inscriptionState(letter, written + 10 * day);
  assert.strictEqual(sealed.editable, false);
  assert.strictEqual(sealed.readable, false);
  const opened = inscriptionState(letter, written + 60 * day);
  assert.strictEqual(opened.readable, true);
  assert.strictEqual(opened.editable, false);
  assert.strictEqual(opened.waitText, '已到期');

  const reply = createInscription('gate_1', '例：回应', '例：回应正文', written + 60 * day, written + 90 * day);
  reply.replyTo = letter.id;
  assert.strictEqual(dueInscriptions([letter], written + 60 * day).length, 1);
  assert.strictEqual(dueInscriptions([letter], written + 10 * day).length, 0);
  assert.strictEqual(dueInscriptions([letter, reply], written + 60 * day).length, 0);
  const unsealed = createInscription('', '例：未封口', '例：正文', written, written + day);
  assert.strictEqual(dueInscriptions([unsealed], written + 30 * day).length, 0);
});

test('日历距离按年月日计算并处理月末', () => {
  const { distanceText, daysRemaining, wholeDaysBetween } = require('./out2/analysis/time/Distance');
  const at = (y, m, d) => new Date(y, m, d, 12, 0, 0).getTime();
  assert.strictEqual(distanceText(at(2024, 0, 15), at(2026, 3, 20)), '相隔 2 年 3 个月 5 天');
  assert.strictEqual(distanceText(at(2026, 0, 31), at(2026, 2, 1)), '相隔 1 个月 1 天');
  assert.strictEqual(distanceText(at(2026, 0, 1), at(2026, 0, 1)), '同一天');
  assert.strictEqual(distanceText(at(2026, 5, 1), at(2026, 0, 1)), '同一天');
  assert.strictEqual(distanceText(at(2024, 1, 29), at(2025, 1, 28)), '相隔 1 年');
  assert.strictEqual(daysRemaining(at(2026, 0, 1), at(2026, 0, 2)), 1);
  assert.strictEqual(daysRemaining(at(2026, 0, 2), at(2026, 0, 1)), 0);
  assert.strictEqual(wholeDaysBetween(at(2026, 0, 1), at(2026, 0, 4)), 3);
});

test('门三表与写入守卫落在更新条件里', () => {
  const schema = fs.readFileSync(SCHEMA_FILE, 'utf8');
  assert.ok(schema.includes('DB_TABLES.GATE'));
  assert.ok(schema.includes('DB_TABLES.INSCRIPTION'));
  assert.ok(schema.includes('DB_TABLES.REREAD'));
  assert.ok(schema.includes('earliest_conclusion_at INTEGER NOT NULL'));
  assert.ok(schema.includes('sealed_at INTEGER NOT NULL DEFAULT 0'));
  assert.ok(schema.includes("target_type TEXT NOT NULL DEFAULT 'anchor'"));
  const { DB_TABLES, LEVELED_TABLES } = require('./out2/db/DbConstants');
  for (const table of [DB_TABLES.GATE, DB_TABLES.INSCRIPTION, DB_TABLES.REREAD]) {
    assert.ok(LEVELED_TABLES.includes(table), `${table} 未登记密级`);
  }
  const dao = fs.readFileSync('entry/src/main/ets/db/dao/GateDao.ts', 'utf8');
  // 时间闸与封口的守卫写在更新条件里，页面绕不过去。
  assert.ok(dao.includes('predicates.equalTo(GATE_COLS.STATUS, \'outside\')'));
  assert.ok(dao.includes('predicates.lessThanOrEqualTo(GATE_COLS.EARLIEST_CONCLUSION_AT, now)'));
  assert.ok(dao.includes('predicates.lessThanOrEqualTo(GATE_COLS.EARLIEST_CONCLUSION_AT, earliest)'));
  assert.ok(dao.includes('predicates.equalTo(INSCRIPTION_COLS.SEALED_AT, 0)'));
  const insert = dao.substring(dao.indexOf('async insert('), dao.indexOf('async answer('));
  assert.ok(insert.includes('[GATE_COLS.ASKED_AT]: gate.askedAt'));
  assert.ok(insert.includes('[GATE_COLS.EARLIEST_CONCLUSION_AT]: gate.earliestConclusionAt'));
  const answer = dao.substring(dao.indexOf('async answer('), dao.indexOf('async extendWait('));
  assert.strictEqual(answer.includes('ASKED_AT'), false);
  assert.strictEqual(answer.includes('EARLIEST_CONCLUSION_AT]:'), false);
  const draft = dao.substring(dao.indexOf('async updateDraft('), dao.indexOf('async seal('));
  assert.strictEqual(draft.includes('SEALED_AT]:'), false);
  assert.strictEqual(draft.includes('WRITTEN_AT]:'), false);
  const service = fs.readFileSync('entry/src/main/ets/gate/GateService.ts', 'utf8');
  assert.ok(service.includes('checkConclusion(gate, text, now)'));
  assert.ok(service.includes('checkWaitChange(gate, proposed)'));
  assert.ok(service.includes('countScenesSince(gate.askedAt)'));
  assert.ok(service.includes('dueInscriptions(await this.gates.allInscriptions(), now)'));
});

test('重读漂移两次理解都保留且不排先后', () => {
  const { driftTimeline } = require('./out2/analysis/time/Drift');
  const { createReread, toRereadTarget, rereadTargetText } = require('./out2/model/Reread');
  const at = (y, m, d) => new Date(y, m, d, 12, 0, 0).getTime();
  const empty = driftTimeline([], at(2026, 10, 22));
  assert.strictEqual(empty.rereadCount, 0);
  assert.strictEqual(empty.changedCount, 0);
  assert.deepStrictEqual(empty.entries, []);
  assert.ok(empty.cannotSay.length > 0);
  assert.ok(empty.cannotSay.some((line) => line.includes('不表示进步或退步')));

  const first = createReread('anchor', 'anchor_1', at(2024, 0, 15));
  first.thenUnderstanding = '例：当时的理解';
  first.nowUnderstanding = '例：那时的另一种理解';
  const second = createReread('anchor', 'anchor_1', at(2026, 3, 20));
  second.thenUnderstanding = '例：当时的理解';
  second.nowUnderstanding = '例：当时的理解';
  const third = createReread('anchor', 'anchor_1', at(2026, 6, 1));
  third.nowUnderstanding = '例：只有现在这一栏';
  const timeline = driftTimeline([third, first, second], at(2026, 10, 22));
  assert.strictEqual(timeline.rereadCount, 3);
  assert.strictEqual(timeline.changedCount, 1);
  assert.strictEqual(timeline.entries[0].id, first.id);
  assert.strictEqual(timeline.entries[0].gap, '');
  assert.strictEqual(timeline.entries[1].gap, '相隔 2 年 3 个月 5 天');
  assert.strictEqual(timeline.entries[1].changed, false);
  assert.strictEqual(timeline.entries[2].changed, false);
  assert.ok(timeline.entries[0].ago.startsWith('相隔'));
  assert.strictEqual(toRereadTarget('scene'), 'scene');
  assert.strictEqual(toRereadTarget('unknown'), 'anchor');
  assert.strictEqual(rereadTargetText('scene'), '早期现场');
});

test('门页与重读面板接入时间闸', () => {
  const routes = fs.readFileSync('entry/src/main/ets/navigation/Routes.ts', 'utf8');
  const index = fs.readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  const placement = fs.readFileSync('entry/src/main/ets/navigation/EntryPlacement.ts', 'utf8');
  const page = fs.readFileSync('entry/src/main/ets/pages/GatePage.ets', 'utf8');
  const panel = fs.readFileSync('entry/src/main/ets/components/DriftPanel.ets', 'utf8');
  assert.ok(routes.includes("GATE: 'gate'"));
  assert.ok(index.includes('name === ROUTES.GATE'));
  assert.ok(index.includes('GatePage()'));
  assert.ok(placement.includes("id: 'drawer_gate'"));
  assert.ok(page.includes('checkConclusion(this.selected, this.conclusionText, now)'));
  assert.ok(page.includes('等待只能延长，不能缩短'));
  assert.ok(page.includes('正文封着，到期才可读'));
  assert.ok(page.includes('封口后正文不可改'));
  assert.ok(page.includes('到期不发通知'));
  assert.ok(page.includes('service.extendWait('));
  assert.ok(page.includes('DriftPanel()'));
  // 未到期不渲染结论输入与结论按钮；到期分支有「开始结论」与结论输入。
  assert.strictEqual(page.includes('结论（未开放）'), false);
  const openAt = page.indexOf('} else if (this.gateView.open) {');
  const waitingAt = page.indexOf("Text('等待只能延长，不能缩短。')");
  const refusalAt = page.indexOf("id('gate_refusal')");
  assert.ok(openAt > 0 && waitingAt > openAt && refusalAt > waitingAt);
  const openBranch = page.substring(openAt, waitingAt);
  assert.ok(openBranch.includes('TextInput({ text: this.conclusionText'));
  assert.ok(openBranch.includes('开始结论'));
  const waitingBranch = page.substring(waitingAt, refusalAt);
  assert.strictEqual(waitingBranch.includes('TextInput({ text: this.conclusionText'), false);
  assert.strictEqual(waitingBranch.includes("buttonId: 'gate_conclude'"), false);
  assert.ok(panel.includes('当时'));
  assert.ok(panel.includes('现在'));
  assert.ok(panel.includes('上一次重读时你这样理解'));
  assert.ok(panel.includes('service.reread(this.targetType, this.selectedId'));
  assert.ok(panel.includes('次理解变了'));
  // 封存的锚点正文不进入重读候选。
  assert.ok(panel.includes('item.level !== SecurityLevel.SEALED'));
});

test('到期刻字只在痕迹里出现一行', () => {
  const home = fs.readFileSync('entry/src/main/ets/views/WorkbenchView.ets', 'utf8');
  assert.ok(home.includes('this.dueLetterLine()'));
  assert.ok(home.includes('有一封到期的刻字'));
  assert.ok(home.includes('service.dueLetters()'));
  assert.ok(home.includes("id('home_due_letters')"));
  assert.ok(home.includes('this.guardedPush(ROUTES.GATE'));
  // 到期不推送通知，也不显示连续天数。
  assert.strictEqual(home.includes('reminderAgent'), false);
  assert.strictEqual(home.includes('publishReminder'), false);
});

test('分区禁推断，未标注不能保存', () => {
  const { createOther, createInference, INFERENCE_ZONES, inferenceZoneLabel, toInferenceZone } =
    require('./out2/model/Other');
  const { checkInference, allowedZones } = require('./out2/analysis/other/InferenceBoundary');
  const other = createOther('例：一位同事', 1000);
  assert.strictEqual(INFERENCE_ZONES.length, 5);
  assert.strictEqual(inferenceZoneLabel('motive'), '动机');
  assert.strictEqual(toInferenceZone('whatever'), '');
  assert.strictEqual(allowedZones(other).length, 5);

  assert.strictEqual(checkInference(other, 'motive', '例：一条记录').accepted, true);
  assert.strictEqual(checkInference(other, 'motive', '   ').accepted, false);
  const unmarked = checkInference(other, '', '例：一条记录');
  assert.strictEqual(unmarked.accepted, false);
  assert.ok(unmarked.reason.includes('未标注不能保存'));

  other.noInferenceZones = ['motive', 'health'];
  assert.strictEqual(allowedZones(other).length, 3);
  const banned = checkInference(other, 'motive', '例：一条记录');
  assert.strictEqual(banned.accepted, false);
  assert.ok(banned.reason.includes('任何路径不得放宽'));
  assert.strictEqual(checkInference(other, 'course', '例：一条记录').accepted, true);
  // 未标注同样不能绕过分区禁止。
  assert.strictEqual(checkInference(other, '', '例：一条记录').accepted, false);

  const inference = createInference(other.id, '例：我这一侧的记录', 'course', 2000);
  assert.strictEqual(inference.awaitingReply, false);
  assert.strictEqual(inference.claimId, '');
  assert.strictEqual(inference.origin, 'inference');
});

test('披露只描述范围，升级需要检验事件', () => {
  const { checkDisclosureChange, checkVoiceScope } = require('./out2/analysis/other/InferenceBoundary');
  const { TrustLevel } = require('./out2/model/TrustLevel');
  const up = checkDisclosureChange(TrustLevel.FRIENDLY, TrustLevel.SINCERE, '');
  assert.strictEqual(up.accepted, false);
  assert.ok(up.reason.includes('检验事件'));
  assert.strictEqual(
    checkDisclosureChange(TrustLevel.FRIENDLY, TrustLevel.SINCERE, 'ev_1').accepted, true);
  assert.strictEqual(
    checkDisclosureChange(TrustLevel.SINCERE, TrustLevel.TRANSPARENT, '  ').accepted, false);
  // 降级随时允许，不需要任何链接。
  assert.strictEqual(
    checkDisclosureChange(TrustLevel.TRANSPARENT, TrustLevel.FRIENDLY, '').accepted, true);
  assert.strictEqual(
    checkDisclosureChange(TrustLevel.SINCERE, TrustLevel.SINCERE, '').accepted, true);

  assert.strictEqual(checkVoiceScope('hidden', true).accepted, false);
  assert.strictEqual(checkVoiceScope('hidden', false).accepted, true);
  assert.strictEqual(checkVoiceScope('quote', true).accepted, true);
});

test('承认检查累计与回应并置', () => {
  const { createRecognition, createInference, createReply } = require('./out2/model/Other');
  const { recognitionEffect, compareReply } = require('./out2/analysis/other/Recognition');
  const empty = recognitionEffect([]);
  assert.strictEqual(empty.samples, 0);
  assert.strictEqual(empty.meanBefore, null);
  assert.strictEqual(empty.meanAfter, null);
  assert.strictEqual(empty.meanDrop, null);
  assert.ok(empty.cannotSay.length > 0);
  assert.ok(empty.cannotSay.some((line) => line.includes('不构成对方动机的判断')));

  const first = createRecognition('inf_1', 1000);
  first.consistent = true;
  first.costBefore = 4;
  first.costAfter = 2;
  const second = createRecognition('inf_2', 2000);
  second.consistent = true;
  second.costBefore = 3;
  second.costAfter = 1;
  const unanswered = createRecognition('inf_3', 3000);
  const halfRated = createRecognition('inf_4', 4000);
  halfRated.consistent = true;
  halfRated.costBefore = 3;
  const effect = recognitionEffect([first, second, unanswered, halfRated]);
  assert.strictEqual(effect.samples, 2);
  assert.strictEqual(effect.excluded, 2);
  assert.strictEqual(effect.meanBefore, 3.5);
  assert.strictEqual(effect.meanAfter, 1.5);
  assert.strictEqual(effect.meanDrop, 2);
  assert.strictEqual(effect.excludeReasons.length, 2);

  const inference = createInference('other_1', '例：我这一侧的推断', 'course', 1000);
  inference.awaitingReply = true;
  const waiting = compareReply(inference, null);
  assert.strictEqual(waiting.comparable, false);
  assert.ok(waiting.consequences.some((line) => line.includes('仍在等对方回应')));
  assert.ok(waiting.cannotSay.some((line) => line.includes('不等于默认同意')));
  const answered = compareReply(inference, createReply(inference.id, '例：对方的回应', 5000));
  assert.strictEqual(answered.comparable, true);
  assert.ok(answered.consequences.some((line) => line.includes('最高上限')));
  assert.ok(answered.consequences.some((line) => line.includes('不改写对方的话')));
  assert.strictEqual(compareReply(inference, createReply(inference.id, '  ', 5000)).comparable, false);
});

test('他者五表与旧关系确定分流', () => {
  const schema = fs.readFileSync(SCHEMA_FILE, 'utf8');
  for (const name of ['OTHER', 'OTHER_VOICE', 'MY_INFERENCE', 'OTHER_REPLY', 'RECOGNITION_CHECK']) {
    assert.ok(schema.includes(`DB_TABLES.${name}`), `${name} 未建表`);
  }
  assert.ok(schema.includes('no_inference_zones TEXT NOT NULL'));
  assert.ok(schema.includes('consistent INTEGER'));
  assert.ok(schema.includes('cost_before INTEGER'));
  const { DB_TABLES, LEVELED_TABLES } = require('./out2/db/DbConstants');
  for (const table of [DB_TABLES.OTHER, DB_TABLES.OTHER_VOICE,
    DB_TABLES.MY_INFERENCE, DB_TABLES.OTHER_REPLY]) {
    assert.ok(LEVELED_TABLES.includes(table), `${table} 未登记密级`);
  }
  const migration = fs.readFileSync('entry/src/main/ets/other/OtherMigration.ts', 'utf8');
  assert.ok(migration.includes("entry.source === 'stated'"));
  assert.ok(migration.includes('if (await dao.exists(otherId))'));
  assert.ok(migration.includes("voice.quoteScope !== 'hidden'"));
  assert.ok(migration.includes('relation.forbidAnalysis ? INFERENCE_ZONES.slice() : []'));
  // 旧表只读保留，迁移不写回 relation。
  assert.strictEqual(migration.includes('RelationDao(store).update'), false);
  assert.strictEqual(migration.includes('softDelete'), false);
  const helper = fs.readFileSync('entry/src/main/ets/db/DbHelper.ts', 'utf8');
  assert.ok(helper.includes('await migrateRelationsToOthers(store)'));
  const dao = fs.readFileSync('entry/src/main/ets/db/dao/OtherDao.ts', 'utf8');
  const state = dao.substring(dao.indexOf('async updateInferenceState('),
    dao.indexOf('async inferencesFor('));
  assert.strictEqual(state.includes('MY_INFERENCE_COLS.TEXT]:'), false);
  assert.strictEqual(state.includes('MY_INFERENCE_COLS.ZONE]:'), false);
});

test('他者页三区分列，禁推断分区可见', () => {
  const routes = fs.readFileSync('entry/src/main/ets/navigation/Routes.ts', 'utf8');
  const index = fs.readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  const placement = fs.readFileSync('entry/src/main/ets/navigation/EntryPlacement.ts', 'utf8');
  const page = fs.readFileSync('entry/src/main/ets/pages/OtherPage.ets', 'utf8');
  const voice = fs.readFileSync('entry/src/main/ets/components/OtherVoiceSection.ets', 'utf8');
  const mine = fs.readFileSync('entry/src/main/ets/components/MyInferenceSection.ets', 'utf8');
  assert.ok(routes.includes("OTHER: 'other'"));
  assert.ok(index.includes('name === ROUTES.OTHER'));
  assert.ok(index.includes('OtherPage()'));
  assert.ok(placement.includes("id: 'drawer_other'"));
  assert.ok(page.includes('OtherVoiceSection({ otherId: this.selected.id })'));
  assert.ok(page.includes('MyInferenceSection({ other: this.selected })'));
  assert.ok(page.includes('披露层级只描述范围，不产生任何推断许可'));
  assert.ok(page.includes('任何路径不得放宽'));
  assert.ok(page.includes('到期只在痕迹里列一行，不发通知'));
  assert.ok(page.includes('代称，不写真实姓名'));
  assert.ok(page.includes('service.changeDisclosure(this.selected, tier, this.evidenceLink)'));

  assert.ok(voice.includes('只放对方自己说过的'));
  assert.ok(voice.includes("if (value === 'hidden') {"));
  assert.ok(voice.includes('this.allowContext = false;'));
  assert.ok(voice.includes('service.addVoice(this.otherId, this.text, this.scope, this.allowContext)'));

  assert.ok(mine.includes('任何一条都不会被显示成对方说过'));
  assert.ok(mine.includes('（禁）'));
  assert.ok(mine.includes('这与对方自己的运行逻辑一致吗'));
  assert.ok(mine.includes('我的记录'));
  assert.ok(mine.includes('对方回应'));
  assert.ok(mine.includes('还没有两侧都评过的检查，均值留空，不按零计'));
  assert.ok(mine.includes('service.markAwaiting(this.selected, awaiting)'));
  // 分区禁止时不写入，只给出理由。
  const pick = mine.substring(mine.indexOf('private async pickZone('), mine.indexOf('private async add('));
  assert.ok(pick.includes('this.notice ='));
  assert.ok(pick.includes('return;'));
});

test('待回应计数读新表，首页入口指向他者页', () => {
  const home = fs.readFileSync('entry/src/main/ets/views/WorkbenchView.ets', 'utf8');
  const placement = fs.readFileSync('entry/src/main/ets/navigation/EntryPlacement.ts', 'utf8');
  assert.ok(home.includes('this.awaitingReply = await service.awaitingReplyCount()'));
  assert.ok(home.includes('this.loadAwaitingReply()'));
  assert.ok(home.includes('route: ROUTES.OTHER'));
  assert.strictEqual(home.includes('value: `${this.agendaReply}`'), false);
  assert.ok(placement.includes("id: 'drawer_other'"));
  const settings = fs.readFileSync('entry/src/main/ets/pages/SettingsPage.ets', 'utf8');
  assert.ok(settings.includes("'旧关系'"));
  assert.ok(settings.includes("'只读历史'"));
  const dao = fs.readFileSync('entry/src/main/ets/db/dao/OtherDao.ts', 'utf8');
  assert.ok(dao.includes('async countAwaitingReply()'));
  assert.ok(dao.includes('predicates.equalTo(MY_INFERENCE_COLS.AWAITING_REPLY, 1)'));
});

test('底线五项涉及他者或公开时必填，越线必须写说明', () => {
  const { createAct, BOTTOM_LINES, BOTTOM_LINE_LABELS, needsFullChecks, bottomLineLabel } =
    require('./out2/model/Act');
  const { checkBottomLines, publicCopyAllowed } = require('./out2/analysis/act/BottomLines');
  assert.strictEqual(BOTTOM_LINES.length, 5);
  assert.strictEqual(BOTTOM_LINE_LABELS.length, 5);
  assert.strictEqual(bottomLineLabel('law'), '不违背重大法律');

  const task = createAct('task', 1000);
  assert.strictEqual(needsFullChecks(task), false);
  assert.strictEqual(checkBottomLines(task).accepted, true);
  assert.strictEqual(publicCopyAllowed(task), true);

  const relation = createAct('relation', 1000);
  assert.strictEqual(needsFullChecks(relation), true);
  const blank = checkBottomLines(relation);
  assert.strictEqual(blank.accepted, false);
  assert.strictEqual(blank.missing.length, 5);
  assert.ok(blank.reason.includes('五项必填'));

  for (const line of relation.bottomLines) {
    line.verdict = 'pass';
  }
  assert.strictEqual(checkBottomLines(relation).accepted, true);
  relation.bottomLines[2].verdict = 'crossed';
  const noNote = checkBottomLines(relation);
  assert.strictEqual(noNote.accepted, false);
  assert.deepStrictEqual(noNote.missing, ['trust']);
  relation.bottomLines[2].note = '例：越线说明';
  assert.strictEqual(checkBottomLines(relation).accepted, true);

  // 纯事务但面向公开，同样五项必填。
  const publicTask = createAct('task', 1000);
  publicTask.publicFacing = true;
  assert.strictEqual(needsFullChecks(publicTask), true);
  assert.strictEqual(checkBottomLines(publicTask).accepted, false);

  // 越法律线仍可留痕，但公共副本关闭。
  const law = createAct('task', 1000);
  law.bottomLines[4].verdict = 'crossed';
  assert.strictEqual(checkBottomLines(law).accepted, false);
  law.bottomLines[4].note = '例：越线说明';
  assert.strictEqual(checkBottomLines(law).accepted, true);
  assert.strictEqual(publicCopyAllowed(law), false);
});

test('权重取 0 到 4，不相等时必须写理由', () => {
  const { emptyWeights } = require('./out2/model/Act');
  const { checkWeights } = require('./out2/analysis/act/BottomLines');
  assert.strictEqual(checkWeights(emptyWeights(), '').accepted, true);
  const uneven = emptyWeights();
  uneven.meaning = 4;
  const refused = checkWeights(uneven, '');
  assert.strictEqual(refused.accepted, false);
  assert.ok(refused.reason.includes('这样分配的理由'));
  assert.strictEqual(checkWeights(uneven, '例：这次以意义为先').accepted, true);
  const outOfRange = emptyWeights();
  outOfRange.self = 5;
  assert.strictEqual(checkWeights(outOfRange, '例：理由').accepted, false);
  const negative = emptyWeights();
  negative.other = -1;
  assert.strictEqual(checkWeights(negative, '例：理由').accepted, false);
});

test('策略实验只统计已判定后果并按情境与姿态分组', () => {
  const { createAct, postureLabel, toPosture, toActOutcome } = require('./out2/model/Act');
  const { postureOutcomes } = require('./out2/analysis/act/Posture');
  assert.strictEqual(postureLabel('soft'), '示弱');
  assert.strictEqual(toPosture('whatever'), 'direct');
  assert.strictEqual(toActOutcome('whatever'), null);
  assert.strictEqual(toActOutcome('worse'), 'worse');

  const empty = postureOutcomes([]);
  assert.deepStrictEqual(empty.rows, []);
  assert.strictEqual(empty.excluded, 0);
  assert.ok(empty.cannotSay.length > 0);
  assert.ok(empty.cannotSay.some((line) => line.includes('不衡量沟通能力')));

  const make = (situation, posture, actual, outcome, at) => {
    const act = createAct(situation, at);
    act.posture = posture;
    act.actualConsequence = actual;
    act.outcome = outcome;
    return act;
  };
  const acts = [
    make('relation', 'soft', '例：对方没有升级', 'better', 1),
    make('relation', 'soft', '例：协商顺利', 'better', 2),
    make('relation', 'soft', '例：僵住了', 'worse', 3),
    make('relation', 'strong', '例：对方升级', 'worse', 4),
    make('task', 'direct', '例：按期完成', 'as_expected', 5),
    make('relation', 'soft', '', null, 6),
    make('relation', 'soft', '例：有后果但没判定', null, 7)
  ];
  const report = postureOutcomes(acts);
  assert.strictEqual(report.excluded, 2);
  assert.strictEqual(report.excludeReasons.length, 2);
  assert.strictEqual(report.rows.length, 3);
  assert.strictEqual(report.rows[0].situation, 'task');
  assert.strictEqual(report.rows[0].asExpected, 1);
  const soft = report.rows.find((row) => row.posture === 'soft');
  assert.strictEqual(soft.samples, 3);
  assert.strictEqual(soft.better, 2);
  assert.strictEqual(soft.worse, 1);
  assert.strictEqual(soft.asExpected, 0);
});

test('情理法三栏缺失给出原文提示，情栏须指向具体的人', () => {
  const { createAct } = require('./out2/model/Act');
  const { emptyLayers, LAYER_HINTS, LAYER_LABELS } = require('./out2/model/Expression');
  const { checkLayers } = require('./out2/analysis/act/Expression');
  assert.deepStrictEqual(LAYER_HINTS, ['容易失去边界', '容易把人转成资源', '容易失去具体的人']);
  assert.deepStrictEqual(LAYER_LABELS, ['法', '理', '情']);

  const task = createAct('task', 1000);
  const blank = checkLayers(task, emptyLayers());
  assert.strictEqual(blank.accepted, true);
  assert.deepStrictEqual(blank.missing, ['法', '理', '情']);
  assert.deepStrictEqual(blank.hints, LAYER_HINTS);

  const relation = createAct('relation', 1000);
  const noFeeling = checkLayers(relation, emptyLayers());
  assert.strictEqual(noFeeling.accepted, false);
  assert.ok(noFeeling.reason.includes('「情」栏必填'));

  const layers = emptyLayers();
  layers.feeling = '例：一位具体的人的处境';
  const noLink = checkLayers(relation, layers);
  assert.strictEqual(noLink.accepted, false);
  assert.ok(noLink.reason.includes('具体的他者记录'));
  layers.otherId = 'other_1';
  layers.law = '例：不可越过的边界';
  layers.reason = '例：后果检查';
  const full = checkLayers(relation, layers);
  assert.strictEqual(full.accepted, true);
  assert.deepStrictEqual(full.missing, []);
  assert.deepStrictEqual(full.hints, []);
});

test('抽象集合词只提示，不阻断', () => {
  const { createAct } = require('./out2/model/Act');
  const { emptyLayers, abstractTermsIn, ABSTRACT_TERMS } = require('./out2/model/Expression');
  const { checkLayers } = require('./out2/analysis/act/Expression');
  assert.ok(ABSTRACT_TERMS.includes('群众'));
  assert.deepStrictEqual(abstractTermsIn('例：群众和大家都会这样'), ['群众', '大家']);
  assert.deepStrictEqual(abstractTermsIn('例：一位具体的人'), []);

  const relation = createAct('relation', 1000);
  const layers = emptyLayers();
  layers.law = '例：边界';
  layers.reason = '例：后果';
  layers.feeling = '例：为了群众';
  layers.otherId = 'other_1';
  const report = checkLayers(relation, layers);
  assert.strictEqual(report.accepted, true);
  assert.ok(report.abstractWarning.includes('群众'));
  assert.ok(report.abstractWarning.includes('没有指向具体的人'));
});

test('双栏都存，四问必填，越法律线不生成公共副本', () => {
  const { createAct } = require('./out2/model/Act');
  const { createTranslation, emptyMeasure, MEASURE_LABELS } = require('./out2/model/Expression');
  const { checkPublicCopy } = require('./out2/analysis/act/Expression');
  assert.strictEqual(MEASURE_LABELS.length, 4);
  const act = createAct('relation', 1000);
  const empty = createTranslation(act.id, '', '', 1000);
  assert.strictEqual(checkPublicCopy(act, empty).accepted, false);

  const draft = createTranslation(act.id, '', '例：我的私人语言', 1000);
  const noPublic = checkPublicCopy(act, draft);
  assert.strictEqual(noPublic.accepted, false);
  assert.ok(noPublic.reason.includes('两栏都要存'));
  assert.strictEqual(draft.privateText, '例：我的私人语言');

  draft.publicText = '例：公共语言';
  const noMeasure = checkPublicCopy(act, draft);
  assert.strictEqual(noMeasure.accepted, false);
  assert.strictEqual(noMeasure.missing.length, 4);
  draft.measure = emptyMeasure();
  draft.measure.audience = '例：对象';
  draft.measure.angle = '例：角度';
  draft.measure.consequence = '例：后果';
  assert.strictEqual(checkPublicCopy(act, draft).missing.length, 1);
  draft.measure.honesty = '例：两者能否同时保持';
  assert.strictEqual(checkPublicCopy(act, draft).accepted, true);
  // 回程可选，私人原文不被覆盖。
  draft.afterTranslation = '例：翻译之后我自己怎么看';
  assert.strictEqual(checkPublicCopy(act, draft).accepted, true);
  assert.strictEqual(draft.privateText, '例：我的私人语言');

  act.bottomLines[4].verdict = 'crossed';
  act.bottomLines[4].note = '例：越线说明';
  const blocked = checkPublicCopy(act, draft);
  assert.strictEqual(blocked.accepted, false);
  assert.ok(blocked.reason.includes('不生成公共副本'));
  assert.strictEqual(checkPublicCopy(null, draft).accepted, true);
});

test('行动三表建表，私人原文只在插入时写入', () => {
  const schema = fs.readFileSync(SCHEMA_FILE, 'utf8');
  for (const name of ['ACT', 'TRANSLATION', 'SCALE_VIEW']) {
    assert.ok(schema.includes(`DB_TABLES.${name}`), `${name} 未建表`);
  }
  assert.ok(schema.includes('bottom_lines TEXT NOT NULL'));
  assert.ok(schema.includes('private_text TEXT NOT NULL'));
  assert.ok(schema.includes('after_translation TEXT NOT NULL'));
  const { DB_TABLES, LEVELED_TABLES } = require('./out2/db/DbConstants');
  for (const table of [DB_TABLES.ACT, DB_TABLES.TRANSLATION, DB_TABLES.SCALE_VIEW]) {
    assert.ok(LEVELED_TABLES.includes(table), `${table} 未登记密级`);
  }
  const dao = fs.readFileSync('entry/src/main/ets/db/dao/ActDao.ts', 'utf8');
  const fields = dao.substring(dao.indexOf('private writeTranslationFields('),
    dao.indexOf('private async readTranslations('));
  assert.strictEqual(fields.includes('PRIVATE_TEXT'), false);
  const insert = dao.substring(dao.indexOf('async insertTranslation('),
    dao.indexOf('async updateTranslation('));
  assert.ok(insert.includes('[TRANSLATION_COLS.PRIVATE_TEXT]: item.privateText'));
  const safe = fs.readFileSync('entry/src/main/ets/db/SafeJson.ts', 'utf8');
  assert.ok(safe.includes('export function parseBottomLines('));
  assert.ok(safe.includes("return found ?? { key: key, verdict: 'unmarked', note: '' }"));
});

test('尺度覆盖度按现场计数，空缺不算退步', () => {
  const { createScaleView, SCALES, SCALE_QUESTIONS, scaleQuestion, toScale } =
    require('./out2/model/ScaleView');
  const { scaleCoverage, defaultScaleThresholds } = require('./out2/analysis/act/ScaleCoverage');
  assert.strictEqual(SCALES.length, 5);
  assert.strictEqual(SCALE_QUESTIONS.length, 5);
  assert.strictEqual(scaleQuestion('history'), '拉长到十年、一代人，它的形状是什么');
  assert.strictEqual(toScale('whatever'), 'individual');
  const thresholds = defaultScaleThresholds();
  const now = 40 * 86400000;

  const empty = scaleCoverage([], [], now, thresholds);
  assert.strictEqual(empty.scenes, 0);
  assert.strictEqual(empty.ratio, null);
  assert.strictEqual(empty.notice, '');
  assert.ok(empty.cannotSay.some((line) => line.includes('不评分、不排名')));

  const ids = ['s1', 's2', 's3', 's4', 's5', 's6'];
  const views = [
    createScaleView('s1', 'individual', '例：个体', now),
    createScaleView('s1', 'group', '例：群体', now),
    createScaleView('s2', 'individual', '例：个体', now),
    createScaleView('s3', 'individual', '', now),
    createScaleView('s4', 'individual', '例：太早', now - 40 * 86400000),
    createScaleView('s4', 'book', '例：太早', now - 40 * 86400000)
  ];
  const report = scaleCoverage(views, ids, now, thresholds);
  assert.strictEqual(report.scenes, 6);
  assert.strictEqual(report.multiScaleScenes, 1);
  assert.ok(Math.abs(report.ratio - 1 / 6) < 1e-9);
  assert.strictEqual(report.notice, '同一段经验只在个体尺度上被看过。');

  const few = scaleCoverage(views, ['s1', 's2'], now, thresholds);
  assert.strictEqual(few.scenes, 2);
  assert.strictEqual(few.notice, '');
  const view = createScaleView('s1', 'relation', '例：关系', now);
  assert.strictEqual(view.id, 'sv_s1_relation');
});

test('行动页接入底线、姿态与双栏翻译', () => {
  const routes = fs.readFileSync('entry/src/main/ets/navigation/Routes.ts', 'utf8');
  const index = fs.readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  const placement = fs.readFileSync('entry/src/main/ets/navigation/EntryPlacement.ts', 'utf8');
  const page = fs.readFileSync('entry/src/main/ets/pages/ActPage.ets', 'utf8');
  const lines = fs.readFileSync('entry/src/main/ets/components/BottomLineEditor.ets', 'utf8');
  const translation = fs.readFileSync('entry/src/main/ets/components/TranslationSection.ets', 'utf8');
  assert.ok(routes.includes("ACT: 'act'"));
  assert.ok(index.includes('name === ROUTES.ACT'));
  assert.ok(index.includes('ActPage()'));
  assert.ok(placement.includes("id: 'drawer_act'"));
  assert.ok(page.includes('BottomLineEditor({'));
  assert.ok(page.includes('TranslationSection({ actId: this.selected.id, act: this.selected })'));
  assert.ok(page.includes('needsFullChecks(this.selected)'));
  assert.ok(page.includes('实际后果与判定成对保存'));
  assert.ok(page.includes('还没有成对保存的后果，统计留空'));
  assert.ok(page.includes('service.postureReport()'));
  assert.ok(page.includes('Math.min(4, Math.max(0, Math.round(parsed)))'));

  assert.ok(lines.includes('越线说明（必填）'));
  assert.ok(lines.includes('涉及他者或面向公开，五项必填'));
  assert.ok(lines.includes('@Event onVerdict'));
  assert.ok(lines.includes('@Event onNote'));
  // 只有越线时才出现说明输入框。
  const noteAt = lines.indexOf("if (this.lineOf(key).verdict === 'crossed') {");
  assert.ok(noteAt > 0);
  assert.ok(lines.substring(noteAt).includes('越线说明（必填）'));

  assert.ok(translation.includes('左栏是原文，写入后不再改动'));
  assert.ok(translation.includes('翻译之后我自己怎么看'));
  assert.ok(translation.includes('不翻译的私有概念'));
  assert.ok(translation.includes('MEASURE_LABELS[0]'));
  assert.ok(translation.includes('MEASURE_LABELS[3]'));
  assert.ok(translation.includes('LAYER_CONTENT[0]'));
  assert.ok(translation.includes('LAYER_CONTENT[2]'));
  assert.ok(translation.includes('service.checkCopy(this.actId, this.selected)'));
  assert.ok(translation.includes('service.layers(this.act, this.selected.layers)'));
  assert.ok(translation.includes('layer_abstract_warning'));
});

test('现场详情每条现场挂一个尺度面板', () => {
  const panel = fs.readFileSync('entry/src/main/ets/components/ScalePanel.ets', 'utf8');
  const detail = fs.readFileSync('entry/src/main/ets/pages/NoteDetailPage.ets', 'utf8');
  assert.ok(detail.includes("import { ScalePanel } from '../components/ScalePanel'"));
  assert.ok(detail.includes("if (kind === 'scene') {"));
  assert.ok(detail.includes('ScalePanel({ sceneId: material.id })'));
  assert.ok(panel.includes("换个${term('scale')}看"));
  assert.ok(panel.includes('写完即存'));
  assert.ok(panel.includes('scaleQuestion(this.activeScale)'));
  assert.ok(panel.includes('service.saveScaleView(this.sceneId, this.activeScale, this.text)'));
  assert.ok(panel.includes('service.coverage()'));
  assert.ok(panel.includes('近三十天还没有现场，覆盖度留空'));
  assert.ok(panel.includes('·已写'));
  // 组件属性不能与 CustomComponent 基类同名。
  assert.strictEqual(panel.includes('@Local scale:'), false);
});

test('降低监控后计数收起，静默才停追问', () => {
  const { quietIndicators, asksQuestions } = require('./out2/analysis/meta/Fatigue');
  assert.strictEqual(quietIndicators('full', false), false);
  assert.strictEqual(quietIndicators('reduced', false), true);
  assert.strictEqual(quietIndicators('silent', false), true);
  assert.strictEqual(quietIndicators('full', true), true);
  // 减弱仍允许一次追问，静默与无理由模式才完全停止。
  assert.strictEqual(asksQuestions('full', false), true);
  assert.strictEqual(asksQuestions('reduced', false), true);
  assert.strictEqual(asksQuestions('silent', false), false);
  assert.strictEqual(asksQuestions('full', true), false);

  const home = fs.readFileSync('entry/src/main/ets/views/WorkbenchView.ets', 'utf8');
  assert.ok(home.includes('quietIndicators(this.meta.monitorLevel, this.meta.noReasonMode)'));
  assert.ok(home.includes('asksQuestions(this.meta.monitorLevel, this.meta.noReasonMode)'));
  assert.ok(home.includes('this.loadMetaState()'));
  assert.ok(home.includes('this.reductionLine()'));
  assert.ok(home.includes("value: '—',"));
  assert.ok(home.includes("caption: '已收起',"));
  assert.ok(home.includes('无理由模式：记录行动，不询问意义'));
  assert.ok(home.includes('&& this.asking()'));
  // 模块本身仍然可达，收起的只是数字。
  assert.ok(home.includes('route: item.route'));
  assert.ok(home.includes('tabKey: item.tabKey'));
});

test('圆角与热区按官方角色取值', () => {
  const theme = fs.readFileSync('entry/src/main/ets/theme/AppTheme.ets', 'utf8');
  assert.ok(theme.includes("badge: $r('sys.float.ohos_id_corner_radius_default_xs')"));
  assert.ok(theme.includes("media: $r('sys.float.ohos_id_corner_radius_default_s')"));
  assert.ok(theme.includes("card: $r('sys.float.ohos_id_corner_radius_card')"));
  assert.ok(theme.includes("control: $r('sys.float.ohos_id_corner_radius_button')"));
  assert.ok(theme.includes("sheet: $r('sys.float.ohos_id_corner_radius_panel')"));
  assert.ok(theme.includes("pageTop: $r('sys.float.padding_level36')"));
  assert.ok(theme.includes("pageBottom: $r('sys.float.padding_level24')"));
  assert.ok(theme.includes("touch: $r('sys.float.ohos_id_button_height')"));
  assert.ok(theme.includes("touchMin: $r('sys.float.ohos_id_button_height')"));
  const card = fs.readFileSync('entry/src/main/ets/components/SectionCard.ets', 'utf8');
  assert.ok(card.includes('.borderRadius(OfficialTokens.metric.radiusCardVp)'));
  const chip = fs.readFileSync('entry/src/main/ets/components/TagChip.ets', 'utf8');
  assert.ok(chip.includes('.constraintSize({ minWidth: AppTheme.spacing.touchMin, minHeight: AppTheme.spacing.touchMin })'));
  assert.ok(chip.includes('.borderRadius(AppTheme.radius.badge)'));
  assert.ok(chip.includes('.textAlign(TextAlign.Center)'));
});

test('行动页的选择与动作走统一热区组件', () => {
  const chip = fs.readFileSync('entry/src/main/ets/components/ChoiceChip.ets', 'utf8');
  const button = fs.readFileSync('entry/src/main/ets/components/TextButton.ets', 'utf8');
  const page = fs.readFileSync('entry/src/main/ets/pages/ActPage.ets', 'utf8');
  assert.ok(chip.includes('.constraintSize({ minHeight: OfficialTokens.metric.compactActionVp })'));
  assert.ok(chip.includes('.borderRadius(OfficialTokens.metric.compactActionVp / 2)'));
  assert.ok(chip.includes('.id(this.chipId)'));
  assert.ok(button.includes('.constraintSize({ minWidth: OfficialTokens.size.touch, minHeight: 48 })'));
  assert.ok(button.includes('.borderRadius(OfficialTokens.metric.radiusControlVp)'));
  assert.ok(button.includes('.id(this.buttonId)'));
  assert.ok(page.includes("import { ChoiceChip } from '../components/ChoiceChip'"));
  assert.ok(page.includes("import { TextButton } from '../components/TextButton'"));
  assert.ok(page.includes("buttonId: 'act_create'"));
  assert.ok(page.includes("buttonId: 'act_save'"));
  assert.ok(page.includes('chipId: `act_posture_${value}`'));
  assert.ok(page.includes('chipId: `act_outcome_${value}`'));
  assert.ok(page.includes("chipId: 'act_public_facing'"));
  // 页内不再自绘 chip 配色，重复实现已移除。
  assert.strictEqual(page.includes('private chipColor('), false);
  assert.strictEqual(page.includes('private chipBackground('), false);
});

test('三类否决权各自成立，证据不足不算否决', () => {
  const { settlementVeto, replyVeto, gateVeto, CHALLENGE_CANNOT_SAY } =
    require('./out2/analysis/model/Veto');
  const { createChallenge, VETO_SOURCES, vetoSourceLabel, toVetoSource } =
    require('./out2/model/ModelChallenge');
  const { modelStatusText, toModelStatus } = require('./out2/model/ModelVersion');
  assert.strictEqual(VETO_SOURCES.length, 3);
  assert.strictEqual(vetoSourceLabel('other_reply'), '他者回应');
  assert.strictEqual(vetoSourceLabel('gate'), '时间到门');
  assert.strictEqual(toVetoSource('whatever'), 'settlement');
  assert.strictEqual(modelStatusText('challenged'), '待修订');
  assert.strictEqual(toModelStatus('challenged'), 'challenged');
  assert.strictEqual(toModelStatus('whatever'), 'active');

  assert.strictEqual(settlementVeto('mv_1', 'fail').raises, true);
  assert.strictEqual(settlementVeto('mv_1', 'partial').raises, true);
  assert.strictEqual(settlementVeto('mv_1', 'hold').raises, false);
  // 不知道不等于错。
  const insufficient = settlementVeto('mv_1', 'insufficient');
  assert.strictEqual(insufficient.raises, false);
  assert.ok(insufficient.reason.includes('不作为否定模型的依据'));
  assert.strictEqual(settlementVeto('mv_1', 'undecidable').raises, false);
  assert.strictEqual(settlementVeto('mv_1', '').raises, false);
  assert.strictEqual(settlementVeto('', 'fail').raises, false);

  assert.strictEqual(replyVeto('mv_1', '例：对方的回应').raises, true);
  assert.strictEqual(replyVeto('mv_1', '   ').raises, false);
  assert.strictEqual(replyVeto('', '例：回应').raises, false);
  assert.strictEqual(gateVeto('mv_1', '例：结论').raises, true);
  assert.strictEqual(gateVeto('mv_1', '').raises, false);
  assert.strictEqual(gateVeto('', '例：结论').raises, false);

  const challenge = createChallenge('mv_1', 'other_reply', 'reply_1', '例：说明', 1000);
  assert.strictEqual(challenge.modelId, 'mv_1');
  assert.strictEqual(challenge.targetId, 'reply_1');
  assert.strictEqual(challenge.level, 'local_only');
  assert.ok(CHALLENGE_CANNOT_SAY.length >= 3);
  assert.ok(CHALLENGE_CANNOT_SAY.some((line) => line.includes('不表示模型已被推翻')));
  assert.ok(CHALLENGE_CANNOT_SAY.some((line) => line.includes('挑战本身不改版本号')));
});

test('模型页显示挑战，门页可指定它检验的模型', () => {
  const page = fs.readFileSync('entry/src/main/ets/pages/ModelPage.ets', 'utf8');
  const gate = fs.readFileSync('entry/src/main/ets/pages/GatePage.ets', 'utf8');
  const picker = fs.readFileSync('entry/src/main/ets/components/ModelPicker.ets', 'utf8');
  assert.ok(page.includes('this.challengeCard()'));
  assert.ok(page.includes('service.challengesFor(model.id)'));
  assert.ok(page.includes('vetoSourceLabel(item.source)'));
  assert.ok(page.includes('CHALLENGE_CANNOT_SAY'));
  assert.ok(page.includes('`${item.id}_${item.status}`'));
  assert.ok(gate.includes('ModelPicker({'));
  assert.ok(gate.includes('service.linkModel(this.selected.id, modelId)'));
  assert.ok(picker.includes('service.recent(20)'));
  assert.ok(picker.includes('未指定模型时，结算、回应与结论都不会触及任何模型'));
  assert.ok(picker.includes('还没有模型，先去模型页写一个可失效的假设'));
  // 三条否决路径都经同一个挑战入口。
  for (const file of ['prediction/PredictionService.ts', 'other/OtherService.ts', 'gate/GateService.ts']) {
    const source = fs.readFileSync(`entry/src/main/ets/${file}`, 'utf8');
    assert.ok(source.includes('models.challenge('), `${file} 未接入挑战入口`);
    assert.ok(source.includes('ModelService.fromStore(this.store)'), `${file} 未复用已有 store`);
  }
  const claim = fs.readFileSync('entry/src/main/ets/model/Claim.ts', 'utf8');
  assert.ok(claim.includes("modelId: prediction.modelId ?? ''"));
});

test('文体决定证据类别，第三人称不产生客观性', () => {
  const { formEvidence, followsOriginal, formSupportsText } =
    require('./out2/analysis/evidence/FormEvidence');
  const { MATERIAL_FORMS } = require('./out2/model/ExperienceMaterial');
  const { materialFormText } = require('./out2/note/NoteDetail');
  assert.strictEqual(MATERIAL_FORMS.length, 8);
  assert.strictEqual(materialFormText('first_person'), '第一人称（未区分）');
  assert.strictEqual(materialFormText('third_person'), '第三人称自我观察');

  // 最关键的一条：把自己写成「他」仍归自我模型。
  assert.strictEqual(formEvidence('third_person').evidenceClass, 'self_model');
  assert.strictEqual(formEvidence('third_person').sceneCap, 1);
  assert.strictEqual(formEvidence('declaration').evidenceClass, 'self_model');
  assert.strictEqual(formEvidence('dialogue').evidenceClass, 'self_model');
  assert.strictEqual(formEvidence('scene_account').evidenceClass, 'scene');
  assert.strictEqual(formEvidence('scene_account').sceneCap, null);
  assert.strictEqual(formEvidence('poem').evidenceClass, 'felt');
  assert.strictEqual(formEvidence('poem').sceneCap, 0);
  assert.strictEqual(formEvidence('reading_note').evidenceClass, 'book');
  assert.strictEqual(formEvidence('public_claim').evidenceClass, 'book');
  assert.strictEqual(formEvidence('public_claim').sceneCap, 0);
  // 旧值不猜测属于宣言还是场景，按较低的一侧计。
  assert.strictEqual(formEvidence('first_person').sceneCap, 1);
  // 未标注与分层补充不覆盖任何东西。
  assert.strictEqual(formEvidence(''), null);
  assert.strictEqual(formEvidence('layered'), null);
  assert.strictEqual(followsOriginal('layered'), true);
  assert.strictEqual(followsOriginal('poem'), false);
  assert.ok(formSupportsText('layered').includes('随原条目'));
  assert.ok(formSupportsText('').includes('按记录本身的来源计'));
  assert.ok(formSupportsText('poem').includes('不能按字面机制解释'));
});

test('文体参与强度计算，诗性概括不能证明现场', () => {
  const { computeStrength } = require('./out2/analysis/evidence/StrengthMatrix');
  const base = (evidence) => {
    return {
      scope: 'scene_fact',
      evidence: evidence,
      blockedScopes: [],
      observedSpanDays: 200,
      minSpanDays: 90,
      hasTestableForm: true,
      hasAlternative: true
    };
  };
  const plain = computeStrength(base([{ source: 'scene', effect: 'supports' }]), 1000);
  assert.strictEqual(plain.value.cap, 3);
  const asThirdPerson = computeStrength(
    base([{ source: 'scene', effect: 'supports', form: 'third_person' }]), 1000);
  assert.strictEqual(asThirdPerson.value.cap, 1);
  assert.deepStrictEqual(asThirdPerson.value.supporting, ['self_model']);
  const asPoem = computeStrength(
    base([{ source: 'felt', effect: 'supports', form: 'poem' }]), 1000);
  assert.strictEqual(asPoem.value.cap, 0);
  assert.ok(asPoem.excludeReasons.some((line) => line.includes('文体限制')));
  const asScene = computeStrength(
    base([{ source: 'self_model', effect: 'supports', form: 'scene_account' }]), 1000);
  assert.strictEqual(asScene.value.cap, 3);
  const asNote = computeStrength(
    base([{ source: 'practice', effect: 'supports', form: 'reading_note' }]), 1000);
  assert.strictEqual(asNote.value.cap, 0);
  // 未标注与分层补充保持原类别。
  assert.strictEqual(computeStrength(
    base([{ source: 'scene', effect: 'supports', form: '' }]), 1000).value.cap, 3);
  assert.strictEqual(computeStrength(
    base([{ source: 'scene', effect: 'supports', form: 'layered' }]), 1000).value.cap, 3);
  // 诗与事实序列并置时，证明现场的是事实那一条。
  const both = computeStrength(base([
    { source: 'felt', effect: 'supports', form: 'poem' },
    { source: 'scene', effect: 'supports', form: 'scene_account' }
  ]), 1000);
  assert.strictEqual(both.value.cap, 3);
  // 文体只收紧现场事实，其他范围仍按类别矩阵。
  const model = computeStrength({
    scope: 'my_model',
    evidence: [{ source: 'scene', effect: 'supports', form: 'poem' }],
    blockedScopes: [], observedSpanDays: 200, minSpanDays: 90,
    hasTestableForm: true, hasAlternative: true
  }, 1000);
  assert.strictEqual(model.value.cap, 2);
});

test('材料条与导出都带文体和它能支持什么', () => {
  const detail = fs.readFileSync('entry/src/main/ets/pages/TraceInfoPage.ets', 'utf8');
  const edit = fs.readFileSync('entry/src/main/ets/pages/NoteEditPage.ets', 'utf8');
  const section = fs.readFileSync('entry/src/main/ets/export/render/EventSection.ts', 'utf8');
  assert.ok(detail.includes('formSupportsText(material.form)'));
  assert.ok(detail.includes('它能支持什么：'));
  assert.ok(section.includes('formSupportsText(material.form)'));
  assert.ok(section.includes('它能支持什么：'));
  // 两处选择器都给出八种文体加未标注，旧值不再作为可选项。
  for (const name of ['QUICK_FORM_OPTIONS', 'FORM_OPTIONS']) {
    const start = edit.indexOf(`const ${name}: MetaOption[] = [`);
    const block = edit.substring(start, edit.indexOf('];', start));
    for (const value of ['scene_account', 'declaration', 'dialogue', 'third_person',
      'poem', 'reading_note', 'layered', 'public_claim']) {
      assert.ok(block.includes(`value: '${value}'`), `${name} 缺 ${value}`);
    }
    assert.ok(block.includes("value: '', label: '未标注'"));
    assert.strictEqual(block.includes("'first_person'"), false);
  }
  // 快速速记不替本人决定文体。
  assert.ok(edit.includes("@Local quickForm: MaterialForm = '';"));
  assert.strictEqual(edit.includes("form: 'first_person'"), false);
});

test('共同实践的参与方式只能来自对方', () => {
  const { createJointPractice, MODE_SOURCES, modeSourceLabel, toModeSource } =
    require('./out2/model/JointPractice');
  const { checkJointPractice, jointEvidence, otherInputUnknown, JOINT_CANNOT_SAY } =
    require('./out2/analysis/other/JointPractice');
  assert.strictEqual(MODE_SOURCES.length, 2);
  assert.strictEqual(modeSourceLabel('stated'), '对方明确陈述');
  assert.strictEqual(modeSourceLabel('jointly_agreed'), '双方共同确认');
  assert.strictEqual(modeSourceLabel(''), '未标注来源');
  assert.strictEqual(toModeSource('inferred'), '');

  const practice = createJointPractice('other_1', '例：一起做一件事', 1000);
  assert.strictEqual(checkJointPractice(practice).accepted, false);
  practice.participationMode = '例：对方可接受的方式';
  const noSource = checkJointPractice(practice);
  assert.strictEqual(noSource.accepted, false);
  assert.ok(noSource.reason.includes('不能由我推断'));
  practice.modeSource = 'stated';
  assert.strictEqual(checkJointPractice(practice).accepted, false);
  practice.myInput = '例：我投入的部分';
  assert.strictEqual(checkJointPractice(practice).accepted, true);
  // 对方投入留空合法。
  assert.strictEqual(otherInputUnknown(practice), true);
  assert.strictEqual(checkJointPractice(practice).accepted, true);

  // 没有实际结果时不产出证据。
  assert.strictEqual(jointEvidence(practice), null);
  practice.outcome = '例：实际结果';
  const evidence = jointEvidence(practice);
  assert.strictEqual(evidence.source, 'other');
  assert.strictEqual(evidence.effect, 'supports');
  practice.modeSource = '';
  assert.strictEqual(jointEvidence(practice), null);
  assert.ok(JOINT_CANNOT_SAY.some((line) => line.includes('不要求对方配合证明我的模型')));
  assert.ok(JOINT_CANNOT_SAY.some((line) => line.includes('留空就是不知道')));
});

test('他者页接入共同实践', () => {
  const page = fs.readFileSync('entry/src/main/ets/pages/OtherPage.ets', 'utf8');
  const section = fs.readFileSync('entry/src/main/ets/components/JointPracticeSection.ets', 'utf8');
  assert.ok(page.includes('JointPracticeSection({ otherId: this.selected.id })'));
  assert.ok(section.includes('与对方一起做什么'));
  assert.ok(section.includes('不能由我推断对方愿意怎样参与'));
  assert.ok(section.includes('对方投入留空：不知道就是不知道'));
  assert.ok(section.includes('JOINT_CANNOT_SAY'));
  assert.ok(section.includes('service.saveJoint(this.selected)'));
  assert.ok(section.includes('chipId: `joint_mode_source_${value}`'));
  assert.ok(section.includes('对方投入了什么（可留空）'));
});

test('裁决输出共同承担时可直接建立共同实践', () => {
  const page = fs.readFileSync('entry/src/main/ets/pages/CostPage.ets', 'utf8');
  const service = fs.readFileSync('entry/src/main/ets/other/OtherService.ts', 'utf8');
  assert.ok(page.includes("if (this.verdict().advice === 'joint') {"));
  assert.ok(page.includes('service.startJoint(this.jointOtherId, this.jointTask)'));
  assert.ok(page.includes('先选一个具体的人。'));
  assert.ok(page.includes('还没有他者记录，先去他者页记一个代称。'));
  assert.ok(page.includes('this.navStack.pushPathByName(ROUTES.OTHER, null)'));
  assert.ok(page.includes('来源只能是对方陈述或双方共同确认'));
  // 双方代价用固定 id 写入，清空即删除。
  assert.ok(service.includes('`cn_joint_${practice.id}_${sides[index]}`'));
  assert.ok(service.includes('await this.costs.deleteById(id)'));
  assert.ok(service.includes("reviewId: '',"));
  assert.ok(service.includes('jointId: practice.id'));
  const dao = fs.readFileSync('entry/src/main/ets/db/dao/CostNoteDao.ts', 'utf8');
  assert.ok(dao.includes('async upsert('));
  assert.ok(dao.includes('return changed > 0 ? changed : this.insert(note);'));
});

test('批判两类各有必填，只否定不算完成', () => {
  const { createCritique, criterionOf, critiqueKindLabel, critiqueTowardLabel,
    toCritiqueKind, toCritiqueToward, toCritiqueStatus } = require('./out2/model/Critique');
  const { checkCritique, isUnfinished, countsAsGrounds } = require('./out2/analysis/model/Critique');
  assert.strictEqual(critiqueKindLabel('logic'), '逻辑漏洞');
  assert.strictEqual(critiqueTowardLabel('self'), '朝向自己');
  assert.strictEqual(toCritiqueKind('whatever'), 'logic');
  assert.strictEqual(toCritiqueToward('whatever'), 'self');
  assert.strictEqual(toCritiqueStatus('whatever'), 'open');

  const logic = createCritique('model', 'mv_1', 'logic', 'self', 1000);
  const blank = checkCritique(logic);
  assert.strictEqual(blank.accepted, false);
  assert.ok(blank.reason.includes('只写「这不对」不算完成'));
  logic.text = '例：第二步不成立';
  assert.strictEqual(checkCritique(logic).accepted, true);
  // 只有否定、没有补充变量：可以保存，但不计入解释力提升。
  assert.strictEqual(isUnfinished(logic), true);
  assert.strictEqual(countsAsGrounds(logic), false);
  logic.addedVariable = '例：补上的变量';
  assert.strictEqual(isUnfinished(logic), false);
  assert.strictEqual(countsAsGrounds(logic), true);

  const prediction = createCritique('claim', 'pr_1', 'prediction', 'external', 1000);
  prediction.ifTrue = '例：成立会看到的';
  const oneSided = checkCritique(prediction);
  assert.strictEqual(oneSided.accepted, false);
  assert.ok(oneSided.reason.includes('两侧都要写'));
  assert.strictEqual(criterionOf(prediction), '');
  prediction.ifFalse = '例：不成立会看到的';
  assert.strictEqual(checkCritique(prediction).accepted, true);
  assert.strictEqual(isUnfinished(prediction), false);
  assert.strictEqual(countsAsGrounds(prediction), true);
  const criterion = criterionOf(prediction);
  assert.ok(criterion.includes('成立会看到：例：成立会看到的'));
  assert.ok(criterion.includes('不成立会看到：例：不成立会看到的'));
  assert.strictEqual(criterionOf(logic), '');
});

test('自审比例与对立材料配额只在样本够时提示', () => {
  const { createCritique } = require('./out2/model/Critique');
  const { selfReviewRatio, stanceQuota } = require('./out2/analysis/model/Critique');
  const empty = selfReviewRatio([]);
  assert.strictEqual(empty.total, 0);
  assert.strictEqual(empty.ratio, null);
  assert.strictEqual(empty.notice, '');
  assert.ok(empty.cannotSay.some((line) => line.includes('不说明批判质量')));

  const external = [];
  for (let i = 0; i < 5; i += 1) {
    external.push(createCritique('model', 'mv_1', 'logic', 'external', 1000 + i));
  }
  const allExternal = selfReviewRatio(external);
  assert.strictEqual(allExternal.ratio, 0);
  assert.strictEqual(allExternal.notice, '批判只朝向外部。');
  const few = selfReviewRatio(external.slice(0, 3));
  assert.strictEqual(few.notice, '');
  external[0].toward = 'self';
  const mixed = selfReviewRatio(external);
  assert.strictEqual(mixed.towardSelf, 1);
  assert.ok(Math.abs(mixed.ratio - 0.2) < 1e-9);
  assert.strictEqual(mixed.notice, '');

  const noReadings = stanceQuota([]);
  assert.strictEqual(noReadings.readings, 0);
  assert.strictEqual(noReadings.allSupporting, false);
  assert.strictEqual(noReadings.notice, '');
  const agree = stanceQuota(['support', 'support', 'support', 'support', 'support']);
  assert.strictEqual(agree.allSupporting, true);
  assert.strictEqual(agree.notice, '近 30 天阅读材料全为支持立场，没有对立材料。');
  assert.strictEqual(stanceQuota(['support', 'support', 'support', 'support', 'support'], 5, 7).notice,
    '近 7 天阅读材料全为支持立场，没有对立材料。');
  const withChallenge = stanceQuota(['support', 'challenge', 'support', 'support', 'support']);
  assert.strictEqual(withChallenge.allSupporting, false);
  assert.strictEqual(withChallenge.challenging, 1);
  // 未表态不计入支持或对立。
  const unmarked = stanceQuota(['', '', '', '', '']);
  assert.strictEqual(unmarked.undecided, 5);
  assert.strictEqual(unmarked.allSupporting, false);
  assert.strictEqual(unmarked.notice, '');
  assert.ok(unmarked.cannotSay.some((line) => line.includes('未表态的材料不计入')));
});

test('模型页接入批判入口与两个比值', () => {
  const page = fs.readFileSync('entry/src/main/ets/pages/ModelPage.ets', 'utf8');
  const section = fs.readFileSync('entry/src/main/ets/components/CritiqueSection.ets', 'utf8');
  assert.ok(page.includes('CritiqueSection({ modelId: this.selected.id })'));
  assert.ok(section.includes("凡事先${term('critique')}"));
  assert.ok(section.includes('哪一步不成立'));
  assert.ok(section.includes('如果它对，会看到什么'));
  assert.ok(section.includes('如果它错，会看到什么'));
  assert.ok(section.includes('只有否定也可以保存'));
  assert.ok(section.includes('未完成的批判'));
  assert.ok(section.includes('service.selfReview()'));
  assert.ok(section.includes('service.stanceQuota(Date.now())'));
  assert.ok(section.includes('还没有批判条目，自审比例留空'));
  assert.ok(section.includes('近期没有阅读材料，立场配额留空'));
  const service = fs.readFileSync('entry/src/main/ets/claim/CritiqueService.ts', 'utf8');
  assert.ok(service.includes('countsAsGrounds(item)'));
  assert.ok(service.includes("item.source === 'reading'"));
});

test('往返比只在有回程时给出比值', () => {
  const { createTrackSwitch, trackLabel, toTrack } = require('./out2/model/TrackSwitch');
  const { trackRatio, defaultTrackThresholds } = require('./out2/analysis/note/TrackRatio');
  assert.strictEqual(trackLabel('felt'), '感受');
  assert.strictEqual(toTrack('whatever'), 'felt');
  const thresholds = defaultTrackThresholds();

  const empty = trackRatio([], thresholds);
  assert.strictEqual(empty.feltToInterpretation, 0);
  assert.strictEqual(empty.ratio, null);
  assert.strictEqual(empty.notice, '');
  assert.ok(empty.cannotSay.some((line) => line.includes('不说明感受是否充分')));

  const moves = [];
  for (let i = 0; i < 6; i += 1) {
    moves.push(createTrackSwitch('s1', 'felt', 'interpretation', 1000 + i));
  }
  moves.push(createTrackSwitch('s1', 'interpretation', 'felt', 2000));
  const oneBack = trackRatio(moves, thresholds);
  assert.strictEqual(oneBack.feltToInterpretation, 6);
  assert.strictEqual(oneBack.interpretationToFelt, 1);
  assert.strictEqual(oneBack.ratio, 6);
  assert.strictEqual(oneBack.notice, '感受尚未展开就已成为认知资源。');

  // 一次都没回到感受：比值留空，但同样给提示。
  const noBack = trackRatio(moves.slice(0, 6), thresholds);
  assert.strictEqual(noBack.ratio, null);
  assert.strictEqual(noBack.notice, '感受尚未展开就已成为认知资源。');

  const balanced = [];
  for (let i = 0; i < 4; i += 1) {
    balanced.push(createTrackSwitch('s1', 'felt', 'interpretation', 1000 + i));
    balanced.push(createTrackSwitch('s1', 'interpretation', 'felt', 2000 + i));
  }
  const even = trackRatio(balanced, thresholds);
  assert.strictEqual(even.ratio, 1);
  assert.strictEqual(even.notice, '');
  // 同轨到同轨不算一次往返。
  const same = trackRatio([createTrackSwitch('s1', 'felt', 'felt', 1000)], thresholds);
  assert.strictEqual(same.feltToInterpretation, 0);
  assert.strictEqual(same.interpretationToFelt, 0);
  // 样本不够时不提示。
  const few = trackRatio(moves.slice(0, 2), thresholds);
  assert.strictEqual(few.notice, '');
});

test('速记详情显示轨间往返', () => {
  const detail = fs.readFileSync('entry/src/main/ets/pages/NoteDetailPage.ets', 'utf8');
  const edit = fs.readFileSync('entry/src/main/ets/pages/NoteEditPage.ets', 'utf8');
  assert.ok(detail.includes('tracks.ratioFor(noteId)'));
  assert.ok(detail.includes('这条记录还没有轨间往返'));
  assert.ok(detail.includes('没有回程，比值留空'));
  assert.ok(detail.includes('note_track_notice'));
  assert.ok(edit.includes('.onFocus(() => {'));
  assert.ok(edit.includes('this.noteTrackFocus(kind)'));
  assert.ok(edit.includes('await this.flushTrackSwitches(saved.eventId)'));
  assert.ok(edit.includes('await this.flushTrackSwitches(this.noteId)'));
  // 其他轨既不发起也不打断一次往返。
  const focus = edit.substring(edit.indexOf('private noteTrackFocus('),
    edit.indexOf('private async flushTrackSwitches('));
  assert.ok(focus.includes('if (track === null) {'));
  assert.ok(focus.includes('this.lastTrack !== track'));
});

test('内化三量由应用行为产生，不描述人', () => {
  const { mandatoryStepCount, meanMandatorySteps, metaSecondsOf, repeatedPromptCount, internalization } =
    require('./out2/analysis/meta/Internalization');
  // 强制步骤数读自应用自己的保存规则。
  assert.strictEqual(mandatoryStepCount(false, false), 1);
  assert.strictEqual(mandatoryStepCount(true, false), 2);
  assert.strictEqual(mandatoryStepCount(true, true), 3);
  assert.strictEqual(mandatoryStepCount(false, true), 1);
  // 没有运行记录时取下限一，有记录时按各次实际要求取均值。
  assert.strictEqual(meanMandatorySteps([]), 1);
  const runOf = (decided, joint, metaSeconds) => {
    return { decidedRecorded: decided, jointRecorded: joint, metaSeconds: metaSeconds };
  };
  assert.strictEqual(meanMandatorySteps([runOf(false, false, 0), runOf(true, true, 0)]), 2);
  assert.strictEqual(meanMandatorySteps([runOf(false, false, 0)]), 1);
  // 监控占比的分子是元检查实际耗时，不是调节步耗时。
  assert.strictEqual(metaSecondsOf([runOf(false, false, 30), runOf(false, false, 12)]), 42);
  assert.strictEqual(metaSecondsOf([]), 0);
  assert.strictEqual(metaSecondsOf([runOf(false, false, -5)]), 0);

  const now = 40 * 86400000;
  const asks = [
    { promptKey: 'q1', shownAt: now },
    { promptKey: 'q1', shownAt: now - 1000 },
    { promptKey: 'q1', shownAt: now - 2000 },
    { promptKey: 'q2', shownAt: now },
    { promptKey: 'q3', shownAt: now - 40 * 86400000 },
    { promptKey: '', shownAt: now }
  ];
  assert.strictEqual(repeatedPromptCount(asks, now), 2);
  assert.strictEqual(repeatedPromptCount([], now), 0);

  const quiet = internalization(1, 0, 30, 120);
  assert.strictEqual(quiet.mandatorySteps, 1);
  assert.strictEqual(quiet.metaShare, 0.25);
  assert.strictEqual(quiet.notice, '');
  assert.ok(quiet.cannotSay.some((line) => line.includes('不描述人的状态')));
  assert.ok(quiet.cannotSay.some((line) => line.includes('不自动增加监控')));
  assert.ok(quiet.cannotSay.some((line) => line.includes('不能宣布达成')));
  // 没有运行时长时占比留空，不显示零。
  assert.strictEqual(internalization(1, 0, 0, 0).metaShare, null);
  const forcing = internalization(3, 2, 30, 120);
  assert.ok(forcing.notice.includes('可以选择降低监控强度'));
});

test('追问按问题记账，承诺页显示内化三量', () => {
  const panel = fs.readFileSync('entry/src/main/ets/components/ReviewPromptPanel.ets', 'utf8');
  const home = fs.readFileSync('entry/src/main/ets/views/WorkbenchView.ets', 'utf8');
  const vow = fs.readFileSync('entry/src/main/ets/pages/VowPage.ets', 'utf8');
  assert.ok(panel.includes('@Event onAsk: (promptKey: string) => void'));
  assert.ok(panel.includes('this.announceCurrent()'));
  assert.ok(panel.includes('this.onAsk(visible[this.promptIndex % visible.length].id)'));
  assert.ok(home.includes('this.recordPromptAsk(promptKey)'));
  assert.ok(home.includes('service.recordAsk(promptKey)'));
  assert.ok(vow.includes('this.internalizationCard()'));
  assert.ok(vow.includes('metrics.read()'));
  assert.ok(vow.includes('强制步骤数'));
  assert.ok(vow.includes('重复追问数'));
  assert.ok(vow.includes('还没有运行时长，留空'));
  // 追问记录不带密级列：它描述应用，不是关于人的记录。
  const constants = fs.readFileSync('entry/src/main/ets/db/DbConstants.ts', 'utf8');
  const leveled = constants.substring(constants.indexOf('LEVELED_TABLES'),
    constants.indexOf('DB_TABLES_CHILD_FIRST'));
  assert.strictEqual(leveled.includes('PROMPT_ASK'), false);
});

test('活壳追问按问题记账', () => {
  const panel = fs.readFileSync('entry/src/main/ets/components/ReviewPromptPanel.ets', 'utf8');
  const form = fs.readFileSync('entry/src/main/ets/components/ReviewForm.ets', 'utf8');
  const home = fs.readFileSync('entry/src/main/ets/views/WorkbenchView.ets', 'utf8');
  const crypto = require('crypto');
  assert.ok(panel.includes('this.onAsk(visible[this.promptIndex % visible.length].id)'));
  const instantiation = form.substring(form.indexOf('ReviewPromptPanel({'),
    form.indexOf('onDismiss:', form.indexOf('ReviewPromptPanel({')));
  assert.ok(instantiation.includes('onAsk: (promptKey: string) => {'));
  assert.ok(instantiation.includes('this.recordPromptAsk(promptKey)'));
  assert.ok(form.includes('service.recordAsk(promptKey)'));
  // WorkbenchView has no instantiation site; its bytes stay pinned against accidental edits.
  const normalized = home.replace(/\r\n/g, '\n');
  assert.strictEqual(crypto.createHash('sha256').update(normalized, 'utf8').digest('hex'),
    'b173085f3e4466a13a30ffe1aeb27797804a6201a9cab54b1fb3173561ff6bd0');
});

test('追问记账空键不写', () => {
  const metrics = fs.readFileSync('entry/src/main/ets/settings/MetaMetricsService.ts', 'utf8');
  const record = metrics.substring(metrics.indexOf('async recordAsk('), metrics.indexOf('async read('));
  assert.ok(record.includes('if (promptKey.length === 0) {'));
  assert.ok(record.includes('return;'));
  assert.ok(record.includes('await this.asks.record(promptKey, now);'));
  const { repeatedPromptCount } = require('./out2/analysis/meta/Internalization');
  assert.strictEqual(repeatedPromptCount([{ promptKey: '', shownAt: 2000 }], 2000, 30), 0);
});

test('内化趋势按前后两窗判定', () => {
  const { internalizationTrend } = require('./out2/analysis/meta/InternalizationTrend');
  const windowOf = (mandatorySteps, repeatedPrompts, metaShare) => {
    return { mandatorySteps: mandatorySteps, repeatedPrompts: repeatedPrompts, metaShare: metaShare };
  };
  const previous = windowOf(3, 2, 0.4);
  assert.deepStrictEqual(internalizationTrend(windowOf(2, 1, 0.2), previous),
    { allDown: true, anyUp: false, mixed: false });
  assert.deepStrictEqual(internalizationTrend(windowOf(2, 3, 0.2), previous),
    { allDown: false, anyUp: true, mixed: false });
  assert.deepStrictEqual(internalizationTrend(windowOf(3, 2, 0.1), previous),
    { allDown: false, anyUp: false, mixed: true });
  // A null share on either side takes that quantity out of the comparison.
  assert.deepStrictEqual(internalizationTrend(windowOf(2, 1, null), windowOf(3, 2, null)),
    { allDown: true, anyUp: false, mixed: false });
  assert.deepStrictEqual(internalizationTrend(windowOf(2, 1, 0.2), windowOf(3, 2, null)),
    { allDown: true, anyUp: false, mixed: false });
});

test('三量同降且产出修订才减默认', () => {
  const { internalizationTrend, shouldReduceDefaults } = require('./out2/analysis/meta/InternalizationTrend');
  const down = internalizationTrend({ mandatorySteps: 1, repeatedPrompts: 0, metaShare: 0.1 },
    { mandatorySteps: 2, repeatedPrompts: 1, metaShare: 0.2 });
  assert.strictEqual(shouldReduceDefaults(down, true), true);
  assert.strictEqual(shouldReduceDefaults(down, false), false);
  const up = internalizationTrend({ mandatorySteps: 3, repeatedPrompts: 0, metaShare: 0.1 },
    { mandatorySteps: 2, repeatedPrompts: 1, metaShare: 0.2 });
  assert.strictEqual(shouldReduceDefaults(up, true), false);
  const mixed = internalizationTrend({ mandatorySteps: 2, repeatedPrompts: 1, metaShare: 0.1 },
    { mandatorySteps: 2, repeatedPrompts: 1, metaShare: 0.2 });
  assert.strictEqual(shouldReduceDefaults(mixed, true), false);
});

test('任一量上升不自动加监控', () => {
  const { internalizationTrend, trendAdvice } = require('./out2/analysis/meta/InternalizationTrend');
  const up = internalizationTrend({ mandatorySteps: 3, repeatedPrompts: 0, metaShare: 0.1 },
    { mandatorySteps: 2, repeatedPrompts: 1, metaShare: 0.2 });
  assert.strictEqual(trendAdvice(up).autoRaise, false);
  assert.strictEqual(trendAdvice(up).suggestLower, true);
  const down = internalizationTrend({ mandatorySteps: 1, repeatedPrompts: 0, metaShare: 0.1 },
    { mandatorySteps: 2, repeatedPrompts: 1, metaShare: 0.2 });
  assert.strictEqual(trendAdvice(down).autoRaise, false);
  assert.strictEqual(trendAdvice(down).suggestLower, false);
});

test('减默认只降提示与展开不阻断', () => {
  const { reducedDefaults, openZone } = require('./out2/analysis/meta/InternalizationTrend');
  assert.deepStrictEqual(reducedDefaults(), { promptVisible: false, openSteps: [0] });
  assert.deepStrictEqual(openZone([0], 3), [0, 3]);
  assert.deepStrictEqual(openZone([0], 0), [0]);
  assert.deepStrictEqual(openZone([0, 3], 2), [0, 2, 3]);
});

test('减默认接在活壳运行上', () => {
  const form = fs.readFileSync('entry/src/main/ets/components/ReviewForm.ets', 'utf8');
  assert.ok(form.includes('await this.applyInternalizationDefaults(hostContext)'));
  assert.ok(form.includes('const readout = await metrics.readTrend()'));
  assert.ok(form.includes('if (!readout.reduceDefaults)'));
  assert.ok(form.includes('const reduced = reducedDefaults()'));
  assert.ok(form.includes('this.promptVisible = reduced.promptVisible'));
  assert.ok(form.includes('this.openSteps = reduced.openSteps'));
  assert.ok(form.includes('this.openSteps = openZone(this.openSteps, index)'));
  const method = form.substring(form.indexOf('private async applyInternalizationDefaults('),
    form.indexOf('private openStep('));
  assert.ok(method.includes('if (this.template !== null) {'));
  assert.strictEqual(method.includes('setMonitorLevel'), false);
});

test('上升提示在承诺页三量卡', () => {
  const vow = fs.readFileSync('entry/src/main/ets/pages/VowPage.ets', 'utf8');
  assert.ok(vow.includes("id('vow_internalization_trend')"));
  assert.ok(vow.includes('this.trend.advice.suggestLower'));
  assert.ok(vow.includes('metrics.readTrend()'));
  const trendBlock = vow.substring(vow.indexOf('this.trend.advice.suggestLower'),
    vow.indexOf('ForEach(this.inner.cannotSay'));
  assert.strictEqual(trendBlock.includes('setMonitorLevel'), false);
});

test('改词典即时生效且退役键不生效', () => {
  const { TERM_KEYS, defaultTerm } = require('./out2/model/Lexicon');
  const { applyLexicon, term, clearLexicon } = require('./out2/settings/Terms');
  applyLexicon([{ key: 'trace', term: '刻痕', note: '', createdAt: 1 }]);
  assert.strictEqual(term('trace'), '刻痕');
  assert.strictEqual(term('review'), '省察');
  // The retired keys keep no default and accept no override.
  assert.strictEqual(TERM_KEYS.includes('workbench'), false);
  assert.strictEqual(TERM_KEYS.includes('drawer'), false);
  assert.strictEqual(TERM_KEYS.length, 23);
  applyLexicon([{ key: 'workbench', term: '工作间', note: '', createdAt: 2 }]);
  assert.strictEqual(term('workbench'), 'workbench');
  assert.strictEqual(defaultTerm('workbench'), 'workbench');
  clearLexicon();
  assert.strictEqual(term('trace'), '痕迹');
});

test('复盘标题收口到词典', () => {
  const page = fs.readFileSync('entry/src/main/ets/pages/ReviewPage.ets', 'utf8');
  assert.ok(page.includes("title: term('review')"));
  // 周/月不再占首屏页签；两者仍在标题栏「更多」里各自命名。
  assert.ok(page.includes("'改做月运行'"));
  assert.ok(page.includes("'改做周运行'"));
  assert.strictEqual(page.includes('Tabs('), false);
  assert.strictEqual(page.includes("title: '复盘'"), false);
  const { defaultTerm } = require('./out2/model/Lexicon');
  assert.strictEqual(defaultTerm('review'), '省察');
});

test('改词后底栏同步', () => {
  const shell = fs.readFileSync('entry/src/main/ets/pages/WorkbenchShell.ets', 'utf8');
  assert.ok(shell.includes('subscribeTabRefresh(TabKey.TRACE, this.lexiconListener)'));
  assert.ok(shell.includes('subscribeTabRefresh(TabKey.RUN, this.lexiconListener)'));
  assert.ok(shell.includes('subscribeTabRefresh(TabKey.LIMIT, this.lexiconListener)'));
  assert.ok(shell.includes('subscribeTabRefresh(TabKey.MINE, this.lexiconListener)'));
  assert.ok(shell.includes('unsubscribeTabRefresh(TabKey.TRACE, this.lexiconListener)'));
  assert.ok(shell.includes('private lexiconListener: () => void'));
  assert.ok(shell.includes('this.tabLabels = TAB_ITEMS.map((item: TabItem): string => term(item.termKey))'));
});

test('词典概念键正文全覆盖', () => {
  const { TERM_KEYS } = require('./out2/model/Lexicon');
  const files = [];
  const walk = (dir) => {
    for (const name of fs.readdirSync(dir)) {
      const full = `${dir}/${name}`;
      if (fs.statSync(full).isDirectory()) {
        walk(full);
        continue;
      }
      if (full.endsWith('.ets') || full.endsWith('.ts')) {
        files.push(full);
      }
    }
  };
  walk('entry/src/main/ets');
  const body = files.filter((file) => !file.endsWith('LexiconPage.ets'))
    .map((file) => fs.readFileSync(file, 'utf8')).join('\n');
  for (const key of TERM_KEYS) {
    const literal = body.includes(`term('${key}')`);
    // The four root positions are mapped by key in the bottom bar.
    const bottom = ['trace', 'review', 'limit', 'mine'].includes(key) && body.includes('term(item.termKey)');
    assert.ok(literal || bottom, `${key} 没有正文调用`);
  }
  assert.strictEqual(TERM_KEYS.length, 23);
});

test('导出保留私人概念标记', () => {
  const { lexiconExportEntries } = require('./out2/export/LexiconExport');
  const { renderLexiconSection } = require('./out2/export/render/LexiconSection');
  const { renderExportDocument } = require('./out2/export/render');
  const entries = [
    { key: 'review', term: '过一遍', note: '', createdAt: 1 },
    { key: 'trace', term: '刻痕', note: '', createdAt: 2 },
    { key: 'gate', term: '门', note: '', createdAt: 3 },
    { key: 'workbench', term: '工作间', note: '', createdAt: 4 }
  ];
  const kept = lexiconExportEntries(entries);
  assert.strictEqual(kept.length, 2);
  assert.deepStrictEqual(kept[0], { key: 'review', fallback: '省察', own: '过一遍' });
  assert.deepStrictEqual(kept[1], { key: 'trace', fallback: '痕迹', own: '刻痕' });
  const section = renderLexiconSection(kept);
  assert.ok(section.includes('## 私人概念'));
  assert.ok(section.includes('省察 → 过一遍（私人概念）'));
  assert.ok(section.includes('痕迹 → 刻痕（私人概念）'));
  const markdown = renderExportDocument({
    events: [], decisions: [], relations: [], predictions: [], anchors: [],
    statusRecords: [], reviews: [], lexicon: kept, exportedAt: 1000
  });
  assert.ok(markdown.includes('## 私人概念'));
  assert.ok(markdown.includes('省察 → 过一遍（私人概念）'));
  // Nothing renamed means no section at all.
  assert.strictEqual(renderLexiconSection([]), '');
});

test('结算按事件发生时间，判断不可撤回', () => {
  const service = fs.readFileSync('entry/src/main/ets/prediction/PredictionService.ts', 'utf8');
  const page = fs.readFileSync('entry/src/main/ets/pages/PredictionSettlePage.ets', 'utf8');
  const dao = fs.readFileSync('entry/src/main/ets/db/dao/PredictionDao.ts', 'utf8');
  assert.ok(service.includes('const eventDate = occurredAt.trim().length > 0 ? occurredAt.trim() : existing.settlementDate'));
  assert.ok(service.includes("throw new Error('event date required')"));
  assert.ok(service.includes("throw new Error('event not happened')"));
  assert.strictEqual(service.includes('prediction not due'), false);
  assert.ok(page.includes('按事件发生时间判定，不按你何时得知'));
  assert.ok(page.includes("id('settle_occurred_at')"));
  assert.ok(page.includes('Date.now(), this.occurredAt'));
  assert.strictEqual(page.includes('还没到结算日'), false);
  assert.ok(dao.includes('[PREDICTION_COLS.OCCURRED_AT] = occurredAt'));
  // 判断不可撤回：预测没有删除路径。
  assert.strictEqual(/async\s+delete/.test(dao), false);
  assert.strictEqual(/async\s+delete/.test(service), false);
});

test('行动受益人涉及他者时必填，集合词只提示', () => {
  const { createAct } = require('./out2/model/Act');
  const { checkBeneficiary, beneficiaryWarning } = require('./out2/analysis/act/BottomLines');
  const task = createAct('task', 1000);
  assert.strictEqual(checkBeneficiary(task).accepted, true);
  const relation = createAct('relation', 1000);
  const blank = checkBeneficiary(relation);
  assert.strictEqual(blank.accepted, false);
  assert.ok(blank.reason.includes('这件事服务谁'));
  relation.beneficiary = '例：为了群众';
  assert.strictEqual(checkBeneficiary(relation).accepted, true);
  assert.ok(beneficiaryWarning(relation).includes('没有指向具体的人'));
  relation.beneficiary = '例：一位具体的人';
  assert.strictEqual(beneficiaryWarning(relation), '');
  const publicTask = createAct('task', 1000);
  publicTask.publicFacing = true;
  assert.strictEqual(checkBeneficiary(publicTask).accepted, false);

  const page = fs.readFileSync('entry/src/main/ets/pages/ActPage.ets', 'utf8');
  const service = fs.readFileSync('entry/src/main/ets/act/ActService.ts', 'utf8');
  assert.ok(page.includes("id('act_beneficiary')"));
  assert.ok(page.includes('act_beneficiary_warning'));
  assert.ok(page.includes('beneficiaryWarning(this.selected)'));
  assert.ok(service.includes('checkBeneficiary(act)'));
});

test('关系抽象只并置不抽取，取用后走五步门', () => {
  const page = fs.readFileSync('entry/src/main/ets/pages/ModelPage.ets', 'utf8');
  const section = fs.readFileSync('entry/src/main/ets/components/AbstractionSection.ets', 'utf8');
  const service = fs.readFileSync('entry/src/main/ets/claim/ModelService.ts', 'utf8');
  const rules = fs.readFileSync('entry/src/main/ets/analysis/model/Abstraction.ts', 'utf8');
  assert.ok(page.includes('AbstractionSection({ modelId: this.selected.id })'));
  assert.ok(section.includes('应用只并置，不替你抽取'));
  assert.ok(section.includes('ABSTRACTION_CANNOT_SAY'));
  assert.ok(section.includes('service.promoteAbstraction(item.id)'));
  assert.ok(section.includes('五步齐备后才生成新版本'));
  assert.ok(rules.includes('unique.length < 2'));
  assert.ok(rules.includes('表面相似不等于同一条关系'));
  assert.ok(service.includes("status: 'draft_revision',"));
  assert.ok(service.includes('await this.abstractions.markPromoted(item.id, revised.id)'));
  // 候选句与并置的现场写入后不再改动。
  const dao = fs.readFileSync('entry/src/main/ets/db/dao/AbstractionDao.ts', 'utf8');
  const mark = dao.substring(dao.indexOf('async markPromoted('), dao.indexOf('async queryFor('));
  assert.strictEqual(mark.includes('STATEMENT]:'), false);
  assert.strictEqual(mark.includes('SCENE_IDS]:'), false);
});

test('命题转换五步齐备才算假设，未转换永远停在提示', () => {
  const { createConversion, otherInputText, toOtherInput, toConversionStatus } =
    require('./out2/model/ClaimConversion');
  const { needsConversion, checkConversion, staysAsLead, CONVERSION_CANNOT_SAY, TYPE_LABEL_NOTICE } =
    require('./out2/analysis/claim/Conversion');
  assert.strictEqual(otherInputText('not_provided'), '对方未提供');
  assert.strictEqual(toOtherInput('whatever'), '');
  assert.strictEqual(toConversionStatus('whatever'), 'draft');

  assert.strictEqual(needsConversion('other_inner'), true);
  assert.strictEqual(needsConversion('relation_course'), true);
  assert.strictEqual(needsConversion('public_law'), true);
  assert.strictEqual(needsConversion('scene_fact'), false);
  assert.strictEqual(needsConversion('my_model'), false);

  const conversion = createConversion('pr_1', 1000);
  const blank = checkConversion(conversion);
  assert.strictEqual(blank.accepted, false);
  assert.strictEqual(blank.missing.length, 6);
  conversion.observedScope = '例：三条现场';
  conversion.alternative = '例：另一种解释';
  conversion.otherInput = 'not_provided';
  conversion.criterion = '例：若出现反例则不成立';
  conversion.dueAt = '2026-12-31';
  conversion.reachConfirmed = true;
  assert.strictEqual(checkConversion(conversion).accepted, true);
  // 说对方提供了信息，就必须链接到那条自述。
  conversion.otherInput = 'stated';
  const noLink = checkConversion(conversion);
  assert.strictEqual(noLink.accepted, false);
  assert.ok(noLink.missing.includes('对方自述的链接'));
  conversion.otherVoiceId = 'voice_1';
  assert.strictEqual(checkConversion(conversion).accepted, true);
  conversion.dueAt = '2026/12/31';
  assert.strictEqual(checkConversion(conversion).accepted, false);

  assert.strictEqual(staysAsLead('other_inner', false), true);
  assert.strictEqual(staysAsLead('other_inner', true), false);
  assert.strictEqual(staysAsLead('scene_fact', false), false);
  assert.ok(CONVERSION_CANNOT_SAY.some((line) => line.includes('不反复追问')));
  assert.ok(TYPE_LABEL_NOTICE.includes('不能替代具体的人'));
});

test('判断详情给出改写入口与类型标记', () => {
  const page = fs.readFileSync('entry/src/main/ets/pages/PredictionInfoPage.ets', 'utf8');
  const section = fs.readFileSync('entry/src/main/ets/components/ConversionSection.ets', 'utf8');
  const service = fs.readFileSync('entry/src/main/ets/prediction/PredictionService.ts', 'utf8');
  assert.ok(page.includes('ConversionSection({ claimId: this.detail.id, scope: this.claimScope })'));
  assert.ok(section.includes('这条主张目前只是线索'));
  assert.ok(section.includes('现在改写'));
  assert.ok(section.includes('仍是草稿，可以一直不改写'));
  assert.ok(section.includes('TYPE_LABEL_NOTICE'));
  assert.ok(section.includes('CONVERSION_CANNOT_SAY'));
  assert.ok(section.includes('这个范围不需要转换'));
  assert.ok(section.includes("id('conversion_alternative')"));
  assert.ok(section.includes("id('conversion_criterion')"));
  assert.ok(service.includes('requiresConversion: needsConversion(scope)'));
  assert.ok(service.includes('converted: await this.isConverted(id)'));
  const matrix = fs.readFileSync('entry/src/main/ets/analysis/evidence/StrengthMatrix.ts', 'utf8');
  assert.ok(matrix.includes('未转换的强主张不进命中率与校准曲线'));
});

test('规则阶梯只显示事实分布，位置变化须写理由', () => {
  const { createRule, createPositionChange, RULE_POSITIONS, POWER_KINDS,
    rulePositionLabel, powerKindLabel, toRulePosition, toPowerKind } = require('./out2/model/Rule');
  const { checkRule, checkPositionChange, ruleLadder, positionTimeline } =
    require('./out2/analysis/rule/Ladder');
  assert.strictEqual(RULE_POSITIONS.length, 5);
  assert.strictEqual(POWER_KINDS.length, 4);
  assert.strictEqual(rulePositionLabel('making'), '制定');
  assert.strictEqual(powerKindLabel('entry'), '入口');
  assert.strictEqual(toRulePosition('whatever'), 'dominated');
  assert.strictEqual(toPowerKind('whatever'), 'rule');

  const rule = createRule('例：一条规则', 1000);
  assert.strictEqual(checkRule(rule).accepted, false);
  rule.maker = '例：某个平台';
  assert.strictEqual(checkRule(rule).accepted, true);
  const blank = createRule('   ', 1000);
  blank.maker = '例：某个平台';
  assert.strictEqual(checkRule(blank).accepted, false);

  assert.strictEqual(checkPositionChange('adapting', 'adapting', '例：理由').accepted, false);
  const noReason = checkPositionChange('adapting', 'using', '  ');
  assert.strictEqual(noReason.accepted, false);
  assert.ok(noReason.reason.includes('位置为什么变了'));
  assert.strictEqual(checkPositionChange('adapting', 'using', '例：理由').accepted, true);

  const empty = ruleLadder([]);
  assert.strictEqual(empty.total, 0);
  assert.strictEqual(empty.rungs.length, 5);
  assert.ok(empty.cannotSay.some((line) => line.includes('不是评分')));
  assert.ok(empty.cannotSay.some((line) => line.includes('应用不推断')));

  const rules = [];
  for (let i = 0; i < 3; i += 1) {
    const item = createRule(`例：规则 ${i}`, 1000 + i);
    item.myPosition = 'adapting';
    rules.push(item);
  }
  const making = createRule('例：参与制定的规则', 2000);
  making.myPosition = 'making';
  rules.push(making);
  const exited = createRule('例：已退出的规则', 3000);
  exited.myPosition = 'making';
  exited.status = 'exited';
  rules.push(exited);
  const ladder = ruleLadder(rules);
  assert.strictEqual(ladder.total, 4);
  assert.strictEqual(ladder.making, 1);
  assert.strictEqual(ladder.rungs.find((r) => r.position === 'adapting').count, 3);

  const changes = [
    createPositionChange('rule_1', 'recognizing', 'using', '例：理由', 3000),
    createPositionChange('rule_1', 'dominated', 'adapting', '例：理由', 1000),
    createPositionChange('rule_1', 'adapting', 'recognizing', '例：理由', 2000)
  ];
  const timeline = positionTimeline(changes);
  assert.strictEqual(timeline[0].to, 'adapting');
  assert.strictEqual(timeline[2].to, 'using');
});

test('规则页显示阶梯与位置变化，不作等级宣告', () => {
  const routes = fs.readFileSync('entry/src/main/ets/navigation/Routes.ts', 'utf8');
  const index = fs.readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  const placement = fs.readFileSync('entry/src/main/ets/navigation/EntryPlacement.ts', 'utf8');
  const page = fs.readFileSync('entry/src/main/ets/pages/RulePage.ets', 'utf8');
  assert.ok(routes.includes("RULE: 'rule'"));
  assert.ok(index.includes('name === ROUTES.RULE'));
  assert.ok(index.includes('RulePage()'));
  assert.ok(placement.includes("id: 'drawer_rule'"));
  assert.ok(page.includes('记录人与规则的关系，不是记录任务'));
  assert.ok(page.includes('位置为什么变了（移动前必填）'));
  assert.ok(page.includes('service.move(this.selected, to, this.moveReason)'));
  assert.ok(page.includes('this.ladder.cannotSay'));
  assert.ok(page.includes('条参与了制定'));
  assert.strictEqual(page.includes('已进入'), false);
  assert.strictEqual(page.includes('恭喜'), false);
});

test('词典改称呼，清空后每个概念仍有默认词', () => {
  const { TERM_KEYS, DEFAULT_TERMS, defaultTerm, createEntry, isRenamed } =
    require('./out2/model/Lexicon');
  const { applyLexicon, term, renamedCount, clearLexicon } = require('./out2/settings/Terms');
  assert.ok(TERM_KEYS.length >= 20);
  for (const key of TERM_KEYS) {
    assert.ok(DEFAULT_TERMS[key] !== undefined, `${key} 没有默认词`);
    assert.strictEqual(term(key), defaultTerm(key));
  }
  assert.strictEqual(defaultTerm('unknown_key'), 'unknown_key');

  const entries = [
    createEntry('review', '过一遍', '例：自己的说法', 1000),
    createEntry('trace', '刻痕', '', 1000),
    createEntry('run', '   ', '', 1000)
  ];
  applyLexicon(entries);
  assert.strictEqual(term('review'), '过一遍');
  assert.strictEqual(term('trace'), '刻痕');
  // 空白词条不生效，仍取默认。
  assert.strictEqual(term('run'), defaultTerm('run'));
  assert.strictEqual(renamedCount(), 2);
  assert.strictEqual(isRenamed(entries[0]), true);
  assert.strictEqual(isRenamed(createEntry('run', defaultTerm('run'), '', 1000)), false);

  clearLexicon();
  assert.strictEqual(term('review'), defaultTerm('review'));
  assert.strictEqual(renamedCount(), 0);
  // 未改过的概念不受影响。
  applyLexicon([createEntry('gate', '想不通的问题', '', 1000)]);
  assert.strictEqual(term('gate'), '想不通的问题');
  assert.strictEqual(term('claim'), defaultTerm('claim'));
  clearLexicon();
});

test('底栏的称呼走词典', () => {
  const shell = fs.readFileSync('entry/src/main/ets/pages/WorkbenchShell.ets', 'utf8');
  const placement = fs.readFileSync('entry/src/main/ets/navigation/EntryPlacement.ts', 'utf8');
  const page = fs.readFileSync('entry/src/main/ets/pages/LexiconPage.ets', 'utf8');
  const routes = fs.readFileSync('entry/src/main/ets/navigation/Routes.ts', 'utf8');
  const index = fs.readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  assert.ok(shell.includes('await store.activate()'));
  assert.ok(shell.includes('this.refreshLabels()'));
  assert.ok(shell.includes('term(item.termKey)'));
  assert.ok(shell.includes('}, this.tabLabel(index))'));
  assert.ok(placement.includes("id: 'drawer_lexicon'"));
  assert.ok(routes.includes("LEXICON: 'lexicon'"));
  assert.ok(index.includes('LexiconPage()'));
  assert.ok(page.includes('应用的语言也属于你'));
  assert.ok(page.includes('留空放回默认'));
  assert.ok(page.includes('store.setTerm(this.selectedKey, this.draftTerm, this.draftNote)'));
  assert.ok(page.includes('requestActiveTabRefresh()'));
});

test('运行模板由本人编排，不按使用次数排序', () => {
  const { createTemplate, templateSummary, runEntryLabel, toRunEntry, RUN_ENTRIES } =
    require('./out2/model/RunTemplate');
  const { checkTemplate, orderTemplates, moveTemplate, TEMPLATE_CANNOT_SAY } =
    require('./out2/analysis/run/Templates');
  assert.strictEqual(RUN_ENTRIES.length, 3);
  // 蓝图 §5.1：溯源从现场起手，终局从要做的决定起手，检验从到期判断起手。
  assert.strictEqual(runEntryLabel('scene'), '溯源');
  assert.strictEqual(runEntryLabel('act'), '终局');
  assert.strictEqual(runEntryLabel('claim'), '检验');
  assert.strictEqual(toRunEntry('whatever'), 'scene');

  const blank = createTemplate('  ', 1000);
  assert.strictEqual(checkTemplate(blank).accepted, false);
  const template = createTemplate('例：睡前五分钟', 1000);
  template.showTimer = false;
  template.budgetSeconds = 0;
  template.steps = [];
  assert.strictEqual(checkTemplate(template).accepted, true);
  const summary = templateSummary(template);
  assert.ok(summary.includes('只有现场'));
  assert.ok(summary.includes('无预算'));
  assert.ok(summary.includes('不显示计时'));
  template.budgetSeconds = -1;
  assert.strictEqual(checkTemplate(template).accepted, false);

  const a = createTemplate('例：甲', 1000);
  a.sortOrder = 2;
  const b = createTemplate('例：乙', 2000);
  b.sortOrder = 0;
  const c = createTemplate('例：丙', 3000);
  c.sortOrder = 1;
  const ordered = orderTemplates([a, b, c]);
  assert.deepStrictEqual(ordered.map((item) => item.name), ['例：乙', '例：丙', '例：甲']);
  const moved = moveTemplate([a, b, c], a.id, -1);
  assert.deepStrictEqual(moved.map((item) => item.name), ['例：乙', '例：甲', '例：丙']);
  assert.deepStrictEqual(moved.map((item) => item.sortOrder), [0, 1, 2]);
  // 越界不动。
  assert.deepStrictEqual(moveTemplate([a, b, c], b.id, -1).map((item) => item.name),
    ['例：乙', '例：丙', '例：甲']);
  assert.ok(TEMPLATE_CANNOT_SAY.some((line) => line.includes('不推荐模板')));
  assert.ok(TEMPLATE_CANNOT_SAY.some((line) => line.includes('不按使用次数排序')));
});

test('我的走法页把编排权交给本人', () => {
  const page = fs.readFileSync('entry/src/main/ets/pages/RunTemplatePage.ets', 'utf8');
  const placement = fs.readFileSync('entry/src/main/ets/navigation/EntryPlacement.ts', 'utf8');
  const routes = fs.readFileSync('entry/src/main/ets/navigation/Routes.ts', 'utf8');
  const index = fs.readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  assert.ok(routes.includes("RUN_TEMPLATE: 'run_template'"));
  assert.ok(index.includes('RunTemplatePage()'));
  assert.ok(placement.includes("id: 'drawer_run_template'"));
  assert.ok(page.includes('写自己的方法'));
  assert.ok(page.includes('三种起手是预设，不是模具'));
  assert.ok(page.includes('走哪几步，按点击顺序排列'));
  assert.ok(page.includes('当前顺序：只有现场'));
  assert.ok(page.includes('0 表示不限时'));
  assert.ok(page.includes('TEMPLATE_CANNOT_SAY'));
  assert.ok(page.includes('this.toggleStep(step)'));
  assert.ok(page.includes('this.move(item.id, -1)'));
  assert.ok(page.includes('this.move(item.id, 1)'));
  assert.ok(page.includes('service.move(id, delta)'));
  assert.ok(page.includes("term('run')"));
});

test('今日一签同一天固定，只取本人现场与感受', () => {
  const { pickDailyLine, echoSuffix, OLD_TRACE_DAYS } = require('./out2/analysis/note/DailyLine');
  const day = 86400000;
  const now = 400 * day;
  const make = (id, kind, observedAt, level, deleted) => {
    return {
      id: id, eventId: `ev_${id}`, kind: kind, text: `例：${id}`, observedAt: observedAt,
      level: level, deleted: deleted === true
    };
  };
  assert.strictEqual(OLD_TRACE_DAYS, 180);
  assert.strictEqual(pickDailyLine([], now, '2026-11-22'), null);

  const materials = [
    make('m1', 'scene', now - 300 * day, 'local_only', false),
    make('m2', 'feeling', now - 250 * day, 'local_only', false),
    make('m3', 'scene', now - 10 * day, 'local_only', false),
    make('m4', 'interpretation', now - 300 * day, 'local_only', false),
    make('m5', 'scene', now - 300 * day, 'sealed', false),
    make('m6', 'feeling', now - 300 * day, 'local_only', true)
  ];
  const first = pickDailyLine(materials, now, '2026-11-22');
  assert.ok(first !== null);
  // 同一天多次打开是同一条。
  const again = pickDailyLine(materials, now + 3600000, '2026-11-22');
  assert.strictEqual(again.materialId, first.materialId);
  // 只从本人现场与感受里取，封存与已删除不进入。
  assert.ok(['m1', 'm2'].includes(first.materialId));
  assert.ok(first.daysAgo >= OLD_TRACE_DAYS);
  // 没有旧痕迹时回落到全部可用的。
  const recent = [make('m3', 'scene', now - 10 * day, 'local_only', false)];
  const fallback = pickDailyLine(recent, now, '2026-11-22');
  assert.strictEqual(fallback.materialId, 'm3');
  assert.strictEqual(fallback.daysAgo, 10);
  // 全是不可用的材料时不显示。
  assert.strictEqual(pickDailyLine([make('m5', 'scene', now, 'sealed', false)], now, '2026-11-22'), null);
  assert.strictEqual(pickDailyLine([make('m4', 'interpretation', now, 'local_only', false)], now, '2026-11-22'), null);

  assert.strictEqual(echoSuffix(now - 200 * day, now), '200 天前写过');
  assert.strictEqual(echoSuffix(now - 10 * day, now), '');
  assert.strictEqual(echoSuffix(now - 180 * day, now), '180 天前写过');
});

test('今日一签上首屏，可关且不催', () => {
  const home = fs.readFileSync('entry/src/main/ets/views/WorkbenchView.ets', 'utf8');
  const settings = fs.readFileSync('entry/src/main/ets/pages/SettingsPage.ets', 'utf8');
  const dao = fs.readFileSync('entry/src/main/ets/db/dao/ExperienceMaterialDao.ts', 'utf8');
  assert.ok(home.includes('this.dailyLineRow()'));
  assert.ok(home.includes('pickDailyLine(materials, now, todayDateString(now))'));
  assert.ok(home.includes("id('home_daily_line')"));
  assert.ok(home.includes('天前写过'));
  assert.ok(home.includes('!this.appSettings.dailyLineEnabled'));
  assert.ok(home.includes('this.openNoteDetail(this.dailyLine?.eventId'));
  assert.ok(dao.includes('async queryOldestVisible('));
  assert.ok(dao.includes('.orderByAsc(MATERIAL_COLS.OBSERVED_AT)'));
  assert.ok(settings.includes("id('settings_daily_line')"));
  assert.ok(settings.includes('关掉之后首屏少一行，其余不变'));
  // 一签在监控收起时也不显示。
  const row = home.substring(home.indexOf('dailyLineRow()'), home.indexOf('reductionLine()'));
  assert.ok(row.includes('!this.quiet()'));
});

test('随便想想零结构，离开只问一次', () => {
  const page = fs.readFileSync('entry/src/main/ets/pages/FreeWritePage.ets', 'utf8');
  const placement = fs.readFileSync('entry/src/main/ets/navigation/EntryPlacement.ts', 'utf8');
  const routes = fs.readFileSync('entry/src/main/ets/navigation/Routes.ts', 'utf8');
  const index = fs.readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  assert.ok(routes.includes("FREE_WRITE: 'free_write'"));
  assert.ok(index.includes('FreeWritePage()'));
  assert.ok(placement.includes("id: 'drawer_free_write'"));
  assert.ok(page.includes('没有步骤，没有预算，没有倒计时，也不要求产出'));
  assert.ok(page.includes('留下还是丢掉？'));
  assert.ok(page.includes('丢掉不留记录，也不留计数'));
  assert.ok(page.includes('unproductive: true'));
  assert.ok(page.includes('onDestinationBackPressed'));
  // 没有计时、预算与保存提示。
  assert.strictEqual(page.includes('setInterval'), false);
  assert.strictEqual(page.includes('budgetSeconds'), false);
  assert.strictEqual(page.includes('未保存'), false);
  // 丢掉直接离开，不调用任何保存。
  const drop = page.substring(page.indexOf("buttonId: 'free_drop'"),
    page.indexOf("buttonId: 'free_continue'"));
  assert.ok(drop.includes('this.leave()'));
  assert.strictEqual(drop.includes('service.save'), false);
});

test('回声搜索只在搜索时标出旧痕迹', () => {
  const view = fs.readFileSync('entry/src/main/ets/views/NoteListView.ets', 'utf8');
  const card = fs.readFileSync('entry/src/main/ets/components/NoteCard.ets', 'utf8');
  assert.ok(view.includes('echoSuffix(item.timestamp, Date.now())'));
  assert.ok(view.includes("if (this.search.trim().length === 0) {"));
  assert.ok(view.includes('echo: this.echoFor(item)'));
  assert.ok(card.includes("@Param echo: string = '';"));
  assert.ok(card.includes('if (this.echo.length > 0) {'));
});

test('年轮五十二圈不断裂，空白周仍在圈上', () => {
  const { buildRings, ringsNotice, RING_WEEKS, RINGS_CANNOT_SAY } =
    require('./out2/analysis/note/Rings');
  const make = (id, kind, at, level, deleted) => {
    return {
      id: id, eventId: 'ev1', kind: kind, text: '例', observedAt: at,
      level: level, deleted: deleted === true
    };
  };
  const empty = buildRings([], 2026);
  assert.strictEqual(empty.rings.length, RING_WEEKS);
  assert.strictEqual(empty.total, 0);
  assert.strictEqual(empty.maxCount, 0);
  assert.strictEqual(ringsNotice(empty), '今年只有空圈。');
  for (const ring of empty.rings) {
    assert.ok(ring.width > 0, '空白周也要有宽度');
    assert.strictEqual(ring.count, 0);
  }
  assert.ok(RINGS_CANNOT_SAY.some((line) => line.includes('不与去年比较')));
  assert.ok(RINGS_CANNOT_SAY.some((line) => line.includes('年轮不断裂')));

  const jan = new Date(2026, 0, 3, 12).getTime();
  const feb = new Date(2026, 1, 10, 12).getTime();
  const materials = [
    make('a', 'scene', jan, 'local_only', false),
    make('b', 'scene', jan, 'local_only', false),
    make('c', 'feeling', jan, 'local_only', false),
    make('d', 'feeling', feb, 'local_only', false),
    make('e', 'scene', jan, 'sealed', false),
    make('f', 'scene', jan, 'local_only', true),
    make('g', 'scene', new Date(2025, 0, 3, 12).getTime(), 'local_only', false)
  ];
  const rings = buildRings(materials, 2026);
  assert.strictEqual(rings.total, 4);
  assert.strictEqual(rings.maxCount, 3);
  assert.strictEqual(rings.rings[0].count, 3);
  assert.strictEqual(rings.rings[0].sceneCount, 2);
  assert.strictEqual(rings.rings[0].feltCount, 1);
  assert.ok(Math.abs(rings.rings[0].density - 2 / 3) < 1e-9);
  // 现场多的一周纹理更密。
  const weekSix = rings.rings[5];
  assert.strictEqual(weekSix.count, 1);
  assert.strictEqual(weekSix.density, 0);
  assert.ok(rings.rings[0].width > weekSix.width);
  assert.ok(weekSix.width > rings.rings[10].width);
  assert.strictEqual(ringsNotice(rings), '');
  assert.strictEqual(rings.rings[0].weekStart, '2026-01-01');
  // 一周的痕迹按时间取，封存与已删除不进。
  const { materialsInWeek } = require('./out2/analysis/note/Rings');
  assert.deepStrictEqual(materialsInWeek(materials, 2026, 0).map((item) => item.id), ['a', 'b', 'c']);
  assert.strictEqual(materialsInWeek(materials, 2026, 20).length, 0);
  assert.strictEqual(materialsInWeek(materials, 2025, 0).length, 1);
});

test('年轮页面画圈可点，不作年度评级', () => {
  const chart = fs.readFileSync('entry/src/main/ets/components/charts/YearRingsChart.ets', 'utf8');
  const page = fs.readFileSync('entry/src/main/ets/pages/YearRingsPage.ets', 'utf8');
  const rings = fs.readFileSync('entry/src/main/ets/analysis/note/Rings.ts', 'utf8');
  const dao = fs.readFileSync('entry/src/main/ets/db/dao/ExperienceMaterialDao.ts', 'utf8');
  const placement = fs.readFileSync('entry/src/main/ets/navigation/EntryPlacement.ts', 'utf8');
  const routes = fs.readFileSync('entry/src/main/ets/navigation/Routes.ts', 'utf8');
  const index = fs.readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  assert.ok(routes.includes("YEAR_RINGS: 'year_rings'"));
  assert.ok(index.includes('YearRingsPage()'));
  assert.ok(placement.includes("id: 'drawer_year_rings'"));
  assert.ok(chart.includes('this.context.arc(this.centre(), this.centre()'));
  assert.ok(chart.includes('this.context.globalAlpha = 0.45 + 0.55 * (ring.count / maxCount);'));
  assert.ok(chart.includes("@Monitor('data', 'diameter')"));
  assert.ok(chart.includes('this.onPick(rings[best])'));
  assert.ok(dao.includes('async queryYear('));
  assert.ok(page.includes('buildRings(materials, this.year)'));
  assert.ok(page.includes('它仍然在圈上'));
  assert.ok(rings.includes('RINGS_CANNOT_SAY'));
  assert.strictEqual(page.includes('RINGS_CANNOT_SAY'), false);
  assert.ok(page.includes("id('rings_notice')"));
  // 点任一圈进入那一周的痕迹，逐条可点开原记录。
  assert.ok(page.includes('materialsInWeek(this.yearMaterials, this.year, ring.week)'));
  assert.ok(page.includes('this.navStack.pushPathByName(ROUTES.NOTE_DETAIL, params)'));
  assert.ok(page.includes('noteId: item.eventId'));
  // 不评级、不比较、不显示今天已记录的勾选态。
  assert.strictEqual(page.includes('更勤奋'), false);
  assert.strictEqual(page.includes('超过'), false);
  assert.strictEqual(page.includes('今天已记录'), false);
});

test('年轮首屏三块与三层半模态', () => {
  const page = fs.readFileSync('entry/src/main/ets/pages/YearRingsPage.ets', 'utf8');
  const why = fs.readFileSync('entry/src/main/ets/components/WhySheet.ets', 'utf8');
  const chart = fs.readFileSync('entry/src/main/ets/components/charts/YearRingsChart.ets', 'utf8');
  // 首屏三块：图形、一年一句的输入与保存、按周。
  assert.ok(page.includes("id('rings_figure')"));
  assert.ok(page.includes("id('rings.sentence.input')"));
  assert.ok(page.includes("id('rings.sentence.save')"));
  assert.ok(page.includes("id('rings.sentence.line')"));
  assert.ok(page.includes('写一句这一年想留下的'));
  assert.ok(page.includes("id('rings.week.open')"));
  assert.ok(page.includes("id('rings.export.open')"));
  // 空态、加载、错误。
  assert.ok(page.includes("id('rings.skeleton')"));
  assert.ok(page.includes("id('rings_notice')"));
  assert.ok(page.includes('ringsNotice(this.figureData())'));
  assert.ok(page.includes("id('rings.error')"));
  assert.ok(page.includes("id('rings.retry')"));
  // 画布在主题切换后重绘。
  assert.ok(chart.includes('onThemeChanged(this.themeListener)'));
  // 三层半模态互斥，只有一层。
  assert.ok(page.includes('private openSheet('));
  assert.ok(page.includes('if (this.sheetOpen()) {'));
  assert.strictEqual((page.match(/bindSheet\(/g) || []).length, 1);
  assert.ok(page.includes("id('rings.more.sheet')"));
  assert.ok(page.includes("id('rings.year')"));
  assert.ok(page.includes("id('rings.export')"));
  assert.ok(page.includes('导出这一年'));
  assert.ok(page.includes('ringsExportFileName'));
  assert.ok(page.includes("id('rings.week.sheet')"));
  assert.ok(page.includes('rings.week.row_'));
  assert.ok(page.includes('· ${ring.count} 条'));
  assert.ok(page.includes('weekSummary(ring.week)'));
  assert.ok(page.includes("buttonId: 'rings.week.back'"));
  // 解释入口按设计撤下；固定正文与逐条不可说仍保留在 WhySheet 中。
  assert.ok(why.includes("export const WHY_RINGS_WIDTH = '中心是年初，最外是当下。"));
  assert.strictEqual(page.includes('WHY_RINGS_WIDTH'), false);
  assert.strictEqual(page.includes('RINGS_CANNOT_SAY'), false);
  assert.ok(why.includes("Text(`· ${line}`)"));
  // 一年一句经加密速记保存，页面接上存储。
  assert.ok(page.includes('YearSentenceService'));
  assert.ok(page.includes('service.save(this.year, text)'));
  // 不做激励。
  assert.strictEqual(page.includes('连续'), false);
  assert.strictEqual(page.includes('排行'), false);
});

test('一年一句走加密速记且不进痕迹与导出', () => {
  const sentence = fs.readFileSync('entry/src/main/ets/note/YearSentenceService.ts', 'utf8');
  const notes = fs.readFileSync('entry/src/main/ets/note/QuickNoteService.ts', 'utf8');
  const exportService = fs.readFileSync('entry/src/main/ets/export/ExportService.ts', 'utf8');
  const options = fs.readFileSync('entry/src/main/ets/export/ExportOptions.ts', 'utf8');
  const page = fs.readFileSync('entry/src/main/ets/pages/YearRingsPage.ets', 'utf8');
  // 存储走既有加密速记；空句子不写入，同年再存覆盖同一条。
  assert.strictEqual(sentence.includes('preferences'), false);
  assert.ok(sentence.includes('QuickNoteService.open'));
  assert.ok(sentence.includes('updateNote'));
  assert.ok(sentence.includes('YEAR_RING_TAG'));
  assert.ok(sentence.includes('yearRingTag(year)'));
  assert.ok(sentence.includes('SecurityLevel.LOCAL_ONLY'));
  assert.ok(sentence.includes('NoteDepth.QUICK'));
  assert.ok(sentence.includes('sentence.length === 0'));
  assert.ok(sentence.includes('materials: []'));
  // 时间线、计数与周统计排除年轮标签，年轮句子不生成材料。
  assert.ok(notes.includes('export function isYearRingEvent'));
  assert.ok(notes.includes('event.tags.includes(tag)'));
  assert.ok(notes.includes('carriesYearRingTag(draft.tags)'));
  assert.ok((notes.match(/!isYearRingEvent\(event\)/g) || []).length >= 4);
  // 导出过滤同一标签，清单单独一行写明。
  assert.ok(exportService.includes('liveEvents.filter((event: Event) => !isYearRingEvent(event))'));
  assert.ok(options.includes('年轮的句子不进入导出'));
  // 页面：保存后留下一行，失败就地说明并保留文字。
  assert.ok(page.includes('this.savedSentence = text'));
  assert.ok(page.includes('没有存上，文字还在。'));
  assert.ok(page.includes('sentenceText = value'));
});

test('到期读刻字两栏并置，重读可给过去回信', () => {
  const gate = fs.readFileSync('entry/src/main/ets/pages/GatePage.ets', 'utf8');
  const drift = fs.readFileSync('entry/src/main/ets/components/DriftPanel.ets', 'utf8');
  assert.ok(gate.includes("id('gate_echo_distance')"));
  assert.ok(gate.includes('distanceText(this.replyTarget.writtenAt, Date.now())'));
  assert.ok(gate.includes('两栏都保留，回应成为新的一封'));
  const echo = gate.substring(gate.indexOf("if (this.replyTarget !== null) {"),
    gate.indexOf("id('gate_unlock_days')"));
  assert.ok(echo.includes("Text('当时')"));
  assert.ok(echo.includes("Text('现在')"));
  assert.ok(drift.includes('给过去回信'));
  assert.ok(drift.includes("service.letterToRecord(this.targetType, this.selectedId"));
  assert.ok(drift.includes('回信本身是一封刻字，有自己的解锁日；原记录不被改写'));
  assert.ok(drift.includes("id('drift_letter_send')"));
});

test('安静房间只留纸与笔', () => {
  const page = fs.readFileSync('entry/src/main/ets/pages/QuietRoomPage.ets', 'utf8');
  const vow = fs.readFileSync('entry/src/main/ets/pages/VowPage.ets', 'utf8');
  const routes = fs.readFileSync('entry/src/main/ets/navigation/Routes.ts', 'utf8');
  const index = fs.readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  assert.ok(routes.includes("QUIET_ROOM: 'quiet_room'"));
  assert.ok(index.includes('QuietRoomPage()'));
  assert.ok(page.includes('今天不讲道理。'));
  assert.ok(page.includes("placeholder: '做了什么'"));
  assert.ok(page.includes("kind: 'existing_action'"));
  assert.ok(page.includes('store.setNoReasonMode(false)'));
  assert.ok(page.includes("store.setMonitorLevel('full')"));
  assert.ok(vow.includes('this.navStack.pushPathByName(ROUTES.QUIET_ROOM, null)'));
  // 没有数字、图表、徽标、进度条与计数，也没有倒计时。
  for (const banned of ['MetricBar', 'ScissorChart', 'Progress(', 'LoadingProgress',
    'setInterval', 'budgetSeconds', 'ForEach']) {
    assert.strictEqual(page.includes(banned), false, `安静房间不该出现 ${banned}`);
  }
  // 不询问意义、不要求理由。
  assert.strictEqual(page.includes('意义'), false);
  assert.strictEqual(page.includes('为什么'), false);
});

test('封蜡长按五百毫秒，印记纯装饰且受减少动效控制', () => {
  const gate = fs.readFileSync('entry/src/main/ets/pages/GatePage.ets', 'utf8');
  const haptics = fs.readFileSync('entry/src/main/ets/app/Haptics.ts', 'utf8');
  const manifest = fs.readFileSync('entry/src/main/module.json5', 'utf8');
  const settings = fs.readFileSync('entry/src/main/ets/pages/SettingsPage.ets', 'utf8');
  const model = fs.readFileSync('entry/src/main/ets/model/Gate.ts', 'utf8');
  assert.ok(gate.includes('LongPressGesture({ duration: 500 })'));
  assert.ok(gate.includes('await sealFeedback(!this.reduceMotion)'));
  assert.ok(gate.includes('长按刻字 500 毫秒封口，或点上面的封口按钮'));
  assert.ok(gate.includes('印记形状纯装饰，无含义'));
  assert.ok(gate.includes('gate_seal_shape_'));
  assert.ok(gate.includes('gate_seal_mark_'));
  assert.ok(gate.includes('duration: this.reduceMotion ? 0 : 250'));
  // 手势有等价的可见控件。
  assert.ok(gate.includes('buttonId: `gate_seal_${item.id}`'));
  assert.ok(model.includes("SEAL_SHAPES: string[] = ['round', 'square', 'notched']"));
  assert.ok(haptics.includes('vibrator.isSupportEffectSync(SEAL_EFFECT)'));
  assert.ok(haptics.includes("usage: 'touch'"));
  assert.ok(haptics.includes('if (!enabled) {'));
  assert.ok(manifest.includes('ohos.permission.VIBRATE'));
  assert.ok(settings.includes("id('settings_reduce_motion')"));
  assert.ok(settings.includes('默认关。开启后封蜡、收束等仪式仍然发生'));
});

test('偶然相遇只取相隔九十天的两条本人痕迹', () => {
  const { pickEncounter, ENCOUNTER_GAP_DAYS, ENCOUNTER_CANNOT_SAY } =
    require('./out2/analysis/note/Encounter');
  const day = 86400000;
  const now = 400 * day;
  const make = (id, kind, at, level, deleted) => {
    return {
      id: id, eventId: `ev_${id}`, kind: kind, text: `例：${id}`, observedAt: at,
      level: level, deleted: deleted === true
    };
  };
  assert.strictEqual(ENCOUNTER_GAP_DAYS, 90);
  assert.strictEqual(pickEncounter([], 0), null);
  assert.strictEqual(pickEncounter([make('a', 'scene', now, 'local_only', false)], 0), null);
  // 相隔不够九十天的不配对。
  const close = [
    make('a', 'scene', now - 10 * day, 'local_only', false),
    make('b', 'feeling', now, 'local_only', false)
  ];
  assert.strictEqual(pickEncounter(close, 0), null);

  const far = [
    make('a', 'scene', now - 300 * day, 'local_only', false),
    make('b', 'feeling', now - 100 * day, 'local_only', false),
    make('c', 'scene', now, 'local_only', false),
    make('d', 'interpretation', now - 300 * day, 'local_only', false),
    make('e', 'scene', now - 300 * day, 'sealed', false),
    make('f', 'feeling', now - 300 * day, 'local_only', true)
  ];
  const first = pickEncounter(far, 0);
  assert.ok(first !== null);
  assert.ok(first.gapDays >= ENCOUNTER_GAP_DAYS);
  assert.ok(['a', 'b', 'c'].includes(first.left.id));
  assert.ok(['a', 'b', 'c'].includes(first.right.id));
  assert.notStrictEqual(first.left.id, first.right.id);
  // 换一对按种子推进，同一种子给同一对。
  const again = pickEncounter(far, 0);
  assert.strictEqual(again.left.id, first.left.id);
  assert.strictEqual(again.right.id, first.right.id);
  const next = pickEncounter(far, 1);
  assert.ok(`${next.left.id}_${next.right.id}` !== `${first.left.id}_${first.right.id}`);
  assert.ok(ENCOUNTER_CANNOT_SAY.some((line) => line.includes('不计数')));
  assert.ok(ENCOUNTER_CANNOT_SAY.some((line) => line.includes('不判断它们有没有关系')));
});

test('偶然相遇三个出口，连关系走变量候选', () => {
  const page = fs.readFileSync('entry/src/main/ets/pages/EncounterPage.ets', 'utf8');
  const placement = fs.readFileSync('entry/src/main/ets/navigation/EntryPlacement.ts', 'utf8');
  const routes = fs.readFileSync('entry/src/main/ets/navigation/Routes.ts', 'utf8');
  const index = fs.readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  assert.ok(routes.includes("ENCOUNTER: 'encounter'"));
  assert.ok(index.includes('EncounterPage()'));
  assert.ok(placement.includes("id: 'drawer_encounter'"));
  assert.ok(page.includes('它们有关系吗？'));
  assert.ok(page.includes("buttonId: 'encounter_link'"));
  assert.ok(page.includes("buttonId: 'encounter_next'"));
  assert.ok(page.includes("buttonId: 'encounter_leave'"));
  assert.ok(page.includes('还没有相隔够远的两条痕迹'));
  assert.ok(page.includes('service.addAbstraction('));
  assert.ok(page.includes('[this.pair.left.id, this.pair.right.id]'));
  assert.ok(page.includes('应用不替你抽取'));
  assert.ok(page.includes('ENCOUNTER_CANNOT_SAY'));
  // 今天不想直接离开，不写任何东西。
  const leave = page.substring(page.indexOf("buttonId: 'encounter_leave'"),
    page.indexOf('this.linkEditor()'));
  assert.ok(leave.includes('this.leave()'));
  assert.strictEqual(leave.includes('service.'), false);
});

test('主色派生整套色板并保证正文对比度', () => {
  const { derivePalette, nearestCompliant, brandHint } = require('./out2/theme/BrandPalette');
  const { contrastRatio, MIN_BODY_CONTRAST, isHexColor, mixHex } = require('./out2/theme/Contrast');
  assert.strictEqual(isHexColor('#4A6FA5'), true);
  assert.strictEqual(isHexColor('4A6FA5'), false);
  assert.strictEqual(isHexColor('#GGGGGG'), false);
  assert.strictEqual(mixHex('#000000', '#FFFFFF', 0), '#000000');
  assert.strictEqual(mixHex('#000000', '#FFFFFF', 1), '#FFFFFF');

  // 浅色与深色各自派生，两种模式下正文都达到下限。
  for (const brand of ['#4A6FA5', '#FF75D9', '#FFFF00', '#000000', '#FFFFFF', '#8FB4E3']) {
    for (const dark of [false, true]) {
      const palette = derivePalette(brand, dark);
      const surface = dark ? '#1A1A1A' : '#FFFFFF';
      assert.ok(palette.ratio >= MIN_BODY_CONTRAST,
        `${brand} dark=${dark} 只有 ${palette.ratio}`);
      assert.ok(contrastRatio(palette.onPrimary, palette.primary) >= MIN_BODY_CONTRAST,
        `${brand} dark=${dark} 按钮文字不合格`);
      // 派生色也要达标：强调文字压淡底、选中描边与禁用填充压页面底。
      assert.ok(contrastRatio(palette.primaryDeep, palette.wash) >= MIN_BODY_CONTRAST,
        `${brand} dark=${dark} 词标签文字不合格`);
      assert.ok(contrastRatio(palette.primaryDeep, surface) >= MIN_BODY_CONTRAST,
        `${brand} dark=${dark} 强调文字压页面底不合格`);
      assert.ok(contrastRatio(palette.borderSelected, surface) >= 3,
        `${brand} dark=${dark} 选中描边不合格`);
      assert.ok(contrastRatio(palette.primaryDisabled, surface) >= 1.2,
        `${brand} dark=${dark} 禁用填充与底色分不开`);
      assert.strictEqual(palette.brand, brand.toUpperCase());
      assert.strictEqual(nearestCompliant(brand, dark), palette.primary);
    }
  }
  // 已合格的色原样保留。
  const good = derivePalette('#185FA5', false);
  assert.strictEqual(good.compliant, true);
  assert.strictEqual(good.primary, '#185FA5');
  assert.ok(brandHint('#185FA5', false).includes('合格'));
  // 不合格的色给出改用值，不阻断选择。
  const pale = derivePalette('#FFFF00', false);
  assert.strictEqual(pale.compliant, false);
  assert.notStrictEqual(pale.primary, '#FFFF00');
  const hint = brandHint('#FFFF00', false);
  assert.ok(hint.includes('界面已改用'));
  assert.ok(hint.includes(pale.primary));
  // 非法输入回落到默认色，不抛异常。
  assert.strictEqual(derivePalette('not-a-colour', false).brand, '#4A6FA5');
});

test('主色取色已撤下，界面只用官方配色', () => {
  const settings = fs.readFileSync('entry/src/main/ets/pages/SettingsPage.ets', 'utf8');
  const theme = fs.readFileSync('entry/src/main/ets/theme/AppTheme.ets', 'utf8');
  const index = fs.readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  const hds = fs.readFileSync('entry/src/main/ets/theme/HdsStyle.ts', 'utf8');
  assert.strictEqual(settings.includes("id('settings_brand_hex')"), false);
  assert.strictEqual(settings.includes("buttonId: 'settings_brand_nearest'"), false);
  assert.strictEqual(theme.includes('applyBrand()'), false);
  assert.strictEqual(theme.includes('derivePalette(brandColor, darkMode)'), false);
  assert.strictEqual(theme.includes('refreshBrand'), false);
  assert.strictEqual(index.includes('BrandStore'), false);
  assert.strictEqual(hds.includes('pickerOptions'), false);
  // 品牌色只来自系统令牌。
  assert.ok(theme.includes("primary: $r('sys.color.brand')"));
});

test('我的形状按本人挑选取三句话与三个词，全部可以空着', () => {
  const {
    resolveSentences, resolveWords, defaultWordKeys, sentenceCandidates, buildShape,
    SHAPE_SENTENCE_COUNT, SHAPE_WORD_COUNT, SHAPE_EMPTY_NOTICE, SHAPE_CANNOT_SAY
  } = require('./out2/analysis/note/MyShape');
  const { buildRings } = require('./out2/analysis/note/Rings');
  const make = (id, text, level, deleted) => {
    return {
      id: id, eventId: 'ev1', kind: 'feeling', text: text,
      observedAt: new Date(2026, 0, 3, 12).getTime(),
      level: level, deleted: deleted === true
    };
  };
  const materials = [
    make('a', '第一句', 'local_only', false),
    make('b', '第二句', 'local_only', false),
    make('c', '第三句', 'local_only', false),
    make('d', '第四句', 'local_only', false),
    make('e', '封存的句子', 'sealed', false),
    make('f', '删掉的句子', 'local_only', true),
    make('g', '   ', 'local_only', false)
  ];
  assert.strictEqual(SHAPE_SENTENCE_COUNT, 3);
  assert.strictEqual(SHAPE_WORD_COUNT, 3);
  // 顺序取本人挑选的顺序，不按时间重排。
  const lines = resolveSentences(['c', 'a', 'b'], materials);
  assert.deepStrictEqual(lines.map((line) => line.id), ['c', 'a', 'b']);
  assert.strictEqual(lines[0].text, '第三句');
  // 超出三条截断，重复只算一次。
  assert.deepStrictEqual(
    resolveSentences(['a', 'a', 'b', 'c', 'd'], materials).map((line) => line.id),
    ['a', 'b', 'c']);
  // 封存、已删除、空白正文与不存在的 id 都不进形状。
  assert.deepStrictEqual(resolveSentences(['e', 'f', 'g', 'zz'], materials), []);
  assert.deepStrictEqual(resolveSentences([], materials), []);

  const candidates = sentenceCandidates(materials, 10);
  assert.deepStrictEqual(candidates.map((item) => item.id), ['a', 'b', 'c', 'd']);
  assert.strictEqual(sentenceCandidates(materials, 2).length, 2);

  const entry = (key, term, createdAt) => {
    return { key: key, term: term, note: '', createdAt: createdAt };
  };
  const entries = [
    entry('trace', '痕迹', 10),
    entry('review', '回看', 20),
    entry('gate', '闸口', 30),
    entry('run', '走一遍', 40),
    entry('vow', '应许', 50),
    entry('act', '', 60)
  ];
  // 未改称呼的条目不进形状。
  assert.deepStrictEqual(resolveWords(['trace', 'gate', 'act'], entries),
    [{ key: 'gate', term: '闸口' }]);
  assert.deepStrictEqual(resolveWords(['vow', 'run', 'review', 'gate'], entries)
    .map((word) => word.key), ['vow', 'run', 'review']);
  // 默认取最近改的三个，不按使用次数排序。
  // 没有正文时按最近改的排；有正文时按本人用得最多的排。
  assert.deepStrictEqual(defaultWordKeys(entries, []), ['vow', 'run', 'gate']);
  assert.deepStrictEqual(defaultWordKeys([entry('trace', '痕迹', 1)], []), []);
  const { termUseCount } = require('./out2/analysis/note/MyShape');
  const wrote = (id, text, interactionSource, deleted) => {
    return {
      id: id, kind: 'scene', text: text, interactionSource: interactionSource ?? '',
      level: 'local_only', deleted: deleted === true, observedAt: 1, createdAt: 1
    };
  };
  const writing = [
    wrote('w1', '例：应许 应许 应许'),
    wrote('w2', '例：走一趟'),
    wrote('w3', '例：闸口 闸口'),
    wrote('w4', '例：应许', 'stated'),
    wrote('w5', '例：应许', '', true)
  ];
  assert.strictEqual(termUseCount('应许', writing), 3);
  assert.strictEqual(termUseCount('闸口', writing), 2);
  assert.strictEqual(termUseCount('', writing), 0);
  assert.strictEqual(termUseCount('没有这个词', writing), 0);
  assert.deepStrictEqual(defaultWordKeys(entries, writing), ['vow', 'gate', 'run']);

  const emptyShape = buildShape(buildRings([], 2026), materials, [], entries, []);
  assert.strictEqual(emptyShape.empty, true);
  assert.strictEqual(emptyShape.sentences.length, 0);
  assert.strictEqual(emptyShape.words.length, 0);
  assert.strictEqual(SHAPE_EMPTY_NOTICE, '还没有痕迹。');
  const filled = buildShape(buildRings(materials, 2026), materials, ['a'], entries, ['vow']);
  assert.strictEqual(filled.empty, false);
  assert.strictEqual(filled.sentences.length, 1);
  assert.strictEqual(filled.words.length, 1);
  assert.ok(SHAPE_CANNOT_SAY.some((line) => line.includes('不反映任何级别')));
  assert.ok(SHAPE_CANNOT_SAY.some((line) => line.includes('空着图仍然成立')));
});

test('形状的选择存本机，空列表与从未挑选分开', () => {
  const store = fs.readFileSync('entry/src/main/ets/settings/ShapeStore.ts', 'utf8');
  const chart = fs.readFileSync('entry/src/main/ets/components/charts/YearRingsChart.ets', 'utf8');
  assert.ok(store.includes("const STORE_NAME = 'cogit_shape';"));
  assert.ok(store.includes('async loadSentences('));
  assert.ok(store.includes('Promise<string[] | null>'));
  assert.ok(store.includes("text.trim().length === 0 ? null : readIds(text, SHAPE_WORD_COUNT)"));
  assert.ok(store.includes('ids.slice(0, SHAPE_SENTENCE_COUNT)'));
  assert.ok(store.includes('keys.slice(0, SHAPE_WORD_COUNT)'));
  assert.ok(store.includes('await this.prefs.flush();'));
  // 缩略图与整图共用一张画布，笔画随直径缩放。
  assert.ok(chart.includes('@Param diameter: number = BASE_SIZE;'));
  assert.ok(chart.includes('const scale = this.diameter / BASE_SIZE;'));
  assert.ok(chart.includes('this.context.lineWidth = (ring.count === 0 ? ring.width : Math.min(ring.width, 3)) * scale;'));
  assert.ok(chart.includes('.width(this.diameter)'));
  // 缩略时空白周淡出但仍在圈上，整图不淡出。
  assert.ok(chart.includes('this.context.globalAlpha = Math.max(0.35, scale);'));
  assert.ok(chart.includes('this.context.globalAlpha = 1;'));
});

test('我的形状挂在「我的」顶部，挑选页可挑可清空', () => {
  const card = fs.readFileSync('entry/src/main/ets/components/MyShapeCard.ets', 'utf8');
  const page = fs.readFileSync('entry/src/main/ets/pages/ShapePickPage.ets', 'utf8');
  const view = fs.readFileSync('entry/src/main/ets/views/MineView.ets', 'utf8');
  const routes = fs.readFileSync('entry/src/main/ets/navigation/Routes.ts', 'utf8');
  const index = fs.readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  assert.ok(routes.includes("SHAPE_PICK: 'shape_pick'"));
  assert.ok(index.includes('ShapePickPage()'));
  // 身份卡在前，合成图在四入口之后，是这一页的第三块。
  assert.ok(view.indexOf('this.identityBlock()') < view.indexOf('this.shapeBlock()'));
  assert.ok(view.indexOf('this.shortcutsBlock()') < view.indexOf('this.shapeBlock()'));
  assert.ok(view.includes('refreshToken: this.shapeVersion'));
  assert.ok(view.includes('this.shapeVersion += 1;'));
  assert.ok(card.includes('diameter: THUMB'));
  assert.ok(card.includes('SHAPE_EMPTY_NOTICE'));
  assert.ok(card.includes('savedWords === null ? defaultWordKeys(entries, writing) : savedWords'));
  // 挑中的句子不论多旧都留在形状上，逐条按 id 取。
  assert.ok(card.includes('const found = await dao.queryById(id);'));
  assert.ok(card.includes("id('shape_caption')"));
  assert.ok(card.includes("buttonId: 'shape_pick'"));
  // 形状不显示任何级别、评分与比较。
  assert.strictEqual(card.includes('等级'), false);
  assert.strictEqual(card.includes('评分'), false);
  assert.strictEqual(card.includes('超过'), false);
  assert.ok(page.includes('this.sentenceIds.length >= SHAPE_SENTENCE_COUNT'));
  assert.ok(page.includes('this.wordKeys.length >= SHAPE_WORD_COUNT'));
  assert.ok(page.includes('await this.store.saveSentences([]);'));
  assert.ok(page.includes('await this.store.saveWords([]);'));
  assert.ok(page.includes('sentenceCandidates(recent, CANDIDATE_LIMIT)'));
  assert.ok(page.includes('isRenamed(entry)'));
  assert.ok(page.includes("id('shape_no_trace')"));
  assert.ok(page.includes("id('shape_no_word')"));
  assert.ok(page.includes("buttonId: 'shape_open_lexicon'"));
  assert.ok(page.includes('this.navStack.pushPathByName(ROUTES.LEXICON, null)'));
});

test('我的页首屏三块与三个半模态', () => {
  const view = fs.readFileSync('entry/src/main/ets/views/MineView.ets', 'utf8');
  const card = fs.readFileSync('entry/src/main/ets/components/MyShapeCard.ets', 'utf8');
  const identity = fs.readFileSync('entry/src/main/ets/components/IdentityCard.ets', 'utf8');
  const settings = fs.readFileSync('entry/src/main/ets/pages/SettingsPage.ets', 'utf8');
  const why = fs.readFileSync('entry/src/main/ets/components/WhySheet.ets', 'utf8');
  // 首屏四块：身份、四宫格、合成图、分组入口，顺序固定。
  assert.ok(view.indexOf('this.identityBlock()') > 0);
  assert.ok(view.indexOf('this.identityBlock()') < view.indexOf('this.shortcutsBlock()'));
  assert.ok(view.indexOf('this.shortcutsBlock()') < view.indexOf('this.shapeBlock()'));
  assert.ok(view.indexOf('this.shapeBlock()') < view.indexOf('this.entriesColumn()'));
  // 四宫格是四个真实入口。
  assert.ok(view.includes("'mine.shortcut.note'"));
  assert.ok(view.includes("'mine.shortcut.claim'"));
  assert.ok(view.includes("'mine.shortcut.plan'"));
  assert.ok(view.includes("'mine.shortcut.settings'"));
  // 旧七行入口离开首屏。
  for (const gone of ['mine_entry_identity', 'mine_entry_settings', 'mine_entry_background',
    'mine_entry_lexicon', 'mine_entry_relation', 'mine_entry_rule', 'mine_entry_encounter']) {
    assert.strictEqual(view.includes(gone), false);
  }
  // 入口：年轮、我的词典、数据看板、导出与备份、偶然相遇；设置由四宫格进入，关于移入设置页。
  assert.ok(view.includes("id: 'mine.entry.rings'"));
  assert.ok(view.includes("id: 'mine.entry.lexicon'"));
  assert.ok(view.includes("id: 'mine.entry.analytics'"));
  assert.ok(view.includes("id: 'mine.entry.export'"));
  assert.ok(view.includes("id: 'mine.entry.encounter'"));
  assert.strictEqual(view.includes("id: 'mine.entry.settings'"), false);
  assert.strictEqual(view.includes("id: 'mine.entry.about'"), false);
  assert.strictEqual(view.includes("id: 'mine.entry.plan'"), false);
  assert.strictEqual(view.includes("id: 'mine.entry.relation'"), false);
  assert.ok(view.includes("label: '数据看板'"));
  assert.ok(view.includes("label: '导出与备份'"));
  assert.ok(view.includes('ROUTES.SETTINGS'));
  assert.ok(view.includes('route: ROUTES.ANALYTICS'));
  assert.ok(settings.includes("'settings_entry_about'"));
  // 根位置页签用大标题，没有返回键；身份入口由整张卡承担。
  assert.ok(view.includes('HdsPageHeader({'));
  assert.strictEqual(view.includes("actionId: 'mine.why'"), false);
  assert.strictEqual(view.includes('showBack: true'), false);
  assert.strictEqual(view.includes('this.pathStack.pop()'), false);
  assert.ok(identity.includes("id('mine.identity')"));
  // 半模态互斥：任一半模态打开时首屏入口不响应。
  assert.ok(view.includes('private sheetOpen(): boolean'));
  assert.ok(view.includes('return this.shapeSheetOpen;'));
  assert.ok(view.includes('if (this.sheetOpen()) {'));
  assert.ok(view.includes('this.shapeSheetOpen = open;'));
  // 这张图：图可点开，四个动作与空态都在。
  assert.ok(card.includes('openFigureSheet'));
  assert.ok(card.includes("id('shape_caption')"));
  assert.ok(card.includes("buttonId: 'shape_pick'"));
  assert.ok(card.includes("buttonId: 'shape_pick_words'"));
  assert.ok(card.includes("id('mine.shape.export')"));
  assert.ok(card.includes("id('mine.shape.empty')"));
  assert.ok(card.includes('SHAPE_EMPTY_NOTICE'));
  assert.ok(card.includes('bindSheet($$this.sheetVisible'));
  // 关于：版本、许可、隐私说明，都在设置页。
  assert.ok(settings.includes("id('settings.about.sheet')"));
  assert.ok(settings.includes('bundleManager.getBundleInfoForSelf'));
  assert.ok(settings.includes('AGPL-3.0'));
  assert.ok(settings.includes('所有记录留在本机，导出与备份由你逐次确认。'));
  // 图形解释从标题栏撤下，解释正文仍保留在 WhySheet 中。
  assert.strictEqual(view.includes('WHY_SHAPE_GROWS'), false);
  assert.strictEqual(view.includes("actionId: 'mine.why'"), false);
  assert.ok(why.includes('图只由痕迹的量与分布长成。空着的时候，图仍然成立。它不评价你，也不催你。'));
  // 旧入口在设置页保留。
  assert.ok(settings.includes("'settings_entry_lexicon'"));
  assert.ok(settings.includes("'settings_entry_relation'"));
  assert.ok(settings.includes("'settings_entry_rule'"));
});

test('我的形状合成图取既定布局与字阶', () => {
  const { shapeLayout, shapeSentenceSpec, shapeWordSpec, ringStrokeKeys, shapeYearSpec } =
    require('./out2/theme/ShapeSpec');
  // 年轮缩略直径固定一百零四。
  assert.strictEqual(shapeLayout().thumbDiameter, 104);
  // 窄窗口最小画布一百零四。
  assert.strictEqual(shapeLayout(360).minCanvas, 104);
  assert.strictEqual(shapeLayout(320).minCanvas, 104);
  // 句子与圆周至少八vp。
  assert.strictEqual(shapeLayout().sentenceGap, 8);
  // 长句两行省略号。
  assert.deepStrictEqual(shapeSentenceSpec(),
    { maxLines: 2, overflow: 'ellipsis', fontKey: 'body', colorKey: 'ink', lineHeight: 24 });
  // 三个词取标签字阶淡墨。
  assert.deepStrictEqual(shapeWordSpec(),
    { fontKey: 'label', colorKey: 'inkQuiet', lineHeight: 18, chip: false });
  // 年轮有数据圈取主色空圈取热空。
  assert.deepStrictEqual(ringStrokeKeys(), { recorded: 'primary', empty: 'heatEmpty' });
  // 中心年份取正文字阶中等字重。
  assert.deepStrictEqual(shapeYearSpec(),
    { fontKey: 'body', weight: 'Medium', colorKey: 'primary', lineHeight: 22 });
});

test('我的形状导出排除封存与对方自述', () => {
  const { shapeExportFilter, shapeExportState } = require('./out2/export/ShapeExport');
  // 导出排除封存与对方自述。
  assert.strictEqual(shapeExportFilter({ level: 'SEALED' }), false);
  assert.strictEqual(shapeExportFilter({ kind: 'voice' }), false);
  assert.strictEqual(shapeExportFilter({ level: 'ANALYZABLE', kind: 'scene' }), true);
  // 既有密级取小写时同样排除。
  assert.strictEqual(shapeExportFilter({ level: 'sealed' }), false);
  assert.strictEqual(shapeExportFilter({ level: 'local_only', kind: 'feeling' }), true);
  assert.strictEqual(shapeExportFilter({ deleted: true, level: 'ANALYZABLE', kind: 'scene' }), false);
  // 写入抛错时图形保留、错误原因非空。
  const failed = shapeExportState('写入失败');
  assert.strictEqual(failed.figureKept, true);
  assert.strictEqual(failed.reason.length > 0, true);
  const succeeded = shapeExportState('');
  assert.strictEqual(succeeded.figureKept, true);
  assert.strictEqual(succeeded.reason, '');
});

test('冷启动恰好三屏', () => {
  const { onboardScreens } = require('./out2/settings/Onboarding');
  assert.deepStrictEqual(onboardScreens(), ['what', 'walk', 'privacy']);
});

test('屏一三句话不含术语', () => {
  const { whatLines } = require('./out2/settings/Onboarding');
  const { TERM_KEYS } = require('./out2/model/Lexicon');
  const lines = whatLines();
  assert.strictEqual(lines.length, 3);
  for (const line of lines) {
    for (const key of TERM_KEYS) {
      assert.strictEqual(line.includes(key), false);
    }
    for (const banned of ['省察', '判断', '密级']) {
      assert.strictEqual(line.includes(banned), false);
    }
  }
});

test('术语首现带一行解释', () => {
  const { termExplanation } = require('./out2/settings/Onboarding');
  assert.ok(termExplanation('review').length > 0);
  assert.ok(termExplanation('unknown_key').length > 0);
});

test('隐私矩阵三乘三', () => {
  const { privacyMatrix } = require('./out2/settings/Onboarding');
  const matrix = privacyMatrix();
  assert.strictEqual(matrix.cells.length, 9);
  for (const level of ['local', 'analyzable', 'public']) {
    for (const provider of ['template', 'mock', 'model']) {
      const cell = matrix.cells.find((item) => item.level === level && item.provider === provider);
      assert.ok(cell !== undefined);
      assert.ok(cell.label.length > 0);
      assert.ok(cell.scope.length > 0);
    }
  }
});

test('对方自述不出本机常驻', () => {
  const { privacyMatrix } = require('./out2/settings/Onboarding');
  assert.ok(privacyMatrix().voice.includes('不出本机'));
});

test('合成样本幂等', () => {
  const { demoSeedPlan } = require('./out2/settings/DemoSeed');
  // 空库写入 demo-data 子集：现场两条、判断版本两条、已结算判断十二条。
  assert.deepStrictEqual(demoSeedPlan(0), { insert: 16 });
  // 库非空不写入，也不覆盖本人记录。
  assert.deepStrictEqual(demoSeedPlan(1), { insert: 0 });
  assert.deepStrictEqual(demoSeedPlan(37), { insert: 0 });
});

test('称呼留空就不用称呼，应用不替本人取名字', () => {
  const { sanitizeProfile, DEFAULT_PROFILE } = require('./out2/profile/Profile');
  assert.strictEqual(DEFAULT_PROFILE.nickname, '');
  const blank = sanitizeProfile({ nickname: '   ', signature: '', title: '', avatarPath: '' });
  assert.strictEqual(blank.nickname, '');
  const named = sanitizeProfile({ nickname: ' 自称 ', signature: '', title: '', avatarPath: '' });
  assert.strictEqual(named.nickname, '自称');
  const card = fs.readFileSync('entry/src/main/ets/components/IdentityCard.ets', 'utf8');
  const editor = fs.readFileSync('entry/src/main/ets/pages/IdentityEditPage.ets', 'utf8');
  assert.ok(card.includes('if (this.profile.nickname.length > 0) {'));
  assert.ok(editor.includes('留空就不用称呼。'));
  assert.strictEqual(editor.includes("nickname: '记录者'"), false);
});

test('长期结果跨度由已记录的条目算出，判断自身年龄不算', () => {
  const { longTermSpanDays, SPAN_CANNOT_SAY } = require('./out2/analysis/evidence/Span');
  const DAY = 86400000;
  const row = (id, sourceType, createdAt) => {
    return { id: id, sourceType: sourceType, createdAt: createdAt };
  };
  assert.strictEqual(longTermSpanDays([]), 0);
  // 只有一条长期结果时跨度为零。
  assert.strictEqual(longTermSpanDays([row('a', 'time', 10 * DAY)]), 0);
  // 非长期结果不参与跨度。
  assert.strictEqual(longTermSpanDays([
    row('a', 'practice', 0), row('b', 'practice', 200 * DAY)
  ]), 0);
  assert.strictEqual(longTermSpanDays([
    row('a', 'time', 10 * DAY), row('b', 'time', 110 * DAY), row('c', 'practice', 0)
  ]), 100);
  // 顺序无关。
  assert.strictEqual(longTermSpanDays([
    row('b', 'time', 110 * DAY), row('a', 'time', 10 * DAY)
  ]), 100);
  assert.ok(SPAN_CANNOT_SAY.some((line) => line.includes('不由自述')));
  const service = fs.readFileSync('entry/src/main/ets/prediction/PredictionService.ts', 'utf8');
  assert.ok(service.includes('observedSpanDays: longTermSpanDays(rows)'));
  assert.strictEqual(service.includes('now - prediction.createdAt'), false);
});

test('既有行动先于理由，界面显示两次书写之间的时间差', () => {
  const { actionReasonGap, reasonStillOpen, ACTION_REASON_NOTICE } =
    require('./out2/analysis/note/ActionReason');
  const MIN = 60000;
  const action = (createdAt, reasonText, reasonAddedAt) => {
    return {
      id: 'a', kind: 'existing_action', text: '例：先摸了备用钥匙',
      createdAt: createdAt, reasonText: reasonText, reasonAddedAt: reasonAddedAt
    };
  };
  // 只写做了什么也是完整记录。
  assert.strictEqual(actionReasonGap(action(1000, '', 0)), '');
  assert.strictEqual(reasonStillOpen(action(1000, '', 0)), true);
  assert.strictEqual(actionReasonGap(action(1000, '   ', 5000)), '');
  assert.strictEqual(actionReasonGap(action(1000, '例：三条理由', 1000 + 30 * MIN)), '理由后补 30 分钟');
  assert.strictEqual(actionReasonGap(action(1000, '例：三条理由', 1000 + 5 * 60 * MIN)), '理由后补 5 小时');
  assert.strictEqual(actionReasonGap(action(1000, '例：三条理由', 1000 + 72 * 60 * MIN)), '理由后补 3 天');
  assert.strictEqual(actionReasonGap(action(1000, '例：同时写下', 1000)), '理由与行动同时写下');
  assert.strictEqual(reasonStillOpen(action(1000, '例：三条理由', 5000)), false);
  assert.strictEqual(reasonStillOpen({ id: 'b', kind: 'scene', createdAt: 1 }), false);
  assert.strictEqual(ACTION_REASON_NOTICE, '理由可以后补，也可以一直空着。');

  const page = fs.readFileSync('entry/src/main/ets/pages/NoteDetailPage.ets', 'utf8');
  const dao = fs.readFileSync('entry/src/main/ets/db/dao/ExperienceMaterialDao.ts', 'utf8');
  const helper = fs.readFileSync('entry/src/main/ets/analysis/note/ActionReason.ts', 'utf8');
  // 时间差量的是行动与理由两次书写，不是写下时距现场。
  assert.ok(helper.includes('const gap = addedAt - material.createdAt;'));
  assert.ok(page.includes("if (kind === 'existing_action') {"));
  assert.ok(page.includes('this.actionReason(material)'));
  assert.ok(page.includes('ACTION_REASON_NOTICE'));
  // 写理由只改理由两列，行动正文与时间不动。
  assert.ok(dao.includes('async setReason('));
  assert.ok(dao.includes(".equalTo(MATERIAL_COLS.KIND, 'existing_action')"));
  assert.strictEqual(dao.includes('[MATERIAL_COLS.TEXT]: text'), false);
});

test('六步编号在表单、调度器、详情与导出里一致', () => {
  const form = fs.readFileSync('entry/src/main/ets/components/ReviewForm.ets', 'utf8');
  const scheduler = fs.readFileSync('entry/src/main/ets/analysis/run/Scheduler.ts', 'utf8');
  const detail = fs.readFileSync('entry/src/main/ets/pages/ReviewDetailPage.ets', 'utf8');
  const render = fs.readFileSync('entry/src/main/ets/export/render/ReviewSection.ts', 'utf8');
  // 蓝图 §5.3：现场 → 关系 → 模型 → 证据 → 代价 → 调节。
  const { STEP_SCENE, STEP_RELATION, STEP_MODEL, STEP_EVIDENCE, STEP_COST, STEP_REGULATION } =
    require('./out2/analysis/run/Scheduler');
  assert.deepStrictEqual(
    [STEP_SCENE, STEP_RELATION, STEP_MODEL, STEP_EVIDENCE, STEP_COST, STEP_REGULATION],
    [0, 1, 2, 3, 4, 5]);
  assert.ok(form.includes("const ZONE_SHORT_LABELS: string[] = ['现场', '关系', '模型', '校正', '成本', '修订'];"));
  // 表单第 1 区取关系正文，第 2 区取模型正文。
  const zoneText = form.slice(form.indexOf('private zoneText('), form.indexOf('private updateZone('));
  assert.ok(zoneText.includes('if (index === 1) {\n      return this.zoneRelation;'));
  assert.ok(zoneText.includes('if (index === 2) {\n      return this.zoneModel;'));
  assert.ok(detail.includes("this.zoneSection('2. 关系与主要矛盾', this.payload.relation)"));
  assert.ok(detail.includes("this.zoneSection('3. 当前模型', this.payload.model)"));
  const relationLine = render.indexOf('- 关系与矛盾：');
  const modelLine = render.indexOf('- 模型：');
  assert.ok(relationLine > 0 && modelLine > relationLine);
});

test('对方自述不进今日一签与偶然相遇', () => {
  const { isAuthorTrace, AUTHOR_TRACE_CANNOT_SAY } = require('./out2/analysis/note/AuthorTrace');
  const { pickDailyLine } = require('./out2/analysis/note/DailyLine');
  const { pickEncounter } = require('./out2/analysis/note/Encounter');
  const DAY = 86400000;
  const now = new Date(2026, 10, 23, 12).getTime();
  const row = (id, kind, interactionSource, level, deleted, ageDays) => {
    return {
      id: id, kind: kind, text: `例：${id}`, interactionSource: interactionSource,
      level: level, deleted: deleted === true, observedAt: now - ageDays * DAY, createdAt: now
    };
  };
  assert.strictEqual(isAuthorTrace(row('a', 'scene', '', 'local_only', false, 1)), true);
  assert.strictEqual(isAuthorTrace(row('b', 'scene', 'observed', 'local_only', false, 1)), true);
  assert.strictEqual(isAuthorTrace(row('c', 'scene', 'stated', 'local_only', false, 1)), false);
  assert.strictEqual(isAuthorTrace(row('d', 'scene', '', 'sealed', false, 1)), false);
  assert.strictEqual(isAuthorTrace(row('e', 'scene', '', 'local_only', true, 1)), false);
  assert.ok(AUTHOR_TRACE_CANNOT_SAY.some((line) => line.includes('那是别人的话')));

  // 只有对方自述时，今日一签留空。
  const statedOnly = [
    row('s1', 'scene', 'stated', 'local_only', false, 200),
    row('s2', 'feeling', 'stated', 'local_only', false, 220)
  ];
  assert.strictEqual(pickDailyLine(statedOnly, now, '2026-11-23'), null);
  const mixed = statedOnly.concat([row('mine', 'scene', '', 'local_only', false, 200)]);
  const line = pickDailyLine(mixed, now, '2026-11-23');
  assert.ok(line !== null);
  assert.strictEqual(line.materialId, 'mine');
  // 偶然相遇同样只取本人的两条。
  assert.strictEqual(pickEncounter(statedOnly, 0), null);
});

test('界面文案不出现催促表述，全文检索进断言', () => {
  // 趣味文档 §16.2 的九个词；§16.1 与 §11.2 自己规定的空态句子另行放行。
  const BANNED = ['已连续', '快来', '差一点', '加油', '坚持', '别放弃', '今天也要', '打卡'];
  const ALLOWED = [
    '这里还没有东西。写一句就算。',
    '还没有想不通的问题。也可能只是还没写下来。',
    '还没有痕迹。'
  ];
  const root = 'entry/src/main/ets';
  const hits = [];
  const walk = (dir) => {
    for (const name of fs.readdirSync(dir)) {
      const full = `${dir}/${name}`;
      if (fs.statSync(full).isDirectory()) {
        walk(full);
        continue;
      }
      if (!full.endsWith('.ets') && !full.endsWith('.ts')) {
        continue;
      }
      const lines = fs.readFileSync(full, 'utf8').split('\n');
      lines.forEach((line, index) => {
        for (const word of BANNED) {
          if (line.includes(word)) {
            hits.push(`${full}:${index + 1} ${word}`);
          }
        }
        // 「还没有」是陈述缺席，与催促无关；其余「还没」形式只放行文档原句。
        if (line.includes('还没') && !line.includes('还没有') &&
          !ALLOWED.some((sentence) => line.includes(sentence))) {
          hits.push(`${full}:${index + 1} 还没`);
        }
      });
    }
  };
  walk(root);
  assert.deepStrictEqual(hits, [], `催促表述命中：\n${hits.join('\n')}`);
});

test('运行模板真正驱动一次运行，应用不推荐也不按次数排序', () => {
  const form = fs.readFileSync('entry/src/main/ets/components/ReviewForm.ets', 'utf8');
  const page = fs.readFileSync('entry/src/main/ets/pages/ReviewPage.ets', 'utf8');
  const header = fs.readFileSync('entry/src/main/ets/components/RunHeader.ets', 'utf8');
  assert.ok(form.includes('@Param template: RunTemplate | null = null;'));
  assert.ok(form.includes('private applyTemplate(): void {'));
  assert.ok(form.includes("@Monitor('template')"));
  // 模板决定开哪几步、按什么顺序、预算多少、是否显示计时。
  assert.ok(form.includes('this.openSteps = steps.length > 0 ? steps : [0];'));
  assert.ok(form.includes('this.situation = template.situation;'));
  assert.ok(form.includes('this.breadth = template.breadth;'));
  assert.ok(form.includes('this.showTimer = template.showTimer;'));
  assert.ok(form.includes('budgetSeconds: this.template.budgetSeconds,'));
  assert.ok(form.includes('const steps = this.template !== null ? this.openSteps : base.steps;'));
  // 换回默认恢复六步，已经写下的正文不动。
  assert.ok(form.includes('this.openSteps = [0, 1, 2, 3, 4, LAST_ZONE];'));
  assert.ok(page.includes('template: this.chosen'));
  // 走法选择与编排在标题栏「更多」里，不再占运行首屏。
  assert.ok(page.includes("'review.template.default'"));
  assert.ok(page.includes('`review.template.${template.id}`'));
  assert.ok(page.includes("'review.menu.templates'"));
  assert.ok(page.includes('ROUTES.RUN_TEMPLATE'));
  assert.strictEqual(page.includes("id('review_open_templates')"), false);
  // 终止不再占运行条，改由标题栏「更多」发出命令。
  assert.ok(page.includes("'review.menu.terminate'"));
  assert.ok(header.includes('@Param showTimer: boolean = true;'));
  assert.ok(header.includes("_rest`"));
  assert.strictEqual(page.includes('推荐'), false);
  assert.strictEqual(page.includes('使用次数'), false);
  // 起手入口是可见按钮，走法列表另有可见入口。
  const shell = fs.readFileSync('entry/src/main/ets/pages/WorkbenchShell.ets', 'utf8');
  assert.strictEqual(shell.includes('LongPressGesture'), false);
  const startCard = fs.readFileSync('entry/src/main/ets/components/ReviewStartCard.ets', 'utf8');
  assert.ok(startCard.includes("buttonId: 'review.home.start'"));
  assert.ok(page.includes('ROUTES.RUN_TEMPLATE'));
});

test('未转换的强主张不进命中率与校准', () => {
  const settled = (id, claimScope) => {
    return {
      id: id, status: 'settled', level: 'local_only', outcome: 'hold', hit: true,
      confidence: 80, settlementDate: '2026-10-20', claimScope: claimScope
    };
  };
  const rows = [
    settled('a', 'scene_fact'),
    settled('b', 'other_inner'),
    settled('c', 'relation_course'),
    settled('d', 'public_law')
  ];
  // 三条强主张未转换时只留现场那条进统计。
  const before = buildPredictionStats(rows, METRICS_NOW);
  assert.strictEqual(before.settled, 4);
  assert.strictEqual(before.unconverted, 3);
  assert.strictEqual(before.calibration.settled, 1);
  assert.strictEqual(before.hits, 1);
  // 转换完成后回到统计里。
  const after = buildPredictionStats(rows, METRICS_NOW, 6, ['b', 'c']);
  assert.strictEqual(after.unconverted, 1);
  assert.strictEqual(after.calibration.settled, 3);
  // 不需要转换的范围不受影响。
  const sceneOnly = buildPredictionStats([settled('a', 'scene_fact')], METRICS_NOW);
  assert.strictEqual(sceneOnly.unconverted, 0);
  assert.strictEqual(sceneOnly.calibration.settled, 1);
  const view = fs.readFileSync('entry/src/main/ets/views/AnalyticsView.ets', 'utf8');
  assert.ok(view.includes('report.unconverted'));
  assert.ok(view.includes('不进命中率与校准'));
});

test('已放下一栏与完成同等保留，不显示舍弃率', () => {
  const page = fs.readFileSync('entry/src/main/ets/pages/LetGoPage.ets', 'utf8');
  const routes = fs.readFileSync('entry/src/main/ets/navigation/Routes.ts', 'utf8');
  const index = fs.readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  const placement = fs.readFileSync('entry/src/main/ets/navigation/EntryPlacement.ts', 'utf8');
  const review = fs.readFileSync('entry/src/main/ets/pages/ReviewPage.ets', 'utf8');
  assert.ok(routes.includes("LET_GO: 'let_go'"));
  assert.ok(index.includes('LetGoPage()'));
  assert.ok(placement.includes("id: 'drawer_let_go'"));
  assert.ok(review.includes("'review.menu.letgo'"));
  assert.ok(page.includes('已投入'));
  assert.ok(page.includes('item.discardReason'));
  assert.ok(page.includes('没有写原因，也可以。'));
  assert.ok(page.includes('这里还没有东西。'));
  assert.ok(page.includes('LET_GO_CANNOT_SAY'));
  // 中性排版，不用失败色；页面上没有任何比率计算。
  assert.strictEqual(page.includes('danger'), false);
  assert.strictEqual(page.includes('rate'), false);
  assert.strictEqual(page.includes('toFixed'), false);
  assert.ok(page.includes('不显示舍弃率'));
  assert.ok(page.includes('不是失败记录'));
});

test('底栏恰好四项，顺序为痕迹省察限度我的', () => {
  const { TAB_ITEMS } = require('./out2/navigation/TabItems');
  assert.strictEqual(TAB_ITEMS.length, 4);
  assert.deepStrictEqual(TAB_ITEMS.map((item) => item.key), ['trace', 'run', 'limit', 'mine']);
  assert.deepStrictEqual(TAB_ITEMS.map((item) => item.label), ['痕迹', '省察', '限度', '我的']);
  assert.deepStrictEqual(TAB_ITEMS.map((item) => item.termKey), ['trace', 'review', 'limit', 'mine']);
});

test('未知键与越界位置回退到痕迹', () => {
  const { TabKey, tabIndex, tabKeyAt, tabItemAt } = require('./out2/navigation/TabItems');
  assert.strictEqual(tabIndex('unknown'), 0);
  assert.strictEqual(tabKeyAt(-1), TabKey.TRACE);
  assert.strictEqual(tabKeyAt(9), TabKey.TRACE);
  assert.strictEqual(tabItemAt(1).key, TabKey.RUN);
});

test('外壳四页签平铺，起手面板留在外壳', () => {
  const shell = fs.readFileSync('entry/src/main/ets/pages/WorkbenchShell.ets', 'utf8');
  assert.strictEqual(shell.includes('DrawerView'), false);
  assert.strictEqual(shell.includes('更多'), false);
  assert.strictEqual(shell.includes('shell.runkey'), false);
  assert.ok(shell.includes("this.tabCell(tabIndex(TabKey.TRACE), 'shell.tab.trace')"));
  assert.ok(shell.includes("this.tabCell(tabIndex(TabKey.RUN), 'shell.tab.run')"));
  assert.ok(shell.includes("this.tabCell(tabIndex(TabKey.LIMIT), 'shell.tab.limit')"));
  assert.ok(shell.includes("this.tabCell(tabIndex(TabKey.MINE), 'shell.tab.mine')"));
  // 判据是节点真的带上 id，不只是调用点传了这个字符串。
  const tabCellBody = shell.slice(shell.indexOf('tabCell(index: number, cellId: string)'),
    shell.indexOf('tabCell(index: number, cellId: string)') + 900);
  assert.ok(tabCellBody.includes('.id(cellId)'));
  // 省察根位置自带起手卡，三个起手与换材料说明都由卡承担。
  const home = fs.readFileSync('entry/src/main/ets/views/ReviewHomeView.ets', 'utf8');
  assert.ok(home.includes('ReviewStartCard('));
  assert.ok(home.includes('this.startRun()'));
  const startCard = fs.readFileSync('entry/src/main/ets/components/ReviewStartCard.ets', 'utf8');
  assert.ok(startCard.includes('RUN_ENTRIES'));
  assert.ok(startCard.includes("id('run.start.change')"));
});

test('二十二个抽屉入口全部有归处', () => {
  const { ENTRY_PLACEMENTS } = require('./out2/navigation/EntryPlacement');
  assert.strictEqual(ENTRY_PLACEMENTS.length, 22);
  const ids = ENTRY_PLACEMENTS.map((item) => item.id).sort();
  assert.deepStrictEqual(ids, [
    'drawer_act', 'drawer_anchor', 'drawer_cost', 'drawer_encounter',
    'drawer_free_write', 'drawer_gate', 'drawer_let_go', 'drawer_lexicon', 'drawer_model',
    'drawer_other', 'drawer_plan', 'drawer_relation', 'drawer_review', 'drawer_review_history',
    'drawer_rule', 'drawer_run_template', 'drawer_settings', 'drawer_status', 'drawer_tension',
    'drawer_vow', 'drawer_weekly', 'drawer_year_rings'
  ]);
  assert.strictEqual(ENTRY_PLACEMENTS.filter((item) => item.status === 'placed').length, 22);
  assert.strictEqual(ENTRY_PLACEMENTS.filter((item) => item.status === 'pending').length, 0);
});

test('归位目标要么是根位置要么是既有路由', () => {
  const { ENTRY_PLACEMENTS } = require('./out2/navigation/EntryPlacement');
  const { ROUTES } = require('./out2/navigation/Routes');
  const roots = ['trace', 'run', 'limit', 'mine'];
  const routes = Object.keys(ROUTES).map((key) => ROUTES[key]);
  for (const item of ENTRY_PLACEMENTS) {
    assert.ok(roots.includes(item.destination) || routes.includes(item.destination),
      `${item.id} 指向未知目标 ${item.destination}`);
  }
});

test('标题栏只取通用模糊', () => {
  const { titleBarStyle } = require('./out2/theme/HdsStyle');
  assert.strictEqual(titleBarStyle().scrollEffectType, 0);
});

test('标题栏随滚动开启模糊', () => {
  const { titleBarStyle } = require('./out2/theme/HdsStyle');
  assert.strictEqual(titleBarStyle().enableScrollEffect, true);
});

test('标题栏背板透明，材质由通用模糊承担', () => {
  const { titleBarStyle } = require('./out2/theme/HdsStyle');
  const style = titleBarStyle();
  assert.strictEqual('backgroundKey' in style, false);
  assert.strictEqual('mainTitleKey' in style, false);
  assert.strictEqual(style.enableScrollEffect, true);
});

test('标题栏样式不含主色', () => {
  const { titleBarStyle } = require('./out2/theme/HdsStyle');
  const brandKeys = ['primary', 'primaryDeep', 'primaryDisabled', 'onPrimary', 'onPrimaryDisabled', 'borderSelected', 'tint', 'chip'];
  for (const value of Object.values(titleBarStyle())) {
    assert.strictEqual(brandKeys.includes(value), false);
  }
});

test('底栏取平铺页签的冻结开关', () => {
  const { tabBarStyle } = require('./out2/theme/HdsStyle');
  assert.deepStrictEqual(tabBarStyle(), {
    dividerMode: 0,
    scrollable: false,
    animationDuration: 0
  });
});

test('内容索引覆盖四个页签', () => {
  const { contentIndexFor } = require('./out2/navigation/TabItems');
  assert.strictEqual(contentIndexFor('trace'), 0);
  assert.strictEqual(contentIndexFor('run'), 1);
  assert.strictEqual(contentIndexFor('limit'), 2);
  assert.strictEqual(contentIndexFor('mine'), 3);
});

test('内容索引回读越界回退痕迹', () => {
  const { keyAtContentIndex } = require('./out2/navigation/TabItems');
  assert.strictEqual(keyAtContentIndex(0), 'trace');
  assert.strictEqual(keyAtContentIndex(1), 'run');
  assert.strictEqual(keyAtContentIndex(2), 'limit');
  assert.strictEqual(keyAtContentIndex(3), 'mine');
  assert.strictEqual(keyAtContentIndex(-1), 'trace');
  assert.strictEqual(keyAtContentIndex(9), 'trace');
});

test('反馈背板与正文取中性色', () => {
  const { snackbarStyle } = require('./out2/theme/HdsStyle');
  assert.deepStrictEqual(snackbarStyle(), {
    backgroundKey: 'surface',
    contentKey: 'ink',
    titleKey: 'ink',
    durationMs: 5000,
    operationType: 1
  });
});

test('反馈不取主色', () => {
  const { snackbarStyle } = require('./out2/theme/HdsStyle');
  const brandKeys = ['primary', 'primaryDeep', 'primaryDisabled', 'onPrimary', 'onPrimaryDisabled', 'borderSelected', 'tint', 'chip'];
  for (const value of Object.values(snackbarStyle())) {
    assert.strictEqual(brandKeys.includes(value), false);
  }
});

test('操作栏样式取冻结值', () => {
  const { actionBarStyle } = require('./out2/theme/HdsStyle');
  assert.deepStrictEqual(actionBarStyle(), { backgroundKey: 'surface', blurStyle: 0, isHorizontal: true });
});

test('设备类型含平板与二合一', () => {
  const manifest = JSON.parse(fs.readFileSync('entry/src/main/module.json5', 'utf8'));
  assert.deepStrictEqual(manifest.module.deviceTypes, ['phone', 'tablet', '2in1']);
});

test('断点三档阈值', () => {
  const { breakpointFor } = require('./out2/theme/Breakpoints');
  assert.strictEqual(breakpointFor(359), 'sm');
  assert.strictEqual(breakpointFor(600), 'md');
  assert.strictEqual(breakpointFor(840), 'lg');
});

test('栏数四八十二', () => {
  const { gridColumnsFor } = require('./out2/theme/Breakpoints');
  assert.strictEqual(gridColumnsFor('sm'), 4);
  assert.strictEqual(gridColumnsFor('md'), 8);
  assert.strictEqual(gridColumnsFor('lg'), 12);
});

test('八百四十以上侧边页签', () => {
  const { navPlacementFor } = require('./out2/theme/Breakpoints');
  assert.strictEqual(navPlacementFor(839), 'bottom');
  assert.strictEqual(navPlacementFor(840), 'side');
});

test('限度与我的分栏五比七', () => {
  const { splitSpansFor } = require('./out2/theme/Breakpoints');
  const expected = {
    left: { xs: 12, sm: 12, md: 5, lg: 5 },
    right: { xs: 12, sm: 12, md: 7, lg: 7 }
  };
  assert.deepStrictEqual(splitSpansFor('limit'), expected);
  assert.deepStrictEqual(splitSpansFor('mine'), expected);
});

test('现场详情四轨两行两列', () => {
  const { splitSpansFor } = require('./out2/theme/Breakpoints');
  assert.deepStrictEqual(splitSpansFor('tracks'), { xs: 12, sm: 12, md: 6, lg: 6 });
});

test('正文列宽上限六百四十', () => {
  const { contentMaxWidth } = require('./out2/theme/Breakpoints');
  assert.strictEqual(contentMaxWidth(), 640);
});

test('限度身体卡两行读数与承诺入口', () => {
  const limit = fs.readFileSync('entry/src/main/ets/views/LimitView.ets', 'utf8');
  const status = fs.readFileSync('entry/src/main/ets/pages/StatusPage.ets', 'utf8');
  assert.ok(limit.includes("rowId: 'limit.card.body'"));
  assert.ok(limit.includes("this.bodyReadingCell('平均睡眠', 'sleep')"));
  assert.ok(limit.includes("this.bodyReadingCell('本周运动', 'exercise')"));
  assert.ok(limit.includes("this.bodyReadingCell('身体报警', 'alert')"));
  assert.ok(limit.includes("Text('还没有读数。')"));
  // 越线行由观察提示逐条给出，带警示色。
  assert.ok(limit.includes('身体越线 · '));
  assert.ok(limit.includes('.fontColor(OfficialTokens.color.alert)'));
  assert.ok(limit.includes("没有读出来。"));
  assert.ok(limit.includes("this.open(ROUTES.STATUS);"));
  assert.ok(status.includes("'limit.body.vow'"));
  assert.ok(status.includes("六步与疲惫信号，承诺没有做到时看得到"));
  assert.ok(status.includes("pushPathByName(ROUTES.VOW, null)"));
});

test('限度代价卡两行六维与承担流向', () => {
  const limit = fs.readFileSync('entry/src/main/ets/views/LimitView.ets', 'utf8');
  const cost = fs.readFileSync('entry/src/main/ets/pages/CostPage.ets', 'utf8');
  assert.ok(limit.includes("rowId: 'limit.card.cost'"));
  assert.ok(limit.includes("this.open(ROUTES.COST);"));
  // 设计稿把六维收成两列三行，承担流向进入代价页。
  assert.ok(limit.includes(".columnsTemplate('1fr 1fr')"));
  assert.ok(limit.includes('只描述已写下的承担'));
  assert.ok(limit.includes("Text('还没有代价记录。')"));
  assert.ok(limit.includes("Text('没有读出来。')"));
  assert.ok(limit.includes("'limit.card.cost.retry'"));
  assert.ok(limit.includes("'limit.card.cost.skeleton'"));
  // 三块收进一张卡后，原来的三块与相关状态不再出现在限度首屏。
  assert.strictEqual(limit.includes('ScissorChart'), false);
  assert.strictEqual(limit.includes('limit.scissors'), false);
  assert.strictEqual(limit.includes('limit.bearing'), false);
  assert.strictEqual(limit.includes('limit.cost.reading'), false);
  // 监控强度入口从设计稿起回到限度首屏，打开应用自身的设置页。
  assert.ok(limit.includes('MetaStateStore'));
  assert.ok(limit.includes("'limit.monitor.entry'"));
  assert.ok(limit.includes('this.open(ROUTES.VOW);'));
  // 六个固定列取前六个维度，意义与其他只留给旧记录。
  assert.ok(limit.includes('COST_DIMENSION_COLUMNS'));
  assert.deepStrictEqual(
    require('./out2/model/CostNote').COST_DIMENSION_COLUMNS,
    ['cognition', 'emotion', 'body', 'relationship', 'time', 'public']);
  // 从代价卡进入后三块按顺序出现：六维、承担流向、剪刀差。
  const ledger = cost.indexOf('六维代价');
  const flow = cost.indexOf('承担流向');
  const scissor = cost.indexOf('功能与愉悦的剪刀差');
  assert.ok(ledger > 0 && flow > ledger && scissor > flow);
});

test('限度门卡三行与解释位置', () => {
  const limit = fs.readFileSync('entry/src/main/ets/views/LimitView.ets', 'utf8');
  const why = fs.readFileSync('entry/src/main/ets/components/WhySheet.ets', 'utf8');
  const service = fs.readFileSync('entry/src/main/ets/gate/GateService.ts', 'utf8');
  assert.ok(limit.includes("rowId: 'limit.card.gate'"));
  assert.ok(limit.includes("'limit.card.gate.skeleton'"));
  assert.ok(limit.includes("'limit.card.gate.retry'"));
  assert.ok(limit.includes("this.pathStack.pushPathByName(ROUTES.GATE, params);"));
  assert.ok(limit.includes("'没有未到期的门'"));
  assert.ok(limit.includes('扇未到期的门'));
  assert.ok(limit.includes('最近 ${this.monthDay(nearest)}'));
  assert.ok(limit.includes("Text('到期后会出现在痕迹里')"));
  // 首屏不再保留旧的封存行与列表状态。
  assert.strictEqual(limit.includes('limit.gate.sealed'), false);
  assert.strictEqual(limit.includes('limit.gate.open'), false);
  assert.strictEqual(limit.includes('GATE_ROWS'), false);
  assert.strictEqual(limit.includes('gateStateText'), false);
  assert.strictEqual(limit.includes('visibleGates'), false);
  assert.strictEqual(limit.includes('GateEntryParams'), false);
  // 设计稿把标题栏的解释入口撤下；解释正文仍保留在 WhySheet 中。
  assert.strictEqual(limit.includes("actionLabel: '为什么'"), false);
  assert.strictEqual(limit.includes('WHY_LIMIT_EVIDENCE'), false);
  assert.ok(why.includes('WHY_LIMIT_EVIDENCE'));
  assert.ok(why.includes('一条判断能有多强，取决于它背后证据的类别。自评、单次观察、他人转述都封顶。两个弱来源不叠加成一个强来源。'));
  assert.ok(why.includes("id('why.sheet')"));
  assert.ok(service.includes('allInscriptions()'));
});

test('省察运行首屏收口与提示默认收起', () => {
  const form = fs.readFileSync('entry/src/main/ets/components/ReviewForm.ets', 'utf8');
  const sheet = fs.readFileSync('entry/src/main/ets/analysis/run/RunSheet.ts', 'utf8');
  // 当前问题一屏一个，按 Title_S 显示；当前步名在运行条左侧，步号在白色轨里。
  const questionAt = form.indexOf("id('run.step.question')");
  assert.ok(questionAt > 0);
  const questionBlock = form.slice(questionAt, questionAt + 200);
  assert.ok(questionBlock.includes('.fontSize(OfficialTokens.font.titleM)'));
  assert.ok(questionBlock.includes('.fontWeight(FONT_WEIGHT.title)'));
  assert.ok(form.includes("'run.rail.current'"));
  assert.ok(form.includes('STEP_NUMERALS[this.activeZone]'));
  const header = fs.readFileSync('entry/src/main/ets/components/RunHeader.ets', 'utf8');
  assert.ok(header.includes('_step_label'));
  // 首屏正文：问题 + 提示 2 + 已选材料 5 + 三键 9 不超过 40 字。
  const hintStart = form.indexOf('const ZONE_HINTS');
  const hintBlock = form.slice(hintStart, form.indexOf('];', hintStart));
  const questionLines = hintBlock.split('\n').filter((line) => line.trim().startsWith("'"));
  assert.strictEqual(questionLines.length, 6);
  questionLines.forEach((line) => {
    const text = line.trim().replace(/^'/, '').replace(/',$/, '');
    assert.ok(text.length <= 20, `问题超过首屏预算：${text}`);
  });
  // 输入区带已选材料计数一行，点开是半模态；空态改用占位符。
  assert.ok(form.includes("id('run.material.count')"));
  assert.ok(form.includes("id('run.material.open')"));
  assert.ok(form.includes("id('run.sheet.material')"));
  assert.ok(form.includes('this.zonePlaceholder(index)'));
  assert.strictEqual(form.includes("id('run.step.empty')"), false);
  // 本期提示收进更多半模态，首屏只给问题、输入与三键。
  assert.ok(form.indexOf('ReviewPromptPanel({') > form.indexOf('moreSheet()'));
  assert.ok(form.indexOf('ReviewPromptPanel({') < form.indexOf('this.zoneSection(this.activeZone)'));
  // 走法深度与本周统计只剩更多半模态里的一次调用。
  assert.strictEqual(form.split('this.depthEditor()').length - 1, 1);
  assert.ok(form.includes("id('run.more.sheet')"));
  assert.ok(form.includes("id('run.more.stats')"));
  assert.ok(form.includes("this.statColumn('速记'"));
  // 提示默认收起：只渲染开关，展开后才列出该步提示。
  assert.ok(form.includes("id('run.hints.toggle')"));
  assert.ok(form.includes('if (this.hintsOpen) {\n        ForEach('));
  assert.strictEqual(form.includes('this.visibleHintLines'), false);
  assert.ok(form.includes('this.hintsOpen = !this.hintsOpen;'));
  // 半模态一次只有一层，遮罩挡住首屏入口与三键。
  assert.ok(form.includes("this.requestSheet('material')"));
  assert.ok(form.includes("this.requestSheet('more')"));
  assert.ok(form.includes('this.sheetLayers()'));
  assert.ok(form.includes('this.anySheetOpen()'));
  assert.ok(form.includes('backgroundColor(Color.Black)'));
  assert.ok(form.includes('.opacity(0.3)'));
  assert.ok(form.includes('this.openSheetBody()'));
  assert.strictEqual(form.includes('bindSheet'), false);
  assert.ok(form.includes("return 'material';"));
  assert.ok(form.includes("return 'more';"));
  assert.ok(sheet.includes("'material'"));
  assert.ok(sheet.includes("'more'"));
});

test('判断详情首屏与证据二级页', () => {
  const page = fs.readFileSync('entry/src/main/ets/pages/PredictionDetailPage.ets', 'utf8');
  const info = fs.readFileSync('entry/src/main/ets/pages/PredictionInfoPage.ets', 'utf8');
  const routes = fs.readFileSync('entry/src/main/ets/navigation/Routes.ts', 'utf8');
  const index = fs.readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  const why = fs.readFileSync('entry/src/main/ets/components/WhySheet.ets', 'utf8');
  // 首屏按设计排序：状态标签、判断卡、概率/置信度/版本、证据、动作。
  assert.ok(page.includes('this.statusRow()'));
  assert.ok(page.includes('this.claimBlock()'));
  assert.ok(page.includes('this.metaCard()'));
  assert.ok(page.includes('this.evidenceCard()'));
  assert.ok(page.includes('this.actionsBlock()'));
  assert.ok(page.indexOf('this.statusRow()') < page.indexOf('this.claimBlock()'));
  assert.ok(page.indexOf('this.claimBlock()') < page.indexOf('this.metaCard()'));
  assert.ok(page.indexOf('this.metaCard()') < page.indexOf('this.evidenceCard()'));
  assert.ok(page.indexOf('this.evidenceCard()') < page.indexOf('this.actionsBlock()'));
  assert.strictEqual(page.includes('this.versionSettlementBlock()'), false);
  // 判断卡按设计：判断句一行、三段强度条、状态行与理由行。
  assert.ok(page.includes("nodeId: 'claim_face'"));
  assert.ok(page.includes("id('claim_body')"));
  assert.ok(page.includes('this.claimForm()'));
  assert.ok(page.includes('private strengthCap(): number'));
  // 强度一档标签三值，理由只读显示，证据由下方卡承担。
  assert.ok(page.includes('private strengthTierLabel(): string'));
  assert.ok(page.includes("return '已结论';"));
  assert.ok(page.includes("return '未定';"));
  assert.ok(page.includes("return '线索';"));
  assert.ok(page.includes("id('claim_strength_label')"));
  assert.ok(page.includes('showReason: true'));
  assert.ok(page.includes('reasonReadOnly: true'));
  assert.ok(page.includes('showEvidence: false'));
  assert.ok(page.includes("reasonId: 'claim_strength_reason'"));
  assert.ok(page.includes('showNotes: false'));
  assert.ok(page.includes('showLabel: false'));
  assert.strictEqual(page.includes('这个强度不能说明什么'), false);
  // 概率取投影判断的口头档，置信度取预测自身，版本带修订时间。
  assert.ok(page.includes("id('claim_probability')"));
  assert.ok(page.includes("id('claim_confidence')"));
  assert.ok(page.includes("id('claim_version')"));
  assert.ok(page.includes('bandLabel(this.claim.probabilityBand)'));
  assert.ok(page.includes('this.confidenceText()'));
  assert.ok(page.includes('`v${this.detail.version} · '));
  assert.ok(page.includes('claim_evidence_support'));
  assert.ok(page.includes('claim_evidence_challenge'));
  assert.ok(page.includes('claim_evidence_empty'));
  assert.ok(page.includes('this.supportingCount()'));
  assert.ok(page.includes('this.challengingCount()'));
  assert.ok(page.includes("id('prediction.info.entry')"));
  assert.ok(page.includes("id('claim_status')"));
  assert.ok(page.includes("id('claim.add_evidence')"));
  assert.ok(page.includes("buttonId: 'claim_settle'"));
  assert.ok(page.includes("id('claim_not_due')"));
  assert.ok(page.includes('到期后可结算 · '));
  assert.ok(page.includes("id('claim_settled')"));
  assert.ok(page.includes('已结算，结果不可修改。'));
  // 加载三行骨架，不存在时一行加返回；页面上不再有其它空态。
  assert.ok(page.includes("this.skeletonLine('60%')"));
  assert.ok(page.includes("this.skeletonLine('40%')"));
  assert.ok(page.includes("this.skeletonLine('72%')"));
  assert.ok(page.includes("Text('这条判断不存在。')"));
  assert.ok(page.includes("id('prediction_missing_back')"));
  assert.ok(page.includes("id('prediction_retry')"));
  assert.strictEqual(page.includes('LoadingProgress'), false);
  // 标题栏解释入口按设计撤下；解释正文仍保留在 WhySheet 中。
  assert.strictEqual(page.includes("componentId: 'claim.why'"), false);
  assert.strictEqual(page.includes('WHY_WEAK_SOURCES'), false);
  assert.ok(why.includes('WHY_WEAK_SOURCES'));
  assert.ok(why.includes('两个弱来源不构成一个强来源。组合上限取最大值，不取和。证据类别决定结论能有多强，改不了这一点。'));
  assert.ok(why.includes("id('why.sheet')"));
  // 标题栏只留一个图标溢出键，计划与修改收进半模态。
  assert.ok(page.includes("actionSymbol: $r('sys.symbol.more')"));
  assert.ok(page.includes("'claim.menu.plan'"));
  assert.ok(page.includes("'claim.menu.revise'"));
  assert.strictEqual(page.split('bindSheet(').length - 1, 1);
  // 证据入口进入二级页，返回回到详情。
  assert.ok(page.includes('this.navStack.pushPathByName(ROUTES.PREDICTION_INFO, params)'));
  assert.ok(routes.includes("PREDICTION_INFO: 'prediction_info'"));
  assert.ok(index.includes('name === ROUTES.PREDICTION_INFO'));
  assert.ok(index.includes('PredictionInfoPage()'));
  assert.ok(info.includes("AppDestination({"));
  assert.ok(info.includes("title: '证据'"));
  // 标题栏由系统承担，页面不再自定返回按钮标识。
  assert.strictEqual(info.includes('backId:'), false);
  // 二级页四段与编辑区，节点 id 沿用。
  assert.ok(info.includes('证据清单'));
  assert.ok(info.includes('支持与挑战'));
  assert.ok(info.includes('范围 · 主张到哪里'));
  assert.ok(info.includes('校准'));
  assert.ok(info.includes("nodeId: 'prediction.info.evidence'"));
  assert.ok(info.includes("nodeId: 'prediction.info.calibration'"));
  assert.ok(info.includes('ForEach(CLAIM_SCOPES'));
  assert.ok(info.includes('sampleText()'));
  assert.ok(info.includes('excludedText()'));
  assert.ok(info.includes('EvidenceEditor({'));
  assert.ok(info.includes('this.saveEvidence()'));
  assert.ok(info.includes('id(`claim_ev_save_${this.detail.id}`)'));
  assert.ok(info.includes('idPrefix: `claim_ev_${this.detail.id}`'));
  assert.ok(info.includes('id(`claim_reason_${this.detail.id}`)'));
  assert.ok(info.includes('service.replaceEvidence'));
  assert.ok(info.includes('ConversionSection({ claimId: this.detail.id, scope: this.claimScope })'));
});

test('他者首屏三块、模型摘要折叠与回应为什么半模态', () => {
  const page = fs.readFileSync('entry/src/main/ets/pages/OtherPage.ets', 'utf8');
  const why = fs.readFileSync('entry/src/main/ets/components/WhySheet.ets', 'utf8');
  // 首屏三块按顺序：一人时间线、披露层级、禁推断；模型摘要折叠在最上方。
  assert.ok(page.includes('this.summaryFold(item)'));
  assert.ok(page.includes("id('other.disclosure.value')"));
  assert.ok(page.includes('this.zoneBlock()'));
  assert.ok(page.indexOf("id('other.disclosure.value')") < page.indexOf('this.summaryFold(item)'));
  assert.ok(page.indexOf('this.summaryFold(item)') < page.indexOf('this.zoneBlock()'));
  // 旧的三卡结构退出首屏。
  assert.strictEqual(page.includes('this.profileCard()'), false);
  assert.strictEqual(page.includes('this.summaryFace('), false);
  // 时间线最多五条，三种记录各有文字标签。
  assert.ok(page.includes('const MAX_TIMELINE: number = 5;'));
  assert.ok(page.includes('this.cappedDays().length === 0'));
  assert.ok(page.includes("Text('对方自述')"));
  assert.ok(page.includes("Text('共同实践')"));
  assert.ok(page.includes("Text('我的记录')"));
  assert.strictEqual(page.includes("Text('我的事实记录')"), false);
  assert.strictEqual(page.includes("Text('我的未结论推断')"), false);
  // 披露层级一行三档文字标签。
  assert.ok(page.includes("const TIER_LABELS: string[] = ['友好', '真诚', '透明'];"));
  // 禁推断一行列出分区与空态，点开说明。
  assert.ok(page.includes('private zoneSummaryText(): string'));
  assert.ok(page.includes("return '没有设置不推断的地方';"));
  assert.ok(page.includes('禁推断 · '));
  assert.ok(page.includes('任何路径不得放宽'));
  // 模型摘要默认收起，点开显示条目。
  assert.ok(page.includes('@Local summaryOpen: boolean = false;'));
  assert.ok(page.includes("Text('模型摘要')"));
  assert.ok(page.includes('this.summaryOpen = !this.summaryOpen;'));
  // 回应半模态保留；解释入口按设计撤下，解释正文仍在 WhySheet。
  assert.ok(page.includes("id('other.reply.sheet')"));
  assert.ok(page.includes('private sheetOpen(): boolean'));
  assert.strictEqual(page.includes("id('other_reply_sheet')"), false);
  assert.strictEqual(page.includes('whyVisible'), false);
  assert.strictEqual(page.includes('WHY_OTHER_SEPARATE'), false);
  assert.ok(why.includes('WHY_OTHER_SEPARATE'));
  assert.ok(why.includes('对方说过的话，与我这一侧的推断，从第一笔起就分开存放。对方自述默认不出本机，也不进入任何分析。'));
  // 披露范围在时间线之前，禁推断在时间线之后。
  assert.ok(page.indexOf('this.disclosureBlock()') < page.indexOf('this.cappedDays()'));
  assert.ok(page.indexOf('this.cappedDays()') < page.indexOf('this.zoneBlock()'));
  // 空态、加载五行、错误一行。
  assert.ok(page.includes("hint: '先写一个代称。'"));
  assert.ok(page.includes("Text('没有读出来。')"));
  assert.strictEqual(page.split('this.timelineSkeletonRecord(').length - 1, 5);
  // 新建代称入口保留。
  assert.ok(page.includes("id('other_alias')"));
  assert.ok(page.includes("buttonId: 'other_create'"));
});

test('门与刻字首屏三块与四层半模态', () => {
  const page = fs.readFileSync('entry/src/main/ets/pages/GatePage.ets', 'utf8');
  const why = fs.readFileSync('entry/src/main/ets/components/WhySheet.ets', 'utf8');
  const limit = fs.readFileSync('entry/src/main/ets/views/LimitView.ets', 'utf8');
  // 首屏：门的问题、状态一行、封存面的日期与刻字数，结论与补充刻字分开。
  assert.ok(page.includes('this.gateBrief()'));
  assert.ok(page.indexOf("id('gate.detail.question')") < page.indexOf("id('gate.status.line')"));
  assert.ok(page.indexOf("id('gate.status.line')") < page.indexOf("id('gate.seal.date')"));
  assert.ok(page.indexOf("id('gate.seal.date')") < page.indexOf("id('gate.letters.count')"));
  assert.ok(page.indexOf("id('gate.letters.count')") < page.indexOf("buttonId: 'gate.reply.entry'"));
  assert.ok(page.includes("id('gate.seal.lock')"));
  assert.ok(page.includes('时间到之前，不显示刻字正文。'));
  assert.ok(page.includes("buttonId: 'gate.letter.add'"));
  assert.ok(page.includes('private conclusionDateLine(): string'));
  assert.ok(page.includes('private conclusionDue(): boolean'));
  assert.ok(page.includes("id('gate.conclusion.wait')"));
  assert.ok(page.includes('allowsTap: this.conclusionDue()'));
  assert.ok(page.includes('private gateStatusLine(): string'));
  assert.ok(page.includes('已到可结论时间'));
  assert.ok(page.includes('private letterCountLine(): string'));
  assert.ok(page.includes('private latestReplyableLetter(): Inscription | null'));
  // 一屏只放一扇门：默认落在最近到期的一扇，列表退出首屏。
  assert.ok(page.includes('private preferredGate(): Gate | null'));
  assert.strictEqual(page.includes('visibleGateRows'), false);
  assert.strictEqual(page.split('this.askCard()').length - 1, 1);
  assert.ok(page.indexOf('this.gateBrief()') < page.indexOf('this.allGatesSheet'));
  // 首屏不再放长说明。
  const headStart = page.indexOf('  body() {');
  const headEnd = page.indexOf('  /** Every door in one sheet');
  const head = page.substring(headStart, headEnd);
  assert.strictEqual(head.includes('思考深度不能替代'), false);
  // 四层半模态节点与一层互斥。
  assert.ok(page.includes("id('gate.all.sheet')"));
  assert.ok(page.includes("buttonId: 'gate.create'"));
  assert.ok(page.includes("id('gate.conclusion.sheet')"));
  assert.ok(page.includes("buttonId: 'gate.conclusion.submit'"));
  assert.ok(page.includes("id('gate.more.sheet')"));
  assert.strictEqual(page.includes('WHY_TIME_KEEPS'), false);
  assert.ok(page.includes('private sheetOpen(): boolean'));
  assert.strictEqual(page.split('bindSheet(').length - 1, 1);
  assert.ok(page.includes("this.sheetKind === 'all'"));
  assert.ok(page.includes("this.sheetKind === 'conclusion'"));
  assert.ok(page.includes("this.sheetKind === 'more'"));
  // 全部门按最早可结论时间排序，新建入口在段首。
  assert.ok(page.includes('left.earliestConclusionAt - right.earliestConclusionAt'));
  assert.ok(page.indexOf("id('gate.create')") < page.indexOf('this.sortedGates()'));
  // 为什么正文固定。
  assert.ok(why.includes('WHY_TIME_KEEPS'));
  assert.ok(why.includes('有些理解只能由未来的生命完成。把问题先立在这里，等到那天再回答。时间到之前，正文不显示；时间到之后，同一扇门换成敞开面。'));
  assert.ok(why.includes("id('why.sheet')"));
  // 空态、两行骨架、错误一行。
  assert.ok(page.includes("Text('还没有门。')"));
  assert.ok(page.includes("Text('有些理解只能由未来的生命完成。')"));
  assert.ok(page.includes("id('gate.skeleton')"));
  assert.ok(page.includes("Text('没有读出来。')"));
  assert.ok(page.includes("id('gate.retry')"));
  // 限度门卡进入时定位到卡上那一扇。
  assert.ok(limit.includes('private gateCardTarget(): Gate | null'));
  assert.ok(limit.includes('this.pathStack.pushPathByName(ROUTES.GATE, params);'));
});

test('对话首屏三块、三档与半模态', () => {
  const page = fs.readFileSync('entry/src/main/ets/pages/ChatPage.ets', 'utf8');
  const why = fs.readFileSync('entry/src/main/ets/components/WhySheet.ets', 'utf8');
  const service = fs.readFileSync('entry/src/main/ets/review/ChatService.ts', 'utf8');
  // 首屏顺序：上下文条与账本、消息流或空态、整理区、输入。
  assert.ok(page.indexOf('this.contextBar()') > 0);
  assert.ok(page.indexOf('this.contextBar()') < page.indexOf('this.emptyState()'));
  assert.ok(page.indexOf('this.emptyState()') < page.indexOf('this.inputBar()'));
  // 空态写给第一次打开的人，材料入口保留。
  assert.ok(page.includes("Text('可以就一条记录问一句，也可以直接问。')"));
  assert.ok(page.includes('带进来的记录会先按密级与关系边界筛选；对方自述不会进入。'));
  assert.ok(page.includes("id('chat.empty.pick')"));
  assert.ok(page.includes("Text('挑材料带进来')"));
  assert.strictEqual(page.includes('问一句，或者带一段现场进来。'), false);
  // 上下文条一行来源与回应档，第二行是账本；不显示费用。
  assert.ok(page.includes("id('chat_context_bar')"));
  assert.ok(page.includes('private barText(): string'));
  assert.ok(page.includes("id('chat.provider.current')"));
  assert.ok(page.includes("id('chat.ledger')"));
  assert.strictEqual(page.includes('¥'), false);
  assert.strictEqual(page.includes('预算'), false);
  // 三档标签移进更多半模态，输入栏只留输入与发送。
  assert.ok(page.indexOf('this.providerTabs()') > page.indexOf('moreSheet()'));
  assert.ok(page.includes('id(`chat.provider.${tab.provider}`)'));
  assert.ok(page.includes('this.provider === tab.provider ? AppTheme.color.ink : AppTheme.color.inkQuiet'));
  assert.ok(page.includes("id('chat_send')"));
  assert.ok(page.includes("id('chat_context_pick')"));
  // 骨架与错误都在消息流内；回退时输入文字保留。
  assert.ok(page.includes("id('chat.skeleton')"));
  assert.ok(page.indexOf('this.skeletonRow()') > page.indexOf('messageList()'));
  assert.ok(page.indexOf('this.noticeRow()') > page.indexOf('messageList()'));
  assert.ok(page.includes("this.notice = outcome.message;"));
  assert.ok(/this\.notice = '';\r?\n\s*this\.inputText = '';/.test(page));
  // 候选最多三条，逐条接受、改写、忽略，整组可收起与展开。
  const { visibleCandidates } = require('./out2/review/ChatCandidates');
  const candidates = [0, 1, 2, 3, 4].map((index) => ({ gap: `g${index}`, prompt: `p${index}` }));
  assert.strictEqual(visibleCandidates(candidates, [], false).length, 3);
  assert.strictEqual(visibleCandidates(candidates, [], true).length, 0);
  assert.ok(page.includes("id('chat_candidates_close')"));
  assert.ok(page.includes("id('chat_candidates_expand')"));
  assert.ok(page.includes('_accept`'));
  assert.ok(page.includes('_rewrite`'));
  assert.ok(page.includes('_ignore`'));
  // 一层半模态互斥：更多、材料、确认共用一个 bindSheet。
  assert.ok(page.includes('private sheetOpen(): boolean'));
  assert.ok(page.includes("this.sheetKind === 'confirm'"));
  assert.ok(page.includes("this.sheetKind === 'pick'"));
  assert.strictEqual(page.includes("this.sheetKind === 'why'"), false);
  assert.strictEqual(page.split('bindSheet(').length - 1, 1);
  assert.ok(page.includes("id('chat.more.sheet')"));
  assert.ok(page.includes("id('chat.materials')"));
  assert.ok(page.includes('RequestConfirmSheet({'));
  // 打开半模态时输入栏与候选不响应。
  assert.ok(page.includes('.enabled(!this.sending && !this.sheetOpen())'));
  assert.ok(/private acceptCandidate\(index: number\): void {\r?\n\s*if \(this\.sheetOpen\(\)\) {/.test(page));
  assert.ok(/private selectProvider\(next: LlmProvider\): void {\r?\n\s*if \(this\.sending \|\| this\.sheetOpen\(\)/.test(page));
  // 三档真的改变回答者，切换后重新要确认。
  assert.ok(service.includes('providerOverride?: LlmProvider'));
  assert.ok(service.includes('const provider: LlmProvider = providerOverride ?? this.settings.llmProvider;'));
  assert.ok(/await service\.send\(text, this\.history, this\.contextInputWith\(items\), Date\.now\(\), confirmed,\r?\n\s*this\.provider\);/
    .test(page));
  assert.ok(page.includes('this.confirmedThisSession = false;'));
  // 账本按月累计次数，模型用过一次就记下。
  const { countTurn, ledgerLine } = require('./out2/review/ChatLedger');
  const first = countTurn({ month: '2026-11', turns: 2, usedModel: false }, '2026-11', 'template');
  assert.deepStrictEqual(first, { month: '2026-11', turns: 3, usedModel: false });
  assert.strictEqual(ledgerLine(3, false), '本月 3 次 · 未使用模型');
  const modeled = countTurn(first, '2026-11', 'model');
  assert.strictEqual(modeled.usedModel, true);
  assert.strictEqual(ledgerLine(modeled.turns, modeled.usedModel), '本月 4 次 · 使用模型');
  const nextMonth = countTurn(modeled, '2026-12', 'template');
  assert.deepStrictEqual(nextMonth, { month: '2026-12', turns: 1, usedModel: false });
  // 为什么默认用模板：解释入口按设计撤下，固定正文仍在 WhySheet。
  assert.ok(page.includes("actionLabel: '更多'"));
  assert.strictEqual(page.includes("label: '为什么'"), false);
  assert.strictEqual(page.includes('WHY_CHAT_TEMPLATE'), false);
  assert.ok(why.includes('WHY_CHAT_TEMPLATE'));
  assert.ok(why.includes('模板档离线可用，不发送任何内容。切到模拟或模型档时，先给你一份清单，逐项确认后才发送。'));
  assert.ok(why.includes("id('why.sheet')"));
});

if (failures.length > 0 || asyncPending > 0) {
  // Async cases finish their own accounting; wait for them before reporting.
  syncDone = true;
  finishIfIdle();
} else {
  syncDone = true;
  finishIfIdle();
}
