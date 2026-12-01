import { AppTheme, FONT_WEIGHT } from '../theme/AppTheme';
import { STRENGTH_FULL } from '../analysis/evidence/StrengthMatrix';
import { roleLineHeight } from '../theme/SurfaceSpec';
import { OfficialTokens } from '../theme/OfficialTokens';

const LEVEL_LABELS: string[] = ['不支持', '线索', '有限结论', '可结论'];

/**
 * Three-step strength scale for one claim. It never blocks writing: below full strength
 * it asks for a downgrade reason, and the author decides what to keep.
 */
@ComponentV2
export struct StrengthMeter {
  @Param cap: number = 0;
  @Param scopeLabel: string = '';
  @Param supporting: string[] = [];
  @Param challenging: string[] = [];
  @Param cannotSay: string[] = [];
  @Param reason: string = '';
  @Param reasonId: string = 'strength_reason';
  /** Root id of the meter itself, so a claim's scale can be located in the layout dump. */
  @Param meterId: string = 'strength_meter';
  /** A claim at full strength has no reason node; the caller decides this from the cap. */
  @Param showReason: boolean = true;
  /** The claim screen shows evidence in two equal groups of its own, so it hides these lines. */
  @Param showEvidence: boolean = true;
  /** A read-only claim screen shows the saved reason under the scale, never an input. */
  @Param reasonReadOnly: boolean = false;
  /** The claim screen states the scope beside the title and hides the meter's own copy. */
  @Param showScopeLabel: boolean = true;
  /** The claim screen carries one tier word of its own, so the meter's four-step label steps back. */
  @Param showLabel: boolean = true;
  /** Hides the cannot-say disclosure when the page keeps its first screen to three blocks. */
  @Param showNotes: boolean = true;
  @Event onReasonChange: (value: string) => void = () => {};
  @Local notesOpen: boolean = false;

  private levelLabel(): string {
    const index = Math.min(3, Math.max(0, Math.round(this.cap)));
    return LEVEL_LABELS[index];
  }

  /** Reached cells carry the primary ink; unreached cells stay the empty divider grey. */
  private segmentFill(step: number): ResourceColor {
    return step <= this.cap ? OfficialTokens.color.textPrimary : OfficialTokens.color.divider;
  }

  private reasonHint(): string {
    return this.cap >= 3 ? '可补充说明（可空）' : '为什么现有证据只能到这里（必填）';
  }

  private supportText(): string {
    return this.supporting.length > 0 ? this.supporting.join('、') : '暂无支持性证据';
  }

  private challengeText(): string {
    return this.challenging.length > 0 ? this.challenging.join('、') : '暂无挑战性证据';
  }

  build() {
    Column({ space: AppTheme.spacing.s6 }) {
      if (this.showScopeLabel) {
        Text(this.scopeLabel)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textSecondary)
          .width('100%')
      }

      Row({ space: OfficialTokens.metric.gapMVp }) {
        Row().layoutWeight(1).height(8).borderRadius(AppTheme.radius.xs)
          .backgroundColor(this.segmentFill(1))
          .id(`${this.meterId}_seg1`)
        Row().layoutWeight(1).height(8).borderRadius(AppTheme.radius.xs)
          .backgroundColor(this.segmentFill(2))
          .id(`${this.meterId}_seg2`)
        Row().layoutWeight(1).height(8).borderRadius(AppTheme.radius.xs)
          .backgroundColor(this.segmentFill(3))
          .id(`${this.meterId}_seg3`)
      }
      .width('100%')
      .accessibilityText(`证据强度 ${this.levelLabel()}`)

      if (this.showLabel) {
        Text(this.levelLabel())
          .fontSize(AppTheme.font.caption)
          .fontWeight(FONT_WEIGHT.caption)
          .lineHeight(roleLineHeight('label'))
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
      }

      if (this.reasonReadOnly && this.cap < STRENGTH_FULL && this.reason.length > 0) {
        Text(this.reason)
          .fontSize(AppTheme.font.body)
          .fontWeight(FONT_WEIGHT.note)
          .lineHeight(roleLineHeight('note'))
          .fontColor(OfficialTokens.color.textTertiary)
          .width('100%')
      }

      if (this.showEvidence) {
        Text(`支持：${this.supportText()}`)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
        Text(`挑战：${this.challengeText()}`)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }

      if (this.showReason && !this.reasonReadOnly) {
        TextInput({ text: this.reason, placeholder: this.reasonHint() })
          .id(this.reasonId)
          .fontSize(AppTheme.font.caption)
          .padding(AppTheme.spacing.s8)
          .backgroundColor(AppTheme.color.surfaceAlt)
          .borderRadius(AppTheme.radius.sm)
          .onChange((value: string) => {
            this.onReasonChange(value);
          })
      }

      if (this.showNotes) {
        Row() {
          Text('这个强度不能说明什么')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
            .layoutWeight(1)
          Text(this.notesOpen ? '收起' : '展开')
            .id(`${this.reasonId}_notes`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.inkQuiet)
            .padding(AppTheme.spacing.s8)
            .onClick(() => {
              this.notesOpen = !this.notesOpen;
            })
        }
        .width('100%')

        if (this.notesOpen) {
          ForEach(this.cannotSay, (line: string) => {
            Text(`· ${line}`)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
          }, (line: string) => line)
        }
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .id(this.meterId)
  }
}