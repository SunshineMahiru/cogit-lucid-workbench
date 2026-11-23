import { ExperienceMaterial } from '../../model/ExperienceMaterial';

/**
 * How long after the action its reason was written. The action comes first and the reason
 * may arrive later or never; an empty result means there is nothing to compare yet.
 */
export function actionReasonGap(material: ExperienceMaterial): string {
  const reason = (material.reasonText ?? '').trim();
  const addedAt = material.reasonAddedAt ?? 0;
  if (reason.length === 0 || addedAt <= 0) {
    return '';
  }
  const gap = addedAt - material.createdAt;
  if (gap < 60000) {
    return '理由与行动同时写下';
  }
  const minutes = Math.round(gap / 60000);
  if (minutes < 60) {
    return `理由后补 ${minutes} 分钟`;
  }
  const hours = Math.round(minutes / 60);
  if (hours < 48) {
    return `理由后补 ${hours} 小时`;
  }
  return `理由后补 ${Math.round(hours / 24)} 天`;
}

/** True while the action stands without a reason; that is a complete record, not a missing one. */
export function reasonStillOpen(material: ExperienceMaterial): boolean {
  return material.kind === 'existing_action' && (material.reasonText ?? '').trim().length === 0;
}

export const ACTION_REASON_NOTICE = '理由可以后补，也可以一直空着。';