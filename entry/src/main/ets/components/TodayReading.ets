import { OfficialTokens } from '../theme/OfficialTokens';
import { ROLE_LINE_HEIGHT } from '../theme/SurfaceSpec';
import { StatusService } from '../status';
import { formatDate } from '../analysis/time/DateTime';
import { PREVIEW_WRITE_BLOCKED } from '../preview/PreviewMode';
import { showFeedback } from './Feedback';

const SCORE_STEPS: number[] = [0, 1, 2, 3, 4];
const CELL_HEIGHT = 40;

/**
 * Today's function and pleasure self-ratings, shared by the trace page and the limit page.
 * The two rows sit on the page itself with no container; each tap writes one rating and a
 * second tap on the same cell clears it, which stays different from a rating of zero.
 * Hosts pass the node prefix so both screens keep their own ids for the same cells.
 */
@ComponentV2
export struct TodayReading {
  /** Element id prefix, `trace.rate` or `limit.rate`. */
  @Param nodePrefix: string = 'trace.rate';
  /** Bumped by the host when its tab reloads, so the cells reread today's values. */
  @Param refreshToken: number = 0;
  @Local todayFunction: number | null = null;
  @Local todayPleasure: number | null = null;
  @Local saving: boolean = false;

  aboutToAppear(): void {
    this.loadToday();
  }

  @Monitor('refreshToken')
  onRefreshToken(): void {
    this.loadToday();
  }

  private async loadToday(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    try {
      const service = await StatusService.open(context);
      const record = await service.findRecord(formatDate(Date.now()));
      this.todayFunction = record?.functionScore ?? null;
      this.todayPleasure = record?.pleasureScore ?? null;
    } catch (error) {
      this.todayFunction = null;
      this.todayPleasure = null;
    }
  }

  private isSelected(kind: string, step: number): boolean {
    const current = kind === 'function' ? this.todayFunction : this.todayPleasure;
    return current === step;
  }

  private async rate(kind: 'function' | 'pleasure', step: number): Promise<void> {
    if (this.saving) {
      return;
    }
    const current = kind === 'function' ? this.todayFunction : this.todayPleasure;
    const next = current === step ? null : step;
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      showFeedback(this.getUIContext(), PREVIEW_WRITE_BLOCKED);
      return;
    }
    this.saving = true;
    if (kind === 'function') {
      this.todayFunction = next;
    } else {
      this.todayPleasure = next;
    }
    try {
      const service = await StatusService.open(context);
      await service.rateToday(kind, next);
    } catch (error) {
      if (kind === 'function') {
        this.todayFunction = current;
      } else {
        this.todayPleasure = current;
      }
      showFeedback(this.getUIContext(), '读数没有存上，请重试');
    } finally {
      this.saving = false;
    }
  }

  @Builder
  scoreCell(kind: 'function' | 'pleasure', step: number) {
    Row({ space: OfficialTokens.metric.gapSVp }) {
      Text(`${step}`)
        .fontSize(OfficialTokens.font.subtitleS)
        .fontWeight(FontWeight.Medium)
        .lineHeight(OfficialTokens.metric.lineReading)
        .fontColor(this.isSelected(kind, step) ? OfficialTokens.color.brand : OfficialTokens.color.textPrimary)
      if (this.isSelected(kind, step)) {
        SymbolGlyph($r('sys.symbol.checkmark_circle_fill'))
          .fontSize(OfficialTokens.font.bodyM)
          .fontColor([OfficialTokens.color.brand])
      }
    }
    .id(`${this.nodePrefix}.${kind}.${step}`)
    .width('100%')
    .height(CELL_HEIGHT)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(this.isSelected(kind, step) ? OfficialTokens.color.emphasize : Color.Transparent)
    .borderRadius(OfficialTokens.metric.radiusControlVp)
    .accessibilityText(`${kind === 'function' ? '功能' : '愉悦'} ${step}`)
    .onClick(() => {
      this.rate(kind, step);
    })
  }

  @Builder
  rowLabel(text: string) {
    Text(text)
      .fontSize(OfficialTokens.font.captionL)
      .fontWeight(FontWeight.Medium)
      .lineHeight(ROLE_LINE_HEIGHT.label)
      .fontColor(OfficialTokens.color.textSecondary)
      .width('100%')
  }

  build() {
    Grid() {
      GridItem() {
        this.rowLabel('功能')
      }
      .width('100%')
      ForEach(SCORE_STEPS, (step: number) => {
        GridItem() {
          this.scoreCell('function', step)
        }
        .width('100%')
      }, (step: number) => `function_${step}`)

      GridItem() {
        this.rowLabel('愉悦')
      }
      .width('100%')
      ForEach(SCORE_STEPS, (step: number) => {
        GridItem() {
          this.scoreCell('pleasure', step)
        }
        .width('100%')
      }, (step: number) => `pleasure_${step}`)
    }
    .columnsTemplate('1.2fr 1fr 1fr 1fr 1fr 1fr')
    .rowsTemplate('1fr 1fr')
    .columnsGap(OfficialTokens.metric.gapVp)
    .rowsGap(OfficialTokens.metric.tightGapVp)
    .width('100%')
    .height(CELL_HEIGHT * 2 + OfficialTokens.metric.tightGapVp)
  }
}
