import { LexiconExportEntry } from '../LexiconExport';

/** Renders the private-concepts section; empty when the author renamed nothing. */
export function renderLexiconSection(entries: LexiconExportEntry[]): string {
  if (entries.length === 0) {
    return '';
  }
  const lines: string[] = ['## 私人概念', ''];
  for (const entry of entries) {
    lines.push(`- ${entry.fallback} → ${entry.own}（私人概念）`);
  }
  return lines.join('\n');
}