import { AppTheme } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from '../components/Feedback';
import { HdsNavigationMenuItemOptions, TextStyleMode } from '@kit.UIDesignKit';
import { AppDestination } from '../components/AppDestination';
import { SectionCard } from '../components/SectionCard';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { PlanLinkModule } from '../model/PlanLinkModule';
import { PlanLink } from '../model/PlanLink';
import { PlanService } from '../plan';
import { mergePlanLinks } from '../plan/PlanLinkSelection';
import { LinkCandidate, markLinkSuggestions } from '../plan/PlanLinkCandidate';
import { loadPlanLinkCandidates, planLinkModuleLabel } from '../plan/PlanLinkCatalog';
import { PlanLinkPickerParams } from '../navigation/RouteParams';
import { planPreviewStore } from '../preview/PlanPreviewStore';

const MODULES: PlanLinkModule[] = [
  PlanLinkModule.NOTE,
  PlanLinkModule.PREDICTION,
  PlanLinkModule.REVIEW,
  PlanLinkModule.ANCHOR,
  PlanLinkModule.RELATION,
  PlanLinkModule.STATUS
];

const PAGE_SIZE = 30;

/** Selects records from the six modules for one plan node. */
@ComponentV2
export struct PlanLinkPickerPage {
  @Local module: PlanLinkModule = PlanLinkModule.NOTE;
  @Local candidates: LinkCandidate[] = [];
  @Local selectedKeys: string[] = [];
  @Local keyword: string = '';
  @Local visibleCount: number = PAGE_SIZE;
  @Local isLoading: boolean = true;
  @Local isSaving: boolean = false;
  @Local isPreview: boolean = false;
  @Local errorText: string = '';
  private planId: string = '';
  private nodeId: string = '';
  private weekStart: string = '';
  private weekEnd: string = '';
  private service: PlanService | null = null;
  private navStack: NavPathStack | null = null;
  private existingLinks: PlanLink[] = [];

  private keyOf(item: LinkCandidate): string {
    return `${item.module}:${item.targetId}`;
  }

  private async load(planId: string, nodeId: string, weekStart: string, weekEnd: string): Promise<void> {
    this.planId = planId;
    this.nodeId = nodeId;
    this.weekStart = weekStart;
    this.weekEnd = weekEnd;
    const hostContext = this.getUIContext().getHostContext();
    let links: PlanLink[] = [];
    if (hostContext === undefined) {
      this.isPreview = true;
      links = planPreviewStore.links(nodeId);
    } else {
      try {
        this.service = await PlanService.open(hostContext);
        links = await this.service.listLinks(nodeId);
      } catch (error) {
        this.isPreview = true;
        links = planPreviewStore.links(nodeId);
      }
    }
    const keys: string[] = [];
    for (const link of links) {
      keys.push(`${link.module}:${link.targetId}`);
    }
    this.selectedKeys = keys;
    this.existingLinks = links;
    try {
      this.candidates = await loadPlanLinkCandidates(hostContext, weekStart, weekEnd);
      this.applySuggestions(links);
    } catch (error) {
      this.candidates = [];
      this.errorText = '关联候选加载失败';
    }
    this.isLoading = false;
  }

  private applySuggestions(links: PlanLink[]): void {
    const relationIds: string[] = [];
    const tags: string[] = [];
    for (const link of links) {
      if (link.module === PlanLinkModule.RELATION) {
        relationIds.push(link.targetId);
      }
      for (const item of this.candidates) {
        if (item.module === link.module && item.targetId === link.targetId) {
          for (const relationId of item.relationIds) {
            relationIds.push(relationId);
          }
          for (const tag of item.tags) {
            tags.push(tag);
          }
        }
      }
    }
    this.candidates = markLinkSuggestions(this.candidates, this.weekStart, this.weekEnd, relationIds, tags);
  }

  private visibleCandidates(): LinkCandidate[] {
    const rows: LinkCandidate[] = [];
    const key = this.keyword.trim().toLowerCase();
    for (const item of this.candidates) {
      if (item.module !== this.module) {
        continue;
      }
      if (key.length === 0 || matchesKeyword(item, key)) {
        rows.push(item);
      }
    }
    return rows;
  }

  /** 当前页显示的候选；关键词与模块变化时重置到第一页。 */
  private pagedCandidates(): LinkCandidate[] {
    return this.visibleCandidates().slice(0, this.visibleCount);
  }

  private hasMore(): boolean {
    return this.visibleCandidates().length > this.visibleCount;
  }

  private resetPaging(): void {
    this.visibleCount = PAGE_SIZE;
  }

  private isSelected(item: LinkCandidate): boolean {
    return this.selectedKeys.includes(this.keyOf(item));
  }

  private toggle(item: LinkCandidate): void {
    const key = this.keyOf(item);
    const next: string[] = [];
    let removed = false;
    for (const existing of this.selectedKeys) {
      if (existing === key) {
        removed = true;
      } else {
        next.push(existing);
      }
    }
    if (!removed) {
      next.push(key);
    }
    this.selectedKeys = next;
  }

  private async save(): Promise<void> {
    if (this.isSaving) {
      return;
    }
    this.isSaving = true;
    try {
      const links = mergePlanLinks(this.planId, this.nodeId, this.existingLinks, this.candidates,
        this.selectedKeys);
      if (this.isPreview || this.service === null) {
        planPreviewStore.clearLinks(this.nodeId);
        for (const link of links) {
          planPreviewStore.addLink(link.planId, this.nodeId, link.module, link.targetId, link.label);
        }
      } else {
        await this.service.replaceLinks(this.nodeId, links);
      }
      if (this.navStack !== null) {
        this.navStack.pop(true);
      }
    } catch (error) {
      showFeedback(this.getUIContext(), '关联保存失败，请重试');
    } finally {
      this.isSaving = false;
    }
  }

  private saveMenuItems(): Array<HdsNavigationMenuItemOptions> {
    return [{
      content: {
        label: this.isSaving ? '保存中' : '保存',
        type: TextStyleMode.NORMAL,
        componentId: 'plan_link_save',
        isEnabled: !this.isSaving,
        action: () => {
          this.save();
        }
      }
    }];
  }

  @Builder
  moduleChip(module: PlanLinkModule) {
    Text(planLinkModuleLabel(module))
      .fontSize(AppTheme.font.body)
      .fontColor(this.module === module ? AppTheme.color.onPrimary : AppTheme.color.textSecondary)
      .padding({ left: AppTheme.spacing.s10, right: AppTheme.spacing.s10, top: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
      .backgroundColor(this.module === module ? AppTheme.color.primary : AppTheme.color.surfaceAlt)
      .borderRadius(AppTheme.radius.lg)
      .onClick(() => {
        this.module = module;
        this.resetPaging();
      })
  }

  @Builder
  candidateRow(item: LinkCandidate) {
    Row({ space: 8 }) {
      Text(this.isSelected(item) ? '✓' : '○')
        .fontSize(AppTheme.font.title)
        .fontColor(this.isSelected(item) ? AppTheme.color.primary : AppTheme.color.textMuted)
        .width(24)
        .textAlign(TextAlign.Center)
      Column({ space: 2 }) {
        Row({ space: 6 }) {
          Text(item.title.length > 0 ? item.title : '未命名记录')
            .fontSize(AppTheme.font.bodyStrong)
            .fontColor(AppTheme.color.text)
            .layoutWeight(1)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          if (item.suggested) {
            Text('本周')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.primaryDeep)
              .padding({ left: AppTheme.spacing.s6, right: AppTheme.spacing.s6, top: AppTheme.spacing.s2, bottom: AppTheme.spacing.s2 })
              .backgroundColor(AppTheme.color.tint)
              .borderRadius(AppTheme.radius.xs)
          }
        }
        .width('100%')
        Text(item.subtitle.length > 0 ? item.subtitle : '暂无说明')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({ top: AppTheme.spacing.s8, bottom: AppTheme.spacing.s8 })
    .onClick(() => {
      this.toggle(item);
    })
  }

  @Builder
  pickerBody() {
    if (this.isLoading) {
      Column() {
        LoadingProgress().width(OfficialTokens.size.tabIcon).height(OfficialTokens.size.tabIcon).color(AppTheme.color.primary)
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
    } else {
      Column({ space: 10 }) {
        Scroll() {
          Row({ space: 6 }) {
            ForEach(MODULES, (module: PlanLinkModule) => {
              this.moduleChip(module)
            }, (module: PlanLinkModule) => module)
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%')

        Search({ value: this.keyword, placeholder: '搜索标题、说明或标签' })
          .id('plan_link_search')
          .maxLength(40)
          .onChange((value: string) => {
            this.keyword = value;
            this.resetPaging();
          })

        if (this.errorText.length > 0) {
          Column({ space: 8 }) {
            Text(this.errorText)
              .fontSize(AppTheme.font.body)
              .fontColor(AppTheme.color.danger)
            Text('重试')
              .fontSize(AppTheme.font.body)
              .fontColor(AppTheme.color.primary)
              .onClick(() => {
                this.errorText = '';
                this.isLoading = true;
                this.load(this.planId, this.nodeId, this.weekStart, this.weekEnd);
              })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else if (this.visibleCandidates().length === 0) {
          Column() {
            NoteEmptyState({
              title: this.keyword.trim().length > 0
                ? '没有匹配的记录'
                : `${planLinkModuleLabel(this.module)}暂无记录`,
              hint: this.keyword.trim().length > 0 ? '换一个关键词再试' : '先到对应模块记一条，再回来关联',
              dashed: true
            })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else {
          Scroll() {
            Column() {
              ForEach(this.pagedCandidates(), (item: LinkCandidate) => {
                this.candidateRow(item)
              }, (item: LinkCandidate) => `${this.keyOf(item)}_${this.isSelected(item) ? 1 : 0}`)
              if (this.hasMore()) {
                Text(`加载更多（还有 ${this.visibleCandidates().length - this.visibleCount} 条）`)
                  .id('plan_link_more')
                  .fontSize(AppTheme.font.body)
                  .fontColor(AppTheme.color.primary)
                  .width('100%')
                  .textAlign(TextAlign.Center)
                  .padding({ top: AppTheme.spacing.s10, bottom: AppTheme.spacing.s10 })
                  .onClick(() => {
                    this.visibleCount = this.visibleCount + PAGE_SIZE;
                  })
              }
            }
            .width('100%')
          }
          .width('100%')
          .layoutWeight(1)
          .align(Alignment.TopStart)
          .scrollBar(BarState.Off)
        }

        Text(`已选 ${this.selectedKeys.length} 条`)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
      .width('100%')
      .height('100%')
      .padding({ left: AppTheme.spacing.s20, right: AppTheme.spacing.s20, top: AppTheme.spacing.s10, bottom: AppTheme.spacing.s16 })
    }
  }

  build() {
    AppDestination({
      route: 'plan_link_picker',
      title: '关联记录',
      content: () => {
        this.pickerBody()
      },
      menuItems: this.saveMenuItems(),
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
        if (context.pathInfo.param === undefined) {
          this.isLoading = false;
          return;
        }
        const params = context.pathInfo.param as PlanLinkPickerParams;
        this.load(params.planId, params.nodeId, params.weekStart, params.weekEnd);
      }
    })
  }
}

function matchesKeyword(item: LinkCandidate, keyword: string): boolean {
  if (item.title.toLowerCase().includes(keyword)) {
    return true;
  }
  if (item.subtitle.toLowerCase().includes(keyword)) {
    return true;
  }
  for (const tag of item.tags) {
    if (tag.toLowerCase().includes(keyword)) {
      return true;
    }
  }
  return false;
}
