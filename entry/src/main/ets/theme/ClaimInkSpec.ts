/**
 * Ink states how much evidence a claim carries; brand states what the author can do now.
 * The three levels differ in size, weight and ink, never in brand colour. The theme resolves
 * the live values from the official text tiers and warning colour; the hex constants below are
 * their light and dark fallbacks, used only by the pure contrast rules.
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
export const HATCH_RATIO = 0.88;
/** How far the strain colour is washed toward the sheet to fill the scissor gap. */
export const STRAIN_WASH_RATIO = 0.88;
/** Light fallback of `sys.color.font_primary`, the strongest claim ink. */
export const LIGHT_INK = '#191919';
/** Dark fallback of `sys.color.font_primary`. */
export const DARK_INK = '#E5FFFFFF';
/** Light fallback of `sys.color.font_secondary`, the held claim ink. */
export const LIGHT_INK_QUIET = '#666666';
/** Dark fallback of `sys.color.font_secondary`. */
export const DARK_INK_QUIET = '#99FFFFFF';
/** Light fallback of `sys.color.font_tertiary`, the lead claim ink. */
export const LIGHT_INK_FAINT = '#999999';
/** Dark fallback of `sys.color.font_tertiary`. */
export const DARK_INK_FAINT = '#66FFFFFF';
/** Light fallback of `sys.color.warning`, the strain colour of the scissor gap. */
export const LIGHT_STRAIN = '#E84026';
/** Dark fallback of `sys.color.warning`. */
export const DARK_STRAIN = '#D94838';
