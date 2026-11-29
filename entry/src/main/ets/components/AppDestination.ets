import { OfficialTokens } from '../theme/OfficialTokens';
import { titleBarStyle } from '../theme/HdsStyle';
import { PageBackground } from './PageBackground';
import { backgroundKeyForRoute } from '../settings/PageBackgroundService';
import {
  BlurStrategy,
  HdsNavDestination,
  HdsNavigationMenuItemOptions,
  TitleSize
} from '@kit.UIDesignKit';

/**
 * Shared destination shell. Every route builds its page through this component so the opaque
 * surface, the system title bar and the background layer exist once. The title bar is drawn by
 * the platform, which owns the 56 vp height, the back control, the 1 px divider and the scroll
 * blur; a page that passes its scroller gets the blur tied to that scroll source.
 */
@ComponentV2
export struct AppDestination {
  @Require @Param route: string;
  @Param title: string = '';
  /** Routes with a fully custom layout keep the bar hidden. */
  @Param hideTitleBar: boolean = false;
  /** The page's scroll source; the title bar blurs as this source scrolls. */
  @Param scroller: Scroller | undefined = undefined;
  @BuilderParam content: () => void = this.emptyContent;
  @Param menuItems: Array<HdsNavigationMenuItemOptions> = [];
  @Event onDestinationReady: (context: NavDestinationContext) => void = () => {
  };
  @Event onDestinationShown: () => void = () => {
  };
  @Event onDestinationBackPressed: () => boolean = () => false;

  private navStack: NavPathStack | null = null;

  @Builder
  emptyContent() {
  }

  private scrollers(): Array<Scroller> {
    return this.scroller === undefined ? [] : [this.scroller];
  }

  build() {
    HdsNavDestination() {
      Stack() {
        PageBackground({ route: backgroundKeyForRoute(this.route) })
        Column() {
          this.content()
        }
        .width('100%')
        .layoutWeight(1)
      }
      .width('100%')
      .height('100%')
      .backgroundColor(OfficialTokens.color.page)
    }
    .hideTitleBar(this.hideTitleBar)
    .titleBar({
      content: {
        title: {
          mainTitle: this.title,
          mainTitleId: 'nav.destination.title',
          mainTitleSize: TitleSize.TITLE_S
        },
        menu: this.menuItems.length > 0 ? { value: this.menuItems } : undefined
      },
      style: {
        scrollEffectOpts: {
          enableScrollEffect: this.scroller !== undefined && titleBarStyle().enableScrollEffect,
          scrollEffectType: titleBarStyle().scrollEffectType
        },
        blurStrategy: BlurStrategy.ADAPTIVE
      }
    })
    .bindToScrollable(this.scrollers())
    .systemTransition(NavigationSystemTransitionType.DEFAULT)
    .backgroundColor(OfficialTokens.color.page)
    .onReady((context: NavDestinationContext) => {
      this.navStack = context.pathStack;
      this.onDestinationReady(context);
    })
    .onShown(() => {
      this.onDestinationShown();
    })
    .onBackPressed(() => {
      return this.onDestinationBackPressed();
    })
  }
}
