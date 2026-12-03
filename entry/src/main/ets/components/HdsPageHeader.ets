import { OfficialTokens } from '../theme/OfficialTokens';
import { titleBarStyle } from '../theme/HdsStyle';
import { AppTheme, isDarkMode, offThemeChanged, onThemeChanged, resolveColorHex, THEME_FALLBACK, withAlpha }
  from '../theme/AppTheme';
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
  @Param showBack: boolean = false;
  @Param backId: string = 'nav.destination.back';
  @Event onBack: () => void = () => {
  };
  /** One visible action beside the title, e.g. the trace page's why entry. */
  @Param actionLabel: string = '';
  @Param actionId: string = '';
  /** When given, the action draws as a round icon button and the label becomes its a11y text. */
  @Param actionSymbol: Resource | undefined = undefined;
  @Event onAction: () => void = () => {
  };
  /** Structured page actions for pushed pages; the label is the item's own text. */
  @Param menuItems: Array<HdsNavigationMenuItemOptions> = [];
  /** Translucent page tint under the blur; recomputed when the light or dark mode flips. */
  @Local barTint: ResourceColor = Color.Transparent;

  private themeListener: () => void = (): void => {
    this.barTint = this.computeTint();
  };

  aboutToAppear(): void {
    this.barTint = this.computeTint();
    onThemeChanged(this.themeListener);
  }

  aboutToDisappear(): void {
    offThemeChanged(this.themeListener);
  }

  private barHeight(): Length {
    return 56;
  }

  private titleSize(): number {
    return 24;
  }

  /** Backdrop blur radius from the global token; the disabled switch turns blur off. */
  private barBlurRadius(): number {
    const style = titleBarStyle();
    return style.enableScrollEffect ? style.scrollBlurRadius : 0;
  }

  /**
   * Page colour at the global tint alpha. Resolving the resource keeps the tint on the official
   * palette in both modes; the fallbacks only cover a missing resource context.
   */
  private computeTint(): ResourceColor {
    const style = titleBarStyle();
    if (!style.enableScrollEffect || style.scrollTintAlpha <= 0) {
      return Color.Transparent;
    }
    const context = this.getUIContext().getHostContext();
    const pageHex = resolveColorHex(AppTheme.color.page, context);
    const base = pageHex.length > 0 ? pageHex : (isDarkMode() ? THEME_FALLBACK.pageDark : THEME_FALLBACK.page);
    return withAlpha(base, style.scrollTintAlpha);
  }

  /** Round back control: the official circle backboard with the system chevron. */
  @Builder
  backControl() {
    Column() {
      SymbolGlyph($r('sys.symbol.chevron_backward'))
        .fontSize(18)
        .fontColor([OfficialTokens.color.iconPrimary])
    }
    .id(this.backId)
    .width(OfficialTokens.size.touch)
    .height(OfficialTokens.size.touch)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(OfficialTokens.color.circleButton)
    .borderRadius(OfficialTokens.metric.radiusControlVp)
    .accessibilityText('返回')
    .clickEffect({ level: ClickEffectLevel.LIGHT })
    .onClick(() => {
      this.onBack();
    })
  }

  /** Round icon action, or a plain text action when no symbol is given. */
  @Builder
  actionControl(id: string, label: string, symbol: Resource | undefined,
    action: (() => void) | undefined) {
    if (symbol !== undefined) {
      Column() {
        SymbolGlyph(symbol)
          .fontSize(OfficialTokens.size.titleIcon)
          .fontColor([OfficialTokens.color.iconPrimary])
      }
      .id(id)
      .width(OfficialTokens.size.touch)
      .height(OfficialTokens.size.touch)
      .justifyContent(FlexAlign.Center)
      .backgroundColor(OfficialTokens.color.circleButton)
      .borderRadius(OfficialTokens.size.touch)
      .accessibilityText(label)
      .clickEffect({ level: ClickEffectLevel.LIGHT })
      .onClick(() => {
        if (action !== undefined) {
          action();
        }
      })
    } else {
      Text(label)
        .id(id)
        .fontSize(OfficialTokens.font.bodyM)
        .fontColor(OfficialTokens.color.textPrimary)
        .height(OfficialTokens.size.touch)
        .constraintSize({ minWidth: OfficialTokens.size.touch })
        .padding({ left: OfficialTokens.size.gapS, right: OfficialTokens.size.gapS })
        .textAlign(TextAlign.Center)
        .accessibilityText(label)
        .clickEffect({ level: ClickEffectLevel.LIGHT })
        .onClick(() => {
          if (action !== undefined) {
            action();
          }
        })
    }
  }

  build() {
    Row({ space: OfficialTokens.metric.gapVp }) {
      if (this.showBack) {
        this.backControl()
      }
      Text(this.title)
        .id('nav.destination.title')
        .fontSize(this.titleSize())
        .fontWeight(FontWeight.Bold)
        .lineHeight(OfficialTokens.metric.lineTitle)
        .fontColor(OfficialTokens.color.titleBarText)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)

      if (this.actionLabel.length > 0) {
        this.actionControl(this.actionId, this.actionLabel, this.actionSymbol, this.onAction)
      }
      ForEach(this.menuItems, (item: HdsNavigationMenuItemOptions) => {
        this.actionControl(item.content?.componentId ?? '', this.menuLabel(item), undefined, item.content?.action)
      }, (item: HdsNavigationMenuItemOptions, index: number) => `${item.content?.componentId ?? ''}_${index}`)
    }
    .width('100%')
    .height(this.barHeight())
    .padding({
      left: OfficialTokens.size.pageStart,
      right: OfficialTokens.size.pageEnd
    })
    .alignItems(VerticalAlign.Center)
    .backdropBlur(this.barBlurRadius())
    .backgroundColor(this.barTint)
  }

  /** The item's own text when it is a literal; this header renders text actions only. */
  private menuLabel(item: HdsNavigationMenuItemOptions): string {
    const label = item.content?.label;
    return typeof label === 'string' ? label : '';
  }
}
