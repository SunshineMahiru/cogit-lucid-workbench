import { AppDestination } from '../components/AppDestination';
import { TodayReading } from '../components/TodayReading';
import { OfficialTokens } from '../theme/OfficialTokens';
import { ROUTES } from '../navigation/Routes';

/** Today's two readings, reached from the line above the trace timeline. */
@ComponentV2
export struct TodayPage {
  @Builder
  body() {
    Column() {
      TodayReading({ nodePrefix: 'today.rate' })
    }
    .width('100%')
    .padding({
      left: OfficialTokens.size.pageStart,
      right: OfficialTokens.size.pageEnd,
      top: OfficialTokens.size.gapM
    })
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    AppDestination({
      route: ROUTES.TODAY,
      title: '今天',
      content: () => {
        this.body();
      }
    })
  }
}
