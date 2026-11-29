import { OfficialTokens } from '../theme/OfficialTokens';
import { PageBackground } from './PageBackground';
import { HdsPageHeader } from './HdsPageHeader';
import { backgroundKeyForRoute } from '../settings/PageBackgroundService';
import { HdsNavDestination, HdsNavigationMenuItemOptions } from '@kit.UIDesignKit';

/**
 * Shared destination shell. Every route builds its page through this component so the opaque
 * surface, the page header and the background layer exist once. The header follows the measured
 * phone layout: a 56 vp bar, one 24 fp title line, a 40 vp round back control and round actions.
 */
@ComponentV2
export struct AppDestination {
  @Require @Param route: string;
  @Param title: string = '';
  /** Routes with a fully custom layout keep the bar hidden. */
  @Param hideTitleBar: boolean = false;
  @BuilderParam content: () => void = this.emptyContent;
  /** Legacy text actions; new pages pass one round symbol action instead. */
  @Param menuItems: Array<HdsNavigationMenuItemOptions> = [];
  @Param actionLabel: string = '';
  @Param actionId: string = '';
  @Param actionSymbol: Resource | undefined = undefined;
  @Event onAction: () => void = () => {
  };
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

  @Builder
  pageHeader() {
    HdsPageHeader({
      title: this.title,
      secondary: true,
      showBack: true,
      backId: 'nav.destination.back',
      onBack: () => {
        this.goBack();
      },
      actionLabel: this.actionLabel,
      actionId: this.actionId,
      actionSymbol: this.actionSymbol,
      onAction: () => {
        this.onAction();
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
