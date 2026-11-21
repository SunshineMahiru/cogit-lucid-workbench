/** Security classification for a record, deciding whether it may enter LLM context. */
export enum SecurityLevel {
  /** May enter LLM context with user authorization */
  ANALYZABLE = 'analyzable',
  /** Never touches LLM; default level */
  LOCAL_ONLY = 'local_only',
  /** Sealed: excluded from all aggregation and export */
  SEALED = 'sealed'
}

/** Strictness order: analyzable is loosest, sealed is strictest. */
export function securityRank(level: SecurityLevel): number {
  if (level === SecurityLevel.ANALYZABLE) {
    return 0;
  }
  if (level === SecurityLevel.LOCAL_ONLY) {
    return 1;
  }
  return 2;
}

/** Strictest level in the list; an empty list takes the caller's fallback. */
export function strictestSecurityLevel(levels: SecurityLevel[], fallback: SecurityLevel): SecurityLevel {
  let result: SecurityLevel = fallback;
  for (const level of levels) {
    if (securityRank(level) > securityRank(result)) {
      result = level;
    }
  }
  return result;
}
