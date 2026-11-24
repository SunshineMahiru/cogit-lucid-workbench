/**
 * Ink states how much evidence a claim carries; brand states what the author can do now.
 * The three levels differ in size, weight and ink, never in brand colour. These values are
 * resolved by the theme at runtime; the pure module only decides which token each level uses.
 */
import { STRENGTH_FULL, STRENGTH_LIMITED } from '../analysis/evidence/StrengthMatrix';

/** Token names a claim level resolves to, kept apart from the runtime palette. */
export type ClaimFontToken = 'title' | 'subtitle' | 'body';
export type ClaimInkToken = 'ink' | 'inkQuiet' | 'inkFaint';

export interface ClaimInkSpec {
  nodeId: string;
  labelNodeId: string;
  reasonNodeId: string;
  scaleNodeId: string;
  label: string;
  fontToken: ClaimFontToken;
  fontWeight: 'Bold' | 'Medium' | 'Regular';
  inkToken: ClaimInkToken;
}

/** The node carrying a claim's text changes its suffix with the cap, never two at once. */
export function claimNodeId(strength: number): string {
  if (strength >= STRENGTH_FULL) {
    return 'review.evidence.claim.settled';
  }
  if (strength >= STRENGTH_LIMITED) {
    return 'review.evidence.claim.held';
  }
  return 'review.evidence.claim.lead';
}

/** Below full strength the author writes why the evidence cannot carry more. */
export function needsDowngradeReason(strength: number): boolean {
  return strength < STRENGTH_FULL;
}

/** Meter segments are ink, never brand: reached cells fill, the rest stay hairlines. */
export function meterFillKey(step: number, cap: number): 'ink' | 'hairline' {
  return step <= cap ? 'ink' : 'hairline';
}

/** Which tokens one claim level resolves to. */
export function claimInkSpec(strength: number): ClaimInkSpec {
  const node = claimNodeId(strength);
  if (strength >= STRENGTH_FULL) {
    return {
      nodeId: node, labelNodeId: `${node}.label`, reasonNodeId: `${node}.reason`,
      scaleNodeId: `${node}.scale`, label: '已结论',
      fontToken: 'title', fontWeight: 'Bold', inkToken: 'ink'
    };
  }
  if (strength >= STRENGTH_LIMITED) {
    return {
      nodeId: node, labelNodeId: `${node}.label`, reasonNodeId: `${node}.reason`,
      scaleNodeId: `${node}.scale`, label: '有支持，未结论',
      fontToken: 'subtitle', fontWeight: 'Medium', inkToken: 'inkQuiet'
    };
  }
  return {
    nodeId: node, labelNodeId: `${node}.label`, reasonNodeId: `${node}.reason`,
    scaleNodeId: `${node}.scale`, label: '线索',
    fontToken: 'body', fontWeight: 'Regular', inkToken: 'inkFaint'
  };
}

/** Mix ratios of the ink shades against the resolved page colour, from the frozen token plan. */
export const INK_QUIET_RATIO = 0.19;
export const INK_FAINT_RATIO = 0.37;
export const HATCH_RATIO = 0.60;
/** How far the strain colour is washed toward the sheet to fill the scissor gap. */
export const STRAIN_WASH_RATIO = 0.88;
export const LIGHT_INK = '#10233A';
export const DARK_INK = '#E8EAED';
export const LIGHT_STRAIN = '#A6412B';
export const DARK_STRAIN = '#E08A6E';
