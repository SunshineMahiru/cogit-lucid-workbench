import { common } from '@kit.AbilityKit';
import { DbHelper } from '../db/DbHelper';
import { DirectionDao } from '../db/dao/DirectionDao';
import { Direction, createDirection } from '../model/Direction';

/** Reads and writes directions; a new direction starts with no anchor and no goal. */
export class DirectionService {
  private directions: DirectionDao;
  private constructor(directions: DirectionDao) {
    this.directions = directions;
  }
  static async open(context: common.Context): Promise<DirectionService> {
    return new DirectionService(new DirectionDao(await DbHelper.init(context)));
  }
  async list(): Promise<Direction[]> {
    return this.directions.queryAll();
  }
  async create(text: string, now: number = Date.now()): Promise<Direction> {
    const direction = createDirection(text, now);
    await this.directions.insert(direction);
    return direction;
  }
  async save(direction: Direction): Promise<void> {
    await this.directions.update(direction);
  }
}