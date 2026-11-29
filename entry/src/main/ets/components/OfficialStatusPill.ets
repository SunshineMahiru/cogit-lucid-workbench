import { Chip } from '@kit.ArkUI';
import { OfficialTokens } from '../theme/OfficialTokens';

/** Status tiers a marker can state; only the tier picks the form and colour. */
export enum OfficialStatusTone {
  ACTIVE,
  PASSED,
  ENDED,
  UPCOMING
}

/**
 * Status marker: passed carries a solid official capsule with reversed text; active takes a light
 * brand backing with brand text; ended and upcoming stay plain text without a background. The
 * component owns every colour, so callers cannot override the official palette.
 */
@ComponentV2
export struct OfficialStatusPill {
  @Param label: string = '';
  @Param tone: OfficialStatusTone = OfficialStatusTone.ENDED;
  @Param pillId: string = '';

  private isSolid(): boolean {
    return this.tone === OfficialStatusTone.PASSED;
  }

  /** Active uses a light brand backing; passed takes the official success semantics. */
  private solidFill(): ResourceColor {
    return OfficialTokens.color.confirm;
  }

  @Builder
  softPill() {
    Stack({ alignContent: Alignment.Center }) {
      Text(this.label)
        .fontSize(OfficialTokens.font.bodyM)
        .fontWeight(FontWeight.Medium)
        .fontColor(OfficialTokens.color.brand)
        .maxLines(1)
    }
    .height(28)
    .constraintSize({ minWidth: 80 })
    .padding({ left: OfficialTokens.size.gapS, right: OfficialTokens.size.gapS })
    .backgroundColor(OfficialTokens.color.emphasize)
    .borderRadius(4)
  }

  /** Upcoming doors rest on the plain divider grey with secondary ink. */
  @Builder
  upcomingPill() {
    Stack({ alignContent: Alignment.Center }) {
      Text(this.label)
        .fontSize(OfficialTokens.font.bodyM)
        .fontColor(OfficialTokens.color.textSecondary)
        .maxLines(1)
    }
    .height(28)
    .constraintSize({ minWidth: 100 })
    .padding({ left: OfficialTokens.size.gapM, right: OfficialTokens.size.gapM })
    .backgroundColor(OfficialTokens.color.divider)
    .borderRadius(4)
  }

  @Builder
  solidPill() {
    Chip({
      label: {
        text: this.label,
        fontSize: OfficialTokens.font.bodyS,
        fontColor: OfficialTokens.color.onBrand,
        activatedFontColor: OfficialTokens.color.onBrand
      },
      backgroundColor: this.solidFill(),
      activated: true,
      activatedBackgroundColor: this.solidFill(),
      allowClose: false
    })
  }

  @Builder
  plainLabel() {
    Text(this.label)
      .fontSize(OfficialTokens.font.bodyS)
      .fontColor(OfficialTokens.color.textTertiary)
      .maxLines(1)
      .textOverflow({ overflow: TextOverflow.Ellipsis })
  }

  build() {
    Row() {
      if (this.tone === OfficialStatusTone.ACTIVE) {
        this.softPill()
      } else if (this.tone === OfficialStatusTone.UPCOMING) {
        this.upcomingPill()
      } else if (this.isSolid()) {
        this.solidPill()
      } else {
        this.plainLabel()
      }
    }
    .id(this.pillId)
    .accessibilityText(this.label)
  }
}
