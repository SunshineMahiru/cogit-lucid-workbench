import { OfficialTokens } from '../theme/OfficialTokens';
import { loadingDelayFor } from '../theme/Breakpoints';
import { wideWindow } from '../theme/WindowMetrics';
import {
  ColorOptions,
  HdsListItemCard,
  IconSize,
  PrefixIcon,
  PrefixIconOptions,
  SuffixArrow,
  SymbolGlyphOptions
} from '@kit.UIDesignKit';

/**
 * Official block primitives for the root positions: a grouped section title, a list card, a row
 * and a skeleton bar. Every value comes from `OfficialTokens`, so the blocks follow the system
 * theme in both light and dark and never carry a literal colour or size of their own.
 */

/** Widths cycled by the skeleton, so a block of bars never looks like one repeated line. */
const SKELETON_WIDTHS: string[] = ['62%', '40%', '54%', '34%', '70%', '46%'];

/**
 * The one hairline between rows of a list group: 1 px, starting past the leading icon and
 * ending short of the trailing edge. Passed to the platform divider of a List or a group.
 */
export function officialGroupDivider(): ListDividerOptions {
  return {
    strokeWidth: '1px',
    color: OfficialTokens.color.divider,
    startMargin: OfficialTokens.metric.groupDividerStartVp,
    endMargin: OfficialTokens.metric.groupDividerEndVp
  };
}

/**
 * Section title above a group of cards: a quiet secondary line with an optional right action.
 * The caller owns the horizontal page inset; this block only adds vertical space.
 */
@ComponentV2
export struct OfficialSectionTitle {
  @Param title: string = '';
  @Param actionLabel: string = '';
  @Param actionId: string = '';
  @Event onAction: () => void = () => {
  };

  build() {
    Row({ space: OfficialTokens.metric.gapVp }) {
      Text(this.title)
        .fontSize(OfficialTokens.font.bodyL)
        .fontWeight(FontWeight.Medium)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textSecondary)
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      if (this.actionLabel.length > 0) {
        Text(this.actionLabel)
          .id(this.actionId)
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textSecondary)
          .constraintSize({ minHeight: OfficialTokens.size.touch })
          .padding({ left: OfficialTokens.size.gapS, right: OfficialTokens.size.gapS })
          .textAlign(TextAlign.End)
          .clickEffect({ level: ClickEffectLevel.LIGHT })
          .onClick(() => {
            this.onAction();
          })
      }
    }
    .width('100%')
    .constraintSize({ minHeight: OfficialTokens.size.sectionTitleHeight })
    .alignItems(VerticalAlign.Center)
  }
}

/**
 * A group card: one white rounded container for several rows. The group owns the background,
 * radius and clipping; rows inside pass `inGroup` and draw a hairline between neighbours.
 */
@ComponentV2
export struct OfficialListCard {
  @Param cardId: string = '';
  @BuilderParam content: () => void = this.emptyContent;

  @Builder
  emptyContent() {
  }

  build() {
    Column() {
      this.content()
    }
    .width('100%')
    .backgroundColor(OfficialTokens.color.listCard)
    .borderRadius(OfficialTokens.metric.radiusCardVp)
    .clip(true)
    .id(this.cardId)
  }
}

/**
 * One row of a list card. Text rows draw a leading symbol, the primary line, an optional
 * secondary line and description, then the right side (action text, arrow). A caller with a
 * richer body passes the `content` builder instead.
 */
@ComponentV2
export struct OfficialListRow {
  @Param rowId: string = '';
  /** True inside an `OfficialListCard`: no own backboard, only the group's hairline. */
  @Param inGroup: boolean = false;
  /** Exact row height with no vertical padding of its own; zero keeps the padded form. */
  @Param rowHeight: number = 0;
  /** Vertical padding override in vp; a negative value keeps the flush or default step. */
  @Param contentTop: number = -1;
  @Param contentBottom: number = -1;
  /** Draws the group hairline above this row; the first row of a group leaves it off. */
  @Param dividerTop: boolean = false;
  @Param showChevron: boolean = false;
  @Param roundTop: boolean = false;
  @Param roundBottom: boolean = false;
  @Param flush: boolean = false;
  @Param a11yText: string = '';
  @Param primaryText: string = '';
  @Param secondaryText: string = '';
  @Param description: string = '';
  @Param symbolIcon: Resource | undefined = undefined;
  /** Right-side action text before the arrow. */
  @Param operateText: string = '';
  /** Draws the platform list card; the self-drawn row stays the default for custom bodies. */
  @Param officialCard: boolean = false;
  @Event onTap: () => void = () => {
  };
  @BuilderParam content: () => void = this.emptyContent;

  @Builder
  emptyContent() {
  }

  private hasTextMode(): boolean {
    return this.primaryText.length > 0;
  }

  /** One-line rows take the 56 vp efficiency height; richer rows keep the card's own height. */
  private singleLine(): boolean {
    return this.secondaryText.length === 0 && this.description.length === 0;
  }

  private rowRadius(): BorderRadiuses {
    const card: number = OfficialTokens.metric.radiusCardVp;
    return {
      topLeft: this.roundTop ? card : 0,
      topRight: this.roundTop ? card : 0,
      bottomLeft: this.roundBottom ? card : 0,
      bottomRight: this.roundBottom ? card : 0
    };
  }

  /** Card content inset: 12 vp on every side, flush or not, so rows share one inner edge. */
  private inset(): Length {
    return OfficialTokens.size.gapL;
  }

  /** Leading symbol as the platform prefix icon; absent when the row carries none. */
  private prefix(): PrefixIcon | undefined {
    if (this.symbolIcon === undefined) {
      return undefined;
    }
    const glyph: SymbolGlyphOptions = { symbol: this.symbolIcon };
    const options: PrefixIconOptions = { iconSize: IconSize.SYSTEM_ICON, iconValue: glyph };
    return new PrefixIcon(options);
  }

  /** Forward arrow as the platform suffix; absent when the row opens nothing. */
  private suffix(): SuffixArrow | undefined {
    if (!this.showChevron) {
      return undefined;
    }
    const options: ColorOptions = { color: OfficialTokens.color.textTertiary };
    return new SuffixArrow(options);
  }

  /** Platform list card form for plain text rows. */
  @Builder
  officialCardRow() {
    Column() {
      HdsListItemCard({
        prefixItem: this.prefix(),
        textItem: {
          primaryText: { text: this.primaryText },
          secondaryText: this.secondaryText.length > 0 ? { text: this.secondaryText } : undefined,
          description: this.description.length > 0 ? { text: this.description } : undefined
        },
        suffixItem: this.suffix(),
        cardHeight: this.singleLine() ? OfficialTokens.metric.listRowVp : undefined,
        cardBackgroundColor: this.inGroup ? Color.Transparent : OfficialTokens.color.listCard,
        cardBorderRadius: this.inGroup ? 0 : OfficialTokens.metric.radiusCardVp,
        onClick: () => {
          this.onTap();
        }
      })
    }
    .width('100%')
    .id(this.rowId)
    .accessibilityText(this.a11yText)
  }

  /** Text form: symbol, two text lines and the description, then the right side. */
  @Builder
  textContent() {
    Row({ space: OfficialTokens.metric.gapMVp }) {
      if (this.symbolIcon !== undefined) {
        SymbolGlyph(this.symbolIcon)
          .fontSize(OfficialTokens.size.rowIcon)
          .fontColor([OfficialTokens.color.iconSecondary])
      }
      Column({ space: OfficialTokens.metric.tightGapVp }) {
        Text(this.primaryText)
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        if (this.secondaryText.length > 0) {
          Text(this.secondaryText)
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
        }
        if (this.description.length > 0) {
          Text(this.description)
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textTertiary)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      if (this.operateText.length > 0) {
        Text(this.operateText)
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textTertiary)
          .maxLines(1)
      }

      if (this.showChevron) {
        SymbolGlyph($r('sys.symbol.chevron_forward'))
          .fontSize(OfficialTokens.size.rowIcon)
          .fontColor([OfficialTokens.color.textTertiary])
      }
    }
    .width('100%')
    .height(this.rowHeight > 0 ? this.rowHeight : undefined)
    .constraintSize({ minHeight: this.rowHeight > 0 ? this.rowHeight : OfficialTokens.size.touch })
    .alignItems(VerticalAlign.Center)
  }

  build() {
    Column() {
      if (this.dividerTop) {
        Divider()
          .strokeWidth(OfficialTokens.metric.hairlineVp)
          .color(OfficialTokens.color.divider)
          .margin({ left: OfficialTokens.size.gapL, right: OfficialTokens.size.gapL })
      }
      if (this.hasTextMode() && this.officialCard) {
        this.officialCardRow()
      } else {
        Column() {
          if (this.hasTextMode()) {
            this.textContent()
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
                  .fontColor([OfficialTokens.color.textTertiary])
              }
            }
            .width('100%')
            .height(this.rowHeight > 0 ? this.rowHeight : undefined)
            .constraintSize({ minHeight: this.rowHeight > 0 ? this.rowHeight : OfficialTokens.size.touch })
            .alignItems(VerticalAlign.Center)
          }
        }
        .width('100%')
        .padding({
          left: this.inset(),
          right: this.inset(),
          top: this.contentTop >= 0 ? this.contentTop :
            (this.rowHeight > 0 ? 0 : (this.flush ? OfficialTokens.size.gapL : OfficialTokens.size.gapM)),
          bottom: this.contentBottom >= 0 ? this.contentBottom :
            (this.rowHeight > 0 ? 0 : (this.flush ? OfficialTokens.size.gapL : OfficialTokens.size.gapM))
        })
      }
    }
    .width('100%')
    .backgroundColor(this.hasTextMode() && this.officialCard ? Color.Transparent :
      (this.inGroup ? Color.Transparent : OfficialTokens.color.listCard))
    .borderRadius(this.hasTextMode() && this.officialCard ? 0 : (this.inGroup ? 0 : this.rowRadius()))
    .clip(!this.inGroup && !(this.hasTextMode() && this.officialCard))
    .id(this.rowId)
    .accessibilityText(this.a11yText)
    .clickEffect({ level: ClickEffectLevel.LIGHT })
    .onClick(() => {
      if (!(this.hasTextMode() && this.officialCard)) {
        this.onTap();
      }
    })
  }
}

/** Official skeleton bars: the secondary background at the small module radius. */
@ComponentV2
export struct OfficialSkeleton {
  @Param rowCount: number = 2;
  @Param skeletonId: string = '';
  /** Bars appear only when the read outlasts the window's patience, so a fast read never flashes. */
  @Local revealed: boolean = false;
  private revealTimer: number = -1;

  aboutToAppear(): void {
    const delay = loadingDelayFor(wideWindow(this.getUIContext()));
    this.revealTimer = setTimeout(() => {
      this.revealed = true;
    }, delay);
  }

  aboutToDisappear(): void {
    if (this.revealTimer >= 0) {
      clearTimeout(this.revealTimer);
      this.revealTimer = -1;
    }
  }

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
      if (this.revealed) {
        ForEach(this.indices(), (index: number) => {
          Row()
            .width(this.barWidth(index))
            .height(OfficialTokens.size.gapL)
            .backgroundColor(OfficialTokens.color.skeleton)
            .borderRadius(OfficialTokens.radius.small)
        }, (index: number) => `${index}`)
      }
    }
    .width('100%')
    .id(this.skeletonId)
    .alignItems(HorizontalAlign.Start)
  }
}
