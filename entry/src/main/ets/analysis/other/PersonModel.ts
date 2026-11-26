import { MyInference, OtherReply } from '../../model/Other';
import { JointPractice } from '../../model/JointPractice';
import { STRENGTH_HINT, STRENGTH_LIMITED } from '../evidence/StrengthMatrix';
import { jointEvidence } from './JointPractice';

/**
 * The author's model of one person. It reads at most "supported, not concluded": the
 * other-and-joint evidence class caps a claim about my model at bounded strength, so this
 * summary never states a settled conclusion.
 */
export interface PersonModelSummary {
  text: string;
  strength: number;
  supported: boolean;
  downgradeReason: string;
}

export function personModelSummary(inferences: MyInference[], replies: OtherReply[],
  joints: JointPractice[]): PersonModelSummary | null {
  if (inferences.length === 0) {
    return null;
  }
  const replied: string[] = [];
  for (const reply of replies) {
    if (reply.text.trim().length > 0 && !replied.includes(reply.inferenceId)) {
      replied.push(reply.inferenceId);
    }
  }
  let supported = false;
  for (const inference of inferences) {
    if (replied.includes(inference.id)) {
      supported = true;
    }
  }
  for (const joint of joints) {
    if (jointEvidence(joint) !== null) {
      supported = true;
    }
  }
  const ordered = inferences.slice();
  ordered.sort((left: MyInference, right: MyInference): number => right.createdAt - left.createdAt);
  return {
    text: ordered[0].text,
    strength: supported ? STRENGTH_LIMITED : STRENGTH_HINT,
    supported: supported,
    downgradeReason: supported ?
      '对方回应或共同结果只说明这一条被检验过，不证明推断成立。' :
      '只有我这一侧的说法，还没有对方回应或共同结果。'
  };
}
