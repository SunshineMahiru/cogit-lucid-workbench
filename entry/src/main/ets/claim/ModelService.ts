import { common } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';
import { DbHelper } from '../db/DbHelper';
import { ModelVersionDao } from '../db/dao/ModelVersionDao';
import { AbstractionDao } from '../db/dao/AbstractionDao';
import { ModelVersion, ModelVariable, createModelVersion } from '../model/ModelVersion';
import { ModelChallenge, VetoSource, createChallenge } from '../model/ModelChallenge';
import { RelationAbstraction, createAbstraction } from '../model/RelationAbstraction';
import { AbstractionVerdict, checkAbstraction } from '../analysis/model/Abstraction';
import { NegationInput, NegationVerdict, checkNegation } from '../analysis/model/Negation';

/** Reads and appends model versions; the five-step gate decides whether a revision counts. */
export class ModelService {
  private dao: ModelVersionDao;
  private abstractions: AbstractionDao;

  private constructor(dao: ModelVersionDao, abstractions: AbstractionDao) {
    this.dao = dao;
    this.abstractions = abstractions;
  }

  static async open(context: common.Context): Promise<ModelService> {
    const store = await DbHelper.init(context);
    return new ModelService(new ModelVersionDao(store), new AbstractionDao(store));
  }

  /** For callers that already hold the store, so the veto path opens nothing twice. */
  static fromStore(store: relationalStore.RdbStore): ModelService {
    return new ModelService(new ModelVersionDao(store), new AbstractionDao(store));
  }

  async create(title: string, now: number = Date.now()): Promise<ModelVersion> {
    const model = createModelVersion(title.trim(), now);
    await this.dao.insert(model);
    return model;
  }

  async versions(rootId: string): Promise<ModelVersion[]> {
    return this.dao.queryByRoot(rootId);
  }

  async recent(limit: number = 20): Promise<ModelVersion[]> {
    return this.dao.queryRecent(limit);
  }

  async find(id: string): Promise<ModelVersion | null> {
    return this.dao.queryById(id);
  }

  /** Reads the five steps off a draft revision. */
  verdictFor(draft: ModelVersion): NegationVerdict {
    const input: NegationInput = {
      target: draft.failureTarget,
      sources: draft.failureSources,
      sourceNote: draft.failureNote,
      preserved: draft.preserved,
      keptCases: draft.keptCases,
      failingCase: draft.failingCase,
      coverage: draft.coverage
    };
    return checkNegation(input);
  }

  /**
   * Appends a revision. The text is always kept; a revision that only adds words stays a
   * draft and is never presented as a new version of the model.
   */
  async revise(previousId: string, draft: ModelVersion,
    now: number = Date.now()): Promise<ModelVersion | null> {
    const previous = await this.dao.queryById(previousId);
    if (previous === null) {
      return null;
    }
    const verdict = this.verdictFor(draft);
    const next: ModelVersion = draft;
    next.id = `mv_${now}`;
    next.rootId = previous.rootId;
    next.version = previous.version + 1;
    next.supersedes = previous.id;
    next.status = verdict.passes ? 'active' : 'draft_revision';
    next.createdAt = now;
    if (next.level !== previous.level) {
      next.level = previous.level;
    }
    await this.dao.insert(next);
    return next;
  }

  /**
   * Records one veto and puts an active model back under examination. The same record
   * raising the same kind of veto twice adds nothing, and a draft or retired version is
   * never flipped by evidence aimed at the version in use.
   */
  async challenge(modelId: string, source: VetoSource, targetId: string, note: string,
    now: number = Date.now()): Promise<ModelChallenge | null> {
    const model = await this.dao.queryById(modelId);
    if (model === null) {
      return null;
    }
    const existing = await this.dao.challengesFor(modelId);
    const duplicate = existing.find((item: ModelChallenge): boolean =>
      item.source === source && item.targetId === targetId);
    if (duplicate !== undefined) {
      return duplicate;
    }
    const challenge = createChallenge(modelId, source, targetId, note, now);
    challenge.level = model.level;
    await this.dao.insertChallenge(challenge);
    if (model.status === 'active') {
      await this.dao.setStatus(modelId, 'challenged');
    }
    return challenge;
  }

  async challengesFor(modelId: string): Promise<ModelChallenge[]> {
    return this.dao.challengesFor(modelId);
  }

  async abstractionsFor(modelId: string): Promise<RelationAbstraction[]> {
    return this.abstractions.queryFor(modelId);
  }

  /** The sentence is the author's; the app only checks that two scenes were placed together. */
  async addAbstraction(sceneIds: string[], statement: string, modelId: string,
    now: number = Date.now()): Promise<AbstractionVerdict> {
    const item = createAbstraction(sceneIds, statement, modelId, now);
    const verdict = checkAbstraction(item);
    if (!verdict.accepted) {
      return verdict;
    }
    const model = await this.dao.queryById(modelId);
    if (model === null) {
      return { accepted: false, reason: '选一个模型，这句关系才有变量清单可进。' };
    }
    item.level = model.level;
    await this.abstractions.insert(item);
    return verdict;
  }

  /**
   * Taking a candidate in appends a variable to a new revision, which stays a draft until
   * the five steps hold. The candidate itself is never rewritten.
   */
  async promoteAbstraction(id: string, now: number = Date.now()): Promise<ModelVersion | null> {
    const item = await this.abstractions.queryById(id);
    if (item === null || item.status === 'promoted') {
      return null;
    }
    const model = await this.dao.queryById(item.modelId);
    if (model === null) {
      return null;
    }
    const variables: ModelVariable[] = model.variables.slice();
    variables.push({ key: item.id, statement: item.statement });
    const draft: ModelVersion = {
      id: `mv_${now}`,
      rootId: model.rootId,
      version: model.version + 1,
      title: model.title,
      statement: model.statement,
      variables: variables,
      scope: model.scope,
      falsification: model.falsification,
      unknowns: model.unknowns,
      supersedes: model.id,
      revisionReason: `并入关系句：${item.statement}`,
      failureTarget: '',
      failureSources: [],
      failureNote: '',
      preserved: [],
      keptCases: [],
      failingCase: '',
      coverage: [],
      status: 'draft_revision',
      level: model.level,
      createdAt: now
    };
    const revised = await this.revise(model.id, draft, now);
    if (revised !== null) {
      await this.abstractions.markPromoted(item.id, revised.id);
    }
    return revised;
  }
}