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
 * Status marker: active and passed carry a solid official capsule with reversed text; ended and
 * upcoming stay plain text without a background. The component owns every colour, so callers
 * cannot override the official palette.
 */
@ComponentV2
export struct OfficialStatusPill {
  @Param label: string = '';
  @Param tone: OfficialStatusTone = OfficialStatusTone.ENDED;
  @Param pillId: string = '';

  private isSolid(): boolean {
    return this.tone === OfficialStatusTone.ACTIVE || this.tone === OfficialStatusTone.PASSED;
  }

  /** Active takes the official brand; passed takes the official success semantics. */
  private solidFill(): ResourceColor {
    return this.tone === OfficialStatusTone.ACTIVE ? OfficialTokens.color.brand : OfficialTokens.color.confirm;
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
      if (this.isSolid()) {
        this.solidPill()
      } else {
        this.plainLabel()
      }
    }
    .id(this.pillId)
    .accessibilityText(this.label)
  }
}
