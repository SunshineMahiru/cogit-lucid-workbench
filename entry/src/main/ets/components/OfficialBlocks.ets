import {
  ComposeListItem,
  ContentItem,
  LengthMetrics,
  OperateIcon,
  OperateItem,
  OperationOption,
  OperationType,
  SubHeader,
  SymbolGlyphModifier
} from '@kit.ArkUI';
import { OfficialTokens } from '../theme/OfficialTokens';

/**
 * Official block primitives for the root positions: a grouped section title, a list card row and a
 * skeleton bar. Every value comes from `OfficialTokens`, so the blocks follow the system theme in
 * both light and dark and never carry a literal colour or size of their own.
 */

/** Widths cycled by the skeleton, so a block of bars never looks like one repeated line. */
const SKELETON_WIDTHS: string[] = ['62%', '40%', '54%', '34%', '70%', '46%'];

/**
 * Section title above a group of cards: the platform SubHeader carries the title and the
 * optional right action, so the size and inset stay official. The caller owns the horizontal
 * page inset; this block only adds vertical space.
 */
@ComponentV2
export struct OfficialSectionTitle {
  @Param title: string = '';
  @Param actionLabel: string = '';
  @Param actionId: string = '';
  @Event onAction: () => void = () => {
  };

  /** One right-side text action; the header draws and styles it itself. */
  private actionItems(): Array<OperationOption> {
    const item: OperationOption = {
      value: this.actionLabel,
      id: this.actionId,
      action: () => {
        this.onAction();
      }
    };
    return [item];
  }

  build() {
    Column() {
      SubHeader({
        primaryTitle: this.title,
        operationType: this.actionLabel.length > 0 ? OperationType.BUTTON : undefined,
        operationItem: this.actionLabel.length > 0 ? this.actionItems() : undefined,
        contentMargin: {
          start: LengthMetrics.resource($r('sys.float.padding_level0')),
          end: LengthMetrics.resource($r('sys.float.padding_level0'))
        }
      })
    }
    .width('100%')
    .constraintSize({ minHeight: OfficialTokens.size.sectionTitleHeight })
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Start)
  }
}

/**
 * One row of a list card. When text fields are given the row renders the platform
 * ComposeListItem (icon, primary and secondary text, description, arrow and action text); a
 * caller with a richer body passes the `content` builder instead. Rows never draw a divider:
 * adjacent cards are separated by the page background between them.
 */
@ComponentV2
export struct OfficialListRow {
  @Param rowId: string = '';
  /** Retained for existing callers; no row draws a hairline between neighbours any more. */
  @Param showDivider: boolean = false;
  @Param showChevron: boolean = false;
  @Param roundTop: boolean = false;
  @Param roundBottom: boolean = false;
  @Param flush: boolean = false;
  @Param a11yText: string = '';
  /** ComposeListItem form: leading symbol, main line, secondary line and description. */
  @Param primaryText: string = '';
  @Param secondaryText: string = '';
  @Param description: string = '';
  @Param symbolIcon: Resource | undefined = undefined;
  /** ComposeListItem form: right-side action text before the arrow. */
  @Param operateText: string = '';
  @Event onTap: () => void = () => {
  };
  @BuilderParam content: () => void = this.emptyContent;

  @Builder
  emptyContent() {
  }

  private hasTextMode(): boolean {
    return this.primaryText.length > 0;
  }

  private rowRadius(): BorderRadiuses {
    const card: Resource = OfficialTokens.radius.card;
    return {
      topLeft: this.roundTop ? card : 0,
      topRight: this.roundTop ? card : 0,
      bottomLeft: this.roundBottom ? card : 0,
      bottomRight: this.roundBottom ? card : 0
    };
  }

  /** Card content inset: 12 vp on every side, flush or not, so rows share one inner edge. */
  private inset(): Length {
    return OfficialTokens.size.gapM;
  }

  /** The official list item carries the icon, both text lines and the description. */
  private composeContent(): ContentItem {
    const item: ContentItem = new ContentItem();
    item.primaryText = this.primaryText;
    if (this.secondaryText.length > 0) {
      item.secondaryText = this.secondaryText;
    }
    if (this.description.length > 0) {
      item.description = this.description;
    }
    if (this.symbolIcon !== undefined) {
      const glyph: SymbolGlyphModifier = new SymbolGlyphModifier(this.symbolIcon);
      glyph.fontColor([OfficialTokens.color.iconSecondary]);
      item.symbolStyle = glyph;
    }
    return item;
  }

  /** Right side: optional action text and the official forward arrow. */
  private composeOperate(): OperateItem | undefined {
    if (!this.showChevron && this.operateText.length === 0) {
      return undefined;
    }
    const operate: OperateItem = new OperateItem();
    if (this.operateText.length > 0) {
      operate.text = this.operateText;
    }
    if (this.showChevron) {
      const glyph: SymbolGlyphModifier = new SymbolGlyphModifier($r('sys.symbol.chevron_forward'));
      glyph.fontColor([OfficialTokens.color.iconSecondary]);
      const arrow: OperateIcon = { value: '', symbolStyle: glyph };
      operate.arrow = arrow;
    }
    return operate;
  }

  build() {
    Column() {
      if (this.hasTextMode()) {
        ComposeListItem({
          contentItem: this.composeContent(),
          operateItem: this.composeOperate()
        })
      } else {
        Row({ space: OfficialTokens.metric.gapVp }) {
          Column() {
            this.content()
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          if (this.showChevron) {
            SymbolGlyph($r('sys.symbol.chevron_forward'))
              .fontSize(OfficialTokens.size.rowIcon)
              .fontColor([OfficialTokens.color.iconSecondary])
          }
        }
        .width('100%')
        .constraintSize({ minHeight: OfficialTokens.size.touch })
        .padding({
          left: this.inset(),
          right: this.inset(),
          top: this.flush ? OfficialTokens.size.gapL : OfficialTokens.size.gapM,
          bottom: this.flush ? OfficialTokens.size.gapL : OfficialTokens.size.gapM
        })
        .alignItems(VerticalAlign.Center)
      }
    }
    .width('100%')
    .backgroundColor(OfficialTokens.color.listCard)
    .borderRadius(this.rowRadius())
    .clip(true)
    .id(this.rowId)
    .accessibilityText(this.a11yText)
    .clickEffect({ level: ClickEffectLevel.LIGHT })
    .onClick(() => {
      this.onTap();
    })
  }
}

/** Official skeleton bars: the secondary background at the small module radius. */
@ComponentV2
export struct OfficialSkeleton {
  @Param rowCount: number = 2;
  @Param skeletonId: string = '';

  private barWidth(index: number): string {
    return SKELETON_WIDTHS[index % SKELETON_WIDTHS.length];
  }

  private indices(): number[] {
    const list: number[] = [];
    for (let index = 0; index < this.rowCount; index++) {
      list.push(index);
    }
    return list;
  }

  build() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      ForEach(this.indices(), (index: number) => {
        Row()
          .width(this.barWidth(index))
          .height(OfficialTokens.size.gapL)
          .backgroundColor(OfficialTokens.color.skeleton)
          .borderRadius(OfficialTokens.radius.small)
      }, (index: number) => `${index}`)
    }
    .width('100%')
    .id(this.skeletonId)
    .alignItems(HorizontalAlign.Start)
  }
}
