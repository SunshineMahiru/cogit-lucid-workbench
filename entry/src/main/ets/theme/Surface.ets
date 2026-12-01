import { AppTheme } from './AppTheme';
import { SurfaceForm, SurfaceStyle, surfaceStyle } from './SurfaceSpec';

export { surfaceStyle, ROLE_LINE_HEIGHT } from './SurfaceSpec';

/**
 * One record face. The node carries the id the layout dump reads, so the face is also the node
 * whose background colour tells open, sealed and reading apart. No entrance motion: a face
 * appears with the screen it belongs to.
 */
@ComponentV2
export struct SurfaceFace {
  /** Which kind of knowledge this face states. */
  @Param form: SurfaceForm = 'open';
  @Param nodeId: string = '';
  /** Inner padding; a negative number keeps the face's own default. */
  @Param contentPadding: Length = -1;
  /** Corner radius override in vp; a negative number keeps the face's own radius. */
  @Param cornerRadius: number = -1;
  @BuilderParam content: () => void = this.emptyContent;

  @Builder
  emptyContent() {
  }

  private style(): SurfaceStyle {
    return surfaceStyle(this.form);
  }

  private paddingOf(): Length {
    if (typeof this.contentPadding === 'number' && this.contentPadding >= 0) {
      return this.contentPadding;
    }
    return this.form === 'reading' ? 0 : AppTheme.spacing.s16;
  }

  /** Diagonal hatch of a sealed face: a decoration that never carries meaning by itself. */
  private hatchStops(): Array<[ResourceColor, number]> {
    const hatch: ResourceColor = AppTheme.color.hatch;
    return [[hatch, 0], [hatch, 0.04], [Color.Transparent, 0.04], [Color.Transparent, 0.14]];
  }

  build() {
    if (this.form === 'reading') {
      Column() {
        this.content()
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(this.paddingOf())
      .id(this.nodeId)
    } else if (this.form === 'sealed') {
      Column() {
        this.content()
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(this.paddingOf())
      .backgroundColor(AppTheme.color.page)
      .borderRadius(this.style().radius)
      .border({ width: this.style().borderWidth, color: AppTheme.color.border })
      .linearGradient({ angle: 45, repeating: true, colors: this.hatchStops() })
      .id(this.nodeId)
    } else {
      Column() {
        this.content()
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(this.paddingOf())
      .backgroundColor(AppTheme.color.surface)
      .borderRadius(this.cornerRadius >= 0 ? this.cornerRadius : this.style().radius)
      .id(this.nodeId)
    }
  }
}
