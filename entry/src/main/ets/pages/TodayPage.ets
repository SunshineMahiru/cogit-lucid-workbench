import { AppDestination } from '../components/AppDestination';
import { TodayReading } from '../components/TodayReading';
import { AppTheme } from '../theme/AppTheme';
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
      left: AppTheme.spacing.s16,
      right: AppTheme.spacing.s16,
      top: AppTheme.spacing.s8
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
