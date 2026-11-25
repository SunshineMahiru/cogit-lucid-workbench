import { AppTheme } from '../theme/AppTheme';
import { PageBackground } from './PageBackground';
import { backgroundKeyForRoute } from '../settings/PageBackgroundService';
import { HdsNavDestination, HdsNavigationMenuItemOptions, ScrollEffectType } from '@kit.UIDesignKit';
import { titleBarStyle } from '../theme/HdsStyle';

const TITLE_BAR = titleBarStyle();

/**
 * Shared destination shell. Every route builds its page through this component so the
 * opaque surface, the HDS title bar and the background layer exist once. Menus arrive as
 * structured items rendered by the title bar; the brand colour never enters the title bar.
 */
@ComponentV2
export struct AppDestination {
  @Require @Param route: string;
  @Param title: string = '';
  @Param hideTitleBar: boolean = false;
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

  build() {
    HdsNavDestination() {
      Stack() {
        PageBackground({ route: backgroundKeyForRoute(this.route) })
        Column() {
          Column() {
            this.content()
          }
          .width('100%')
          .layoutWeight(1)
        }
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppTheme.color.page)
    }
    .titleBar({
      style: {
        scrollEffectOpts: {
          enableScrollEffect: TITLE_BAR.enableScrollEffect,
          scrollEffectType: ScrollEffectType.COMMON_BLUR
        },
        originalStyle: {
          backgroundStyle: { backgroundColor: AppTheme.color.surface },
          contentStyle: {
            titleStyle: { mainTitleColor: AppTheme.color.text },
            menuStyle: { textColor: AppTheme.color.text },
            backIconStyle: { iconColor: AppTheme.color.text },
            dividerStyle: { dividerColor: AppTheme.color.border }
          }
        }
      },
      content: {
        title: { mainTitle: this.title, mainTitleId: 'nav.destination.title' },
        menu: { value: this.menuItems, maxCount: 4 }
      }
    })
    .hideTitleBar(this.hideTitleBar)
    .systemTransition(NavigationSystemTransitionType.DEFAULT)
    .backgroundColor(AppTheme.color.page)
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