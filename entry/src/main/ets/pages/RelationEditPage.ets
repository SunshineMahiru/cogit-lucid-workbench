import { AppTheme } from '../theme/AppTheme';
import { AppDestination } from '../components/AppDestination';
import { SectionCard } from '../components/SectionCard';
import { RelationService, trustLevelText } from '../relation';
import { RelationEditParams } from '../navigation/RouteParams';
import { TrustLevel } from '../model/TrustLevel';
import { SecurityLevel } from '../model/SecurityLevel';
import { securityLevelText } from '../note';
import { notifyHomeRefresh } from '../app/HomeRefreshBus';

/** Creates or edits one relation profile; interaction logs stay on the detail page. */
@ComponentV2
export struct RelationEditPage {
  @Local name: string = '';
  @Local trustLevel: TrustLevel = TrustLevel.FRIENDLY;
  @Local notes: string = '';
  @Local forbidAnalysis: boolean = false;
  @Local correction: string = '';
  @Local level: SecurityLevel = SecurityLevel.LOCAL_ONLY;
  @Local relationMoreOpen: boolean = false;
  @Local isLoading: boolean = true;
  @Local isSaving: boolean = false;
  @Local isDirty: boolean = false;
  @Local isEditing: boolean = false;
  @Local errorText: string = '';
  @Local isPreview: boolean = false;
  private relationId: string | null = null;
  private navStack: NavPathStack | null = null;

  private async load(relationId: string | null): Promise<void> {
    this.relationId = relationId;
    this.isEditing = relationId !== null;
    if (relationId === null) {
      this.isLoading = false;
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.isPreview = true;
      this.isLoading = false;
      this.errorText = '演示模式下不能编辑关系';
      return;
    }
    try {
      const service = await RelationService.open(hostContext);
      const detail = await service.find(relationId);
      if (detail !== null) {
        this.name = detail.name;
        this.trustLevel = detail.trustLevel;
        this.notes = detail.notes;
        this.forbidAnalysis = detail.forbidAnalysis;
        this.correction = detail.correction;
        this.level = detail.level;
        this.relationMoreOpen = this.notes.length > 0 || this.correction.length > 0
          || this.forbidAnalysis || this.level !== SecurityLevel.LOCAL_ONLY;
      } else {
        this.errorText = '关系记录不存在';
      }
    } catch (error) {
      this.errorText = '关系加载失败';
    } finally {
      this.isLoading = false;
    }
  }

  private async save(): Promise<void> {
    if (this.isSaving || this.isPreview) {
      return;
    }
    if (this.name.trim().length === 0) {
      this.errorText = '请填写关系名称';
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.errorText = '运行环境未就绪';
      return;
    }
    this.isSaving = true;
    this.errorText = '';
    try {
      const service = await RelationService.open(hostContext);
      await service.save(this.relationId, this.name, this.trustLevel, false,
        this.forbidAnalysis, this.level, this.notes, this.correction);
      notifyHomeRefresh();
      this.getUIContext().getPromptAction().showToast({ message: '关系已保存' });
      this.isDirty = false;
      if (this.navStack !== null) {
        this.navStack.pop(true);
      }
    } catch (error) {
      this.errorText = '保存失败，请重试';
    } finally {
      this.isSaving = false;
    }
  }

  @Builder
  trustChip(level: TrustLevel) {
    Text(trustLevelText(level))
      .fontSize(AppTheme.font.bodyStrong)
      .fontColor(this.trustLevel === level ? AppTheme.color.onPrimary : AppTheme.color.text)
      .padding({ left: AppTheme.spacing.s12, right: AppTheme.spacing.s12, top: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
      .backgroundColor(this.trustLevel === level ? AppTheme.color.primary : AppTheme.color.chip)
      .borderRadius(AppTheme.radius.lg)
      .onClick(() => {
        this.trustLevel = level;
        this.isDirty = true;
      })
  }

  @Builder
  levelChip(level: SecurityLevel) {
    Text(securityLevelText(level))
      .fontSize(AppTheme.font.bodyStrong)
      .fontColor(this.level === level ? AppTheme.color.onPrimary : AppTheme.color.text)
      .padding({ left: AppTheme.spacing.s12, right: AppTheme.spacing.s12, top: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
      .backgroundColor(this.level === level ? AppTheme.color.primary : AppTheme.color.chip)
      .borderRadius(AppTheme.radius.lg)
      .onClick(() => {
        this.level = level;
        this.isDirty = true;
      })
  }

  @Builder
  flagChip(label: string, value: boolean, onToggle: () => void) {
    Text(value ? `${label} · 已开启` : `${label} · 未开启`)
      .fontSize(AppTheme.font.body)
      .fontColor(value ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary)
      .padding({ left: AppTheme.spacing.s10, right: AppTheme.spacing.s10, top: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
      .backgroundColor(value ? AppTheme.color.tint : AppTheme.color.chip)
      .borderRadius(AppTheme.radius.md)
      .onClick(onToggle)
  }

  @Builder
  saveMenu() {
    Row() {
      Text(this.isSaving ? '保存中' : '保存')
        .fontSize(AppTheme.font.subtitle)
        .fontColor(this.isPreview ? AppTheme.color.textMuted : AppTheme.color.primary)
        .padding({ left: AppTheme.spacing.s12, right: AppTheme.spacing.s16 })
        .onClick(() => {
          this.save();
        })
    }
    .height(56)
    .alignItems(VerticalAlign.Center)
  }

  build() {
    AppDestination({
      route: 'relation_edit',
      title: this.isEditing ? '编辑关系' : '新建关系',
      content: () => {
        this.relationEditBody();
      },
      menus: () => {
        this.saveMenu();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
        const params = context.pathInfo.param as RelationEditParams;
        this.load(params.relationId);
      },
      onDestinationBackPressed: () => {
        if (!this.isDirty) {
          return false;
        }
        this.getUIContext().showAlertDialog({
          title: '放弃这条关系？',
          message: '已填写的内容不会保存。',
          primaryButton: {
            value: '继续编辑',
            action: () => {
            }
          },
          secondaryButton: {
            value: '放弃',
            action: () => {
              this.isDirty = false;
              if (this.navStack !== null) {
                this.navStack.pop();
              }
            }
          }
        });
        return true;
      }
    })
  }

  @Builder
  relationEditBody() {
      if (this.isLoading) {
        Column() {
          LoadingProgress()
            .width(32)
            .height(32)
            .color(AppTheme.color.primary)
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor(Color.Transparent)
      } else {
        Scroll() {
          Column({ space: 12 }) {
            Text('课程版只保存化名。先给这段关系一个称呼，再标出你能谈到哪一层；互动记录在详情页补充。')
              .fontSize(AppTheme.font.body)
              .lineHeight(18)
              .fontColor(AppTheme.color.textSecondary)
              .width('100%')

            SectionCard() {
              Column({ space: 6 }) {
                Text('名称')
                  .fontSize(AppTheme.font.body)
                  .fontColor(AppTheme.color.textSecondary)
                  .width('100%')
                Text('用化名或代号，列表与导出都用它。')
                  .fontSize(AppTheme.font.caption)
                  .fontColor(AppTheme.color.textMuted)
                  .width('100%')
                TextInput({ text: this.name, placeholder: '例如：示例·甲' })
                  .maxLength(40)
                  .backgroundColor(AppTheme.color.surfaceAlt)
                  .onChange((value: string) => {
                    this.name = value;
                    this.isDirty = true;
                  })
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            SectionCard() {
              Column({ space: 8 }) {
                Text('披露层级')
                  .fontSize(AppTheme.font.body)
                  .fontColor(AppTheme.color.textSecondary)
                  .width('100%')
                Text('友好：日常往来；真诚：可以表达真实想法；透明：可以共同承担敏感材料。层级只说明你能谈到哪一层，不代表可以推断对方动机。')
                  .fontSize(AppTheme.font.caption)
                  .lineHeight(15)
                  .fontColor(AppTheme.color.textMuted)
                  .width('100%')
                Row({ space: 8 }) {
                  this.trustChip(TrustLevel.FRIENDLY)
                  this.trustChip(TrustLevel.SINCERE)
                  this.trustChip(TrustLevel.TRANSPARENT)
                }
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            Row() {
              Text(this.relationMoreOpen ? '收起' : '更多（可选）')
                .fontSize(AppTheme.font.body)
                .fontColor(AppTheme.color.primary)
                .layoutWeight(1)
              SymbolGlyph($r('sys.symbol.chevron_down'))
                .fontSize(14)
                .fontColor([AppTheme.color.primary])
                .rotate({ angle: this.relationMoreOpen ? 180 : 0 })
            }
            .id('relation_more_toggle')
            .width('100%')
            .height(40)
            .padding({ left: AppTheme.spacing.s12, right: AppTheme.spacing.s12 })
            .backgroundColor(AppTheme.color.surface)
            .borderRadius(AppTheme.radius.md)
            .onClick(() => {
              this.relationMoreOpen = !this.relationMoreOpen;
            })

            if (this.relationMoreOpen) {
              SectionCard() {
                Column({ space: 8 }) {
                  Text('默认密级')
                    .fontSize(AppTheme.font.body)
                    .fontColor(AppTheme.color.textSecondary)
                    .width('100%')
                  Text('本地：只在设备上；可分析：切到模型档后可进入上下文；封存：不进入汇总与导出。')
                    .fontSize(AppTheme.font.caption)
                    .lineHeight(15)
                    .fontColor(AppTheme.color.textMuted)
                    .width('100%')
                  Row({ space: 8 }) {
                    this.levelChip(SecurityLevel.LOCAL_ONLY)
                    this.levelChip(SecurityLevel.ANALYZABLE)
                    this.levelChip(SecurityLevel.SEALED)
                  }
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }

              SectionCard() {
                Column({ space: 8 }) {
                  Text('披露与引用边界')
                    .fontSize(AppTheme.font.body)
                    .fontColor(AppTheme.color.textSecondary)
                    .width('100%')
                  Text('本应用不推断对方动机、人格或关系结局。对方的话与自己的推测分开记录，引用范围按每条互动单独设置。')
                    .fontSize(AppTheme.font.caption)
                    .lineHeight(15)
                    .fontColor(AppTheme.color.textMuted)
                    .width('100%')
                  this.flagChip('禁止任何动机推断', this.forbidAnalysis, () => {
                    this.forbidAnalysis = !this.forbidAnalysis;
                    this.isDirty = true;
                  })
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }

              SectionCard() {
                Column({ space: 6 }) {
                  Text('对方怎样纠正了我的理解')
                    .fontSize(AppTheme.font.body)
                    .fontColor(AppTheme.color.textSecondary)
                    .width('100%')
                  Text('只写对方明确说过的内容；这条会参与模型修订，不写猜测。')
                    .fontSize(AppTheme.font.caption)
                    .lineHeight(15)
                    .fontColor(AppTheme.color.textMuted)
                    .width('100%')
                  TextArea({ text: this.correction, placeholder: '例如：他说那天只是累了，不是对我不满' })
                    .height(90)
                    .maxLength(200)
                    .backgroundColor(AppTheme.color.surfaceAlt)
                    .id('relation_correction')
                    .onChange((value: string) => {
                      this.correction = value;
                      this.isDirty = true;
                    })
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }

              SectionCard() {
                Column({ space: 6 }) {
                  Text('关系备注')
                    .fontSize(AppTheme.font.body)
                    .fontColor(AppTheme.color.textSecondary)
                    .width('100%')
                  Text('只写与复盘边界有关的信息，不写隐私细节。')
                    .fontSize(AppTheme.font.caption)
                    .fontColor(AppTheme.color.textMuted)
                    .width('100%')
                  TextArea({ text: this.notes, placeholder: '只写与复盘边界有关的信息' })
                    .height(100)
                    .maxLength(200)
                    .backgroundColor(AppTheme.color.surfaceAlt)
                    .onChange((value: string) => {
                      this.notes = value;
                      this.isDirty = true;
                    })
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              }
            }

            if (this.errorText.length > 0) {
              Text(this.errorText)
                .fontSize(AppTheme.font.body)
                .fontColor(AppTheme.color.danger)
                .width('100%')
            }

            Text(this.isSaving ? '保存中…' : '保存关系')
              .fontSize(AppTheme.font.subtitle)
              .fontColor(this.isPreview ? AppTheme.color.onPrimaryDisabled : AppTheme.color.onPrimary)
              .width('100%')
              .textAlign(TextAlign.Center)
              .padding({ top: AppTheme.spacing.s12, bottom: AppTheme.spacing.s12 })
              .backgroundColor(this.isPreview ? AppTheme.color.textMuted : AppTheme.color.primary)
              .borderRadius(AppTheme.radius.md)
              .onClick(() => {
                this.save();
              })
          }
          .width('100%')
          .padding(AppTheme.spacing.page)
        }
        .width('100%')
        .height('100%')
        .scrollBar(BarState.Off)
        .backgroundColor(Color.Transparent)
      }
  }
}
