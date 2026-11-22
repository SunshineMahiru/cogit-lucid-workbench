import { isHexColor } from './Contrast';

/** The colour the author picked; empty keeps the built-in palette. */
let brandColor: string = '';

export function setBrandColor(hex: string): void {
  brandColor = isHexColor(hex) ? hex.trim().toUpperCase() : '';
}

export function currentBrandColor(): string {
  return brandColor;
}