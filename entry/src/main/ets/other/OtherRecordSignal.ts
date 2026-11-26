type OtherRecordListener = (otherId: string) => void;

const listeners: OtherRecordListener[] = [];

/** The other page counts a person's records for its empty state; sections announce saves. */
export function listenOtherRecords(listener: OtherRecordListener): void {
  listeners.push(listener);
}

export function stopListeningOtherRecords(listener: OtherRecordListener): void {
  const index = listeners.indexOf(listener);
  if (index >= 0) {
    listeners.splice(index, 1);
  }
}

export function notifyOtherRecords(otherId: string): void {
  for (const listener of listeners) {
    listener(otherId);
  }
}
