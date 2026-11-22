import { Act, ActSituation, Posture, POSTURES, ACT_SITUATIONS } from '../../model/Act';

export interface PostureOutcome {
  situation: ActSituation;
  posture: Posture;
  samples: number;
  better: number;
  asExpected: number;
  worse: number;
}

export interface PostureReport {
  /** Only pairs with at least one judged consequence appear. */
  rows: PostureOutcome[];
  excluded: number;
  excludeReasons: string[];
  cannotSay: string[];
}

/**
 * Which stance led to which consequence, counted from the author's own recorded outcomes.
 * Nothing here rates communication skill: an act without an actual consequence, or without
 * the author's reading of it, takes no part.
 */
export function postureOutcomes(acts: Act[]): PostureReport {
  const excludeReasons: string[] = [];
  const noteExclusion = (reason: string): void => {
    if (!excludeReasons.includes(reason)) {
      excludeReasons.push(reason);
    }
  };
  const rows: PostureOutcome[] = [];
  let excluded = 0;
  for (const act of acts) {
    if (act.actualConsequence.trim().length === 0) {
      excluded += 1;
      noteExclusion('还没有写下实际后果');
      continue;
    }
    if (act.outcome === null) {
      excluded += 1;
      noteExclusion('实际后果还没有本人的判定');
      continue;
    }
    let row = rows.find((item: PostureOutcome): boolean =>
      item.situation === act.situation && item.posture === act.posture);
    if (row === undefined) {
      row = {
        situation: act.situation,
        posture: act.posture,
        samples: 0,
        better: 0,
        asExpected: 0,
        worse: 0
      };
      rows.push(row);
    }
    row.samples += 1;
    if (act.outcome === 'better') {
      row.better += 1;
    } else if (act.outcome === 'worse') {
      row.worse += 1;
    } else {
      row.asExpected += 1;
    }
  }
  rows.sort((left: PostureOutcome, right: PostureOutcome): number => {
    const bySituation = ACT_SITUATIONS.indexOf(left.situation) - ACT_SITUATIONS.indexOf(right.situation);
    return bySituation !== 0 ? bySituation : POSTURES.indexOf(left.posture) - POSTURES.indexOf(right.posture);
  });
  return {
    rows: rows,
    excluded: excluded,
    excludeReasons: excludeReasons,
    cannotSay: [
      '只统计已记录实际后果并由本人判定过的行动',
      '不衡量沟通能力',
      '样本少时不同姿态之间不可比较'
    ]
  };
}