import { isHexColor } from './Contrast';

/**
 * Stored colour of the former brand picker. The render path now always uses the official brand
 * token; this state is kept so the picker's storage and services still work.
 */
let brandColor: string = '';

export function setBrandColor(hex: string): void {
  brandColor = isHexColor(hex) ? hex.trim().toUpperCase() : '';
}

export function currentBrandColor(): string {
  return brandColor;
}