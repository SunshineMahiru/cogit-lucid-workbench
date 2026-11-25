import { Gate } from '../../model/Gate';

/**
 * The earliest gate whose day has arrived and that nobody has answered yet; null when none
 * is due. The timeline shows one line, not a notification.
 */
export function dueGate(gates: Gate[], now: number): Gate | null {
  let due: Gate | null = null;
  for (const gate of gates) {
    if (gate.status === 'answered' || gate.earliestConclusionAt > now) {
      continue;
    }
    if (due === null || gate.earliestConclusionAt < due.earliestConclusionAt) {
      due = gate;
    }
  }
  return due;
}
/**
 * Rows other than the selected gate. The selected row leaves the list so its question can move
 * into the detail title instead of rendering twice.
 */
export function visibleGateRows(gates: Gate[], selectedId: string): Gate[] {
  if (selectedId.length === 0) {
    return gates;
  }
  return gates.filter((gate: Gate): boolean => gate.id !== selectedId);
}