import { AppTheme } from '../theme/AppTheme';

/**
 * Page surface: the official page base only. User background images keep their store and
 * service, but no longer render, so every page holds the one system page colour in both modes.
 */
@ComponentV2
export struct PageBackground {
  /** Kept so existing callers keep passing the group key the store still uses. */
  @Param route: string = '';

  build() {
    Column()
      .width('100%')
      .height('100%')
      .backgroundColor(AppTheme.color.page)
      .hitTestBehavior(HitTestMode.None)
  }
}
