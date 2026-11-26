import { AppTheme, LINE_HEIGHT } from '../theme/AppTheme';
import { PageBackground } from './PageBackground';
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

  @Builder
  backControl() {
    Row() {
      SymbolGlyph($r('sys.symbol.chevron_backward'))
        .fontSize(24)
        .fontColor([AppTheme.color.inkQuiet])
    }
    .id('nav.destination.back')
    .width(AppTheme.spacing.touch)
    .height(AppTheme.spacing.touch)
    .justifyContent(FlexAlign.Center)
    .accessibilityText('返回')
    .onClick(() => {
      this.goBack();
    })
  }

  /** The item's own text when it is a literal; this header renders text actions only. */
  private menuLabel(item: HdsNavigationMenuItemOptions): string {
    const label = item.content?.label;
    return typeof label === 'string' ? label : '';
  }

  /** One page menu entry as a text action; the label is the item's own text. */
  @Builder
  menuAction(item: HdsNavigationMenuItemOptions) {
    Text(this.menuLabel(item))
      .id(item.content?.componentId ?? '')
      .fontSize(AppTheme.font.body)
      .fontWeight(FontWeight.Medium)
      .fontColor(AppTheme.color.inkQuiet)
      .height(AppTheme.spacing.touch)
      .constraintSize({ minWidth: AppTheme.spacing.touch })
      .padding({ left: AppTheme.spacing.s8, right: AppTheme.spacing.s8 })
      .textAlign(TextAlign.Center)
      .accessibilityText(this.menuLabel(item))
      .onClick(() => {
        const action = item.content?.action;
        if (action !== undefined) {
          action();
        }
      })
  }

  /** Page name, back control and page actions on one line; name and control never overlap. */
  @Builder
  pageHeader() {
    Row({ space: AppTheme.spacing.s8 }) {
      this.backControl()
      Text(this.title)
        .id('nav.destination.title')
        .fontSize(AppTheme.font.title)
        .fontWeight(FontWeight.Bold)
        .lineHeight(LINE_HEIGHT.title)
        .fontColor(AppTheme.color.ink)
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      ForEach(this.menuItems, (item: HdsNavigationMenuItemOptions) => {
        this.menuAction(item)
      }, (item: HdsNavigationMenuItemOptions, index: number) => `${item.content?.componentId ?? ''}_${index}`)
    }
    .width('100%')
    .padding({
      left: AppTheme.spacing.s16,
      right: AppTheme.spacing.s16,
      top: AppTheme.spacing.pageTop
    })
    .alignItems(VerticalAlign.Center)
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
      .backgroundColor(AppTheme.color.page)
    }
    .hideTitleBar(true)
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
