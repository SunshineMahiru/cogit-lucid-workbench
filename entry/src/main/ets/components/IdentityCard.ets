import { fileUri } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { OfficialTokens } from '../theme/OfficialTokens';
import { profileCache } from '../profile/ProfileCache';
import { Profile } from '../profile/Profile';
import { subscribeProfileRefresh, unsubscribeProfileRefresh } from '../app/ProfileRefreshBus';

/**
 * Read-only identity card: avatar, nickname, label and signature, plus one chevron into the editor.
 * It never navigates on its own; the host decides where the edit entry goes.
 */
@ComponentV2
export struct IdentityCard {
  @Param showAvatar: boolean = true;
  /** Bumped by the host after the editor returns; forces a reload from the shared cache. */
  @Param refreshToken: number = 0;
  @Event onEdit: () => void = () => {
  };
  @Local profile: Profile = profileCache.profile;
  private listener: ((profile?: Profile) => void) | null = null;

  aboutToAppear(): void {
    this.profile = profileCache.profile;
    if (this.listener === null) {
      this.listener = (updated?: Profile) => {
        if (updated !== undefined) {
          this.profile = updated;
        } else {
          this.load();
        }
      };
      subscribeProfileRefresh(this.listener);
    }
    const context = this.getUIContext().getHostContext();
    if (context !== undefined) {
      this.syncCache(context);
    }
  }

  aboutToDisappear(): void {
    if (this.listener !== null) {
      unsubscribeProfileRefresh(this.listener);
      this.listener = null;
    }
  }

  @Monitor('refreshToken')
  onRefreshToken(): void {
    this.load();
  }

  private async syncCache(context: common.Context): Promise<void> {
    await profileCache.ensure(context);
    this.profile = profileCache.profile;
  }

  private async load(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    await profileCache.reload(context);
    this.profile = profileCache.profile;
  }

  /** Either the chosen picture or a neutral person glyph on the emphasize backboard. */
  @Builder
  avatar(size: number) {
    if (this.profile.avatarPath.length > 0) {
      Image(fileUri.getUriFromPath(this.profile.avatarPath))
        .width(size)
        .height(size)
        .objectFit(ImageFit.Cover)
        .borderRadius(24)
        .accessibilityText('头像')
        .onError(() => {
          this.profile = {
            nickname: this.profile.nickname,
            signature: this.profile.signature,
            title: this.profile.title,
            avatarPath: ''
          };
          profileCache.set(this.profile);
        })
    } else {
      Stack({ alignContent: Alignment.Center }) {
        Row()
          .width(size)
          .height(size)
          .backgroundColor(OfficialTokens.color.emphasize)
          .borderRadius(24)
        SymbolGlyph($r('sys.symbol.person_fill'))
          .fontSize(OfficialTokens.size.tabIcon)
          .fontColor([OfficialTokens.color.brand])
      }
      .width(size)
      .height(size)
      .accessibilityText('头像占位')
    }
  }

  build() {
    Row({ space: OfficialTokens.metric.gapMVp }) {
      if (this.showAvatar) {
        this.avatar(48)
      }

      Column({ space: OfficialTokens.metric.tightGapVp }) {
        if (this.profile.nickname.length > 0) {
          Text(this.profile.nickname)
            .fontSize(OfficialTokens.font.titleS)
            .fontWeight(FontWeight.Bold)
            .lineHeight(OfficialTokens.metric.lineSubtitle)
            .fontColor(OfficialTokens.color.textPrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
        }

        if (this.profile.title.length > 0 && this.profile.title !== '未命名') {
          Text(this.profile.title)
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .maxLines(1)
            .padding({
              left: OfficialTokens.size.gapS,
              right: OfficialTokens.size.gapS,
              top: OfficialTokens.metric.tightGapVp,
              bottom: OfficialTokens.metric.tightGapVp
            })
            .backgroundColor(OfficialTokens.color.secondary)
            .borderRadius(OfficialTokens.radius.small)
        }

        Text(this.profile.signature.length > 0 ? this.profile.signature : '写一句留给自己的话')
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      SymbolGlyph($r('sys.symbol.chevron_forward'))
        .fontSize(OfficialTokens.size.rowIcon)
        .fontColor([OfficialTokens.color.textTertiary])
    }
    .id('mine.identity')
    .width('100%')
    .constraintSize({ minHeight: OfficialTokens.metric.identityCardVp })
    .padding({
      left: OfficialTokens.size.gapM,
      right: OfficialTokens.size.gapM,
      top: OfficialTokens.size.gapM,
      bottom: OfficialTokens.size.gapM
    })
    .alignItems(VerticalAlign.Center)
    .accessibilityText('身份信息，打开编辑')
    .clickEffect({ level: ClickEffectLevel.LIGHT })
    .onClick(() => {
      this.onEdit();
    })
  }
}
