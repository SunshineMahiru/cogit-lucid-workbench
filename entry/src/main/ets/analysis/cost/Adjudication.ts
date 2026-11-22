/** Whether a side can carry the cost; unknown stays unknown rather than being inferred. */
export type Capacity = 'can' | 'cannot' | 'unknown';

export interface AdjudicationInput {
  /** Is my stable output only reachable by breaking the other side's stability? */
  onlyByBreakingOther: boolean;
  myCapacity: Capacity;
  /** Only from the other person's own statement or a jointly confirmed record. */
  otherCapacity: Capacity;
  otherCapacityFromStatement: boolean;
  /** Is there an exchange both sides can accept? */
  acceptableExchange: boolean;
}

export type AdjudicationAdvice = 'pause_or_exit' | 'i_carry' | 'other_carries' | 'exit' | 'joint' | 'undecided';

export interface Adjudication {
  advice: AdjudicationAdvice;
  basis: string[];
  /** What this procedure must not be read as saying. */
  cannotSay: string[];
}

export function capacityText(value: Capacity): string {
  if (value === 'can') {
    return '能承受';
  }
  if (value === 'cannot') {
    return '不能承受';
  }
  return '不清楚';
}

export function adviceText(value: AdjudicationAdvice): string {
  if (value === 'pause_or_exit') {
    return '优先暂停或退出';
  }
  if (value === 'i_carry') {
    return '我承担';
  }
  if (value === 'other_carries') {
    return '对方承担';
  }
  if (value === 'exit') {
    return '优先退出';
  }
  if (value === 'joint') {
    return '共同承担';
  }
  return '暂不判定';
}

/**
 * The three questions written out in the philosophy attempt: whether my stability requires
 * breaking theirs, who can carry the cost, and whether an acceptable exchange exists.
 * The other side's capacity may only come from their own account; an inferred capacity
 * leaves the question undecided rather than producing a confident answer.
 */
export function adjudicate(input: AdjudicationInput): Adjudication {
  const basis: string[] = [];
  const cannotSay: string[] = [
    '这是建议与依据，最终决定由本人作出',
    '不推断对方的动机、人格或这段关系的走向'
  ];

  if (input.onlyByBreakingOther) {
    basis.push('我的稳定输出只能通过破坏对方稳定来实现');
    return { advice: 'pause_or_exit', basis: basis, cannotSay: cannotSay };
  }
  basis.push('我的稳定不必以破坏对方稳定为代价');

  if (input.acceptableExchange) {
    basis.push('存在双方可接受的交换条件');
    return { advice: 'joint', basis: basis, cannotSay: cannotSay };
  }

  if (!input.otherCapacityFromStatement) {
    basis.push('对方的承受能力没有对方自述或共同确认作为依据');
    cannotSay.push('从观察推断对方承受能力会越过不得推断区域');
    return { advice: 'undecided', basis: basis, cannotSay: cannotSay };
  }

  if (input.myCapacity === 'can' && input.otherCapacity === 'cannot') {
    basis.push('我能承受，对方不能');
    return { advice: 'i_carry', basis: basis, cannotSay: cannotSay };
  }
  if (input.myCapacity === 'cannot' && input.otherCapacity === 'can') {
    basis.push('对方能承受，我不能');
    return { advice: 'other_carries', basis: basis, cannotSay: cannotSay };
  }
  if (input.myCapacity === 'cannot' && input.otherCapacity === 'cannot') {
    basis.push('双方都不可承受');
    return { advice: 'exit', basis: basis, cannotSay: cannotSay };
  }
  basis.push('至少一方的承受能力尚不清楚');
  return { advice: 'undecided', basis: basis, cannotSay: cannotSay };
}