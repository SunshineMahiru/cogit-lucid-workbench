import { common } from '@kit.AbilityKit';
import { DbHelper } from '../db/DbHelper';
import { TrackSwitchDao } from '../db/dao/TrackSwitchDao';
import { Track, TrackSwitch, createTrackSwitch } from '../model/TrackSwitch';
import { TrackRatio, TrackRatioThresholds, defaultTrackThresholds, trackRatio } from '../analysis/note/TrackRatio';

/** Records where attention went while writing, and reads the back-and-forth ratio. */
export class TrackService {
  private switches: TrackSwitchDao;

  private constructor(switches: TrackSwitchDao) {
    this.switches = switches;
  }

  static async open(context: common.Context): Promise<TrackService> {
    const store = await DbHelper.init(context);
    return new TrackService(new TrackSwitchDao(store));
  }

  /** A move within the same track is not a switch and is not stored. */
  async record(sceneId: string, from: Track, to: Track, now: number = Date.now()): Promise<void> {
    if (from === to || sceneId.length === 0) {
      return;
    }
    await this.switches.insert(createTrackSwitch(sceneId, from, to, now));
  }

  async ratioFor(sceneId: string,
    thresholds: TrackRatioThresholds = defaultTrackThresholds()): Promise<TrackRatio> {
    return trackRatio(await this.switches.queryFor(sceneId), thresholds);
  }

  async recentRatio(limit: number = 200,
    thresholds: TrackRatioThresholds = defaultTrackThresholds()): Promise<TrackRatio> {
    return trackRatio(await this.switches.queryRecent(limit), thresholds);
  }
}