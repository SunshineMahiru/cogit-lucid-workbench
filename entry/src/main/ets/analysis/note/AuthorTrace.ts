import { ExperienceMaterial } from '../../model/ExperienceMaterial';
import { SecurityLevel } from '../../model/SecurityLevel';

/**
 * Whether a material is the author's own to bring back. Sealed and deleted rows never are,
 * and neither is anything the other person said: those words belong to them.
 */
export function isAuthorTrace(item: ExperienceMaterial): boolean {
  if (item.deleted === true || item.level === SecurityLevel.SEALED) {
    return false;
  }
  return item.interactionSource !== 'stated';
}

export const AUTHOR_TRACE_CANNOT_SAY: string[] = [
  '对方自述不进入本人的痕迹抽取，那是别人的话',
  '封存与已删除的内容不进入抽取'
];