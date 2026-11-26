import { AppDestination } from '../components/AppDestination';
import { MineView } from '../views/MineView';

/** The author's own page, reached from the trace screen; it keeps its own full-screen header. */
@ComponentV2
export struct MinePage {
  @Local navStack: NavPathStack = new NavPathStack();

  @Builder
  body() {
    MineView({ pathStack: this.navStack })
  }

  build() {
    AppDestination({
      route: 'mine',
      title: '我的',
      hideTitleBar: true,
      content: () => {
        this.body();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
      }
    })
  }
}