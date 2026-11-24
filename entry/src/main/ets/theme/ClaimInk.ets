import { AppTheme, FONT_WEIGHT, LINE_HEIGHT } from './AppTheme';
import { ClaimFontToken, ClaimInkToken, claimInkSpec } from './ClaimInkSpec';

export { claimNodeId, needsDowngradeReason, meterFillKey, claimInkSpec } from './ClaimInkSpec';

/** A claim's text style resolved against the live palette. */
export interface ClaimInkStyle {
  nodeId: string;
  labelNodeId: string;
  reasonNodeId: string;
  scaleNodeId: string;
  label: string;
  fontSize: Resource;
  fontWeight: FontWeight;
  lineHeight: number;
  color: ResourceColor;
}

function fontOf(token: ClaimFontToken): Resource {
  if (token === 'title') {
    return AppTheme.font.title;
  }
  if (token === 'subtitle') {
    return AppTheme.font.subtitle;
  }
  return AppTheme.font.body;
}

function weightOf(token: ClaimFontToken): FontWeight {
  if (token === 'title') {
    return FONT_WEIGHT.title;
  }
  if (token === 'subtitle') {
    return FONT_WEIGHT.subtitle;
  }
  return FONT_WEIGHT.body;
}

function lineHeightOf(token: ClaimFontToken): number {
  if (token === 'title') {
    return LINE_HEIGHT.title;
  }
  if (token === 'subtitle') {
    return LINE_HEIGHT.subtitle;
  }
  return LINE_HEIGHT.body;
}

function inkOf(token: ClaimInkToken): string {
  if (token === 'ink') {
    return AppTheme.color.ink;
  }
  if (token === 'inkQuiet') {
    return AppTheme.color.inkQuiet;
  }
  return AppTheme.color.inkFaint;
}

/**
 * The three levels of a claim, in the ink they earned. Size, weight and colour move with
 * the cap; nothing here reads the brand colour. This lives in ArkTS because it resolves
 * the runtime palette; the pure token decisions stay in ClaimInkSpec.ts.
 */
export function claimInk(strength: number): ClaimInkStyle {
  const spec = claimInkSpec(strength);
  return {
    nodeId: spec.nodeId,
    labelNodeId: spec.labelNodeId,
    reasonNodeId: spec.reasonNodeId,
    scaleNodeId: spec.scaleNodeId,
    label: spec.label,
    fontSize: fontOf(spec.fontToken),
    fontWeight: weightOf(spec.fontToken),
    lineHeight: lineHeightOf(spec.fontToken),
    color: inkOf(spec.inkToken)
  };
}
