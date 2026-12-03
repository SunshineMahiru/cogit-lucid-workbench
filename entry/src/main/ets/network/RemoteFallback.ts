/**
 * Shared fallback orchestration for remote read-only fetches (stats JSON, practice JSON).
 * One round = one request per URL in order, the local mock first; a failed round is retried
 * automatically once with backoff, then the error surfaces to the caller.
 */

import { API_BASE_URL } from './ApiConfig';

/** One remote read-only host: the local mock first, Gitee, then GitHub. */
export interface RemoteHost {
  key: string;
  base: string;
}

/** A concrete URL to request, keyed by the host that owns it. */
export interface RemoteRequestUrl {
  key: string;
  url: string;
}

/** Successful fallback outcome: the response body plus the host key that served it. */
export interface RemoteFetchOutcome {
  body: string;
  source: string;
}

/** Retry plan for one fetch: automatic rounds after the first and the first backoff delay. */
export interface RemoteRetryPlan {
  autoRounds: number;
  firstDelayMs: number;
}

const GITEE_BASE = 'https://gitee.com/theangelnextdoor/cogit-lucid-workbench/raw/main/docs/mock';
const GITHUB_BASE = 'https://raw.githubusercontent.com/SunshineMahiru/cogit-lucid-workbench/main/docs/mock';
const TIMEOUT_MS = 6000;
const FIRST_DELAY_MS = 500;
const MAX_DELAY_MS = 4000;
const AUTO_ROUNDS = 1;

/** Host order for remote read-only fetches: the local mock, then Gitee, then GitHub. */
export function remoteHosts(): RemoteHost[] {
  return [
    { key: 'mock', base: API_BASE_URL },
    { key: 'gitee', base: GITEE_BASE },
    { key: 'github', base: GITHUB_BASE }
  ];
}

/** Per-request connect and read timeout for remote hosts. */
export function remoteTimeoutMs(): number {
  return TIMEOUT_MS;
}

/** Backoff before an automatic retry round: 500ms doubling, capped at 4000ms. */
export function backoffDelayMs(round: number): number {
  const raw = FIRST_DELAY_MS * Math.pow(2, round);
  return Math.min(raw, MAX_DELAY_MS);
}

/** Automatic retry rounds that follow one failed round. */
export function retryPlan(): RemoteRetryPlan {
  return { autoRounds: AUTO_ROUNDS, firstDelayMs: FIRST_DELAY_MS };
}

/** Real sleep used by the product path; tests inject a deterministic one. */
export function remoteSleep(ms: number): Promise<void> {
  return new Promise<void>((resolve) => {
    setTimeout(resolve, ms);
  });
}

/**
 * Requests the URLs in order per round; the first success returns with its host key.
 * A failed round is followed by at most retryPlan().autoRounds automatic rounds,
 * each waiting backoffDelayMs; after all rounds fail it throws the last failure reason.
 * A manual retry calls this again, so the first round always has zero delay.
 */
export async function fetchWithFallback(
  urls: RemoteRequestUrl[],
  request: (url: string, timeoutMs: number) => Promise<string>,
  sleep: (ms: number) => Promise<void>
): Promise<RemoteFetchOutcome> {
  const timeoutMs = remoteTimeoutMs();
  const totalRounds = 1 + retryPlan().autoRounds;
  let lastMessage = 'remote unavailable';
  let delayRound = 0;
  for (let round = 0; round < totalRounds; round += 1) {
    if (round > 0) {
      await sleep(backoffDelayMs(delayRound));
      delayRound += 1;
    }
    for (const item of urls) {
      try {
        const body = await request(item.url, timeoutMs);
        return { body: body, source: item.key };
      } catch (error) {
        lastMessage = error instanceof Error ? error.message : 'remote unavailable';
      }
    }
  }
  throw new Error(lastMessage);
}

/** Display name shown in the remote source line for a host key. */
export function hostDisplayName(key: string): string {
  if (key === 'mock') {
    return '本机模拟';
  }
  return key === 'gitee' ? 'Gitee' : 'GitHub';
}