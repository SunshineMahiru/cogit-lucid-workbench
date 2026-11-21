/** Shared context for deterministic analyzers. */
export interface AnalysisContext {
  /** Current timestamp, passed in explicitly so analyzers stay testable. */
  now: number;
}

/** A code plus human-readable message used by analyzer outputs. */
export interface AnalysisNote {
  code: string;
  message: string;
}

/**
 * Shared shape for every deterministic verdict: the value plus the sample boundary,
 * what it was based on, and what it must not be read as saying.
 */
export interface AnalysisResult<T> {
  value: T;
  /** Rows that took part in the computation */
  samples: number;
  /** Rows left out, with one reason each */
  excluded: number;
  excludeReasons: string[];
  basis: string[];
  /** Never empty: a verdict without a stated limit is not a verdict */
  cannotSay: string[];
  /** Clock passed in by the caller so the result stays reproducible */
  computedAt: number;
}
