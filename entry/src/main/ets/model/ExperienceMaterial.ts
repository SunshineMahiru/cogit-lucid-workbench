import { SecurityLevel } from './SecurityLevel';

/** What kind of material a record carries; see 04 §5.2 for the meaning of each. */
export type MaterialKind =
  | 'scene'
  | 'feeling'
  | 'body'
  | 'existing_action'
  | 'interpretation'
  | 'unclassified';

/**
 * How the material was written; the genre decides which evidence class it belongs to and
 * how far it may reach. `first_person` is the value stored before declaration and scene
 * account were told apart; it is never guessed into either.
 */
export type MaterialForm =
  | 'declaration'
  | 'scene_account'
  | 'first_person'
  | 'dialogue'
  | 'third_person'
  | 'poem'
  | 'reading_note'
  | 'layered'
  | 'public_claim'
  | '';

/** Every genre in the order the evidence table lists them. */
export const MATERIAL_FORMS: MaterialForm[] = [
  'declaration',
  'scene_account',
  'dialogue',
  'third_person',
  'poem',
  'reading_note',
  'layered',
  'public_claim'
];

/** Where the material came from. */
export type MaterialSource = 'direct' | 'reading' | 'exercise' | 'interaction' | 'reflection' | 'external';

/** Stance a reading note takes toward the user's current position. */
export type MaterialStance = 'support' | 'challenge' | 'undecided' | '';

/** How a material that involves another person reached the author. */
export type InteractionSource = 'observed' | 'stated' | 'shared_activity' | 'inferred' | '';

/** One piece of experience kept inside an event; the unit the review flow cites. */
export interface ExperienceMaterial {
  id: string;
  eventId: string;
  kind: MaterialKind;
  form: MaterialForm;
  text: string;
  observedAt: number;
  source: MaterialSource;
  sourceStance: MaterialStance;
  /** How an interpersonal material reached the author; absent reads as unmarked */
  interactionSource?: InteractionSource;
  /** Evidence beyond private experience, required to back a public claim; may stay empty */
  claimEvidence?: string;
  /** Materials of one scene share this id so the felt and factual tracks stay side by side */
  sceneGroup?: string;
  /** The author marked this stretch as needing no output; it never counts toward completion */
  unproductive?: boolean;
  /** Why an existing action was taken; may be written later or stay empty */
  reasonText?: string;
  /** When that reason was written; 0 while it is still missing */
  reasonAddedAt?: number;
  level: SecurityLevel;
  /** Points at the material this one revises; empty for originals. */
  revisionOf: string;
  deleted: boolean;
  createdAt: number;
}
