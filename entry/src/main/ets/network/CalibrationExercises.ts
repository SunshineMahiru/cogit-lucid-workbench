/**
 * Shape and validation for the synthetic calibration exercises fetched from the remote
 * read-only path. The five probability levels are shared by parsing, storage and stats.
 */

/** One synthetic exercise: pick a probability, then see the outcome and its explanation. */
export interface CalibrationExercise {
  id: string;
  prompt: string;
  options: number[];
  outcome: number;
  explanation: string;
}

interface ExercisePayload {
  id?: Object;
  prompt?: Object;
  options?: Object;
  outcome?: Object;
  explanation?: Object;
}

const FIVE_LEVELS: number[] = [0.5, 0.6, 0.7, 0.8, 0.9];

/** The five probability levels every exercise offers as choice keys. */
export function exerciseOptions(): number[] {
  return FIVE_LEVELS;
}

function need(condition: boolean, field: string): void {
  if (!condition) {
    throw new Error(`invalid exercise payload: ${field}`);
  }
}

/**
 * Parses the exercise array; an item missing id, prompt, options or outcome, or carrying
 * probabilities outside the five levels, rejects the whole payload so no half item renders.
 */
export function parseExercises(payload: Object): CalibrationExercise[] {
  need(Array.isArray(payload), 'items');
  const items: CalibrationExercise[] = [];
  for (const raw of payload as ExercisePayload[]) {
    need(typeof raw.id === 'string' && (raw.id as string).length > 0, 'id');
    need(typeof raw.prompt === 'string' && (raw.prompt as string).length > 0, 'prompt');
    need(typeof raw.outcome === 'number', 'outcome');
    need(typeof raw.explanation === 'string' && (raw.explanation as string).length > 0, 'explanation');
    need(Array.isArray(raw.options), 'options');
    const options: number[] = [];
    for (const value of raw.options as Object[]) {
      need(typeof value === 'number' && FIVE_LEVELS.includes(value as number), 'option value');
      options.push(value as number);
    }
    need(options.length === FIVE_LEVELS.length, 'option count');
    need(raw.outcome === 0 || raw.outcome === 1, 'outcome value');
    items.push({
      id: raw.id as string,
      prompt: raw.prompt as string,
      options: options,
      outcome: raw.outcome as number,
      explanation: raw.explanation as string
    });
  }
  return items;
}