import { common } from '@kit.AbilityKit';
import { DbHelper } from '../db/DbHelper';
import { RunTemplateDao } from '../db/dao/RunTemplateDao';
import { RunTemplate, createTemplate } from '../model/RunTemplate';
import { TemplateVerdict, checkTemplate, moveTemplate, orderTemplates } from '../analysis/run/Templates';

/** Saving, ordering and deleting the author's own arrangements; no recommendation anywhere. */
export class RunTemplateService {
  private templates: RunTemplateDao;

  private constructor(templates: RunTemplateDao) {
    this.templates = templates;
  }

  static async open(context: common.Context): Promise<RunTemplateService> {
    const store = await DbHelper.init(context);
    return new RunTemplateService(new RunTemplateDao(store));
  }

  async create(name: string, now: number = Date.now()): Promise<RunTemplate> {
    const existing = await this.templates.queryAll();
    const template = createTemplate(name, now);
    template.sortOrder = existing.length;
    await this.templates.insert(template);
    return template;
  }

  async list(): Promise<RunTemplate[]> {
    return orderTemplates(await this.templates.queryAll());
  }

  async save(template: RunTemplate): Promise<TemplateVerdict> {
    const verdict = checkTemplate(template);
    if (!verdict.accepted) {
      return verdict;
    }
    await this.templates.update(template);
    return verdict;
  }

  async remove(id: string): Promise<void> {
    await this.templates.remove(id);
  }

  /** Reordering writes only the order column of each template. */
  async move(id: string, delta: number): Promise<void> {
    const ordered = moveTemplate(await this.templates.queryAll(), id, delta);
    for (const item of ordered) {
      await this.templates.update(item);
    }
  }
}