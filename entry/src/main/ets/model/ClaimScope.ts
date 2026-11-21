/** How far a claim reaches; the evidence order caps what each range may assert. */
export type ClaimScope =
  | 'scene_fact'
  | 'my_experience'
  | 'my_model'
  | 'other_inner'
  | 'relation_course'
  | 'public_law';

/** Every scope in display order, loosest reach first. */
export const CLAIM_SCOPES: ClaimScope[] = [
  'scene_fact',
  'my_experience',
  'my_model',
  'other_inner',
  'relation_course',
  'public_law'
];

/** Human label for one scope. */
export function claimScopeText(scope: ClaimScope): string {
  if (scope === 'scene_fact') {
    return '现场事实';
  }
  if (scope === 'my_experience') {
    return '我的体验';
  }
  if (scope === 'my_model') {
    return '我的模型';
  }
  if (scope === 'other_inner') {
    return '他者内部';
  }
  if (scope === 'relation_course') {
    return '关系走向';
  }
  return '公共规律';
}

/** Narrows a stored value; unknown values read as the author's own model. */
export function toClaimScope(value: string): ClaimScope {
  for (const scope of CLAIM_SCOPES) {
    if (scope === value) {
      return scope;
    }
  }
  return 'my_model';
}

/** Scopes that need the other person's own account or long-term outcomes before concluding. */
export function needsStrongerEvidence(scope: ClaimScope): boolean {
  return scope === 'other_inner' || scope === 'relation_course' || scope === 'public_law';
}