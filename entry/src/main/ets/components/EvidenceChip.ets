import { AppTheme } from '../theme/AppTheme';
import { EvidenceSource } from '../model/EvidenceItem';
import { evidenceStyle } from '../theme/EvidenceLanguage';

/** Evidence-source tag as a plain text label, used across review/prediction/relation. */
@ComponentV2
export struct EvidenceChip {
  @Param source: EvidenceSource = 'practice';
  @Param compact: boolean = false;

  build() {
    Text(evidenceStyle(this.source).label)
      .fontSize(AppTheme.font.caption)
      .fontColor(AppTheme.color.inkQuiet)
      .maxLines(1)
  }
}
