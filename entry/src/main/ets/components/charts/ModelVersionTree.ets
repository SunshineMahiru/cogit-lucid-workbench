import { canvasHex, offThemeChanged, onThemeChanged, THEME_FALLBACK } from '../../theme/AppTheme';
import { OfficialTokens } from '../../theme/OfficialTokens';
import { ModelVersion, modelStatusText } from '../../model/ModelVersion';
import { CoverageSummary, coverageSummary, edgeLabel } from '../../analysis/model/Negation';

const ROW_HEIGHT = 72;
const NODE_X = 18;
const NODE_RADIUS = 7;

/**
 * Version chain of one model. Nodes are versions, edges carry what the failure came from,
 * and each node shows how the new frame treats the cases the old one explained.
 */
@ComponentV2
export struct ModelVersionTree {
  @Param versions: ModelVersion[] = [];
  @Param idPrefix: string = 'mtree';
  /** Clock from the page; the coverage verdict is stamped with it. */
  @Param now: number = 0;
  @Local canvasHeight: number = ROW_HEIGHT;
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private context: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private themeListener: (() => void) | null = null;

  aboutToAppear(): void {
    this.themeListener = () => {
      this.draw();
    };
    onThemeChanged(this.themeListener);
  }

  aboutToDisappear(): void {
    if (this.themeListener !== null) {
      offThemeChanged(this.themeListener);
      this.themeListener = null;
    }
  }

  @Monitor('versions')
  onVersionsChanged(): void {
    this.canvasHeight = Math.max(ROW_HEIGHT, this.versions.length * ROW_HEIGHT);
    this.draw();
  }

  private draw(): void {
    const height = Math.max(ROW_HEIGHT, this.versions.length * ROW_HEIGHT);
    this.context.clearRect(0, 0, 40, height);
    if (this.versions.length === 0) {
      return;
    }
    this.context.strokeStyle =
      canvasHex(OfficialTokens.color.brand, this.getUIContext().getHostContext(), THEME_FALLBACK.brand,
        THEME_FALLBACK.brandDark);
    this.context.lineWidth = 2;
    for (let index = 1; index < this.versions.length; index += 1) {
      const from = (index - 1) * ROW_HEIGHT + NODE_X;
      const to = index * ROW_HEIGHT + NODE_X;
      this.context.beginPath();
      this.context.moveTo(NODE_X, from);
      this.context.lineTo(NODE_X, to);
      this.context.stroke();
    }
    for (let index = 0; index < this.versions.length; index += 1) {
      const y = index * ROW_HEIGHT + NODE_X;
      const active = this.versions[index].status === 'active';
      this.context.beginPath();
      this.context.arc(NODE_X, y, NODE_RADIUS, 0, Math.PI * 2);
      if (active) {
        this.context.fillStyle =
          canvasHex(OfficialTokens.color.brand, this.getUIContext().getHostContext(), THEME_FALLBACK.brand,
            THEME_FALLBACK.brandDark);
        this.context.fill();
      } else {
        this.context.strokeStyle =
          canvasHex(OfficialTokens.color.divider, this.getUIContext().getHostContext(), THEME_FALLBACK.line,
            THEME_FALLBACK.lineDark);
        this.context.lineWidth = 2;
        this.context.stroke();
      }
    }
  }

  private summaryFor(model: ModelVersion): CoverageSummary {
    return coverageSummary(model.coverage, this.now).value;
  }

  private coverageText(model: ModelVersion): string {
    const summary = this.summaryFor(model);
    if (summary.still + summary.narrowed + summary.noLonger === 0) {
      return '未记录覆盖回归';
    }
    return `仍解释 ${summary.still} · 需限定 ${summary.narrowed} · 不再解释 ${summary.noLonger}`;
  }

  private coverageColor(model: ModelVersion): ResourceColor {
    return this.summaryFor(model).unexplained > 0 ?
      OfficialTokens.color.warning : OfficialTokens.color.textTertiary;
  }

  private nodeLabel(model: ModelVersion): string {
    const status = modelStatusText(model.status);
    return model.status === 'active' ? `v${model.version} · ${status}` : `草稿 · ${status}`;
  }

  build() {
    if (this.versions.length === 0) {
      Text('还没有版本')
        .fontSize(OfficialTokens.font.bodyS)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')
    } else {
      Row() {
        Canvas(this.context)
          .width(40)
          .height(this.canvasHeight)
          .onReady(() => {
            this.canvasHeight = Math.max(ROW_HEIGHT, this.versions.length * ROW_HEIGHT);
            this.draw();
          })
        Column() {
          ForEach(this.versions, (item: ModelVersion, index: number) => {
            Column({ space: OfficialTokens.metric.tightGapVp }) {
              Text(this.nodeLabel(item))
                .fontSize(OfficialTokens.font.bodyL)
                .fontWeight(FontWeight.Medium)
                .fontColor(OfficialTokens.color.textPrimary)
                .width('100%')
              Text(edgeLabel(item.failureSources, index === 0))
                .fontSize(OfficialTokens.font.bodyS)
                .fontColor(OfficialTokens.color.textSecondary)
                .width('100%')
              Text(this.coverageText(item))
                .fontSize(OfficialTokens.font.bodyS)
                .fontColor(this.coverageColor(item))
                .width('100%')
            }
            .width('100%')
            .height(ROW_HEIGHT)
            .alignItems(HorizontalAlign.Start)
            .id(`${this.idPrefix}_node_${item.id}`)
          }, (item: ModelVersion) => item.id)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)
    }
  }
}