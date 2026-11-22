import { AnalysisResult } from '../types';

/** One confidence band: mean stated probability, observed rate, and how many rows sit in it. */
export interface CalibrationBin {
  label: string;
  predicted: number;
  actual: number;
  samples: number;
}

export interface Decomposition {
  /** Base rate spread; nothing a forecaster does changes it. */
  uncertainty: number;
  /** How far stated probabilities sit from observed rates; lower is better. */
  reliability: number;
  /** How far bands separate from the base rate; higher is better. */
  resolution: number;
  brier: number;
  total: number;
}

export interface Interval {
  center: number;
  half: number;
  low: number;
  high: number;
}

/**
 * Splits the Brier score the way Murphy does, so overconfidence and lack of
 * discrimination can be told apart. One number cannot separate them.
 */
export function decompose(bins: CalibrationBin[], now: number): AnalysisResult<Decomposition> {
  const usable = bins.filter((bin: CalibrationBin): boolean => bin.samples > 0);
  let total = 0;
  let weightedActual = 0;
  for (const bin of usable) {
    total += bin.samples;
    weightedActual += bin.samples * bin.actual;
  }
  const excludeReasons: string[] = [];
  const excluded = bins.length - usable.length;
  if (excluded > 0) {
    excludeReasons.push(`${excluded} 个档没有样本`);
  }
  if (total === 0) {
    const zero: Decomposition = {
      uncertainty: 0, reliability: 0, resolution: 0, brier: 0, total: 0
    };
    return {
      value: zero,
      samples: 0,
      excluded: excluded,
      excludeReasons: excludeReasons,
      basis: [],
      cannotSay: ['没有可判断样本，分解无从谈起', '分解描述概率与结果的匹配，不衡量人的能力'],
      computedAt: now
    };
  }
  const baseRate = weightedActual / total;
  let reliability = 0;
  let resolution = 0;
  for (const bin of usable) {
    const weight = bin.samples / total;
    reliability += weight * Math.pow(bin.predicted - bin.actual, 2);
    resolution += weight * Math.pow(bin.actual - baseRate, 2);
  }
  const uncertainty = baseRate * (1 - baseRate);
  const value: Decomposition = {
    uncertainty: uncertainty,
    reliability: reliability,
    resolution: resolution,
    brier: reliability - resolution + uncertainty,
    total: total
  };
  return {
    value: value,
    samples: total,
    excluded: excluded,
    excludeReasons: excludeReasons,
    basis: usable.map((bin: CalibrationBin): string => `${bin.label} n=${bin.samples}`),
    cannotSay: [
      '分解描述概率与结果的匹配程度，不衡量人的能力',
      '不同主题的样本不能合并成一个总能力分',
      '档内样本很少时，可靠性与分辨率都不稳定'
    ],
    computedAt: now
  };
}

/** Wilson score interval, so a small sample never reads as a precise rate. */
export function wilsonInterval(hits: number, total: number, z: number = 1.96): Interval {
  if (total <= 0) {
    return { center: 0, half: 0, low: 0, high: 0 };
  }
  const rate = hits / total;
  const squared = z * z;
  const denominator = 1 + squared / total;
  const center = (rate + squared / (2 * total)) / denominator;
  const half = z * Math.sqrt(rate * (1 - rate) / total + squared / (4 * total * total)) / denominator;
  return {
    center: center,
    half: half,
    low: Math.max(0, center - half),
    high: Math.min(1, center + half)
  };
}

/**
 * Share of the window a judgment was actually held for. It separates a judgment kept
 * the whole time from one corrected at the last moment.
 */
export function coverageWeight(heldSeconds: number, windowSeconds: number): number {
  if (windowSeconds <= 0) {
    return 0;
  }
  return Math.min(1, Math.max(0, heldSeconds / windowSeconds));
}

/** Rate with its interval, written the way the dashboard shows it. */
export function rateWithInterval(hits: number, total: number): string {
  if (total <= 0) {
    return '—（无样本）';
  }
  const interval = wilsonInterval(hits, total);
  const percent = Math.round(hits / total * 100);
  const low = Math.round(interval.low * 100);
  const high = Math.round(interval.high * 100);
  return `${percent}%（区间 ${low}%–${high}%，n=${total}）`;
}