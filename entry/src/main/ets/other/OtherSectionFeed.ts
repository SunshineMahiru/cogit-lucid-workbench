import { MyInference, OtherVoice } from '../model/Other';
import { JointPractice } from '../model/JointPractice';

/** The three sections of a person page; each keeps its own read and publishes here. */
export type OtherSectionKind = 'voice' | 'inference' | 'joint';

export type OtherRequestKind = 'load' | 'focus';

export interface OtherSectionSnapshot {
  otherId: string;
  kind: OtherSectionKind;
  voices: OtherVoice[];
  inferences: MyInference[];
  joints: JointPractice[];
  failed: boolean;
  version: number;
}

export type OtherFeedListener = (snapshot: OtherSectionSnapshot) => void;
export type OtherSectionRequestListener =
  (kind: OtherRequestKind, section: OtherSectionKind, otherId: string, targetId: string) => void;

const feedListeners: OtherFeedListener[] = [];
const requestListeners: OtherSectionRequestListener[] = [];
let version = 0;

export function publishOtherSection(kind: OtherSectionKind, otherId: string, voices: OtherVoice[],
  inferences: MyInference[], joints: JointPractice[], failed: boolean): void {
  version += 1;
  const snapshot: OtherSectionSnapshot = {
    otherId: otherId,
    kind: kind,
    voices: voices,
    inferences: inferences,
    joints: joints,
    failed: failed,
    version: version
  };
  for (const listener of feedListeners) {
    listener(snapshot);
  }
}

export function listenOtherFeed(listener: OtherFeedListener): void {
  feedListeners.push(listener);
}

export function stopListeningOtherFeed(listener: OtherFeedListener): void {
  const index = feedListeners.indexOf(listener);
  if (index >= 0) {
    feedListeners.splice(index, 1);
  }
}

export function listenOtherSectionRequests(listener: OtherSectionRequestListener): void {
  requestListeners.push(listener);
}

export function stopListeningOtherSectionRequests(listener: OtherSectionRequestListener): void {
  const index = requestListeners.indexOf(listener);
  if (index >= 0) {
    requestListeners.splice(index, 1);
  }
}

/** The page asks every section of one person to read again after a failed load. */
export function requestOtherSectionLoad(otherId: string): void {
  for (const listener of requestListeners) {
    listener('load', 'voice', otherId, '');
    listener('load', 'inference', otherId, '');
    listener('load', 'joint', otherId, '');
  }
}

/** A timeline row asks its section to open that record. */
export function requestOtherSectionFocus(section: OtherSectionKind, otherId: string, targetId: string): void {
  for (const listener of requestListeners) {
    listener('focus', section, otherId, targetId);
  }
}
