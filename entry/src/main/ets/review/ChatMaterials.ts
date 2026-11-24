import { ExperienceMaterial } from '../model/ExperienceMaterial';
import { ChatContextItem } from '../security/ChatContext';

/** Maps a picked material onto one chat context item; a stated line reads as the other person's voice. */
export function chatItemOfMaterial(material: ExperienceMaterial): ChatContextItem {
  return {
    id: material.id,
    kind: material.interactionSource === 'stated' ? 'voice' : 'material',
    text: material.text,
    level: material.level
  };
}

/** Appends picked materials to the entry items; one kind and id appears once, entry first. */
export function mergePickedMaterials(entry: ChatContextItem[], picked: ExperienceMaterial[]): ChatContextItem[] {
  const merged: ChatContextItem[] = entry.slice();
  const seen: string[] = entry.map((item: ChatContextItem): string => `${item.kind}:${item.id}`);
  for (const material of picked) {
    const item = chatItemOfMaterial(material);
    const key = `${item.kind}:${item.id}`;
    if (!seen.includes(key)) {
      seen.push(key);
      merged.push(item);
    }
  }
  return merged;
}