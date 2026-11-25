/** Table names for the relational store. */
export const DB_TABLES = {
  EVENT: 'event',
  DECISION: 'decision',
  RELATION: 'relation',
  PREDICTION: 'prediction',
  ANCHOR: 'anchor',
  STATUS_RECORD: 'status_record',
  REVIEW_RESULT: 'review_result',
  REVIEW_MATERIAL: 'review_material',
  REVIEW_DECISION: 'review_decision',
  DECISION_RECORD: 'decision_record',
  PLAN: 'plan',
  PLAN_PROJECT: 'plan_project',
  PLAN_NODE: 'plan_node',
  PLAN_ITEM: 'plan_item',
  PLAN_LINK: 'plan_link',
  DIRECTION: 'direction',
  REQUEST_AUDIT: 'request_audit',
  EXPERIENCE_MATERIAL: 'experience_material',
  EVIDENCE_ITEM: 'evidence_item',
  COST_NOTE: 'cost_note',
  RUN: 'run',
  MODEL_VERSION: 'model_version',
  TENSION: 'tension',
  TENSION_CONDITION: 'tension_condition',
  TENSION_REVIEW: 'tension_review',
  TENSION_LINK: 'tension_link',
  VOW: 'vow',
  VOW_CYCLE: 'vow_cycle',
  VOW_TRACE: 'vow_trace',
  GATE: 'gate',
  INSCRIPTION: 'inscription',
  REREAD: 'reread',
  OTHER: 'other',
  OTHER_VOICE: 'other_voice',
  MY_INFERENCE: 'my_inference',
  OTHER_REPLY: 'other_reply',
  RECOGNITION_CHECK: 'recognition_check',
  ACT: 'act',
  TRANSLATION: 'translation',
  SCALE_VIEW: 'scale_view',
  MODEL_CHALLENGE: 'model_challenge',
  JOINT_PRACTICE: 'joint_practice',
  CRITIQUE: 'critique',
  TRACK_SWITCH: 'track_switch',
  PROMPT_ASK: 'prompt_ask',
  RELATION_ABSTRACTION: 'relation_abstraction',
  CLAIM: 'claims',
  CLAIM_EVIDENCE: 'claim_evidence',
  CLAIM_CONVERSION: 'claim_conversion',
  RULE: 'rule',
  RULE_TRIAL: 'rule_trial',
  RULE_POSITION_CHANGE: 'rule_position_change',
  RUN_TEMPLATE: 'run_template'
} as const;

/**
 * Every table, children before parents, for operations that wipe the store.
 * Keep this list in sync with DB_TABLES; the fixture in `.test/check.js` asserts it.
 */
/**
 * Tables that carry a `level` column. Restore keeps their sealed rows in place while replacing
 * the rest; add a table here the moment it gains a security level.
 */
export const LEVELED_TABLES: string[] = [
  DB_TABLES.EVENT,
  DB_TABLES.DECISION,
  DB_TABLES.RELATION,
  DB_TABLES.PREDICTION,
  DB_TABLES.ANCHOR,
  DB_TABLES.STATUS_RECORD,
  DB_TABLES.REVIEW_RESULT,
  DB_TABLES.PLAN,
  DB_TABLES.PLAN_ITEM,
  DB_TABLES.EXPERIENCE_MATERIAL,
  DB_TABLES.EVIDENCE_ITEM,
  DB_TABLES.DECISION_RECORD,
  DB_TABLES.RUN,
  DB_TABLES.MODEL_VERSION,
  DB_TABLES.TENSION,
  DB_TABLES.VOW,
  DB_TABLES.GATE,
  DB_TABLES.INSCRIPTION,
  DB_TABLES.REREAD,
  DB_TABLES.OTHER,
  DB_TABLES.OTHER_VOICE,
  DB_TABLES.MY_INFERENCE,
  DB_TABLES.OTHER_REPLY,
  DB_TABLES.ACT,
  DB_TABLES.DIRECTION,
  DB_TABLES.TRANSLATION,
  DB_TABLES.SCALE_VIEW,
  DB_TABLES.MODEL_CHALLENGE,
  DB_TABLES.JOINT_PRACTICE,
  DB_TABLES.CRITIQUE,
  DB_TABLES.TRACK_SWITCH,
  DB_TABLES.RELATION_ABSTRACTION,
  DB_TABLES.CLAIM,
  DB_TABLES.CLAIM_EVIDENCE,
  DB_TABLES.CLAIM_CONVERSION,
  DB_TABLES.RULE,
  DB_TABLES.RUN_TEMPLATE
];

export const DB_TABLES_CHILD_FIRST: string[] = [
  DB_TABLES.REVIEW_MATERIAL,
  DB_TABLES.SCALE_VIEW,
  DB_TABLES.EXPERIENCE_MATERIAL,
  DB_TABLES.EVIDENCE_ITEM,
  DB_TABLES.COST_NOTE,
  DB_TABLES.REQUEST_AUDIT,
  DB_TABLES.PLAN_LINK,
  DB_TABLES.DIRECTION,
  DB_TABLES.PLAN_ITEM,
  DB_TABLES.PLAN_NODE,
  DB_TABLES.PLAN_PROJECT,
  DB_TABLES.PLAN,
  DB_TABLES.EVENT,
  DB_TABLES.DECISION,
  DB_TABLES.RELATION,
  DB_TABLES.PREDICTION,
  DB_TABLES.REREAD,
  DB_TABLES.ANCHOR,
  DB_TABLES.STATUS_RECORD,
  DB_TABLES.REVIEW_DECISION,
  DB_TABLES.DECISION_RECORD,
  DB_TABLES.RUN,
  DB_TABLES.MODEL_VERSION,
  DB_TABLES.TENSION_CONDITION,
  DB_TABLES.TENSION_REVIEW,
  DB_TABLES.TENSION_LINK,
  DB_TABLES.TENSION,
  DB_TABLES.VOW_CYCLE,
  DB_TABLES.VOW_TRACE,
  DB_TABLES.VOW,
  DB_TABLES.INSCRIPTION,
  DB_TABLES.GATE,
  DB_TABLES.RECOGNITION_CHECK,
  DB_TABLES.OTHER_REPLY,
  DB_TABLES.MY_INFERENCE,
  DB_TABLES.OTHER_VOICE,
  DB_TABLES.OTHER,
  DB_TABLES.TRANSLATION,
  DB_TABLES.ACT,
  DB_TABLES.MODEL_CHALLENGE,
  DB_TABLES.JOINT_PRACTICE,
  DB_TABLES.CRITIQUE,
  DB_TABLES.TRACK_SWITCH,
  DB_TABLES.PROMPT_ASK,
  DB_TABLES.RELATION_ABSTRACTION,
  DB_TABLES.CLAIM_EVIDENCE,
  DB_TABLES.CLAIM,
  DB_TABLES.CLAIM_CONVERSION,
  DB_TABLES.RULE_TRIAL,
  DB_TABLES.RULE_POSITION_CHANGE,
  DB_TABLES.RULE,
  DB_TABLES.RUN_TEMPLATE,
  DB_TABLES.REVIEW_RESULT
];

/** Column names for the run table. */
export const RUN_COLS = {
  ID: 'id',
  SOURCE_PLAN_NODE_ID: 'source_plan_node_id',
  PERIOD: 'period',
  REVIEW_ID: 'review_id',
  SITUATION: 'situation',
  DEPTH: 'depth',
  BREADTH: 'breadth',
  PRECISION: 'precision',
  BUDGET_SECONDS: 'budget_seconds',
  ELAPSED_SECONDS: 'elapsed_seconds',
  END_KIND: 'end_kind',
  DISCARD_REASON: 'discard_reason',
  PATH: 'path',
  EXTENSIONS: 'extensions',
  PRINCIPLE: 'principle',
  META_SECONDS: 'meta_seconds',
  META_ANSWERS: 'meta_answers',
  META_SKIPPED: 'meta_skipped',
  DECIDED_RECORDED: 'decided_recorded',
  JOINT_RECORDED: 'joint_recorded',
  LEVEL: 'level',
  CREATED_AT: 'created_at'
} as const;

/** Column names for the model version table. */
export const MODEL_VERSION_COLS = {
  ID: 'id',
  ROOT_ID: 'root_id',
  VERSION: 'version',
  TITLE: 'title',
  STATEMENT: 'statement',
  VARIABLES: 'variables',
  SCOPE: 'scope',
  FALSIFICATION: 'falsification',
  UNKNOWNS: 'unknowns',
  SUPERSEDES: 'supersedes',
  REVISION_REASON: 'revision_reason',
  FAILURE_TARGET: 'failure_target',
  FAILURE_SOURCES: 'failure_sources',
  FAILURE_NOTE: 'failure_note',
  PRESERVED: 'preserved',
  KEPT_CASES: 'kept_cases',
  FAILING_CASE: 'failing_case',
  COVERAGE: 'coverage',
  STATUS: 'status',
  LEVEL: 'level',
  CREATED_AT: 'created_at'
} as const;

/** Column names for the tension tables. */
export const TENSION_COLS = {
  ID: 'id',
  SIDE_A: 'side_a',
  SIDE_B: 'side_b',
  NATURE: 'nature',
  // rank is a SQLite window-function keyword; the column carries a prefix.
  RANK: 'tension_rank',
  JUDGED_AT: 'judged_at',
  JUDGE_BASIS: 'judge_basis',
  STATUS: 'status',
  LEVEL: 'level',
  CREATED_AT: 'created_at'
} as const;

export const TENSION_CONDITION_COLS = {
  ID: 'id',
  TENSION_ID: 'tension_id',
  TEXT: 'text',
  INDICATOR_KIND: 'indicator_kind',
  INDICATOR_ID: 'indicator_id',
  FIRED_AT: 'fired_at'
} as const;

export const TENSION_REVIEW_COLS = {
  ID: 'id',
  TENSION_ID: 'tension_id',
  REVIEWED_AT: 'reviewed_at',
  ACTUAL_TENSION_ID: 'actual_tension_id',
  MISS_REASON: 'miss_reason'
} as const;

export const TENSION_LINK_COLS = {
  ID: 'id',
  TENSION_ID: 'tension_id',
  MODULE: 'module',
  TARGET_ID: 'target_id',
  CREATED_AT: 'created_at'
} as const;

/** Column names for the vow tables. */
export const VOW_COLS = {
  ID: 'id',
  TEXT: 'text',
  ORIGIN: 'origin',
  STEP: 'step',
  STOPPED_WAITING_FOR: 'stopped_waiting_for',
  NARRATIVE: 'narrative',
  STATUS: 'status',
  LEVEL: 'level',
  CREATED_AT: 'created_at'
} as const;

export const VOW_CYCLE_COLS = {
  ID: 'id',
  VOW_ID: 'vow_id',
  BUILT_AT: 'built_at',
  REALIZED_AT: 'realized_at',
  LOST_AT: 'lost_at',
  REBUILT_AT: 'rebuilt_at',
  PLEASURE: 'pleasure',
  BODY_COST: 'body_cost',
  RELATION_COST: 'relation_cost'
} as const;

export const VOW_TRACE_COLS = {
  ID: 'id',
  VOW_ID: 'vow_id',
  TARGET_TYPE: 'target_type',
  TARGET_ID: 'target_id',
  CREATED_AT: 'created_at'
} as const;

/** Column names for the gate, inscription and reread tables. */
export const GATE_COLS = {
  ID: 'id',
  QUESTION: 'question',
  ASKED_AT: 'asked_at',
  EARLIEST_CONCLUSION_AT: 'earliest_conclusion_at',
  CONCLUSION: 'conclusion',
  CONCLUDED_AT: 'concluded_at',
  MODEL_ID: 'model_id',
  STATUS: 'status',
  LEVEL: 'level'
} as const;

export const INSCRIPTION_COLS = {
  ID: 'id',
  GATE_ID: 'gate_id',
  TITLE: 'title',
  TEXT: 'text',
  WRITTEN_AT: 'written_at',
  SEALED_AT: 'sealed_at',
  SEAL_SHAPE: 'seal_shape',
  UNLOCK_AT: 'unlock_at',
  REPLY_TO: 'reply_to',
  RECORD_TYPE: 'record_type',
  RECORD_ID: 'record_id',
  LEVEL: 'level'
} as const;

export const REREAD_COLS = {
  ID: 'id',
  TARGET_TYPE: 'target_type',
  TARGET_ID: 'target_id',
  REREAD_AT: 'reread_at',
  THEN_UNDERSTANDING: 'then_understanding',
  NOW_UNDERSTANDING: 'now_understanding',
  LEVEL: 'level'
} as const;

/** Column names for the other-person tables. */
export const OTHER_COLS = {
  ID: 'id',
  ALIAS: 'alias',
  DISCLOSURE: 'disclosure',
  NO_INFERENCE_ZONES: 'no_inference_zones',
  LOOK_BACK_AT: 'look_back_at',
  LEVEL: 'level'
} as const;

export const OTHER_VOICE_COLS = {
  ID: 'id',
  OTHER_ID: 'other_id',
  TEXT: 'text',
  SAID_AT: 'said_at',
  QUOTE_SCOPE: 'quote_scope',
  ALLOW_CONTEXT: 'allow_context',
  LEVEL: 'level'
} as const;

export const MY_INFERENCE_COLS = {
  ID: 'id',
  OTHER_ID: 'other_id',
  TEXT: 'text',
  ZONE: 'zone',
  CLAIM_ID: 'claim_id',
  AWAITING_REPLY: 'awaiting_reply',
  REPLY_ID: 'reply_id',
  ORIGIN: 'origin',
  CREATED_AT: 'created_at',
  LEVEL: 'level'
} as const;

export const OTHER_REPLY_COLS = {
  ID: 'id',
  INFERENCE_ID: 'inference_id',
  TEXT: 'text',
  REPLIED_AT: 'replied_at',
  LEVEL: 'level'
} as const;

export const RECOGNITION_COLS = {
  ID: 'id',
  INFERENCE_ID: 'inference_id',
  CONSISTENT: 'consistent',
  RESTATEMENT: 'restatement',
  COST_BEFORE: 'cost_before',
  COST_AFTER: 'cost_after',
  CREATED_AT: 'created_at'
} as const;

/** Column names for the act table. */
export const ACT_COLS = {
  ID: 'id',
  SOURCE_PLAN_ITEM_ID: 'source_plan_item_id',
  SITUATION: 'situation',
  W_EFFICIENCY: 'w_efficiency',
  W_MEANING: 'w_meaning',
  W_SINCERITY: 'w_sincerity',
  W_STRATEGY: 'w_strategy',
  W_SELF: 'w_self',
  W_OTHER: 'w_other',
  WEIGHT_REASON: 'weight_reason',
  BOTTOM_LINES: 'bottom_lines',
  POSTURE: 'posture',
  BEARER: 'bearer',
  BENEFICIARY: 'beneficiary',
  WHO_WHAT_WHEN: 'who_what_when',
  RESOLUTION_EVIDENCE: 'resolution_evidence',
  EXPECTED_CONSEQUENCE: 'expected_consequence',
  ACTUAL_CONSEQUENCE: 'actual_consequence',
  OUTCOME: 'outcome',
  REJECTED_ALTERNATIVES: 'rejected_alternatives',
  OUTCOME_RANGE: 'outcome_range',
  WORST_CASE_ACCEPTABLE: 'worst_case_acceptable',
  OPPORTUNITY_COST: 'opportunity_cost',
  BODY_STATE_AT_DECISION: 'body_state_at_decision',
  MOTIVATION: 'motivation',
  DUE_AT: 'due_at',
  REVIEW_AT: 'review_at',
  PUBLIC_FACING: 'public_facing',
  LEVEL: 'level',
  CREATED_AT: 'created_at'
} as const;

/** Column names for the two-column translation. */
export const TRANSLATION_COLS = {
  ID: 'id',
  ACT_ID: 'act_id',
  SCENE_ID: 'scene_id',
  PRIVATE_TEXT: 'private_text',
  PUBLIC_TEXT: 'public_text',
  UNTRANSLATABLE: 'untranslatable',
  AFTER_TRANSLATION: 'after_translation',
  M_AUDIENCE: 'm_audience',
  M_ANGLE: 'm_angle',
  M_CONSEQUENCE: 'm_consequence',
  M_HONESTY: 'm_honesty',
  L_LAW: 'l_law',
  L_REASON: 'l_reason',
  L_FEELING: 'l_feeling',
  L_OTHER_ID: 'l_other_id',
  CREATED_AT: 'created_at',
  LEVEL: 'level'
} as const;

/** Column names for the five scale projections of a scene. */
export const SCALE_VIEW_COLS = {
  ID: 'id',
  SCENE_ID: 'scene_id',
  SCALE: 'scale',
  TEXT: 'text',
  WRITTEN_AT: 'written_at',
  LEVEL: 'level'
} as const;

/** Column names for the evidence that puts a model back under examination. */
export const MODEL_CHALLENGE_COLS = {
  ID: 'id',
  MODEL_ID: 'model_id',
  SOURCE: 'source',
  TARGET_ID: 'target_id',
  NOTE: 'note',
  CREATED_AT: 'created_at',
  LEVEL: 'level'
} as const;

/** Column names for doing something together with another person. */
export const JOINT_COLS = {
  ID: 'id',
  OTHER_ID: 'other_id',
  TASK: 'task',
  PARTICIPATION_MODE: 'participation_mode',
  MODE_SOURCE: 'mode_source',
  MY_INPUT: 'my_input',
  OTHER_INPUT: 'other_input',
  OUTCOME: 'outcome',
  MY_COST: 'my_cost',
  OTHER_COST: 'other_cost',
  REVIEW_AT: 'review_at',
  LEVEL: 'level',
  CREATED_AT: 'created_at'
} as const;

/** Column names for the moves of attention between the felt and interpretation tracks. */
export const TRACK_SWITCH_COLS = {
  ID: 'id',
  SCENE_ID: 'scene_id',
  FROM_TRACK: 'from_track',
  TO_TRACK: 'to_track',
  AT: 'at',
  LEVEL: 'level'
} as const;

/** Column names for the questions the app put in front of the author. */
export const PROMPT_ASK_COLS = {
  ID: 'id',
  PROMPT_KEY: 'prompt_key',
  SHOWN_AT: 'shown_at'
} as const;

/** Column names for the relation sentences written across scenes. */
export const ABSTRACTION_COLS = {
  ID: 'id',
  SCENE_IDS: 'scene_ids',
  STATEMENT: 'statement',
  MODEL_ID: 'model_id',
  STATUS: 'status',
  PROMOTED_TO: 'promoted_to',
  LEVEL: 'level',
  CREATED_AT: 'created_at'
} as const;

/** Column names for one assertion with a stated reach. */
export const CLAIM_COLS = {
  ID: 'id',
  TEXT: 'text',
  SCOPE: 'scope',
  PROBABILITY_BAND: 'probability_band',
  PROBABILITY_VALUE: 'probability_value',
  DOWNGRADE_REASON: 'downgrade_reason',
  TESTABLE: 'testable',
  CRITERION: 'criterion',
  DUE_AT: 'due_at',
  MODEL_ID: 'model_id',
  ROOT_ID: 'root_id',
  VERSION: 'version',
  STATUS: 'status',
  ORIGIN_ID: 'origin_id',
  LEVEL: 'level',
  CREATED_AT: 'created_at'
} as const;

/** Column names for the material a claim rests on. */
export const CLAIM_EVIDENCE_COLS = {
  ID: 'id',
  CLAIM_ID: 'claim_id',
  EVIDENCE_ID: 'evidence_id',
  LEVEL: 'level',
  CREATED_AT: 'created_at'
} as const;

/** Column names for turning an assertion into a testable hypothesis. */
export const CONVERSION_COLS = {
  ID: 'id',
  CLAIM_ID: 'claim_id',
  OBSERVED_SCOPE: 'observed_scope',
  ALTERNATIVE: 'alternative',
  OTHER_INPUT: 'other_input',
  OTHER_VOICE_ID: 'other_voice_id',
  CRITERION: 'criterion',
  DUE_AT: 'due_at',
  REACH_CONFIRMED: 'reach_confirmed',
  STATUS: 'status',
  LEVEL: 'level',
  CREATED_AT: 'created_at'
} as const;

/** Column names for the rules the author stands against. */
export const RULE_COLS = {
  ID: 'id',
  STATEMENT: 'statement',
  MAKER: 'maker',
  SERVES: 'serves',
  MY_POSITION: 'my_position',
  POWER_KIND: 'power_kind',
  EFFECT_ON_ME: 'effect_on_me',
  EFFECT_ON_OTHERS: 'effect_on_others',
  STATUS: 'status',
  LEVEL: 'level',
  CREATED_AT: 'created_at'
} as const;

export const RULE_TRIAL_COLS = {
  ID: 'id',
  RULE_ID: 'rule_id',
  WHAT_I_DID: 'what_i_did',
  OUTCOME: 'outcome',
  TESTED_AT: 'tested_at'
} as const;

export const RULE_CHANGE_COLS = {
  ID: 'id',
  RULE_ID: 'rule_id',
  FROM_POSITION: 'from_position',
  TO_POSITION: 'to_position',
  REASON: 'reason',
  CHANGED_AT: 'changed_at'
} as const;

/** Column names for the runs the author arranged themselves. */
export const RUN_TEMPLATE_COLS = {
  ID: 'id',
  NAME: 'name',
  ENTRY: 'entry',
  STEPS: 'steps',
  SITUATION: 'situation',
  DEPTH: 'depth',
  BREADTH: 'breadth',
  PRECISION: 'precision',
  BUDGET_SECONDS: 'budget_seconds',
  SHOW_TIMER: 'show_timer',
  SORT_ORDER: 'sort_order',
  LEVEL: 'level',
  CREATED_AT: 'created_at'
} as const;

/** Column names for the critique entries. */
export const CRITIQUE_COLS = {
  ID: 'id',
  TARGET_TYPE: 'target_type',
  TARGET_ID: 'target_id',
  KIND: 'kind',
  TOWARD: 'toward',
  TEXT: 'text',
  IF_TRUE: 'if_true',
  IF_FALSE: 'if_false',
  ADDED_VARIABLE: 'added_variable',
  STATUS: 'status',
  LEVEL: 'level',
  CREATED_AT: 'created_at'
} as const;

/** Column names for the event table. */
export const EVENT_COLS = {
  ID: 'id',
  TITLE: 'title',
  CONTENT: 'content',
  TYPE: 'type',
  TIMESTAMP: 'timestamp',
  TAGS: 'tags',
  LEVEL: 'level',
  DEPTH: 'depth',
  RELATED_DECISION_IDS: 'related_decision_ids',
  RELATED_RELATION_IDS: 'related_relation_ids',
  REVISION_OF: 'revision_of',
  VERSION: 'version',
  DELETED: 'deleted'
} as const;

/** Column names for the decision table. */
export const DECISION_COLS = {
  ID: 'id',
  TITLE: 'title',
  BACKGROUND: 'background',
  OPTIONS: 'options',
  CHOICE: 'choice',
  EXPECTED_OUTCOME: 'expected_outcome',
  TIMESTAMP: 'timestamp',
  RELATED_EVENT_IDS: 'related_event_ids',
  RELATED_RELATION_IDS: 'related_relation_ids',
  LEVEL: 'level',
  REVIEWED: 'reviewed',
  DONE: 'done',
  KNOWN_CONDITIONS: 'known_conditions'
} as const;

/** Column names for the relation table. */
export const RELATION_COLS = {
  ID: 'id',
  NAME: 'name',
  TRUST_LEVEL: 'trust_level',
  INTERACTION_LOG: 'interaction_log',
  RAW_MATERIAL_TEST: 'raw_material_test',
  FORBID_ANALYSIS: 'forbid_analysis',
  LEVEL: 'level',
  DELETED: 'deleted',
  CORRECTION: 'correction',
  CORRECTION_AT: 'correction_at',
  NOTES: 'notes'
} as const;

/** Column names for the prediction table. */
export const PREDICTION_COLS = {
  ID: 'id',
  TARGET: 'target',
  JUDGMENT: 'judgment',
  CONFIDENCE: 'confidence',
  REASON: 'reason',
  SETTLEMENT_DATE: 'settlement_date',
  STATUS: 'status',
  ACTUAL_RESULT: 'actual_result',
  HIT: 'hit',
  VERSION: 'version',
  ROOT_ID: 'root_id',
  LEVEL: 'level',
  OUTCOME: 'outcome',
  SCOPE: 'scope',
  FALSIFICATION: 'falsification',
  UNKNOWNS: 'unknowns',
  REVISION_REASON: 'revision_reason',
  INVALIDATED: 'invalidated',
  PRESERVED: 'preserved',
  REPOSITIONED: 'repositioned',
  EVIDENCE_LEVEL: 'evidence_level',
  MISSING: 'missing',
  EXPLANATORY_GAIN: 'explanatory_gain',
  CLAIM_SCOPE: 'claim_scope',
  DOWNGRADE_REASON: 'downgrade_reason',
  MODEL_ID: 'model_id',
  OCCURRED_AT: 'occurred_at',
  TYPE_LABEL: 'type_label',
  CREATED_AT: 'created_at'
} as const;

/** Column names for the anchor table. */
export const ANCHOR_COLS = {
  ID: 'id',
  TEXT: 'text',
  SOURCE: 'source',
  ORDER: 'sort_order',
  LEVEL: 'level',
  ROOT_ID: 'root_id',
  VERSION: 'version',
  STATUS: 'status',
  CONTEXT: 'context',
  REVISION_REASON: 'revision_reason',
  SYNTHETIC: 'synthetic',
  CREATED_AT: 'created_at'
} as const;

/** Column names for the status record table. */
export const STATUS_RECORD_COLS = {
  ID: 'id',
  DATE: 'date',
  SLEEP_HOURS: 'sleep_hours',
  EXERCISE_COUNT: 'exercise_count',
  ALERT_COUNT: 'alert_count',
  NOTE: 'note',
  BODY_SIGNALS: 'body_signals',
  FUNCTION_STATE: 'function_state',
  EMOTION: 'emotion',
  ENVIRONMENT: 'environment',
  CAPACITY: 'capacity',
  FUNCTION_GAIN: 'function_gain',
  COST_PAID: 'cost_paid',
  UNKNOWN_READINGS: 'unknown_readings',
  CORRECTED_AT: 'corrected_at',
  REVISIONS: 'revisions',
  LEVEL: 'level',
  DELETED: 'deleted',
  FUNCTION_SCORE: 'function_score',
  PLEASURE_SCORE: 'pleasure_score'
} as const;

/** Column names for the review result table. */
export const REVIEW_COLS = {
  ID: 'id',
  PERIOD: 'period',
  RANGE_LABEL: 'range_label',
  FACTS: 'facts',
  INTERPRETATION: 'interpretation',
  CONTRADICTION: 'contradiction',
  ACTION: 'next_action',
  ANCHOR_IDS: 'anchor_ids',
  PLAN_ID: 'plan_id',
  PLAN_NODE_ID: 'plan_node_id',
  LEVEL: 'level',
  PAYLOAD: 'payload',
  CREATED_AT: 'created_at'
} as const;

/** Column names for the plan goal table. */
export const PLAN_COLS = {
  ID: 'id',
  TITLE: 'title',
  GOAL: 'goal',
  PROJECT_ID: 'project_id',
  START_DATE: 'start_date',
  TARGET_DATE: 'target_date',
  STATUS: 'status',
  IS_PRIMARY: 'is_primary',
  LEVEL: 'level',
  PAUSE_REASON: 'pause_reason',
  RESUME_AT: 'resume_at',
  DEPTH: 'depth',
  TIME_BUDGET: 'time_budget',
  DONE_STANDARD: 'done_standard',
  IMPACT: 'impact',
  BENEFICIARY: 'beneficiary',
  COST_BEARER: 'cost_bearer',
  CREATED_AT: 'created_at'
} as const;

/** Column names for the optional plan project table. */
export const PLAN_PROJECT_COLS = {
  ID: 'id',
  PLAN_ID: 'plan_id',
  NAME: 'name',
  GOAL: 'goal',
  STATUS: 'status',
  SORT_ORDER: 'sort_order'
} as const;

/** Column names for the seven-day node table. */
export const PLAN_NODE_COLS = {
  ID: 'id',
  PLAN_ID: 'plan_id',
  PROJECT_ID: 'project_id',
  WEEK_INDEX: 'week_index',
  START_DATE: 'start_date',
  END_DATE: 'end_date',
  STATUS: 'status',
  REVIEW_ID: 'review_id'
} as const;

/** Column names for the checklist item table. */
export const PLAN_ITEM_COLS = {
  ID: 'id',
  NODE_ID: 'node_id',
  TEXT: 'text',
  DONE: 'done',
  CARRIED_FROM: 'carried_from',
  SORT_ORDER: 'sort_order',
  LEVEL: 'level',
  DISPOSITION: 'disposition',
  DISCARD_REASON: 'discard_reason'
} as const;

/** Column names for the request audit table. */
export const REQUEST_AUDIT_COLS = {
  ID: 'id',
  PROVIDER: 'provider',
  HOST: 'host',
  MATERIAL_IDS: 'material_ids',
  LEVELS: 'levels',
  CHARS: 'chars',
  CONFIRMED: 'confirmed',
  FELL_BACK: 'fell_back',
  REMOVED_COUNT: 'removed_count',
  CREATED_AT: 'created_at'
} as const;

/** Column names for the record link table. */
export const PLAN_LINK_COLS = {
  ID: 'id',
  PLAN_ID: 'plan_id',
  NODE_ID: 'node_id',
  MODULE: 'module',
  TARGET_ID: 'target_id',
  LABEL: 'label',
  CREATED_AT: 'created_at'
} as const;

/** Column names for the direction table. */
export const DIRECTION_COLS = {
  ID: 'id',
  TEXT: 'text',
  GOAL: 'goal',
  ANCHOR_ID: 'anchor_id',
  SOURCE_PLAN_ID: 'source_plan_id',
  LEVEL: 'level',
  CREATED_AT: 'created_at'
} as const;


/** Column names for the experience material table. */
export const MATERIAL_COLS = {
  ID: 'id',
  EVENT_ID: 'event_id',
  KIND: 'kind',
  FORM: 'form',
  TEXT: 'text',
  OBSERVED_AT: 'observed_at',
  SOURCE: 'source',
  SOURCE_STANCE: 'source_stance',
  INTERACTION_SOURCE: 'interaction_source',
  CLAIM_EVIDENCE: 'claim_evidence',
  SCENE_GROUP: 'scene_group',
  UNPRODUCTIVE: 'unproductive',
  REASON_TEXT: 'reason_text',
  REASON_ADDED_AT: 'reason_added_at',
  LEVEL: 'level',
  REVISION_OF: 'revision_of',
  DELETED: 'deleted',
  CREATED_AT: 'created_at'
} as const;

/** Column names for the evidence table. */
export const EVIDENCE_COLS = {
  ID: 'id',
  TARGET_TYPE: 'target_type',
  TARGET_ID: 'target_id',
  SOURCE_TYPE: 'source_type',
  FORM: 'form',
  NOTE: 'note',
  EFFECT: 'effect',
  LEVEL: 'level',
  ZONE: 'zone',
  CREATED_AT: 'created_at'
} as const;

/** Column names for the material snapshots a review cited. */
export const REVIEW_MATERIAL_COLS = {
  REVIEW_ID: 'review_id',
  MATERIAL_ID: 'material_id',
  KIND_SNAPSHOT: 'kind_snapshot',
  TEXT_SNAPSHOT: 'text_snapshot',
  SOURCE_SNAPSHOT: 'source_snapshot',
  LEVEL_SNAPSHOT: 'level_snapshot',
  ZONE: 'zone',
  CITED_AT: 'cited_at',
  SNAPSHOT_MISSING: 'snapshot_missing'
} as const;

/** Column names for the decisions a review cited. */
export const REVIEW_DECISION_COLS = {
  REVIEW_ID: 'review_id',
  DECISION_ID: 'decision_id',
  CREATED_AT: 'created_at'
} as const;

/** Column names for the main decision a review recorded. */
export const DECISION_RECORD_COLS = {
  ID: 'id',
  REVIEW_ID: 'review_id',
  TYPE: 'type',
  REASON: 'reason',
  ACTION: 'action',
  COMMITMENT: 'commitment',
  RELATION_ID: 'relation_id',
  PLAN_ITEM_ID: 'plan_item_id',
  OUTCOME: 'outcome',
  REVIEW_AT: 'review_at',
  LEVEL: 'level',
  DEPTH: 'depth',
  TIME_BUDGET: 'time_budget',
  PARTICIPATION_MODE: 'participation_mode',
  CREATED_AT: 'created_at'
} as const;

/** Column names for the cost table. */
export const COST_COLS = {
  ID: 'id',
  REVIEW_ID: 'review_id',
  JOINT_ID: 'joint_id',
  DIMENSION: 'dimension',
  TEXT: 'text',
  BEARABLE: 'bearable',
  MAGNITUDE: 'magnitude',
  BEARER: 'bearer',
  REVERSIBILITY: 'reversibility',
  CREATED_AT: 'created_at'
} as const;
