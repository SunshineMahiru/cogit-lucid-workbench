import { SecurityLevel } from './SecurityLevel';

/** Whether the sentence is still a candidate or has been taken into a revision. */
export type AbstractionStatus = 'candidate' | 'promoted';

/**
 * One sentence about a relation that repeats across scenes. The app only puts the scenes
 * side by side; deciding what relation they share is the author's judgement, never an
 * extraction the program performs.
 */
export interface RelationAbstraction {
  id: string;
  /** Scenes placed side by side; at least two. */
  sceneIds: string[];
  statement: string;
  /** The model whose variable list this sentence is a candidate for. */
  modelId: string;
  status: AbstractionStatus;
  /** The revision that took it in; empty while it is still a candidate. */
  promotedTo: string;
  level: SecurityLevel;
  createdAt: number;
}

export function createAbstraction(sceneIds: string[], statement: string, modelId: string,
  now: number): RelationAbstraction {
  return {
    id: `ra_${now}`,
    sceneIds: sceneIds.slice(),
    statement: statement.trim(),
    modelId: modelId,
    status: 'candidate',
    promotedTo: '',
    level: SecurityLevel.LOCAL_ONLY,
    createdAt: now
  };
}

export function toAbstractionStatus(value: string): AbstractionStatus {
  return value === 'promoted' ? 'promoted' : 'candidate';
}