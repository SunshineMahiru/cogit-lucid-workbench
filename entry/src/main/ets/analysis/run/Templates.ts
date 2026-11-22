import { RunTemplate } from '../../model/RunTemplate';

export interface TemplateVerdict {
  accepted: boolean;
  reason: string;
}

/** A template needs a name the author gave it; nothing else is imposed. */
export function checkTemplate(template: RunTemplate): TemplateVerdict {
  if (template.name.trim().length === 0) {
    return { accepted: false, reason: '给这套走法起个名字。' };
  }
  if (template.budgetSeconds < 0) {
    return { accepted: false, reason: '预算不能是负数；不想限时就填 0。' };
  }
  return { accepted: true, reason: '' };
}

/**
 * The author's own order. Usage counts are never read here: recommending a template or
 * ranking it by how often it was opened would put the app back in the position of legislating.
 */
export function orderTemplates(templates: RunTemplate[]): RunTemplate[] {
  return templates.slice().sort((left: RunTemplate, right: RunTemplate): number => {
    if (left.sortOrder !== right.sortOrder) {
      return left.sortOrder - right.sortOrder;
    }
    return left.createdAt - right.createdAt;
  });
}

/** Moving one template up or down swaps its order with its neighbour; inputs are untouched. */
export function moveTemplate(templates: RunTemplate[], id: string, delta: number): RunTemplate[] {
  const ordered = orderTemplates(templates);
  const index = ordered.findIndex((item: RunTemplate): boolean => item.id === id);
  const target = index + delta;
  const moved = ordered.map((item: RunTemplate, position: number): RunTemplate => {
    const copy: RunTemplate = Object.assign({}, item) as RunTemplate;
    copy.sortOrder = position;
    return copy;
  });
  if (index < 0 || target < 0 || target >= moved.length) {
    return moved;
  }
  const swap = moved[target];
  moved[target] = moved[index];
  moved[index] = swap;
  return moved.map((item: RunTemplate, position: number): RunTemplate => {
    item.sortOrder = position;
    return item;
  });
}

export const TEMPLATE_CANNOT_SAY: string[] = [
  '应用不推荐模板，不评价哪套走法更好',
  '不按使用次数排序，也不统计用了多少次',
  '路径回放只给事实：走了哪几步、每步多久'
];