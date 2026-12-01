import { AppTheme, FONT_WEIGHT } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { NoteDetail, QuickNoteService, securityLevelText } from '../note';
import { ExperienceMaterial } from '../model/ExperienceMaterial';
import { SecurityLevel } from '../model/SecurityLevel';
import { SurfaceFace } from '../theme/Surface';
import { TextButton } from './TextButton';
import { contentMaxWidth, traceFaceOpenLabel, traceFaceTracks } from '../theme/Breakpoints';
import { previewStore } from '../preview/PreviewStore';

/** Read-only companion to the timeline: title, time, body and four tracks; no explanation track. */
@ComponentV2
export struct NoteDetailFace {
  @Param noteId: string = '';
  @Event onOpenFull: () => void = () => {
  };
  @Local detail: NoteDetail | null = null;
  @Local isLoading: boolean = false;
  @Local missing: boolean = false;

  aboutToAppear(): void {
    if (this.noteId.length > 0) {
      this.load(this.noteId);
    }
  }

  @Monitor('noteId')
  onNoteIdChanged(): void {
    if (this.noteId.length === 0) {
      this.detail = null;
      this.missing = false;
      this.isLoading = false;
      return;
    }
    this.load(this.noteId);
  }

  private async load(noteId: string): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.detail = previewStore.findNote(noteId);
      this.missing = this.detail === null;
      this.isLoading = false;
      return;
    }
    this.isLoading = true;
    try {
      const service = await QuickNoteService.open(context);
      this.detail = await service.findNote(noteId);
      this.missing = this.detail === null;
    } catch (error) {
      this.detail = null;
      this.missing = true;
    } finally {
      this.isLoading = false;
    }
  }

  private trackMaterials(kind: string): ExperienceMaterial[] {
    const detail = this.detail;
    if (detail === null || detail.materials === undefined) {
      return [];
    }
    return detail.materials.filter((item: ExperienceMaterial): boolean =>
      (item.kind as string) === kind);
  }

  private trackLabel(kind: string): string {
    if (kind === 'scene') {
      return '事实';
    }
    if (kind === 'feeling') {
      return '感受';
    }
    if (kind === 'body') {
      return '身体';
    }
    return '既有行动';
  }

  @Builder
  trackBlock(kind: string) {
    Column({ space: AppTheme.spacing.s6 }) {
      Text(this.trackLabel(kind)).fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.inkQuiet).width('100%')
      if (this.trackMaterials(kind).length === 0) {
        Text('这一轨还没有材料。').fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.inkFaint).width('100%')
      } else {
        ForEach(this.trackMaterials(kind), (material: ExperienceMaterial) => {
          if (material.level === SecurityLevel.SEALED) {
            SurfaceFace({ form: 'sealed', nodeId: `trace.split.right.sealed_${material.id}` }) {
              Row({ space: AppTheme.spacing.s8 }) {
                SymbolGlyph($r('sys.symbol.lock')).fontSize(AppTheme.font.bodyStrong).fontColor([AppTheme.color.inkQuiet])
                Text(securityLevelText(material.level)).fontSize(AppTheme.font.body)
                  .fontColor(AppTheme.color.ink)
              }.width('100%')
            }
          } else {
            Text(material.text).fontSize(AppTheme.font.body)
              .fontColor(AppTheme.color.ink).width('100%')
          }
        }, (material: ExperienceMaterial) => material.id)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  openFace(detail: NoteDetail) {
    Scroll() {
      Column({ space: AppTheme.spacing.s12 }) {
        Row({ space: AppTheme.spacing.s8 }) {
          Text(detail.type).fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.primary)
            .backgroundColor(AppTheme.color.tint).borderRadius(AppTheme.radius.sm)
          Text(detail.timeLabel).fontSize(AppTheme.font.caption).fontColor(AppTheme.color.inkQuiet)
          Blank()
          Text(securityLevelText(detail.level)).fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.inkQuiet)
        }.width('100%')
        Text(detail.title).fontSize(AppTheme.font.headline).fontWeight(FONT_WEIGHT.bodyStrong)
          .fontColor(AppTheme.color.text).width('100%')
        Text(detail.content).fontSize(AppTheme.font.subtitle)
          .fontColor(AppTheme.color.text).width('100%')
        ForEach(traceFaceTracks(), (kind: string) => {
          this.trackBlock(kind)
        }, (kind: string) => kind)
      }
      .width('100%')
      .padding(AppTheme.spacing.s12)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .layoutWeight(1)
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
  }

  @Builder
  sealedFace(detail: NoteDetail) {
    SurfaceFace({ form: 'sealed', nodeId: 'trace.split.right.sealed' }) {
      Row({ space: AppTheme.spacing.s8 }) {
        SymbolGlyph($r('sys.symbol.lock')).fontSize(AppTheme.font.bodyStrong).fontColor([AppTheme.color.inkQuiet])
        Text(securityLevelText(detail.level)).fontSize(AppTheme.font.body).fontColor(AppTheme.color.ink)
        Blank()
        Text(detail.timeLabel).fontSize(AppTheme.font.caption).fontColor(AppTheme.color.inkQuiet)
      }.width('100%')
    }
  }

  build() {
    Column({ space: AppTheme.spacing.s8 }) {
      if (this.noteId.length > 0) {
        TextButton({
          label: traceFaceOpenLabel(),
          buttonId: 'trace.detail.open',
          muted: true,
          onTap: () => {
            this.onOpenFull();
          }
        })
      }
      if (this.noteId.length === 0) {
        Blank()
      } else if (this.isLoading) {
        Column() {
          LoadingProgress().width(OfficialTokens.size.tabIcon).height(OfficialTokens.size.tabIcon).color(AppTheme.color.primary)
        }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else if (this.missing || this.detail === null) {
        Column() {
          Text('这条现场已不在。').fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.textMuted)
        }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else if (this.detail.level === SecurityLevel.SEALED) {
        this.sealedFace(this.detail as NoteDetail)
      } else {
        this.openFace(this.detail as NoteDetail)
      }
    }
    .id('trace.split.right')
    .width('100%')
    .height('100%')
    .constraintSize({ maxWidth: contentMaxWidth() })
    .padding(AppTheme.spacing.s12)
    .backgroundColor(AppTheme.color.surface)
    .borderRadius(OfficialTokens.metric.radiusCardVp)
    .alignItems(HorizontalAlign.Start)
  }
}