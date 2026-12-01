import { fileUri } from '@kit.CoreFileKit';
import { showFeedback } from '../components/Feedback';
import { OfficialTokens } from '../theme/OfficialTokens';
import { officialSheetType } from '../components/OfficialSheets';
import { AppDestination } from '../components/AppDestination';
import { ImageSourceSheet } from '../components/ImageSourceSheet';
import { OfficialListCard, OfficialListRow, OfficialSectionTitle, OfficialSkeleton } from '../components/OfficialBlocks';
import { OfficialPrimaryButton } from '../components/OfficialButtons';
import { TextButton } from '../components/TextButton';
import { DEFAULT_PROFILE, Profile, sanitizeProfile } from '../profile/Profile';
import { ProfileStore } from '../profile/ProfileStore';
import { pickAvatarUri, removeAvatar, saveAvatar } from '../profile/AvatarService';
import { BackgroundImageSource } from '../settings/PageBackgroundService';
import { notifyProfileRefresh } from '../app/ProfileRefreshBus';
import { profileCache } from '../profile/ProfileCache';

/** Avatar backboard side in vp; the design fixes the avatar at a 48 vp square. */
const AVATAR_SIZE: number = 48;

/** Avatar backboard corner in vp; the design pairs the 48 vp square with an 8 vp radius. */
const AVATAR_RADIUS: number = 8;

/** Full-screen identity editor; a destination so it shares the shell transition instead of a sheet. */
@ComponentV2
export struct IdentityEditPage {
  @Local profile: Profile = {
    nickname: '',
    signature: '把判断留下来，过一段时间再看',
    title: '未命名',
    avatarPath: ''
  };
  @Local draftNickname: string = '';
  @Local draftSignature: string = '';
  @Local draftTitle: string = '';
  @Local draftAvatar: string = '';
  @Local busyKey: string = '';
  @Local showSourceSheet: boolean = false;
  @Local isLoading: boolean = true;
  private navStack: NavPathStack | null = null;
  private store: ProfileStore | null = null;

  private async load(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.isLoading = false;
      return;
    }
    try {
      this.store = await ProfileStore.open(context);
      await profileCache.ensure(context);
      this.profile = profileCache.profile;
      this.draftNickname = this.profile.nickname;
      this.draftSignature = this.profile.signature;
      this.draftTitle = this.profile.title;
      this.draftAvatar = this.profile.avatarPath;
    } catch (error) {
      this.profile = DEFAULT_PROFILE;
    } finally {
      this.isLoading = false;
    }
  }

  private async pickAvatar(source: BackgroundImageSource): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined || this.busyKey.length > 0) {
      return;
    }
    this.busyKey = 'avatar';
    try {
      const uri = await pickAvatarUri(source, context);
      if (uri.length === 0) {
        return;
      }
      this.draftAvatar = await saveAvatar(uri, context, this.draftAvatar);
    } catch (error) {
      this.toast('头像读取失败，换一张或换格式再试');
    } finally {
      this.busyKey = '';
    }
  }

  private async save(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined || this.busyKey.length > 0) {
      return;
    }
    this.busyKey = 'save';
    try {
      const store = this.store ?? await ProfileStore.open(context);
      const next = sanitizeProfile({
        nickname: this.draftNickname,
        signature: this.draftSignature,
        title: this.draftTitle,
        avatarPath: this.draftAvatar
      });
      await store.save(next);
      profileCache.set(next);
      if (this.profile.avatarPath.length > 0 && this.profile.avatarPath !== next.avatarPath) {
        removeAvatar(this.profile.avatarPath);
      }
      notifyProfileRefresh(next);
      if (this.navStack !== null) {
        this.navStack.pop(true);
      }
    } catch (error) {
      this.toast('保存失败，请重试');
    } finally {
      this.busyKey = '';
    }
  }

  private cancel(): void {
    if (this.draftAvatar.length > 0 && this.draftAvatar !== this.profile.avatarPath) {
      removeAvatar(this.draftAvatar);
    }
    if (this.navStack !== null) {
      this.navStack.pop(true);
    }
  }

  private toast(message: string): void {
    showFeedback(this.getUIContext(), message);
  }

  build() {
    AppDestination({
      route: 'identity_edit',
      title: '编辑身份',
      content: () => {
        this.body();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
        this.load();
      },
      onDestinationBackPressed: () => {
        this.cancel();
        return true;
      }
    })
  }

  @Builder
  body() {
    if (this.isLoading) {
      Column() {
        OfficialSkeleton({ rowCount: 4, skeletonId: 'identity_edit_loading' })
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
      Scroll() {
        Column({ space: OfficialTokens.metric.gapMVp }) {
          Column() {
            OfficialSectionTitle({ title: '头像' })
          }
          .width('100%')

          OfficialListRow({
            roundTop: true,
            roundBottom: true
          }) {
            Row({ space: OfficialTokens.metric.gapMVp }) {
              this.avatarPreview()
              Column({ space: OfficialTokens.metric.gapVp }) {
                Text('从头像预览选一张；头像只留在这台设备上。')
                  .fontSize(OfficialTokens.font.bodyS)
                  .lineHeight(OfficialTokens.metric.lineNote)
                  .fontColor(OfficialTokens.color.textSecondary)
                  .width('100%')
                Row({ space: OfficialTokens.metric.gapVp }) {
                  this.sourceChip('相册', BackgroundImageSource.GALLERY)
                  this.sourceChip('拍照', BackgroundImageSource.CAMERA)
                  this.sourceChip('文件', BackgroundImageSource.FILES)
                }
                .width('100%')
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
          }

          Column() {
            OfficialSectionTitle({ title: '称呼' })
          }
          .width('100%')

          OfficialListCard() {
            OfficialListRow({
              inGroup: true
            }) {
              Column({ space: OfficialTokens.metric.gapVp }) {
                this.field('昵称', this.draftNickname, 12, (value: string) => {
                  this.draftNickname = value;
                })
                Text('留空就不用称呼。')
                  .id('identity_nickname_hint')
                  .fontSize(OfficialTokens.font.bodyS)
                  .lineHeight(OfficialTokens.metric.lineNote)
                  .fontColor(OfficialTokens.color.textTertiary)
                  .width('100%')
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            OfficialListRow({
              inGroup: true,
              dividerTop: true
            }) {
              this.field('签名', this.draftSignature, 24, (value: string) => {
                this.draftSignature = value;
              })
            }

            OfficialListRow({
              inGroup: true,
              dividerTop: true
            }) {
              this.field('头衔', this.draftTitle, 8, (value: string) => {
                this.draftTitle = value;
              })
            }
          }

          Row({ space: OfficialTokens.metric.gapMVp }) {
            TextButton({
              label: '取消',
              buttonId: 'identity_cancel',
              muted: true,
              onTap: () => {
                this.cancel();
              }
            })
            Blank()
            OfficialPrimaryButton({
              label: this.busyKey === 'save' ? '正在保存，请稍候…' : '保存',
              buttonId: 'identity_save',
              allowsTap: this.busyKey.length === 0,
              onTap: () => {
                this.save();
              }
            })
          }
          .width('100%')
          .margin({ top: OfficialTokens.size.gapS })
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .padding({
          left: OfficialTokens.size.pageStart,
          right: OfficialTokens.size.pageEnd,
          top: OfficialTokens.size.gapM,
          bottom: OfficialTokens.size.pageEnd
        })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .height('100%')
      .align(Alignment.Top)
      .scrollBar(BarState.Off)
      .backgroundColor(Color.Transparent)
      .bindSheet($$this.showSourceSheet, this.sourceSheet(), {
        detents: [OfficialTokens.metric.mediumSheetHeight],
        detentSelection: OfficialTokens.metric.mediumSheetHeight,
        dragBar: false,
        showClose: true,
        preferType: officialSheetType(this.getUIContext()),
        maskColor: OfficialTokens.color.mask,
        backgroundColor: OfficialTokens.color.sheet,
        radius: {
          topLeft: OfficialTokens.radius.panel,
          topRight: OfficialTokens.radius.panel,
          bottomLeft: OfficialTokens.radius.none,
          bottomRight: OfficialTokens.radius.none
        }
      })
    }
  }

  @Builder
  sourceSheet() {
    ImageSourceSheet({
      onPick: (source: BackgroundImageSource) => {
        this.showSourceSheet = false;
        this.pickAvatar(source);
      }
    })
  }

  @Builder
  avatarPreview() {
    if (this.draftAvatar.length > 0) {
      Image(fileUri.getUriFromPath(this.draftAvatar))
        .width(AVATAR_SIZE)
        .height(AVATAR_SIZE)
        .objectFit(ImageFit.Cover)
        .borderRadius(AVATAR_RADIUS)
        .accessibilityText('头像')
    } else {
      Column() {
        Text(this.draftNickname.slice(0, 1))
          .fontSize(OfficialTokens.font.titleS)
          .fontColor(OfficialTokens.color.textPrimary)
      }
      .width(AVATAR_SIZE)
      .height(AVATAR_SIZE)
      .justifyContent(FlexAlign.Center)
      .backgroundColor(OfficialTokens.color.emphasize)
      .borderRadius(AVATAR_RADIUS)
      .accessibilityText('头像占位')
    }
  }

  @Builder
  sourceChip(label: string, source: BackgroundImageSource) {
    Text(label)
      .fontSize(OfficialTokens.font.bodyS)
      .fontColor(OfficialTokens.color.onEmphasize)
      .padding({
        left: OfficialTokens.size.gapM,
        right: OfficialTokens.size.gapM
      })
      .height(OfficialTokens.metric.compactActionVp)
      .backgroundColor(OfficialTokens.color.emphasize)
      .borderRadius(OfficialTokens.metric.compactActionVp / 2)
      .textAlign(TextAlign.Center)
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .accessibilityText(label)
      .onClick(() => {
        this.showSourceSheet = true;
      })
  }

  @Builder
  field(label: string, value: string, limit: number, onChange: (value: string) => void) {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Text(label)
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textSecondary)
        .width('100%')
      TextInput({ text: value })
        .fontSize(OfficialTokens.font.bodyM)
        .maxLength(limit)
        .backgroundColor(OfficialTokens.color.secondary)
        .onChange((text: string) => {
          onChange(text);
        })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}
