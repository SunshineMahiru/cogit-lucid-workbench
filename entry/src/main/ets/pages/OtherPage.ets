import { curves } from '@kit.ArkUI';
import { AppTheme } from '../theme/AppTheme';
import { sharedElementMotion } from '../theme/Motion';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { SectionCard } from '../components/SectionCard';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { OtherVoiceSection } from '../components/OtherVoiceSection';
import { MyInferenceSection } from '../components/MyInferenceSection';
import { JointPracticeSection } from '../components/JointPracticeSection';
import { ChoiceChip } from '../components/ChoiceChip';
import { TextButton } from '../components/TextButton';
import { OtherService } from '../other/OtherService';
import { INFERENCE_ZONES, InferenceZone, Other, inferenceZoneLabel, visibleOtherRows } from '../model/Other';
import { TrustLevel } from '../model/TrustLevel';
import { SettingsStore } from '../settings/SettingsStore';
import { ReviewEntryParams } from '../review/StepEntry';
import { term } from '../settings/Terms';

const TIERS: TrustLevel[] = [TrustLevel.FRIENDLY, TrustLevel.SINCERE, TrustLevel.TRANSPARENT];
const TIER_LABELS: string[] = ['基本友善', '经过检验的真诚', '极少数透明'];

function tierLabel(value: TrustLevel): string {
  const index = TIERS.indexOf(value);
  return index < 0 ? TIER_LABELS[0] : TIER_LABELS[index];
}

/** Another person as a subject: their own words, my account, and their answer stay apart. */
@ComponentV2
export struct OtherPage {
  @Local others: Other[] = [];
  @Local selected: Other | null = null;
  @Local isLoading: boolean = true;
  @Local newAlias: string = '';
  @Local evidenceLink: string = '';
  @Local lookBackDaysText: string = '';
  @Local notice: string = '';
  @Local reduceMotion: boolean = false;
  /** Person a step entry asked for; they are selected once the list is loaded. */
  private requestedOtherId: string = '';

  aboutToAppear(): void {
    this.load();
  }

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.isLoading = false;
      return;
    }
    try {
      const service = await OtherService.open(hostContext);
      this.others = await service.list();
      const settings = await SettingsStore.open(hostContext);
      this.reduceMotion = (await settings.load()).reduceMotion;
      if (this.requestedOtherId.length > 0) {
        const wanted = this.others.find((item: Other): boolean => item.id === this.requestedOtherId);
        this.requestedOtherId = '';
        this.selected = wanted ?? null;
      } else if (this.selected !== null) {
        const current = this.others.find((item: Other): boolean => item.id === this.selected?.id);
        this.selected = current ?? null;
      }
    } catch (error) {
      this.others = [];
    } finally {
      this.isLoading = false;
    }
  }

  private selectOther(item: Other): void {
    const motion = sharedElementMotion(this.reduceMotion);
    this.getUIContext().animateTo({
      duration: motion.durationMs,
      curve: curves.cubicBezierCurve(motion.curve[0], motion.curve[1], motion.curve[2], motion.curve[3])
    }, () => {
      this.selected = item;
      this.notice = '';
    });
  }

  private async create(): Promise<void> {
    if (this.newAlias.trim().length === 0) {
      showFeedback(this.getUIContext(), '先写一个代称，不写真实姓名');
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await OtherService.open(hostContext);
      const other = await service.create(this.newAlias);
      this.newAlias = '';
      await this.load();
      this.selected = other;
      this.notice = '';
    } catch (error) {
      showFeedback(this.getUIContext(), '建立失败，请重试');
    }
  }

  private async changeTier(tier: TrustLevel): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selected === null) {
      return;
    }
    try {
      const service = await OtherService.open(hostContext);
      const verdict = await service.changeDisclosure(this.selected, tier, this.evidenceLink);
      this.notice = verdict.reason;
      if (verdict.accepted) {
        await this.load();
      }
    } catch (error) {
      showFeedback(this.getUIContext(), '披露层级保存失败');
    }
  }

  private async toggleZone(zone: InferenceZone): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selected === null) {
      return;
    }
    const next = this.selected;
    if (next.noInferenceZones.includes(zone)) {
      next.noInferenceZones = next.noInferenceZones.filter((item: InferenceZone): boolean => item !== zone);
    } else {
      next.noInferenceZones = next.noInferenceZones.concat([zone]);
    }
    try {
      const service = await OtherService.open(hostContext);
      await service.save(next);
      await this.load();
    } catch (error) {
      showFeedback(this.getUIContext(), '分区设置保存失败');
    }
  }

  private async setLookBack(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selected === null) {
      return;
    }
    const parsed = Number(this.lookBackDaysText.trim());
    const next = this.selected;
    next.lookBackAt = this.lookBackDaysText.trim().length === 0 || Number.isNaN(parsed) ?
      0 : Date.now() + Math.max(0, Math.round(parsed)) * 86400000;
    try {
      const service = await OtherService.open(hostContext);
      await service.save(next);
      this.lookBackDaysText = '';
      await this.load();
    } catch (error) {
      showFeedback(this.getUIContext(), '回看日保存失败');
    }
  }

  private zoneColor(zone: InferenceZone): ResourceColor {
    return this.selected !== null && this.selected.noInferenceZones.includes(zone) ?
      AppTheme.color.warning : AppTheme.color.textSecondary;
  }

  private zoneBackground(zone: InferenceZone): ResourceColor {
    return this.selected !== null && this.selected.noInferenceZones.includes(zone) ?
      AppTheme.color.tint : AppTheme.color.chip;
  }

  private otherSummary(item: Other): string {
    const banned = item.noInferenceZones.length;
    const zones = banned === 0 ? '未设禁推断分区' : `${banned} 个分区禁推断`;
    return `${tierLabel(item.disclosure)} · ${zones}`;
  }

  @Builder
  profileCard() {
    if (this.selected !== null) {
      SectionCard() {
        Column({ space: AppTheme.spacing.s8 }) {
          Text(this.selected.alias)
            .fontSize(AppTheme.font.subtitle)
            .fontColor(AppTheme.color.text)
            .width('100%')
            .geometryTransition(`other_shared_${this.selected.id}`)
          Text('披露层级只描述范围，不产生任何推断许可。')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
          Row({ space: AppTheme.spacing.s6 }) {
            ForEach(TIERS, (tier: TrustLevel) => {
              ChoiceChip({
                label: tierLabel(tier),
                chipId: `other_tier_${tier}`,
                selected: this.selected !== null && this.selected.disclosure === tier,
                onTap: () => {
                  this.changeTier(tier);
                }
              })
            }, (tier: TrustLevel) => `${tier}_${this.selected?.disclosure ?? ''}`)
          }
          .width('100%')
          TextInput({ text: this.evidenceLink, placeholder: '升级需要链接一次检验事件的 id' })
            .id('other_evidence_link')
            .fontSize(AppTheme.font.caption)
            .padding(AppTheme.spacing.s8)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
            .onChange((value: string) => {
              this.evidenceLink = value;
            })

          Text('分区禁推断')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(INFERENCE_ZONES, (zone: InferenceZone) => {
              Text(inferenceZoneLabel(zone))
                .id(`other_zone_${zone}`)
                .fontSize(AppTheme.font.caption)
                .fontColor(this.zoneColor(zone))
                .backgroundColor(this.zoneBackground(zone))
                .padding({
                  left: AppTheme.spacing.s12,
                  right: AppTheme.spacing.s12,
                  top: AppTheme.spacing.s4,
                  bottom: AppTheme.spacing.s4
                })
                .constraintSize({ minHeight: AppTheme.spacing.touchMin })
                .textAlign(TextAlign.Center)
                .margin({ right: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
                .borderRadius(AppTheme.radius.badge)
                .onClick(() => {
                  this.toggleZone(zone);
                })
            }, (zone: InferenceZone) =>
              `${zone}_${this.selected?.noInferenceZones.includes(zone) ? 1 : 0}`)
          }
          .width('100%')
          Text('选中的分区禁止推断，任何路径不得放宽；降级披露随时允许。')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')

          Row({ space: AppTheme.spacing.s8 }) {
            TextInput({ text: this.lookBackDaysText, placeholder: '多少天之后回看（可空）' })
              .id('other_look_back_days')
              .fontSize(AppTheme.font.caption)
              .layoutWeight(1)
              .padding(AppTheme.spacing.s8)
              .backgroundColor(AppTheme.color.surfaceAlt)
              .borderRadius(AppTheme.radius.sm)
              .onChange((value: string) => {
                this.lookBackDaysText = value;
              })
            TextButton({
              label: '设定',
              buttonId: 'other_look_back_set',
              muted: true,
              onTap: () => {
                this.setLookBack();
              }
            })
          }
          .width('100%')
          Text('回看日由本人设定，到期只在痕迹里列一行，不发通知。')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
          if (this.notice.length > 0) {
            Text(this.notice)
              .id('other_notice')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.warning)
              .width('100%')
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
  }

  @Builder
  body() {
    Scroll() {
      Column({ space: AppTheme.spacing.s12 }) {
        SectionCard() {
          Column({ space: AppTheme.spacing.s8 }) {
            Text('记一个人')
              .fontSize(AppTheme.font.bodyStrong)
              .fontColor(AppTheme.color.text)
              .width('100%')
            TextInput({ text: this.newAlias, placeholder: '代称，不写真实姓名' })
              .id('other_alias')
              .fontSize(AppTheme.font.caption)
              .padding(AppTheme.spacing.s8)
              .backgroundColor(AppTheme.color.surfaceAlt)
              .borderRadius(AppTheme.radius.sm)
              .onChange((value: string) => {
                this.newAlias = value;
              })
            TextButton({
              label: '建立',
              buttonId: 'other_create',
              onTap: () => {
                this.create();
              }
            })
            Text('对方是能回应、修正、共同参与的主体，不是我立法的对象。')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }

        if (this.isLoading) {
          LoadingProgress().width(28).height(28).color(AppTheme.color.primary)
        } else if (this.others.length === 0) {
          NoteEmptyState({
            title: '还没有记录任何人',
            hint: '先写一个代称。对方说过的话与我这一侧的说法从第一笔起就分开存放。',
            dashed: true
          })
        } else {
          SectionCard() {
            Column({ space: AppTheme.spacing.s8 }) {
              ForEach(visibleOtherRows(this.others, this.selected?.id ?? ''), (item: Other) => {
                Column({ space: AppTheme.spacing.s2 }) {
                  Text(item.alias)
                    .fontSize(AppTheme.font.bodyStrong)
                    .fontColor(AppTheme.color.text)
                    .width('100%')
                    .geometryTransition(`other_shared_${item.id}`)
                  Text(this.otherSummary(item))
                    .fontSize(AppTheme.font.caption)
                    .fontColor(AppTheme.color.textMuted)
                    .width('100%')
                }
                .id(`other_row_${item.id}`)
                .width('100%')
                .alignItems(HorizontalAlign.Start)
                .padding(AppTheme.spacing.s10)
                .backgroundColor(AppTheme.color.surfaceAlt)
                .borderRadius(AppTheme.radius.sm)
                .onClick(() => {
                  this.selectOther(item);
                })
              }, (item: Other) =>
                `${item.id}_${item.disclosure}_${item.noInferenceZones.length}_${item.lookBackAt}`)
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
        }

        this.profileCard()
        if (this.selected !== null) {
          OtherVoiceSection({ otherId: this.selected.id })
          MyInferenceSection({ other: this.selected })
          JointPracticeSection({ otherId: this.selected.id })
        }
      }
      .width('100%')
      .padding(AppTheme.spacing.page)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
    .backgroundColor(Color.Transparent)
  }

  build() {
    AppDestination({
      route: 'other',
      title: term('other'),
      content: () => {
        this.body();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        const params = context.pathInfo.param as ReviewEntryParams | undefined;
        this.requestedOtherId = params?.otherId ?? '';
      }
    })
  }
}