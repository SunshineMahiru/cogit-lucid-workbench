import { RunBreadth, RunDepth, RunPrecision, Situation } from './Run';
import { SecurityLevel } from './SecurityLevel';

/** Which of the three openings a template starts from. */
export type RunEntry = 'scene' | 'claim' | 'act';

/** The trace opening starts from a scene, the finality opening from a decision to make, the check opening from a claim that came due. */
export const RUN_ENTRIES: RunEntry[] = ['scene', 'act', 'claim'];
export const RUN_ENTRY_LABELS: string[] = ['溯源', '终局', '检验'];

/**
 * A run the author arranged themselves. The three openings are presets, not a mould:
 * the steps, their order, the budget and whether the timer shows are all theirs to set.
 */
export interface RunTemplate {
  id: string;
  name: string;
  entry: RunEntry;
  /** Step indices in the order the author wants to walk them. */
  steps: number[];
  situation: Situation;
  depth: RunDepth;
  breadth: RunBreadth;
  precision: RunPrecision;
  budgetSeconds: number;
  showTimer: boolean;
  /** Manual order; never sorted by how often a template was used. */
  sortOrder: number;
  level: SecurityLevel;
  createdAt: number;
}

export function createTemplate(name: string, now: number): RunTemplate {
  return {
    id: `tpl_${now}`,
    name: name.trim(),
    entry: 'scene',
    steps: [0],
    situation: 'task',
    depth: 'surface',
    breadth: 'local',
    precision: 'estimate',
    budgetSeconds: 120,
    showTimer: true,
    sortOrder: 0,
    level: SecurityLevel.LOCAL_ONLY,
    createdAt: now
  };
}

export function runEntryLabel(value: RunEntry): string {
  const index = RUN_ENTRIES.indexOf(value);
  return index < 0 ? RUN_ENTRY_LABELS[0] : RUN_ENTRY_LABELS[index];
}

export function toRunEntry(value: string): RunEntry {
  const index = RUN_ENTRIES.indexOf(value as RunEntry);
  return index < 0 ? 'scene' : RUN_ENTRIES[index];
}

/** A template with no steps still runs: writing the scene alone is a complete run. */
export function templateSummary(template: RunTemplate): string {
  const steps = template.steps.length === 0 ? '只有现场' : `${template.steps.length} 步`;
  const timer = template.showTimer ? '显示计时' : '不显示计时';
  const budget = template.budgetSeconds <= 0 ? '无预算' : `${Math.round(template.budgetSeconds / 60)} 分钟`;
  return `${runEntryLabel(template.entry)} · ${steps} · ${budget} · ${timer}`;
}