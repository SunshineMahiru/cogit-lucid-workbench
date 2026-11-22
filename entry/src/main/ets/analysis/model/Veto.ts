import { PredictionOutcome } from '../../model/PredictionOutcome';

export interface VetoVerdict {
  raises: boolean;
  reason: string;
}

const NO_MODEL = '这条记录还没有关联到模型，先建立链接。';

/**
 * A settlement against the claim weakens the model it was made under. Missing evidence
 * does not: not knowing is never read as being wrong.
 */
export function settlementVeto(modelId: string, outcome: PredictionOutcome): VetoVerdict {
  if (modelId.trim().length === 0) {
    return { raises: false, reason: NO_MODEL };
  }
  if (outcome === 'fail') {
    return { raises: true, reason: '判断未成立，模型需要重新检查。' };
  }
  if (outcome === 'partial') {
    return { raises: true, reason: '判断只部分成立，模型的适用范围需要限定。' };
  }
  if (outcome === 'hold') {
    return { raises: false, reason: '判断成立，本次结算不削弱模型。' };
  }
  return { raises: false, reason: '证据不足或无法判断，不作为否定模型的依据。' };
}

/**
 * The other person's answer is evidence of the highest class about their inner life, so
 * recording it puts the model back under examination. The app does not decide whether
 * the answer agrees; that judgement stays with the author at the five-step gate.
 */
export function replyVeto(modelId: string, replyText: string): VetoVerdict {
  if (modelId.trim().length === 0) {
    return { raises: false, reason: NO_MODEL };
  }
  if (replyText.trim().length === 0) {
    return { raises: false, reason: '还没有回应正文。' };
  }
  return { raises: true, reason: '对方回应属最高上限的证据，模型需要重新检查。' };
}

/** Time reached the gate and the author wrote a conclusion; the model is re-examined. */
export function gateVeto(modelId: string, conclusion: string): VetoVerdict {
  if (modelId.trim().length === 0) {
    return { raises: false, reason: NO_MODEL };
  }
  if (conclusion.trim().length === 0) {
    return { raises: false, reason: '门还没有写下结论。' };
  }
  return { raises: true, reason: '时间已到并写下结论，模型需要重新检查。' };
}

/** What a challenge cannot do, shown wherever challenges are listed. */
export const CHALLENGE_CANNOT_SAY: string[] = [
  '待修订只表示需要重新检查，不表示模型已被推翻',
  '证据不足与无法判断不进入否决',
  '新版本只在五步门通过之后生成，挑战本身不改版本号'
];