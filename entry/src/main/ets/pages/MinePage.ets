import { AppDestination } from '../components/AppDestination';
import { MineView } from '../views/MineView';

/** The author's own page, reached from the trace screen; it keeps its own full-screen header. */
@ComponentV2
export struct MinePage {
  @Local navStack: NavPathStack = new NavPathStack();

  build() {
    AppDestination({
      route: 'mine',
      title: '我的',
      hideTitleBar: true,
      content: () => {
        MineView({ pathStack: this.navStack })
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
      }
    })
  }
}