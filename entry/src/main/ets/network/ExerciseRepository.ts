import { HttpClient } from './HttpClient';
import {
  fetchWithFallback, remoteHosts, remoteSleep,
  RemoteHost, RemoteRequestUrl, RemoteFetchOutcome
} from './RemoteFallback';
import { CalibrationExercise, parseExercises } from './CalibrationExercises';

/** Loads the synthetic calibration exercises through the shared two-host fallback path. */
export class ExerciseRepository {
  private client: HttpClient;

  constructor(client: HttpClient = new HttpClient()) {
    this.client = client;
  }

  async fetch(): Promise<CalibrationExercise[]> {
    const stamp = Date.now();
    const urls: RemoteRequestUrl[] = remoteHosts().map((host: RemoteHost): RemoteRequestUrl => {
      return { key: host.key, url: `${host.base}/calibration-exercises.json?t=${stamp}` };
    });
    const outcome: RemoteFetchOutcome = await fetchWithFallback(
      urls,
      (url: string, timeoutMs: number): Promise<string> => this.client.getJson(url, timeoutMs),
      remoteSleep
    );
    return parseExercises(JSON.parse(outcome.body));
  }
}