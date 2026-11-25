/**
 * What the monitor still shows at each strength. The level is a rendering decision, never a
 * stored number: lowering it removes nodes from the tree. Three things survive every level —
 * the body alert, the gate due line and the recovery condition — and so does every text label.
 */
export interface RenderDensity {
  scissors: boolean;
  scissorsEntry: boolean;
  bearing: boolean;
  bearingEntry: boolean;
  calibrationChart: boolean;
  traceCount: boolean;
  costCount: boolean;
  bearingCount: boolean;
  heldReason: boolean;
  heldScale: boolean;
  claimLabel: boolean;
  bodyAlert: boolean;
  gateDue: boolean;
  /** A reached letter is a time veto, so the line survives every level. */
  inscriptionDue: boolean;
  monitorRecover: boolean;
  noReasonEntry: boolean;
}

const FULL: RenderDensity = {
  scissors: true, scissorsEntry: false, bearing: true, bearingEntry: false, calibrationChart: true,
  traceCount: true, costCount: true, bearingCount: true,
  heldReason: true, heldScale: true, claimLabel: true,
  bodyAlert: true, gateDue: true, inscriptionDue: true, monitorRecover: true, noReasonEntry: true
};

const REDUCED: RenderDensity = {
  scissors: false, scissorsEntry: true, bearing: false, bearingEntry: true, calibrationChart: false,
  traceCount: false, costCount: false, bearingCount: false,
  heldReason: true, heldScale: true, claimLabel: true,
  bodyAlert: true, gateDue: true, inscriptionDue: true, monitorRecover: true, noReasonEntry: true
};

const SILENT: RenderDensity = {
  scissors: false, scissorsEntry: false, bearing: false, bearingEntry: false, calibrationChart: false,
  traceCount: false, costCount: false, bearingCount: false,
  heldReason: false, heldScale: false, claimLabel: true,
  bodyAlert: true, gateDue: true, inscriptionDue: true, monitorRecover: true, noReasonEntry: true
};

/** Which blocks render at this level; no-reason mode hides every count on top of the level. */
export function renderDensity(level: string, noReasonMode: boolean): RenderDensity {
  const base = level === 'silent' ? SILENT : (level === 'reduced' ? REDUCED : FULL);
  if (!noReasonMode || !base.traceCount) {
    return base;
  }
  return {
    scissors: base.scissors, scissorsEntry: base.scissorsEntry, bearing: base.bearing,
    bearingEntry: base.bearingEntry, calibrationChart: base.calibrationChart,
    traceCount: false, costCount: false, bearingCount: false,
    heldReason: base.heldReason, heldScale: base.heldScale, claimLabel: base.claimLabel,
    bodyAlert: base.bodyAlert, gateDue: base.gateDue, inscriptionDue: base.inscriptionDue,
    monitorRecover: base.monitorRecover, noReasonEntry: base.noReasonEntry
  };
}

/** How many prompts may follow a save: three at full, one when reduced, none when silent or without reasons. */
export function promptCap(level: string, noReasonMode: boolean): number {
  if (noReasonMode || level === 'silent') {
    return 0;
  }
  return level === 'reduced' ? 1 : 3;
}

/** Type role of a held claim's text; only the silent level steps it down to the body size. */
export function heldFontKey(level: string): string {
  return level === 'silent' ? 'body' : 'subtitle';
}
