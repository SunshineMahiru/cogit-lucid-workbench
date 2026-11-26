import { ExperienceMaterial } from '../model/ExperienceMaterial';

/** Materials of one track, in the order they were written. */
export function materialsOfKind(materials: ExperienceMaterial[] | undefined,
  kind: string): ExperienceMaterial[] {
  if (materials === undefined) {
    return [];
  }
  return materials.filter((item: ExperienceMaterial): boolean => (item.kind as string) === kind);
}

/** The one label every screen uses for a track. */
export function trackLabel(kind: string): string {
  if (kind === 'scene') {
    return '事实';
  }
  if (kind === 'feeling') {
    return '感受';
  }
  if (kind === 'body') {
    return '身体';
  }
  return '既有行动';
}
