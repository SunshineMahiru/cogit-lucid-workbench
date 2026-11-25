import { HttpClient } from './HttpClient';
import { RemoteStats, parseRemoteStats } from './RemoteStats';
import {
  fetchWithFallback, remoteHosts, remoteSleep,
  RemoteHost, RemoteRequestUrl, RemoteFetchOutcome
} from './RemoteFallback';

/** Parsed remote stats payload plus the host key that served it. */
export interface RemoteStatsFetch {
  stats: RemoteStats;
  source: string;
}

/** Loads remote read-only JSON through the shared two-host fallback path. */
export class RemoteStatsRepository {
  private client: HttpClient;

  constructor(client: HttpClient = new HttpClient()) {
    this.client = client;
  }

  async fetch(suffix: string): Promise<RemoteStatsFetch> {
    const stamp = Date.now();
    const urls: RemoteRequestUrl[] = remoteHosts().map((host: RemoteHost): RemoteRequestUrl => {
      return { key: host.key, url: `${host.base}${suffix}?t=${stamp}` };
    });
    const outcome: RemoteFetchOutcome = await fetchWithFallback(
      urls,
      (url: string, timeoutMs: number): Promise<string> => this.client.getJson(url, timeoutMs),
      remoteSleep
    );
    return { stats: parseRemoteStats(outcome.body), source: outcome.source };
  }
}
