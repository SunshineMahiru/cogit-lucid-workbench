import { RelationAbstraction } from '../../model/RelationAbstraction';

export interface AbstractionVerdict {
  accepted: boolean;
  reason: string;
}

/**
 * Two scenes are the minimum for a repeat to be visible at all. The sentence must be
 * written by the author: the app never proposes one from the scene text.
 */
export function checkAbstraction(abstraction: RelationAbstraction): AbstractionVerdict {
  const unique: string[] = [];
  for (const id of abstraction.sceneIds) {
    if (id.length > 0 && !unique.includes(id)) {
      unique.push(id);
    }
  }
  if (unique.length < 2) {
    return { accepted: false, reason: '至少并置两条不同的现场，重复才看得见。' };
  }
  if (abstraction.statement.trim().length === 0) {
    return { accepted: false, reason: '写下重复出现的那句关系；应用不替你抽取。' };
  }
  if (abstraction.modelId.trim().length === 0) {
    return { accepted: false, reason: '选一个模型，这句关系才有变量清单可进。' };
  }
  return { accepted: true, reason: '' };
}

export const ABSTRACTION_CANNOT_SAY: string[] = [
  '应用只做并置与提示，不从现场正文自动抽取关系',
  '候选句不自动成立，仍要被判断检验或被规定性否定重定位',
  '表面相似不等于同一条关系'
];