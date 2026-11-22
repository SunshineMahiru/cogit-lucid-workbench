import { MyInference, OtherReply, RecognitionCheck } from '../../model/Other';

export interface RecognitionEffect {
  /** Checks that answered the question and rated both sides. */
  samples: number;
  excluded: number;
  excludeReasons: string[];
  /** Null while no check rated both sides; an absent mean is never reported as zero. */
  meanBefore: number | null;
  meanAfter: number | null;
  meanDrop: number | null;
  cannotSay: string[];
}

/**
 * Whether checking "does this fit their own logic" actually lowered the author's
 * emotional cost. Only checks that answered yes and rated both sides take part.
 */
export function recognitionEffect(checks: RecognitionCheck[]): RecognitionEffect {
  const excludeReasons: string[] = [];
  const noteExclusion = (reason: string): void => {
    if (!excludeReasons.includes(reason)) {
      excludeReasons.push(reason);
    }
  };
  let excluded = 0;
  let beforeSum = 0;
  let afterSum = 0;
  let samples = 0;
  for (const item of checks) {
    if (item.consistent !== true) {
      excluded += 1;
      noteExclusion('未回答「与对方自己的运行逻辑一致」');
      continue;
    }
    if (item.costBefore === null || item.costAfter === null) {
      excluded += 1;
      noteExclusion('重述前后的情绪代价至少一侧未评');
      continue;
    }
    samples += 1;
    beforeSum += item.costBefore;
    afterSum += item.costAfter;
  }
  const meanBefore = samples === 0 ? null : beforeSum / samples;
  const meanAfter = samples === 0 ? null : afterSum / samples;
  return {
    samples: samples,
    excluded: excluded,
    excludeReasons: excludeReasons,
    meanBefore: meanBefore,
    meanAfter: meanAfter,
    meanDrop: samples === 0 ? null : (beforeSum - afterSum) / samples,
    cannotSay: [
      '这只统计已记录的情绪代价自评',
      '不构成对方动机的判断',
      '样本少时差值不稳定'
    ]
  };
}

export interface ReplyComparison {
  inferenceText: string;
  replyText: string;
  /** False until the other side answered; the app never decides which side is right. */
  comparable: boolean;
  /** What the answer changes in the author's own model. */
  consequences: string[];
  cannotSay: string[];
}

/**
 * The answer sits beside the account. It counts as other-and-joint-practice evidence,
 * which carries the highest cap for claims about the other person's inner life.
 */
export function compareReply(inference: MyInference, reply: OtherReply | null): ReplyComparison {
  const comparable = reply !== null && reply.text.trim().length > 0;
  const consequences: string[] = [];
  if (comparable) {
    consequences.push('回应属于他者与共同实践类证据，对他者内部范围有最高上限');
    consequences.push('两侧不一致时，先修订我的模型，不改写对方的话');
  } else if (inference.awaitingReply) {
    consequences.push('这条推断仍在等对方回应，暂不作为结论依据');
  }
  return {
    inferenceText: inference.text,
    replyText: reply === null ? '' : reply.text,
    comparable: comparable,
    consequences: consequences,
    cannotSay: [
      '并置不判定哪一侧为真',
      '对方没有回应不等于默认同意'
    ]
  };
}