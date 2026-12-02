import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from '../components/Feedback';
import { HdsNavigationMenuItemOptions, TextStyleMode } from '@kit.UIDesignKit';
import { AppDestination } from '../components/AppDestination';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { OfficialListCard, OfficialListRow, OfficialSkeleton } from '../components/OfficialBlocks';
import { TextButton } from '../components/TextButton';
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

  /** Candidates shown on the current page; a keyword or module change resets to the first page. */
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
      .fontSize(OfficialTokens.font.bodyM)
      .fontColor(this.module === module ? OfficialTokens.color.onBrand : OfficialTokens.color.textPrimary)
      .padding({
        left: OfficialTokens.size.gapM,
        right: OfficialTokens.size.gapM,
        top: OfficialTokens.size.gapS,
        bottom: OfficialTokens.size.gapS
      })
      .constraintSize({ minHeight: OfficialTokens.size.touch })
      .margin({ right: OfficialTokens.metric.gapVp })
      .backgroundColor(this.module === module ? OfficialTokens.color.brand : OfficialTokens.color.secondary)
      .borderRadius(OfficialTokens.radius.button)
      .textAlign(TextAlign.Center)
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .onClick(() => {
        this.module = module;
        this.resetPaging();
      })
  }

  @Builder
  candidateRow(item: LinkCandidate, index: number) {
    OfficialListRow({
      inGroup: true,
      dividerTop: index > 0,
      a11yText: item.title.length > 0 ? item.title : '未命名记录',
      onTap: () => {
        this.toggle(item);
      }
    }) {
      Row({ space: OfficialTokens.metric.gapMVp }) {
        Text(this.isSelected(item) ? '✓' : '○')
          .fontSize(OfficialTokens.font.titleS)
          .fontColor(this.isSelected(item) ? OfficialTokens.color.brand : OfficialTokens.color.textTertiary)
          .width(OfficialTokens.size.rowIcon)
          .textAlign(TextAlign.Center)
        Column({ space: OfficialTokens.metric.tightGapVp }) {
          Row({ space: OfficialTokens.metric.gapVp }) {
            Text(item.title.length > 0 ? item.title : '未命名记录')
              .fontSize(OfficialTokens.font.bodyL)
              .fontWeight(FontWeight.Medium)
              .lineHeight(OfficialTokens.metric.lineBody)
              .fontColor(OfficialTokens.color.textPrimary)
              .layoutWeight(1)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            if (item.suggested) {
              Text('本周')
                .fontSize(OfficialTokens.font.captionL)
                .fontWeight(FontWeight.Medium)
                .fontColor(OfficialTokens.color.brand)
                .padding({
                  left: OfficialTokens.size.gapS,
                  right: OfficialTokens.size.gapS,
                  top: OfficialTokens.metric.gapSVp,
                  bottom: OfficialTokens.metric.gapSVp
                })
                .backgroundColor(OfficialTokens.color.secondary)
                .borderRadius(OfficialTokens.radius.small)
            }
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          Text(item.subtitle.length > 0 ? item.subtitle : '暂无说明')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .constraintSize({ minHeight: OfficialTokens.size.touch })
      .alignItems(VerticalAlign.Center)
    }
  }

  @Builder
  pickerBody() {
    if (this.isLoading) {
      Column() {
        OfficialSkeleton({ rowCount: 5, skeletonId: 'plan_link_loading' })
      }
      .width('100%')
      .height('100%')
      .padding({
        left: OfficialTokens.size.pageStart,
        right: OfficialTokens.size.pageEnd,
        top: OfficialTokens.size.gapL
      })
      .alignItems(HorizontalAlign.Start)
      .backgroundColor(Color.Transparent)
    } else {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        Scroll() {
          Row({ space: OfficialTokens.metric.gapVp }) {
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
          .backgroundColor(OfficialTokens.color.listCard)
          .borderRadius(OfficialTokens.radius.button)
          .onChange((value: string) => {
            this.keyword = value;
            this.resetPaging();
          })

        if (this.errorText.length > 0) {
          Column({ space: OfficialTokens.metric.gapMVp }) {
            Text(this.errorText)
              .id('plan_link_error')
              .fontSize(OfficialTokens.font.bodyM)
              .lineHeight(OfficialTokens.metric.lineBody)
              .fontColor(OfficialTokens.color.warning)
              .textAlign(TextAlign.Center)
              .width('100%')
            Text('请稍后重试，或换一个模块。')
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textTertiary)
              .textAlign(TextAlign.Center)
              .width('100%')
            TextButton({
              label: '重试',
              buttonId: 'plan_link_retry',
              muted: true,
              onTap: () => {
                this.errorText = '';
                this.isLoading = true;
                this.load(this.planId, this.nodeId, this.weekStart, this.weekEnd);
              }
            })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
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
              OfficialListCard() {
                ForEach(this.pagedCandidates(), (item: LinkCandidate, index: number) => {
                  this.candidateRow(item, index)
                }, (item: LinkCandidate) => `${this.keyOf(item)}_${this.isSelected(item) ? 1 : 0}`)
                if (this.hasMore()) {
                  OfficialListRow({
                    inGroup: true,
                    dividerTop: true,
                    a11yText: '加载更多'
                  }) {
                    Text(`加载更多（还有 ${this.visibleCandidates().length - this.visibleCount} 条）`)
                      .id('plan_link_more')
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.brand)
                      .width('100%')
                      .textAlign(TextAlign.Center)
                      .onClick(() => {
                        this.visibleCount = this.visibleCount + PAGE_SIZE;
                      })
                  }
                }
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
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
      }
      .width('100%')
      .height('100%')
      .padding({
        left: OfficialTokens.size.pageStart,
        right: OfficialTokens.size.pageEnd,
        top: OfficialTokens.size.gapM,
        bottom: OfficialTokens.size.pageEnd
      })
      .backgroundColor(Color.Transparent)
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
