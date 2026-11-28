import { OfficialTokens } from '../theme/OfficialTokens';
import { titleBarStyle } from '../theme/HdsStyle';
import { HdsNavigationMenuItemOptions } from '@kit.UIDesignKit';

/**
 * HDS page title bar: the primary form takes the official emphasize height and primary title size,
 * the secondary form takes the default height and secondary title size, with an optional back
 * control. The scroll blur follows the frozen title bar token, so enabling it in HdsStyle changes
 * this header's material. Actions arrive as data, which keeps one action style across every page.
 */
@ComponentV2
export struct HdsPageHeader {
  @Param title: string = '';
  /** Secondary pages use the default bar height and the secondary title size. */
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

  private barHeight(): Length {
    return this.secondary ? OfficialTokens.size.titleBarSecondary : OfficialTokens.size.titleBarPrimary;
  }

  private titleSize(): Resource {
    return this.secondary ? OfficialTokens.font.titleSecondary : OfficialTokens.font.titlePrimary;
  }

  private barBlur(): BlurStyle {
    return titleBarStyle().enableScrollEffect ? BlurStyle.COMPONENT_THICK : BlurStyle.NONE;
  }

  @Builder
  backControl() {
    Row() {
      SymbolGlyph($r('sys.symbol.chevron_backward'))
        .fontSize(OfficialTokens.size.titleIcon)
        .fontColor([OfficialTokens.color.titleBarIcon])
    }
    .id(this.backId)
    .width(OfficialTokens.size.touch)
    .height(OfficialTokens.size.touch)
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
        .fontSize(OfficialTokens.font.bodyM)
        .fontColor(OfficialTokens.color.titleBarText)
      .height(OfficialTokens.size.touch)
      .constraintSize({ minWidth: OfficialTokens.size.touch })
      .padding({ left: OfficialTokens.size.gapS, right: OfficialTokens.size.gapS })
      .textAlign(TextAlign.Center)
      .accessibilityText(label)
      .onClick(() => {
        if (action !== undefined) {
          action();
        }
      })
  }

  build() {
    Row({ space: OfficialTokens.metric.gapVp }) {
      if (this.showBack) {
        this.backControl()
      }
      Column({ space: OfficialTokens.metric.tightGapVp }) {
        Text(this.title)
          .id('nav.destination.title')
          .fontSize(this.titleSize())
          .fontWeight(FontWeight.Bold)
          .lineHeight(OfficialTokens.metric.lineTitle)
          .fontColor(OfficialTokens.color.titleBarText)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        if (!this.secondary && this.subtitle.length > 0) {
          Text(this.subtitle)
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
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
      left: OfficialTokens.size.titlePadStart,
      right: OfficialTokens.size.titlePadEnd,
      top: this.secondary ? 0 : OfficialTokens.size.titlePadTop,
      bottom: this.secondary ? 0 : OfficialTokens.size.titlePadBottom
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
