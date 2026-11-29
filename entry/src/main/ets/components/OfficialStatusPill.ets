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
      Row()
        .width('100%')
        .height('100%')
        .backgroundColor(OfficialTokens.color.brand)
        .opacity(0.12)
        .borderRadius(OfficialTokens.radius.small)
      Text(this.label)
        .fontSize(OfficialTokens.font.bodyS)
        .fontWeight(FontWeight.Medium)
        .fontColor(OfficialTokens.color.brand)
        .maxLines(1)
    }
    .constraintSize({ minHeight: 24, minWidth: 48 })
    .padding({ left: OfficialTokens.size.gapS, right: OfficialTokens.size.gapS })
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
