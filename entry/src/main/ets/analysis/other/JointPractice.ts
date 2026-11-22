import { JointPractice } from '../../model/JointPractice';
import { EvidenceClass } from '../../model/EvidenceClass';
import { StrengthEvidence } from '../evidence/StrengthMatrix';

export interface JointVerdict {
  accepted: boolean;
  reason: string;
}

/**
 * Doing something together is the only place where the author stops being an observer.
 * The participation mode must come from the other side, never from an inference, and the
 * other side's input may stay empty.
 */
export function checkJointPractice(practice: JointPractice): JointVerdict {
  if (practice.task.trim().length === 0) {
    return { accepted: false, reason: '先写下一起做什么。' };
  }
  if (practice.participationMode.trim().length === 0) {
    return { accepted: false, reason: '先写下对方可接受的参与方式。' };
  }
  if (practice.modeSource === '') {
    return {
      accepted: false,
      reason: '参与方式只能来自对方明确陈述或双方共同确认，不能由我推断。'
    };
  }
  if (practice.myInput.trim().length === 0) {
    return { accepted: false, reason: '先写下我投入了什么。' };
  }
  return { accepted: true, reason: '' };
}

/** A recorded outcome of joint practice is other-and-joint-practice evidence. */
export function jointEvidence(practice: JointPractice): StrengthEvidence | null {
  if (practice.outcome.trim().length === 0 || practice.modeSource === '') {
    return null;
  }
  const source: EvidenceClass = 'other';
  return { source: source, effect: 'supports' };
}

/** True when the other side's input is still unknown, which is allowed. */
export function otherInputUnknown(practice: JointPractice): boolean {
  return practice.otherInput.trim().length === 0;
}

export const JOINT_CANNOT_SAY: string[] = [
  '共同实践不要求对方配合证明我的模型',
  '对方投入留空就是不知道，不按零计，也不填推测',
  '记录一次共同做的事，不表示共同规则已经形成'
];