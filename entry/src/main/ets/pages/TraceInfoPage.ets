import { AppTheme, FONT_WEIGHT, LINE_HEIGHT } from '../theme/AppTheme';
import { SurfaceFace } from '../theme/Surface';
import { AppDestination } from '../components/AppDestination';
import { TextButton } from '../components/TextButton';
import { ROUTES } from '../navigation/Routes';
import { NoteDetailParams } from '../navigation/RouteParams';
import {
  NoteDetail,
  NoteListItem,
  QuickNoteService,
  materialFormText,
  materialKindText,
  materialSourceText,
  securityLevelText
} from '../note';
import { ExperienceMaterial } from '../model/ExperienceMaterial';
import { SecurityLevel } from '../model/SecurityLevel';
import { formSupportsText } from '../analysis/evidence/FormEvidence';
import { formatMonthDayTime } from '../analysis/time/DateTime';
import { previewStore } from '../preview/PreviewStore';

/**
 * Evidence behind one trace: what kind of material it holds, where it came from, what the
 * level allows, the revision chain, and the materials that stayed off the four tracks.
 */
@ComponentV2
export struct TraceInfoPage {
  @Local detail: NoteDetail | null = null;
  @Local revisions: NoteListItem[] = [];
  @Local loading: boolean = true;
  @Local missing: boolean = false;
  private navStack: NavPathStack | null = null;

  private async load(noteId: string): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.detail = previewStore.findNote(noteId);
      this.missing = this.detail === null;
      this.loading = false;
      return;
    }
    try {
      const service = await QuickNoteService.open(hostContext);
      this.detail = await service.findNote(noteId);
      this.missing = this.detail === null;
      if (this.detail !== null) {
        const rows = await service.listRevisions(noteId);
        this.revisions = this.newestFirst(rows);
      }
    } catch (error) {
      this.detail = null;
      this.missing = true;
    } finally {
      this.loading = false;
    }
  }

  /** Newest version first; the open row is marked as current. */
  private newestFirst(rows: NoteListItem[]): NoteListItem[] {
    return rows.slice().sort((left: NoteListItem, right: NoteListItem): number =>
      (right.version ?? 1) - (left.version ?? 1));
  }

  private materials(): ExperienceMaterial[] {
    const detail = this.detail;
    if (detail === null || detail.materials === undefined) {
      return [];
    }
    return detail.materials;
  }

  private unclassified(): ExperienceMaterial[] {
    return this.materials().filter((item: ExperienceMaterial): boolean =>
      item.kind === 'interpretation' || item.kind === 'unclassified');
  }

  /** One row per genre; several materials written in the same genre share one evidence line. */
  private evidenceRows(): ExperienceMaterial[] {
    const rows: ExperienceMaterial[] = [];
    const seen: string[] = [];
    this.materials().forEach((item: ExperienceMaterial) => {
      if (seen.indexOf(item.form) < 0) {
        seen.push(item.form);
        rows.push(item);
      }
    });
    return rows;
  }

  private sourceText(): string {
    const seen: string[] = [];
    this.materials().forEach((item: ExperienceMaterial) => {
      const label = materialSourceText(item.source);
      if (seen.indexOf(label) < 0) {
        seen.push(label);
      }
    });
    return seen.length > 0 ? seen.join(' · ') : '直接经历';
  }

  private levelNote(level: SecurityLevel): string {
    if (level === SecurityLevel.ANALYZABLE) {
      return '可以进入本机分析。';
    }
    if (level === SecurityLevel.SEALED) {
      return '封存内容不进分析，也不进导出。';
    }
    return '只留在这台设备上，不进分析。';
  }

  private goBack(): void {
    if (this.navStack !== null) {
      this.navStack.pop();
    }
  }

  @Builder
  skeletonLine(width: string) {
    Row()
      .width(width)
      .height(2)
      .backgroundColor(AppTheme.color.border)
      .borderRadius(AppTheme.radius.xs)
  }

  @Builder
  sectionTitle(text: string) {
    Text(text)
      .fontSize(AppTheme.font.caption)
      .fontWeight(FONT_WEIGHT.caption)
      .fontColor(AppTheme.color.inkQuiet)
      .width('100%')
  }

  @Builder
  sectionText(text: string) {
    Text(text)
      .fontSize(AppTheme.font.body)
      .lineHeight(LINE_HEIGHT.body)
      .fontColor(AppTheme.color.ink)
      .maxLines(2)
      .textOverflow({ overflow: TextOverflow.Ellipsis })
      .width('100%')
  }

  @Builder
  revisionRow(item: NoteListItem) {
    Column({ space: AppTheme.spacing.s2 }) {
      Row({ space: AppTheme.spacing.s8 }) {
        Text(`v${item.version ?? 1} · ${item.timeLabel}`)
          .fontSize(AppTheme.font.caption)
          .fontWeight(FONT_WEIGHT.caption)
          .fontColor(AppTheme.color.inkQuiet)
        if (this.detail !== null && item.id === this.detail.id) {
          Text('当前')
            .fontSize(AppTheme.font.caption)
            .fontWeight(FONT_WEIGHT.caption)
            .fontColor(AppTheme.color.inkQuiet)
        }
      }
      .width('100%')
      Text(item.summary)
        .fontSize(AppTheme.font.body)
        .lineHeight(LINE_HEIGHT.body)
        .fontColor(AppTheme.color.ink)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
    }
    .id(`trace.info.version.${item.id}`)
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  unclassifiedRow(material: ExperienceMaterial) {
    Column({ space: AppTheme.spacing.s2 }) {
      Text(`${materialKindText(material.kind)} · ${formatMonthDayTime(material.createdAt)}`)
        .fontSize(AppTheme.font.caption)
        .fontWeight(FONT_WEIGHT.caption)
        .fontColor(AppTheme.color.inkQuiet)
        .width('100%')
      Text(material.text)
        .fontSize(AppTheme.font.body)
        .lineHeight(LINE_HEIGHT.body)
        .fontColor(AppTheme.color.ink)
        .width('100%')
    }
    .id(`trace.info.unclassified.${material.id}`)
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  body() {
    if (this.loading) {
      Column({ space: AppTheme.spacing.s16 }) {
        this.skeletonLine('60%')
        this.skeletonLine('40%')
        this.skeletonLine('72%')
      }
      .width('100%')
      .padding(AppTheme.spacing.s16)
      .alignItems(HorizontalAlign.Start)
    } else if (this.missing || this.detail === null) {
      Column() {
        Row({ space: AppTheme.spacing.s8 }) {
          Text('这条记录不存在。')
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.ink)
            .layoutWeight(1)
          TextButton({
            label: '返回',
            buttonId: 'trace.info.missing.back',
            muted: true,
            onTap: () => {
              this.goBack();
            }
          })
        }
        .width('100%')
        .padding(AppTheme.spacing.s16)
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
    } else {
      Scroll() {
        Column({ space: AppTheme.spacing.s12 }) {
          SurfaceFace({ form: 'open', contentPadding: AppTheme.spacing.s12 }) {
            Column({ space: AppTheme.spacing.s6 }) {
              this.sectionTitle('证据类别')
              if (this.materials().length === 0) {
                this.sectionText('未标注文体，按记录本身的来源计。')
              } else {
                ForEach(this.evidenceRows(), (material: ExperienceMaterial) => {
                  this.sectionText(`${materialFormText(material.form)} · ` +
                    `它能支持什么：${formSupportsText(material.form)}`)
                }, (material: ExperienceMaterial) => `evidence_${material.id}`)
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          SurfaceFace({ form: 'open', contentPadding: AppTheme.spacing.s12 }) {
            Column({ space: AppTheme.spacing.s6 }) {
              this.sectionTitle('来源')
              this.sectionText(this.sourceText())
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          SurfaceFace({ form: 'open', contentPadding: AppTheme.spacing.s12 }) {
            Column({ space: AppTheme.spacing.s6 }) {
              this.sectionTitle('密级')
              this.sectionText(securityLevelText(this.detail.level))
              this.sectionText(this.levelNote(this.detail.level))
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          SurfaceFace({ form: 'open', contentPadding: AppTheme.spacing.s12 }) {
            Column({ space: AppTheme.spacing.s10 }) {
              this.sectionTitle('版本历史')
              ForEach(this.revisions, (item: NoteListItem) => {
                this.revisionRow(item)
              }, (item: NoteListItem) => `${item.id}_${item.version ?? 1}`)
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          if (this.unclassified().length > 0) {
            SurfaceFace({ form: 'open', contentPadding: AppTheme.spacing.s12 }) {
              Column({ space: AppTheme.spacing.s10 }) {
                this.sectionTitle('未归类')
                ForEach(this.unclassified(), (material: ExperienceMaterial) => {
                  this.unclassifiedRow(material)
                }, (material: ExperienceMaterial) => material.id)
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
          }
        }
        .id('trace.info.body')
        .width('100%')
        .padding({
          left: AppTheme.spacing.s16,
          right: AppTheme.spacing.s16,
          top: AppTheme.spacing.s12,
          bottom: AppTheme.spacing.s24
        })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
  }

  build() {
    AppDestination({
      route: ROUTES.TRACE_INFO,
      title: '证据',
      backId: 'trace.info.back',
      content: () => {
        this.body();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
        if (context.pathInfo.param === undefined) {
          this.loading = false;
          this.missing = true;
          return;
        }
        const params = context.pathInfo.param as NoteDetailParams;
        this.load(params.noteId);
      }
    })
  }
}
