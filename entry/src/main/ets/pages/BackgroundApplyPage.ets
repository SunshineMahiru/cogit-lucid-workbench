import { AppTheme, isDarkMode, resolveColorHex } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { officialSheetType } from '../components/OfficialSheets';
import { roleLineHeight } from '../theme/SurfaceSpec';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { SectionCard } from '../components/SectionCard';
import { ImageSourceSheet } from '../components/ImageSourceSheet';
import { fileUri } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import {
  BackgroundGroupState,
  BackgroundImageSource,
  PageBackgroundService
} from '../settings/PageBackgroundService';
import { PageBackgroundStore } from '../settings/PageBackgroundStore';
import { contrastHint, DARK_BODY_CONTRAST, MIN_BODY_CONTRAST } from '../theme/Contrast';

/** Lets the user send one staged image to a single page group, several groups, or all of them. */
@ComponentV2
export struct BackgroundApplyPage {
  @Local pendingPath: string = '';
  @Local states: BackgroundGroupState[] = [];
  @Local imageOpacity: number = 0.1;
  @Local isLoading: boolean = true;
  @Local busyKey: string = '';
  @Local selectedKeys: string[] = [];
  @Local showSourceSheet: boolean = false;
  @Local globalApplied: boolean = false;
  @Local surfaceAlpha: number = 1;
  /** Hidden until the destination surface supports translucency without transition bleed. */
  private readonly surfaceAlphaVisible: boolean = false;
  private navStack: NavPathStack = new NavPathStack();
  private hostContext: common.Context | null = null;

  aboutToAppear(): void {
    this.load();
  }

  private async load(): Promise<void> {
    this.hostContext = this.getUIContext().getHostContext() ?? null;
    if (this.hostContext === null) {
      this.isLoading = false;
      return;
    }
    try {
      this.pendingPath = await PageBackgroundService.getPending(this.hostContext);
      this.states = await PageBackgroundService.groupStates(this.hostContext);
      this.globalApplied = (await PageBackgroundService.getGlobal(this.hostContext)).length > 0;
      const store = await PageBackgroundStore.open(this.hostContext);
      this.imageOpacity = await store.getOpacity();
      await this.refreshAlpha();
    } catch (error) {
      this.states = [];
    } finally {
      this.isLoading = false;
    }
  }

  private async refreshStates(): Promise<void> {
    if (this.hostContext === null) {
      return;
    }
    this.states = await PageBackgroundService.groupStates(this.hostContext);
    this.globalApplied = (await PageBackgroundService.getGlobal(this.hostContext)).length > 0;
    await this.refreshAlpha();
  }

  /** Slider mirrors the group being edited, or the global value when nothing is selected. */
  private async refreshAlpha(): Promise<void> {
    if (this.hostContext === null) {
      return;
    }
    const key = this.selectedKeys.length > 0 ? this.selectedKeys[0] : '';
    this.surfaceAlpha = await PageBackgroundService.resolveAlpha(this.hostContext, key);
  }

  private async updateSurfaceAlpha(value: number): Promise<void> {
    this.surfaceAlpha = 1 - value / 100;
    if (this.hostContext === null) {
      return;
    }
    try {
      if (this.selectedKeys.length > 0) {
        for (const key of this.selectedKeys) {
          await PageBackgroundService.setGroupAlpha(this.hostContext, key, this.surfaceAlpha);
        }
      } else {
        await PageBackgroundService.setGlobalAlpha(this.hostContext, this.surfaceAlpha);
      }
    } catch (error) {
      showFeedback(this.getUIContext(), '透明度保存失败，请重试');
    }
  }

  private async resetSurfaceAlpha(): Promise<void> {
    if (this.hostContext === null) {
      return;
    }
    try {
      if (this.selectedKeys.length > 0) {
        for (const key of this.selectedKeys) {
          await PageBackgroundService.clearGroupAlpha(this.hostContext, key);
        }
      } else {
        await PageBackgroundService.resetAlpha(this.hostContext);
      }
      await this.refreshAlpha();
      showFeedback(this.getUIContext(), '已恢复跟随');
    } catch (error) {
      showFeedback(this.getUIContext(), '恢复失败，请重试');
    }
  }

  private async pickAgain(source: BackgroundImageSource): Promise<void> {
    if (this.hostContext === null || this.busyKey.length > 0) {
      return;
    }
    this.busyKey = 'pick';
    try {
      const path = await PageBackgroundService.replacePending(source, this.hostContext);
      if (path.length > 0) {
        this.pendingPath = path;
      }
    } catch (error) {
      showFeedback(this.getUIContext(), '图片读取失败，换一张或换格式再试');
    } finally {
      this.busyKey = '';
    }
  }

  private async applyToGlobal(): Promise<void> {
    if (this.hostContext === null || this.pendingPath.length === 0 || this.busyKey.length > 0) {
      return;
    }
    this.busyKey = 'global';
    try {
      await PageBackgroundService.applyToGlobal(this.pendingPath, this.hostContext);
      this.selectedKeys = [];
      await this.refreshStates();
      showFeedback(this.getUIContext(), '已设为全部页面的默认背景');
    } catch (error) {
      showFeedback(this.getUIContext(), '设置失败，请重试');
    } finally {
      this.busyKey = '';
    }
  }

  private async applyTo(group: string, label: string): Promise<void> {
    if (this.hostContext === null || this.pendingPath.length === 0 || this.busyKey.length > 0) {
      return;
    }
    this.busyKey = group;
    try {
      await PageBackgroundService.applyToGroup(group, this.pendingPath, this.hostContext);
      await this.refreshStates();
      showFeedback(this.getUIContext(), `已应用到${label}`);
    } catch (error) {
      showFeedback(this.getUIContext(), '应用失败，请重试');
    } finally {
      this.busyKey = '';
    }
  }

  private async applyToEveryGroup(): Promise<void> {
    if (this.hostContext === null || this.pendingPath.length === 0 || this.busyKey.length > 0) {
      return;
    }
    this.busyKey = 'all';
    try {
      await PageBackgroundService.applyToAll(this.pendingPath, this.hostContext);
      this.selectedKeys = [];
      await this.refreshStates();
      showFeedback(this.getUIContext(), '已应用到全部页面');
    } catch (error) {
      showFeedback(this.getUIContext(), '应用失败，请重试');
    } finally {
      this.busyKey = '';
    }
  }

  private isSelected(key: string): boolean {
    return this.selectedKeys.includes(key);
  }

  private toggleSelected(key: string): void {
    const next: string[] = [];
    let removed = false;
    for (const item of this.selectedKeys) {
      if (item === key) {
        removed = true;
      } else {
        next.push(item);
      }
    }
    if (!removed) {
      next.push(key);
    }
    this.selectedKeys = next;
    this.refreshAlpha();
  }

  private async applyToSelected(): Promise<void> {
    if (this.hostContext === null || this.pendingPath.length === 0 || this.busyKey.length > 0 ||
      this.selectedKeys.length === 0) {
      return;
    }
    this.busyKey = 'selected';
    try {
      for (const key of this.selectedKeys) {
        await PageBackgroundService.applyToGroup(key, this.pendingPath, this.hostContext);
      }
      const count = this.selectedKeys.length;
      this.selectedKeys = [];
      await this.refreshStates();
      showFeedback(this.getUIContext(), `已应用到 ${count} 个页面`);
    } catch (error) {
      showFeedback(this.getUIContext(), '应用失败，请重试');
    } finally {
      this.busyKey = '';
    }
  }

  private async clearGroup(group: string, label: string): Promise<void> {
    if (this.hostContext === null || this.busyKey.length > 0) {
      return;
    }
    this.busyKey = group;
    try {
      await PageBackgroundService.clear(group, this.hostContext);
      await this.refreshStates();
      showFeedback(this.getUIContext(), `已清除${label}的背景`);
    } catch (error) {
      showFeedback(this.getUIContext(), '清除失败，请重试');
    } finally {
      this.busyKey = '';
    }
  }

  private async clearGlobalImage(): Promise<void> {
    if (this.hostContext === null || this.busyKey.length > 0) {
      return;
    }
    this.busyKey = 'clearGlobal';
    try {
      await PageBackgroundService.clearGlobal(this.hostContext);
      await this.refreshStates();
      showFeedback(this.getUIContext(), '已清除全局默认背景');
    } catch (error) {
      showFeedback(this.getUIContext(), '清除失败，请重试');
    } finally {
      this.busyKey = '';
    }
  }

  private async clearEveryGroup(): Promise<void> {
    if (this.hostContext === null || this.busyKey.length > 0) {
      return;
    }
    this.busyKey = 'clearAll';
    try {
      await PageBackgroundService.clearAll(this.hostContext);
      await this.refreshStates();
      showFeedback(this.getUIContext(), '已清除全部页面背景');
    } catch (error) {
      showFeedback(this.getUIContext(), '清除失败，请重试');
    } finally {
      this.busyKey = '';
    }
  }

  private confirmPlainReset(): void {
    this.getUIContext().showAlertDialog({
      title: '恢复默认纯色底？',
      message: '会清除全部页面的背景图片，并把浓淡恢复为 10%。',
      primaryButton: {
        value: '恢复',
        action: () => {
          this.applyPlainReset();
        }
      },
      secondaryButton: {
        value: '取消',
        action: () => {
        }
      }
    });
  }

  private async applyPlainReset(): Promise<void> {
    if (this.hostContext === null) {
      return;
    }
    try {
      await PageBackgroundService.clearAll(this.hostContext);
      await PageBackgroundService.setOpacity(this.hostContext, 0.1);
      this.imageOpacity = 0.1;
      await this.refreshStates();
      showFeedback(this.getUIContext(), '已恢复默认纯色底');
    } catch (error) {
      showFeedback(this.getUIContext(), '恢复失败，请重试');
    }
  }

  private async updateOpacity(value: number): Promise<void> {
    this.imageOpacity = value / 100;
    if (this.hostContext === null) {
      return;
    }
    try {
      await PageBackgroundService.setOpacity(this.hostContext, this.imageOpacity);
    } catch (error) {
    }
  }

  private async finish(): Promise<void> {
    if (this.hostContext !== null) {
      await PageBackgroundService.discardPending(this.hostContext);
    }
    this.navStack.pop();
  }

  private appliedCount(): number {
    let total = 0;
    for (const state of this.states) {
      if (state.applied) {
        total += 1;
      }
    }
    return total;
  }

  private contrastLine(): string {
    const textHex = resolveColorHex(AppTheme.color.textStrong, this.hostContext);
    const pageHex = resolveColorHex(AppTheme.color.page, this.hostContext);
    if (textHex.length === 0 || pageHex.length === 0) {
      return '对比度待背景就绪后计算';
    }
    const threshold = isDarkMode() ? DARK_BODY_CONTRAST : MIN_BODY_CONTRAST;
    return contrastHint(textHex, pageHex, 1 - this.imageOpacity, threshold);
  }

  @Builder
  sourceSheet() {
    ImageSourceSheet({
      onPick: (source: BackgroundImageSource) => {
        this.showSourceSheet = false;
        this.pickAgain(source);
      }
    })
  }

  build() {
    AppDestination({
      route: 'background',
      title: '页面背景',
      content: () => {
        this.backgroundBody();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
      },
      onDestinationShown: () => {
        this.refreshStates();
      }
    })
  }

  @Builder
  backgroundBody() {
      Column() {
        if (this.isLoading) {
          Column() {
            LoadingProgress()
              .width(OfficialTokens.size.tabIcon)
              .height(OfficialTokens.size.tabIcon)
              .color(AppTheme.color.primary)
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
          .backgroundColor(Color.Transparent)
        } else {
          Scroll() {
            Column({ space: 12 }) {
              SectionCard() {
                Column({ space: 10 }) {
                  Text('待应用的图片')
                    .fontSize(AppTheme.font.subtitle)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(AppTheme.color.text)
                    .width('100%')
                  if (this.pendingPath.length > 0) {
                    Image(fileUri.getUriFromPath(this.pendingPath))
                      .width('100%')
                      .height(190)
                      .objectFit(ImageFit.Cover)
                      .borderRadius(OfficialTokens.metric.radiusCardVp)
                      .opacity(this.imageOpacity + 0.35)
                      .accessibilityText('待应用的页面背景预览')
                      .onError(() => {
                        this.pendingPath = '';
                      })
                  } else {
                    Column() {
                      Text('还没有可应用的图片')
                        .fontSize(AppTheme.font.bodyStrong)
                        .fontColor(AppTheme.color.textSecondary)
                      Text('从相册、相机或文件选一张，再决定用在哪几个页面')
                        .fontSize(AppTheme.font.body)
                        .fontColor(AppTheme.color.textMuted)
                        .margin({ top: AppTheme.spacing.s4 })
                    }
                    .width('100%')
                    .height(96)
                    .justifyContent(FlexAlign.Center)
                    .backgroundColor(AppTheme.color.surfaceAlt)
                    .borderRadius(OfficialTokens.metric.radiusCardVp)
                  }
                  Row({ space: 8 }) {
                    Text(this.busyKey === 'pick' ? '读取中…' : '重新选择图片')
                      .fontSize(AppTheme.font.bodyStrong)
                      .fontColor(AppTheme.color.primary)
                      .padding({ left: AppTheme.spacing.s12, right: AppTheme.spacing.s12, top: AppTheme.spacing.s8, bottom: AppTheme.spacing.s8 })
                      .backgroundColor(AppTheme.color.tint)
                      .borderRadius(AppTheme.radius.sm)
                      .accessibilityText('重新选择背景图片来源')
                      .onClick(() => {
                        this.showSourceSheet = true;
                      })
                    Blank()
                    Text(`覆盖 ${this.appliedCount()} 个页面`)
                      .fontSize(AppTheme.font.body)
                      .fontColor(AppTheme.color.textMuted)
                  }
                  .width('100%')
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }

              SectionCard() {
                Column({ space: 8 }) {
                  Text('全部页面（默认）')
                    .fontSize(AppTheme.font.subtitle)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(AppTheme.color.text)
                    .width('100%')
                  Text('设为默认后，没有单独设置的模块都跟这张图；以后新增的模块也自动继承。')
                    .fontSize(AppTheme.font.body)
                    .lineHeight(roleLineHeight('body'))
                    .fontColor(AppTheme.color.textSecondary)
                    .width('100%')
                  Row({ space: 8 }) {
                    Text(this.globalApplied ? '已设置' : '未设置')
                      .fontSize(AppTheme.font.caption)
                      .fontColor(this.globalApplied ? AppTheme.color.success : AppTheme.color.textMuted)
                      .padding({ left: AppTheme.spacing.s6, right: AppTheme.spacing.s6, top: AppTheme.spacing.s2, bottom: AppTheme.spacing.s2 })
                      .backgroundColor(this.globalApplied ? AppTheme.color.successSurface : AppTheme.color.surfaceAlt)
                      .borderRadius(AppTheme.radius.sm)
                    Blank()
                    if (this.globalApplied) {
                      Text('清除')
                        .fontSize(AppTheme.font.body)
                        .fontColor(AppTheme.color.danger)
                        .padding({ left: AppTheme.spacing.s8, right: AppTheme.spacing.s8, top: AppTheme.spacing.s4, bottom: AppTheme.spacing.s4 })
                        .accessibilityText('清除全局默认背景')
                        .onClick(() => {
                          this.clearGlobalImage();
                        })
                    }
                    Text(this.busyKey === 'global' ? '设置中…' : '设为默认')
                      .fontSize(AppTheme.font.body)
                      .fontColor(this.pendingPath.length > 0 ?
                        AppTheme.color.onPrimary : AppTheme.color.onPrimaryDisabled)
                      .padding({ left: AppTheme.spacing.s10, right: AppTheme.spacing.s10, top: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
                      .backgroundColor(this.pendingPath.length > 0 ? AppTheme.color.primary : AppTheme.color.primaryDisabled)
                      .borderRadius(AppTheme.radius.control)
                      .accessibilityText('把背景设为全部页面的默认背景')
                      .onClick(() => {
                        this.applyToGlobal();
                      })
                  }
                  .width('100%')
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }

              SectionCard() {
                Column({ space: 10 }) {
                  Text('应用到哪些页面')
                    .fontSize(AppTheme.font.subtitle)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(AppTheme.color.text)
                    .width('100%')
                  Text('点右侧按钮把这张图设为该模块所有页面的背景；同一模块内共享一张图。')
                    .fontSize(AppTheme.font.body)
                    .lineHeight(roleLineHeight('body'))
                    .fontColor(AppTheme.color.textSecondary)
                    .width('100%')
                  ForEach(this.states, (state: BackgroundGroupState) => {
                    Row({ space: 8 }) {
                      Text(this.isSelected(state.key) ? '✓' : '')
                        .fontSize(AppTheme.font.bodyStrong)
                        .fontColor(AppTheme.color.onPrimary)
                        .width(22)
                        .height(22)
                        .textAlign(TextAlign.Center)
                        .borderRadius(AppTheme.radius.sm)
                        .border({
                          width: 1,
                          color: this.isSelected(state.key) ? AppTheme.color.primary : AppTheme.color.borderStrong
                        })
                        .backgroundColor(this.isSelected(state.key) ? AppTheme.color.primary : Color.Transparent)
                        .accessibilityText(this.isSelected(state.key) ? `取消选择${state.label}` : `选择${state.label}`)
                        .onClick(() => {
                          this.toggleSelected(state.key);
                        })
                      Text(state.label)
                        .fontSize(AppTheme.font.bodyStrong)
                        .fontColor(AppTheme.color.text)
                      Text(state.own ? '单独设置' : (state.following ? '跟随全局' : '未应用'))
                        .fontSize(AppTheme.font.caption)
                        .fontColor(state.own ? AppTheme.color.success :
                          (state.following ? AppTheme.color.primary : AppTheme.color.textMuted))
                        .padding({ left: AppTheme.spacing.s6, right: AppTheme.spacing.s6, top: AppTheme.spacing.s2, bottom: AppTheme.spacing.s2 })
                        .backgroundColor(state.own ? AppTheme.color.successSurface :
                          (state.following ? AppTheme.color.tint : AppTheme.color.surfaceAlt))
                        .borderRadius(AppTheme.radius.sm)
                      Blank()
                      if (state.own) {
                        Text('清除')
                          .fontSize(AppTheme.font.body)
                          .fontColor(AppTheme.color.danger)
                          .padding({ left: AppTheme.spacing.s8, right: AppTheme.spacing.s8, top: AppTheme.spacing.s4, bottom: AppTheme.spacing.s4 })
                          .accessibilityText(`清除${state.label}的页面背景`)
                          .onClick(() => {
                            this.clearGroup(state.key, state.label);
                          })
                      }
                      Text(this.busyKey === state.key ? '处理中…' :
                        (this.pendingPath.length > 0 ? '应用' : '选图'))
                        .fontSize(AppTheme.font.body)
                        .fontColor(this.pendingPath.length > 0 ?
                          AppTheme.color.onPrimary : AppTheme.color.onPrimaryDisabled)
                        .padding({ left: AppTheme.spacing.s10, right: AppTheme.spacing.s10, top: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
                        .backgroundColor(this.pendingPath.length > 0 ? AppTheme.color.primary : AppTheme.color.primaryDisabled)
                        .borderRadius(AppTheme.radius.control)
                        .accessibilityText(`把背景应用到${state.label}`)
                        .onClick(() => {
                          if (this.pendingPath.length === 0) {
                            this.showSourceSheet = true;
                          } else {
                            this.applyTo(state.key, state.label);
                          }
                        })
                    }
                    .width('100%')
                    .padding({ top: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
                  }, (state: BackgroundGroupState) => `${state.key}-${state.applied}`)

                  Row({ space: 8 }) {
                    Text(this.busyKey === 'selected' ? '应用中…' : `应用到已选（${this.selectedKeys.length}）`)
                      .fontSize(AppTheme.font.bodyStrong)
                      .fontColor(this.selectedKeys.length > 0 && this.pendingPath.length > 0 ?
                        AppTheme.color.onPrimary : AppTheme.color.onPrimaryDisabled)
                      .textAlign(TextAlign.Center)
                      .layoutWeight(1)
                      .padding({ top: AppTheme.spacing.s10, bottom: AppTheme.spacing.s10 })
                      .backgroundColor(this.selectedKeys.length > 0 && this.pendingPath.length > 0 ?
                        AppTheme.color.primary : AppTheme.color.primaryDisabled)
                      .borderRadius(AppTheme.radius.control)
                      .accessibilityText('把背景应用到已勾选的页面')
                      .onClick(() => {
                        this.applyToSelected();
                      })
                    Text(this.busyKey === 'all' ? '应用中…' : '全部应用')
                      .fontSize(AppTheme.font.bodyStrong)
                      .fontColor(AppTheme.color.text)
                      .textAlign(TextAlign.Center)
                      .layoutWeight(1)
                      .padding({ top: AppTheme.spacing.s10, bottom: AppTheme.spacing.s10 })
                      .backgroundColor(AppTheme.color.surfaceAlt)
                      .borderRadius(AppTheme.radius.control)
                      .accessibilityText('把背景应用到全部页面')
                      .onClick(() => {
                        this.applyToEveryGroup();
                      })
                  }
                  .width('100%')
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }

              if (this.surfaceAlphaVisible) {
              SectionCard() {
                Column({ space: 8 }) {
                  Text('页面透明度')
                    .fontSize(AppTheme.font.subtitle)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(AppTheme.color.text)
                    .width('100%')
                  Text(this.selectedKeys.length > 0 ?
                    `作用于已选的 ${this.selectedKeys.length} 个页面；取消勾选后改的是全局值。` :
                    '作用于全部页面；勾选上面的页面可以对单个模块单独设置。')
                    .fontSize(AppTheme.font.body)
                    .lineHeight(roleLineHeight('body'))
                    .fontColor(AppTheme.color.textSecondary)
                    .width('100%')
                  Row({ space: 8 }) {
                    Text('不透明')
                      .fontSize(AppTheme.font.body)
                      .fontColor(AppTheme.color.textMuted)
                    Slider({
                      value: (1 - this.surfaceAlpha) * 100,
                      min: 0,
                      max: 60,
                      step: 1
                    })
                      .layoutWeight(1)
                      .selectedColor(AppTheme.color.primary)
                      .onChange((value: number) => {
                        this.updateSurfaceAlpha(value);
                      })
                    Text(`${Math.round((1 - this.surfaceAlpha) * 100)}%`)
                      .fontSize(AppTheme.font.caption)
                      .fontColor(AppTheme.color.textMuted)
                      .width(36)
                      .textAlign(TextAlign.End)
                  }
                  .width('100%')
                  Row() {
                    Text('没有图片也生效，透出页面后方的底色或壁纸。')
                      .fontSize(AppTheme.font.caption)
                      .fontColor(AppTheme.color.textMuted)
                      .layoutWeight(1)
                    Text('恢复跟随')
                      .fontSize(AppTheme.font.body)
                      .fontColor(AppTheme.color.primary)
                      .padding({ left: AppTheme.spacing.s8, right: AppTheme.spacing.s8, top: AppTheme.spacing.s4, bottom: AppTheme.spacing.s4 })
                      .accessibilityText('把页面透明度恢复为跟随全局或不透明')
                      .onClick(() => {
                        this.resetSurfaceAlpha();
                      })
                  }
                  .width('100%')
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }
              }

              SectionCard() {
                Column({ space: 8 }) {
                  Text('背景浓淡')
                    .fontSize(AppTheme.font.subtitle)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(AppTheme.color.text)
                    .width('100%')
                  Row({ space: 8 }) {
                    Text('淡')
                      .fontSize(AppTheme.font.body)
                      .fontColor(AppTheme.color.textMuted)
                    Slider({
                      value: this.imageOpacity * 100,
                      min: 4,
                      max: 30,
                      step: 1
                    })
                      .layoutWeight(1)
                      .selectedColor(AppTheme.color.primary)
                      .onChange((value: number) => {
                        this.updateOpacity(value);
                      })
                    Text(`${Math.round(this.imageOpacity * 100)}%`)
                      .fontSize(AppTheme.font.caption)
                      .fontColor(AppTheme.color.textMuted)
                      .width(36)
                      .textAlign(TextAlign.End)
                  }
                  .width('100%')
                  Text('数值越高图片越明显，正文可读性会相应下降。')
                    .fontSize(AppTheme.font.body)
                    .fontColor(AppTheme.color.textSecondary)
                    .width('100%')
                  Text(this.contrastLine())
                    .id('background_contrast_hint')
                    .fontSize(AppTheme.font.caption)
                    .lineHeight(roleLineHeight('note'))
                    .fontColor(AppTheme.color.textMuted)
                    .width('100%')
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }

              SectionCard() {
                Column({ space: 6 }) {
                  Row({ space: 8 }) {
                    Text('清除全部背景图片')
                      .fontSize(AppTheme.font.bodyStrong)
                      .fontColor(AppTheme.color.danger)
                      .accessibilityText('清除全部页面的背景图片')
                      .onClick(() => {
                        this.clearEveryGroup();
                      })
                    Blank()
                    Text('恢复默认纯色底')
                      .fontSize(AppTheme.font.body)
                      .fontColor(AppTheme.color.primary)
                      .id('background_reset_plain')
                      .onClick(() => {
                        this.confirmPlainReset();
                      })
                  }
                  .width('100%')
                }
                .width('100%')
              }
            }
            .width('100%')
            .padding(AppTheme.spacing.page)
          }
          .layoutWeight(1)
          .scrollBar(BarState.Off)

          Column() {
            Text('完成')
              .fontSize(AppTheme.font.subtitle)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppTheme.color.onPrimary)
              .width('100%')
              .textAlign(TextAlign.Center)
              .padding({ top: AppTheme.spacing.s12, bottom: AppTheme.spacing.s12 })
              .backgroundColor(AppTheme.color.primary)
              .borderRadius(AppTheme.radius.control)
              .accessibilityText('完成背景设置并返回')
              .onClick(() => {
                this.finish();
              })
          }
          .width('100%')
          .padding({ left: AppTheme.spacing.page, right: AppTheme.spacing.page, top: AppTheme.spacing.s8, bottom: AppTheme.spacing.s24 })
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(Color.Transparent)
      .bindSheet($$this.showSourceSheet, this.sourceSheet(), {
        height: 300,
        dragBar: false,
        showClose: true,
        preferType: officialSheetType(this.getUIContext()),
        maskColor: OfficialTokens.color.mask,
        backgroundColor: AppTheme.color.surface
      })
  }
}
