import { OfficialTokens } from '../theme/OfficialTokens';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard, OfficialListRow, OfficialSectionTitle, OfficialSkeleton } from '../components/OfficialBlocks';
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

  private levelText(): string {
    return this.detail === null ? '' : securityLevelText(this.detail.level);
  }

  private levelLine(): string {
    return this.detail === null ? '' : this.levelNote(this.detail.level);
  }

  private goBack(): void {
    if (this.navStack !== null) {
      this.navStack.pop();
    }
  }

  @Builder
  fieldLabel(label: string) {
    Text(label)
      .fontSize(OfficialTokens.font.bodyS)
      .lineHeight(OfficialTokens.metric.lineNote)
      .fontColor(OfficialTokens.color.textSecondary)
      .width('100%')
  }

  @Builder
  fieldText(text: string) {
    Text(text)
      .fontSize(OfficialTokens.font.bodyM)
      .lineHeight(OfficialTokens.metric.lineBody)
      .fontColor(OfficialTokens.color.textPrimary)
      .maxLines(3)
      .textOverflow({ overflow: TextOverflow.Ellipsis })
      .width('100%')
  }

  @Builder
  revisionRow(item: NoteListItem, index: number) {
    OfficialListRow({
      rowId: `trace.info.version.${item.id}`,
      inGroup: true,
      dividerTop: index > 0
    }) {
      Column({ space: OfficialTokens.metric.tightGapVp }) {
        Row({ space: OfficialTokens.metric.gapVp }) {
          Text(`v${item.version ?? 1} · ${item.timeLabel}`)
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .layoutWeight(1)
          if (this.detail !== null && item.id === this.detail.id) {
            Text('当前')
              .fontSize(OfficialTokens.font.captionL)
              .fontWeight(FontWeight.Medium)
              .fontColor(OfficialTokens.color.onBrand)
              .padding({
                left: OfficialTokens.size.gapS,
                right: OfficialTokens.size.gapS,
                top: OfficialTokens.metric.gapSVp,
                bottom: OfficialTokens.metric.gapSVp
              })
              .backgroundColor(OfficialTokens.color.brand)
              .borderRadius(OfficialTokens.radius.small)
          }
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        Text(item.summary)
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  unclassifiedRow(material: ExperienceMaterial, index: number) {
    OfficialListRow({
      rowId: `trace.info.unclassified.${material.id}`,
      inGroup: true,
      dividerTop: index > 0
    }) {
      Column({ space: OfficialTokens.metric.tightGapVp }) {
        Text(`${materialKindText(material.kind)} · ${formatMonthDayTime(material.createdAt)}`)
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
        Text(material.text)
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  evidenceCard() {
    OfficialListCard() {
      OfficialListRow({
        inGroup: true
      }) {
        Column({ space: OfficialTokens.metric.gapVp }) {
          this.fieldLabel('证据类别')
          if (this.materials().length === 0) {
            this.fieldText('未标注文体，按记录本身的来源计。')
          } else {
            ForEach(this.evidenceRows(), (material: ExperienceMaterial) => {
              this.fieldText(`${materialFormText(material.form)} · ` +
                `它能支持什么：${formSupportsText(material.form)}`)
            }, (material: ExperienceMaterial) => `evidence_${material.id}`)
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }

      OfficialListRow({
        inGroup: true,
        dividerTop: true
      }) {
        Column({ space: OfficialTokens.metric.gapVp }) {
          this.fieldLabel('来源')
          this.fieldText(this.sourceText())
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }

      OfficialListRow({
        inGroup: true,
        dividerTop: true
      }) {
        Column({ space: OfficialTokens.metric.gapVp }) {
          this.fieldLabel('密级')
          this.fieldText(this.levelText())
          Text(this.levelLine())
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textTertiary)
            .width('100%')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
    }
  }

  @Builder
  body() {
    if (this.loading) {
      Column() {
        OfficialSkeleton({ rowCount: 3, skeletonId: 'trace.info.loading' })
      }
      .width('100%')
      .height('100%')
      .padding({
        left: OfficialTokens.size.pageStart,
        right: OfficialTokens.size.pageEnd,
        top: OfficialTokens.size.gapL
      })
      .alignItems(HorizontalAlign.Start)
    } else if (this.missing || this.detail === null) {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        Text('这条记录不存在。')
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textPrimary)
          .textAlign(TextAlign.Center)
          .width('100%')
        Text('它可能已被删除，或链接已经失效。')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textTertiary)
          .textAlign(TextAlign.Center)
          .width('100%')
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
      .height('100%')
      .padding({
        left: OfficialTokens.size.pageStart,
        right: OfficialTokens.size.pageEnd
      })
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
    } else {
      Scroll() {
        Column({ space: OfficialTokens.metric.gapMVp }) {
          Column() {
            OfficialSectionTitle({ title: '证据与密级' })
          }
          .width('100%')

          this.evidenceCard()

          Column() {
            OfficialSectionTitle({ title: '版本历史' })
          }
          .width('100%')

          OfficialListCard() {
            if (this.revisions.length === 0) {
              OfficialListRow({
                inGroup: true
              }) {
                Text('还没有更早的版本。')
                  .fontSize(OfficialTokens.font.bodyM)
                  .lineHeight(OfficialTokens.metric.lineBody)
                  .fontColor(OfficialTokens.color.textTertiary)
                  .width('100%')
              }
            } else {
              ForEach(this.revisions, (item: NoteListItem, index: number) => {
                this.revisionRow(item, index)
              }, (item: NoteListItem) => `${item.id}_${item.version ?? 1}`)
            }
          }

          if (this.unclassified().length > 0) {
            Column() {
              OfficialSectionTitle({ title: '未归类' })
            }
            .width('100%')

            OfficialListCard() {
              ForEach(this.unclassified(), (material: ExperienceMaterial, index: number) => {
                this.unclassifiedRow(material, index)
              }, (material: ExperienceMaterial) => material.id)
            }
          }
        }
        .id('trace.info.body')
        .width('100%')
        .padding({
          left: OfficialTokens.size.pageStart,
          right: OfficialTokens.size.pageEnd,
          top: OfficialTokens.size.gapM,
          bottom: OfficialTokens.size.pageEnd
        })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
      .backgroundColor(Color.Transparent)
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
