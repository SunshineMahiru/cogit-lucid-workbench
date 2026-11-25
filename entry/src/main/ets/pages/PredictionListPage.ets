import { AppTheme } from '../theme/AppTheme';
import { HdsNavigationMenuItemOptions, TextStyleMode } from '@kit.UIDesignKit';
import { AppDestination } from '../components/AppDestination';
import { PredictionLogView } from '../views/PredictionLogView';
import { PredictionListParams } from '../navigation/RouteParams';
import { PredictionStatus } from '../model/PredictionStatus';
import { ROUTES } from '../navigation/Routes';
import { term } from '../settings/Terms';

/**
 * Prediction log route: a thin wrapper around PredictionLogView. The title bar, the create entry
 * and the statistics entry stay here; statistics now scrolls to the dashboard inside the same list
 * instead of opening the standalone dashboard page.
 */
@ComponentV2
export struct PredictionListPage {
  @Local navStack: NavPathStack | null = null;
  @Local refreshToken: number = 0;
  @Local scrollToken: number = 0;
  @Local initialFilter: PredictionStatus | null = null;
  private hasShownOnce: boolean = false;
  private lastPushAt: number = 0;

  private openCreate(): void {
    if (this.navStack === null) {
      return;
    }
    const now = Date.now();
    if (now - this.lastPushAt < 600) {
      return;
    }
    this.lastPushAt = now;
    this.navStack.pushPathByName(ROUTES.PREDICTION_CREATE, { sourcePredictionId: null }, () => {
      this.refreshToken += 1;
    });
  }

  private actionsMenuItems(): Array<HdsNavigationMenuItemOptions> {
    return [
      { content: { label: '统计', type: TextStyleMode.NORMAL, componentId: 'prediction_list_menu_stats', action: () => { this.scrollToken += 1; } } },
      { content: { label: '＋', type: TextStyleMode.NORMAL, componentId: 'prediction_list_menu_add', action: () => { this.openCreate(); } } }
    ];
  }

  @Builder
  listBody() {
    if (this.navStack !== null) {
      PredictionLogView({
        pathStack: this.navStack,
        refreshToken: this.refreshToken,
        scrollToStatsToken: this.scrollToken,
        initialFilter: this.initialFilter,
        collapsibleNotes: true,
        showDashboard: true
      })
    }
  }

  build() {
    AppDestination({
      route: 'prediction_list',
      title: `${term('prediction')}${term('logs')}`,
      content: () => {
        this.listBody();
      },
      menuItems: this.actionsMenuItems(),
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
        if (context.pathInfo.param !== undefined) {
          const params = context.pathInfo.param as PredictionListParams;
          this.initialFilter = params.status;
        }
      },
      onDestinationShown: () => {
        if (this.hasShownOnce) {
          this.refreshToken += 1;
        } else {
          this.hasShownOnce = true;
        }
      }
    })
  }
}