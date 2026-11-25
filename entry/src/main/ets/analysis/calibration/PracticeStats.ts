import { ScatterBucket } from '../../components/charts/ChartModels';
import { exerciseOptions } from '../../network/CalibrationExercises';

/**
 * One recorded practice answer. The aggregation below reads only these attempts;
 * real judgement statistics never receive them.
 */
export interface PracticeAttempt {
  id: string;
  choice: number;
  outcome: number;
}

/** Aggregates practice attempts by the chosen probability; the actual rate is the bucket mean. */
export function practiceBuckets(attempts: PracticeAttempt[]): ScatterBucket[] {
  const buckets: ScatterBucket[] = [];
  for (const level of exerciseOptions()) {
    const outcomes: number[] = [];
    for (const attempt of attempts) {
      if (attempt.choice === level) {
        outcomes.push(attempt.outcome);
      }
    }
    if (outcomes.length === 0) {
      continue;
    }
    let sum = 0;
    for (const outcome of outcomes) {
      sum += outcome;
    }
    const actual = sum / outcomes.length;
    const bucket: ScatterBucket = {
      label: `${level}`,
      predicted: level,
      actual: actual,
      samples: outcomes.length
    };
    buckets.push(bucket);
  }
  return buckets;
}

/** Standing caveat attached wherever practice results are shown. */
export function practiceCannotSay(): string {
  return '练习作答只说明本次练习；练习散点不计入真实判断命中率。';
}

/** Block-level notice: the exercises are synthetic and never enter real statistics. */
export function practiceNotice(): string {
  return '合成练习 · 不计入真实判断命中率';
}

/** Fixed labels of the practice block; none of them may carry score, rank or streak wording. */
export function practiceLabels(): string[] {
  return ['校准练习', '选一个概率', '揭示结果', '再答一次', '清空练习', '练习还没有载入'];
}