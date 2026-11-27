import { AppTheme } from '../theme/AppTheme';
import { titleBarStyle } from '../theme/HdsStyle';
import { HdsNavigationMenuItemOptions } from '@kit.UIDesignKit';

/**
 * HDS page title bar: the primary form is 112 vp with a 30 Bold title, the secondary form is
 * 56 vp with a 20 Bold title and an optional back control. The scroll blur follows the frozen
 * title bar token, so enabling it in HdsStyle changes this header's material. Actions arrive as
 * data, which keeps one action style across every page.
 */
@ComponentV2
export struct HdsPageHeader {
  @Param title: string = '';
  /** Secondary pages use the 56 vp bar and the 20 Bold title. */
  @Param secondary: boolean = false;
  /** Extra line under a primary title; the trace page shows today's date here. */
  @Param subtitle: string = '';
  @Param showBack: boolean = false;
  @Param backId: string = 'nav.destination.back';
  @Event onBack: () => void = () => {
  };
  /** One visible action beside the title, e.g. the trace page's why entry. */
  @Param actionLabel: string = '';
  @Param actionId: string = '';
  @Event onAction: () => void = () => {
  };
  /** Structured page actions for pushed pages; the label is the item's own text. */
  @Param menuItems: Array<HdsNavigationMenuItemOptions> = [];

  private barHeight(): number {
    return this.secondary ? 56 : 112;
  }

  private titleSize(): number {
    return this.secondary ? 20 : 30;
  }

  private barBlur(): BlurStyle {
    return titleBarStyle().enableScrollEffect ? BlurStyle.COMPONENT_THICK : BlurStyle.NONE;
  }

  @Builder
  backControl() {
    Row() {
      SymbolGlyph($r('sys.symbol.chevron_backward'))
        .fontSize(24)
        .fontColor([AppTheme.color.inkQuiet])
    }
    .id(this.backId)
    .width(AppTheme.spacing.touch)
    .height(AppTheme.spacing.touch)
    .justifyContent(FlexAlign.Center)
    .accessibilityText('返回')
    .onClick(() => {
      this.onBack();
    })
  }

  @Builder
  actionControl(id: string, label: string, action: (() => void) | undefined) {
    Text(label)
      .id(id)
      .fontSize(AppTheme.font.body)
      .fontColor(AppTheme.color.inkQuiet)
      .height(AppTheme.spacing.touch)
      .constraintSize({ minWidth: AppTheme.spacing.touchMin })
      .padding({ left: AppTheme.spacing.s4, right: AppTheme.spacing.s4 })
      .textAlign(TextAlign.Center)
      .accessibilityText(label)
      .onClick(() => {
        if (action !== undefined) {
          action();
        }
      })
  }

  build() {
    Row({ space: AppTheme.spacing.s8 }) {
      if (this.showBack) {
        this.backControl()
      }
      Column({ space: 2 }) {
        Text(this.title)
          .id('nav.destination.title')
          .fontSize(this.titleSize())
          .fontWeight(FontWeight.Bold)
          .fontColor(AppTheme.color.ink)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        if (!this.secondary && this.subtitle.length > 0) {
          Text(this.subtitle)
            .fontSize(AppTheme.font.caption)
            .lineHeight(16)
            .fontColor(AppTheme.color.inkQuiet)
            .maxLines(1)
            .width('100%')
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      .justifyContent(FlexAlign.Center)

      if (this.actionLabel.length > 0) {
        this.actionControl(this.actionId, this.actionLabel, this.onAction)
      }
      ForEach(this.menuItems, (item: HdsNavigationMenuItemOptions) => {
        this.actionControl(item.content?.componentId ?? '', this.menuLabel(item), item.content?.action)
      }, (item: HdsNavigationMenuItemOptions, index: number) => `${item.content?.componentId ?? ''}_${index}`)
    }
    .width('100%')
    .height(this.barHeight())
    .padding({
      left: AppTheme.spacing.s16,
      right: AppTheme.spacing.s16,
      top: this.secondary ? 0 : AppTheme.spacing.pageTop,
      bottom: this.secondary ? 0 : AppTheme.spacing.s12
    })
    .alignItems(VerticalAlign.Center)
    .backgroundBlurStyle(this.barBlur())
    .backgroundColor(Color.Transparent)
  }

  /** The item's own text when it is a literal; this header renders text actions only. */
  private menuLabel(item: HdsNavigationMenuItemOptions): string {
    const label = item.content?.label;
    return typeof label === 'string' ? label : '';
  }
}
