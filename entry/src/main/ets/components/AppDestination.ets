import { OfficialTokens } from '../theme/OfficialTokens';
import { PageBackground } from './PageBackground';
import { HdsPageHeader } from './HdsPageHeader';
import { backgroundKeyForRoute } from '../settings/PageBackgroundService';
import { HdsNavDestination, HdsNavigationMenuItemOptions } from '@kit.UIDesignKit';

/**
 * Shared destination shell. Every route builds its page through this component so the
 * opaque surface, the page header and the background layer exist once. The page name is
 * drawn here at the typography the design fixes, and menus arrive as structured items that
 * this header renders as text actions; the brand colour never enters the header.
 */
@ComponentV2
export struct AppDestination {
  @Require @Param route: string;
  @Param title: string = '';
  @Param hideTitleBar: boolean = false;
  /** Node id of the header back control; the default is the id every destination has used. */
  @Param backId: string = 'nav.destination.back';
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

  /** Back repeats what the system back does: a page may consume it first, otherwise the stack pops. */
  private goBack(): void {
    if (this.onDestinationBackPressed()) {
      return;
    }
    if (this.navStack !== null) {
      this.navStack.pop();
    }
  }

  /** Page name, back control and page actions on one line through the shared HDS header. */
  @Builder
  pageHeader() {
    HdsPageHeader({
      title: this.title,
      secondary: true,
      showBack: true,
      backId: this.backId,
      onBack: () => {
        this.goBack();
      },
      menuItems: this.menuItems
    })
  }

  build() {
    HdsNavDestination() {
      Stack() {
        PageBackground({ route: backgroundKeyForRoute(this.route) })
        Column() {
          if (!this.hideTitleBar) {
            this.pageHeader()
          }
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
      .backgroundColor(OfficialTokens.color.page)
    }
    .hideTitleBar(true)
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
