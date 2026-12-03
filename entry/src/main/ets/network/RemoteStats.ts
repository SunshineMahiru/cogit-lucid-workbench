/** Shapes returned by the remote analytics JSON. */

export interface StatsMonth {
  label: string;
  settled: number;
  hit: number;
  hitRate: number;
}

export interface StatsCalibration {
  bucket: string;
  predicted: number;
  actual: number;
  samples: number;
}

export interface StatsOutcome {
  hit: number;
  miss: number;
  void: number;
  superseded: number;
}

export interface StatsConfidence {
  bucket: string;
  count: number;
}

export interface StatsHorizon {
  label: string;
  hitRate: number;
  samples: number;
}

export interface StatsReading {
  date: string;
  sleep: number;
  exercise: number;
  alert: number;
}

export interface StatsSleepBucket {
  label: string;
  hitRate: number;
  samples: number;
}

export interface StatsInteraction {
  alias: string;
  count: number;
}

export interface StatsCoverage {
  date: string;
  recorded: boolean;
}

export interface StatsActivity {
  weekday: number;
  hour: number;
  count: number;
}

export interface StatsMonthDetail {
  month: string;
  calibration: StatsCalibration[];
  outcomes: StatsOutcome;
  confidence: StatsConfidence[];
  horizon: StatsHorizon[];
  readings: StatsReading[];
  sleepBuckets: StatsSleepBucket[];
  interactions: StatsInteraction[];
  coverage: StatsCoverage[];
  activity: StatsActivity[];
}

export interface RemoteStats {
  generatedAt: string;
  range: string;
  months: StatsMonth[];
  calibration: StatsCalibration[];
  outcomes: StatsOutcome;
  confidence: StatsConfidence[];
  horizon: StatsHorizon[];
  readings: StatsReading[];
  sleepBuckets: StatsSleepBucket[];
  interactions: StatsInteraction[];
  coverage: StatsCoverage[];
  activity: StatsActivity[];
  monthly: StatsMonthDetail[];
}

interface RemoteStatsPayload {
  generatedAt?: string;
  range?: string;
  months?: StatsMonth[];
  calibration?: StatsCalibration[];
  outcomes?: StatsOutcome;
  confidence?: StatsConfidence[];
  horizon?: StatsHorizon[];
  readings?: StatsReading[];
  sleepBuckets?: StatsSleepBucket[];
  interactions?: StatsInteraction[];
  coverage?: StatsCoverage[];
  activity?: StatsActivity[];
  monthly?: StatsMonthDetail[];
}

/** Field-by-field view of one JSON item; every field is optional because the input is untrusted. */
interface RawStatsMonth {
  label?: string;
  settled?: number;
  hit?: number;
  hitRate?: number;
}

interface RawStatsCalibration {
  bucket?: string;
  predicted?: number;
  actual?: number;
  samples?: number;
}

interface RawStatsOutcome {
  hit?: number;
  miss?: number;
  void?: number;
  superseded?: number;
}

interface RawStatsConfidence {
  bucket?: string;
  count?: number;
}

interface RawStatsHorizon {
  label?: string;
  hitRate?: number;
  samples?: number;
}

interface RawStatsReading {
  date?: string;
  sleep?: number;
  exercise?: number;
  alert?: number;
}

interface RawStatsSleepBucket {
  label?: string;
  hitRate?: number;
  samples?: number;
}

interface RawStatsInteraction {
  alias?: string;
  count?: number;
}

interface RawStatsCoverage {
  date?: string;
  recorded?: boolean;
}

interface RawStatsActivity {
  weekday?: number;
  hour?: number;
  count?: number;
}

interface RawStatsMonthDetail {
  month?: string;
  calibration?: Object[];
  outcomes?: RawStatsOutcome;
  confidence?: Object[];
  horizon?: Object[];
  readings?: Object[];
  sleepBuckets?: Object[];
  interactions?: Object[];
  coverage?: Object[];
  activity?: Object[];
}

function needArray(value: Object | undefined, name: string): void {
  if (!Array.isArray(value)) {
    throw new Error(`invalid stats payload: ${name}`);
  }
}

function needString(value: string | undefined, name: string): void {
  if (typeof value !== 'string') {
    throw new Error(`invalid stats payload: ${name}`);
  }
}

function needNumber(value: number | undefined, name: string): void {
  if (typeof value !== 'number' || !Number.isFinite(value)) {
    throw new Error(`invalid stats payload: ${name}`);
  }
}

function needBoolean(value: boolean | undefined, name: string): void {
  if (typeof value !== 'boolean') {
    throw new Error(`invalid stats payload: ${name}`);
  }
}

function needRecord(value: Object, name: string): void {
  if (typeof value !== 'object' || value === null) {
    throw new Error(`invalid stats payload: ${name}`);
  }
}

function checkMonths(list: Object[], name: string): void {
  for (let index = 0; index < list.length; index += 1) {
    needRecord(list[index], `${name}[${index}]`);
    const raw = list[index] as RawStatsMonth;
    needString(raw.label, `${name}[${index}].label`);
    needNumber(raw.settled, `${name}[${index}].settled`);
    needNumber(raw.hit, `${name}[${index}].hit`);
    needNumber(raw.hitRate, `${name}[${index}].hitRate`);
  }
}

function checkCalibration(list: Object[], name: string): void {
  for (let index = 0; index < list.length; index += 1) {
    needRecord(list[index], `${name}[${index}]`);
    const raw = list[index] as RawStatsCalibration;
    needString(raw.bucket, `${name}[${index}].bucket`);
    needNumber(raw.predicted, `${name}[${index}].predicted`);
    needNumber(raw.actual, `${name}[${index}].actual`);
    needNumber(raw.samples, `${name}[${index}].samples`);
  }
}

function checkConfidence(list: Object[], name: string): void {
  for (let index = 0; index < list.length; index += 1) {
    needRecord(list[index], `${name}[${index}]`);
    const raw = list[index] as RawStatsConfidence;
    needString(raw.bucket, `${name}[${index}].bucket`);
    needNumber(raw.count, `${name}[${index}].count`);
  }
}

function checkHorizon(list: Object[], name: string): void {
  for (let index = 0; index < list.length; index += 1) {
    needRecord(list[index], `${name}[${index}]`);
    const raw = list[index] as RawStatsHorizon;
    needString(raw.label, `${name}[${index}].label`);
    needNumber(raw.hitRate, `${name}[${index}].hitRate`);
    needNumber(raw.samples, `${name}[${index}].samples`);
  }
}

function checkReadings(list: Object[], name: string): void {
  for (let index = 0; index < list.length; index += 1) {
    needRecord(list[index], `${name}[${index}]`);
    const raw = list[index] as RawStatsReading;
    needString(raw.date, `${name}[${index}].date`);
    needNumber(raw.sleep, `${name}[${index}].sleep`);
    needNumber(raw.exercise, `${name}[${index}].exercise`);
    needNumber(raw.alert, `${name}[${index}].alert`);
  }
}

function checkSleepBuckets(list: Object[], name: string): void {
  for (let index = 0; index < list.length; index += 1) {
    needRecord(list[index], `${name}[${index}]`);
    const raw = list[index] as RawStatsSleepBucket;
    needString(raw.label, `${name}[${index}].label`);
    needNumber(raw.hitRate, `${name}[${index}].hitRate`);
    needNumber(raw.samples, `${name}[${index}].samples`);
  }
}

function checkInteractions(list: Object[], name: string): void {
  for (let index = 0; index < list.length; index += 1) {
    needRecord(list[index], `${name}[${index}]`);
    const raw = list[index] as RawStatsInteraction;
    needString(raw.alias, `${name}[${index}].alias`);
    needNumber(raw.count, `${name}[${index}].count`);
  }
}

function checkCoverage(list: Object[], name: string): void {
  for (let index = 0; index < list.length; index += 1) {
    needRecord(list[index], `${name}[${index}]`);
    const raw = list[index] as RawStatsCoverage;
    needString(raw.date, `${name}[${index}].date`);
    needBoolean(raw.recorded, `${name}[${index}].recorded`);
  }
}

function checkActivity(list: Object[], name: string): void {
  for (let index = 0; index < list.length; index += 1) {
    needRecord(list[index], `${name}[${index}]`);
    const raw = list[index] as RawStatsActivity;
    needNumber(raw.weekday, `${name}[${index}].weekday`);
    needNumber(raw.hour, `${name}[${index}].hour`);
    needNumber(raw.count, `${name}[${index}].count`);
  }
}

function checkOutcomes(value: RawStatsOutcome | undefined, name: string): void {
  if (value === undefined) {
    throw new Error(`invalid stats payload: ${name}`);
  }
  needNumber(value.hit, `${name}.hit`);
  needNumber(value.miss, `${name}.miss`);
  needNumber(value.void, `${name}.void`);
  needNumber(value.superseded, `${name}.superseded`);
}

function checkMonthly(list: Object[], name: string): void {
  for (let index = 0; index < list.length; index += 1) {
    needRecord(list[index], `${name}[${index}]`);
    const raw = list[index] as RawStatsMonthDetail;
    needString(raw.month, `${name}[${index}].month`);
    needArray(raw.calibration, `${name}[${index}].calibration`);
    needArray(raw.confidence, `${name}[${index}].confidence`);
    needArray(raw.horizon, `${name}[${index}].horizon`);
    needArray(raw.readings, `${name}[${index}].readings`);
    needArray(raw.sleepBuckets, `${name}[${index}].sleepBuckets`);
    needArray(raw.interactions, `${name}[${index}].interactions`);
    needArray(raw.coverage, `${name}[${index}].coverage`);
    needArray(raw.activity, `${name}[${index}].activity`);
    checkCalibration(raw.calibration as Object[], `${name}[${index}].calibration`);
    checkOutcomes(raw.outcomes, `${name}[${index}].outcomes`);
    checkConfidence(raw.confidence as Object[], `${name}[${index}].confidence`);
    checkHorizon(raw.horizon as Object[], `${name}[${index}].horizon`);
    checkReadings(raw.readings as Object[], `${name}[${index}].readings`);
    checkSleepBuckets(raw.sleepBuckets as Object[], `${name}[${index}].sleepBuckets`);
    checkInteractions(raw.interactions as Object[], `${name}[${index}].interactions`);
    checkCoverage(raw.coverage as Object[], `${name}[${index}].coverage`);
    checkActivity(raw.activity as Object[], `${name}[${index}].activity`);
  }
}

/** Parses the remote payload; empty arrays are valid, missing sections are not. */
export function parseRemoteStats(body: string): RemoteStats {
  const payload = JSON.parse(body) as RemoteStatsPayload;
  needArray(payload.months, 'months');
  needArray(payload.calibration, 'calibration');
  needArray(payload.confidence, 'confidence');
  needArray(payload.horizon, 'horizon');
  needArray(payload.readings, 'readings');
  needArray(payload.sleepBuckets, 'sleepBuckets');
  needArray(payload.interactions, 'interactions');
  needArray(payload.coverage, 'coverage');
  needArray(payload.activity, 'activity');
  needArray(payload.monthly, 'monthly');
  checkOutcomes(payload.outcomes, 'outcomes');
  checkMonths(payload.months as Object[], 'months');
  checkCalibration(payload.calibration as Object[], 'calibration');
  checkConfidence(payload.confidence as Object[], 'confidence');
  checkHorizon(payload.horizon as Object[], 'horizon');
  checkReadings(payload.readings as Object[], 'readings');
  checkSleepBuckets(payload.sleepBuckets as Object[], 'sleepBuckets');
  checkInteractions(payload.interactions as Object[], 'interactions');
  checkCoverage(payload.coverage as Object[], 'coverage');
  checkActivity(payload.activity as Object[], 'activity');
  checkMonthly(payload.monthly as Object[], 'monthly');
  return {
    generatedAt: typeof payload.generatedAt === 'string' ? payload.generatedAt : '',
    range: typeof payload.range === 'string' ? payload.range : '',
    months: payload.months as StatsMonth[],
    calibration: payload.calibration as StatsCalibration[],
    outcomes: payload.outcomes as StatsOutcome,
    confidence: payload.confidence as StatsConfidence[],
    horizon: payload.horizon as StatsHorizon[],
    readings: payload.readings as StatsReading[],
    sleepBuckets: payload.sleepBuckets as StatsSleepBucket[],
    interactions: payload.interactions as StatsInteraction[],
    coverage: payload.coverage as StatsCoverage[],
    activity: payload.activity as StatsActivity[],
    monthly: payload.monthly as StatsMonthDetail[]
  };
}
