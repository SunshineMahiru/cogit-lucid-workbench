import { ScaleView } from '../../model/ScaleView';

export interface ScaleThresholds {
  /** Days of scenes counted into the coverage. */
  windowDays: number;
  /** Scenes needed before the notice may appear at all. */
  minScenes: number;
  /** Below this share the notice appears. */
  lowRatio: number;
}

/** Synthetic defaults shipped in the repo; the author's own values live in local settings. */
export function defaultScaleThresholds(): ScaleThresholds {
  return { windowDays: 30, minScenes: 5, lowRatio: 0.3 };
}

export interface ScaleCoverage {
  scenes: number;
  /** Scenes written at two or more scales inside the window. */
  multiScaleScenes: number;
  /** Null when there is no scene in the window; an absent share is never zero. */
  ratio: number | null;
  notice: string;
  cannotSay: string[];
}

/**
 * How often the same experience was looked at from more than one scale. It is the
 * observable form of a capability, so it reports a share and one line, never a score.
 */
export function scaleCoverage(views: ScaleView[], sceneIds: string[], now: number,
  thresholds: ScaleThresholds = defaultScaleThresholds()): ScaleCoverage {
  const since = now - thresholds.windowDays * 86400000;
  const counted: string[] = [];
  const scalesByScene: Map<string, Set<string>> = new Map<string, Set<string>>();
  for (const id of sceneIds) {
    counted.push(id);
    scalesByScene.set(id, new Set<string>());
  }
  for (const view of views) {
    if (view.text.trim().length === 0 || view.writtenAt < since) {
      continue;
    }
    const scales = scalesByScene.get(view.sceneId);
    if (scales !== undefined) {
      scales.add(view.scale);
    }
  }
  let multi = 0;
  scalesByScene.forEach((scales: Set<string>) => {
    if (scales.size >= 2) {
      multi += 1;
    }
  });
  const ratio = counted.length === 0 ? null : multi / counted.length;
  const low = ratio !== null && counted.length >= thresholds.minScenes && ratio < thresholds.lowRatio;
  return {
    scenes: counted.length,
    multiScaleScenes: multi,
    ratio: ratio,
    notice: low ? '同一段经验只在个体尺度上被看过。' : '',
    cannotSay: [
      '这是能力的可观测形式，不评分、不排名',
      '空缺的尺度允许存在，不按缺失计为退步'
    ]
  };
}