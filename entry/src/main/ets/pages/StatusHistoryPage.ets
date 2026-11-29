import { OfficialTokens } from '../theme/OfficialTokens';
import { showFeedback } from '../components/Feedback';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard, OfficialListRow, OfficialSkeleton } from '../components/OfficialBlocks';
import { StatusDayRow } from '../components/StatusDayRow';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { StatusDayRow as StatusRow, StatusService } from '../status';
import { StatusRevision } from '../model/StatusRecord';
import { capacityText } from '../model/CapacityJudgment';
import { formatDateTime } from '../analysis/time/DateTime';
import { PREVIEW_STATUS_ROWS } from '../preview/PreviewData';
import { PREVIEW_WRITE_BLOCKED } from '../preview/PreviewMode';

/** Full status history, newest first. */
@ComponentV2
export struct StatusHistoryPage {
  @Local service: StatusService | null = null;
  @Local rows: StatusRow[] = [];
  @Local isLoading: boolean = true;
  @Local isSeeding: boolean = false;
  @Local isPreview: boolean = false;
  @Local undoId: string = '';
  @Local undoDate: string = '';
  @Local listVersion: number = 0;
  @Local expandedId: string = '';
  private hasShownOnce: boolean = false;
  /** The page scroll source; the system title bar blurs as it scrolls. */
  private pageScroller: Scroller = new Scroller();

  aboutToAppear(): void {
    this.load();
  }

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.loadPreview();
      return;
    }
    try {
      this.service = await StatusService.open(hostContext);
      this.rows = await this.service.history();
      this.listVersion += 1;
      this.isLoading = false;
    } catch (error) {
      this.loadPreview();
      showFeedback(this.getUIContext(), '历史读数加载失败，已切换到演示数据');
    }
  }

  private loadPreview(): void {
    this.isPreview = true;
    this.rows = PREVIEW_STATUS_ROWS.slice();
    this.listVersion += 1;
    this.isLoading = false;
  }

  private async refresh(): Promise<void> {
    if (this.isPreview) {
      this.rows = PREVIEW_STATUS_ROWS.slice();
      this.listVersion += 1;
      this.isLoading = false;
      return;
    }
    if (this.service === null) {
      return;
    }
    this.isLoading = true;
    try {
      this.rows = await this.service.history();
      this.listVersion += 1;
    } catch (error) {
      showFeedback(this.getUIContext(), '历史读数加载失败');
    } finally {
      this.isLoading = false;
    }
  }

  private async deleteRow(row: StatusRow): Promise<void> {
    if (this.isPreview) {
      showFeedback(this.getUIContext(), PREVIEW_WRITE_BLOCKED);
      return;
    }
    if (this.service === null) {
      return;
    }
    try {
      await this.service.softDelete(row.id);
      this.undoId = row.id;
      this.undoDate = row.date;
      await this.refresh();
      showFeedback(this.getUIContext(), '已删除，可撤销');
    } catch (error) {
      showFeedback(this.getUIContext(), '删除失败，请重试');
    }
  }

  private async undoDelete(): Promise<void> {
    if (this.service === null || this.undoId.length === 0) {
      return;
    }
    try {
      await this.service.restore(this.undoId);
      this.undoId = '';
      this.undoDate = '';
      await this.refresh();
      showFeedback(this.getUIContext(), '已恢复读数');
    } catch (error) {
      showFeedback(this.getUIContext(), '恢复失败，请重试');
    }
  }

  private async seed(): Promise<void> {
    if (this.isPreview) {
      showFeedback(this.getUIContext(), PREVIEW_WRITE_BLOCKED);
      return;
    }
    if (this.service === null || this.isSeeding) {
      return;
    }
    this.isSeeding = true;
    try {
      const added = await this.service.seedDemoRecords();
      await this.refresh();
      showFeedback(this.getUIContext(), added > 0 ? `已载入 ${added} 天示例读数` : '已有读数，未重复载入');
    } catch (error) {
      showFeedback(this.getUIContext(), '载入失败，请重试');
    } finally {
      this.isSeeding = false;
    }
  }

  build() {
    AppDestination({
      route: 'status_history',
      title: '状态历史',
      scroller: this.pageScroller,
      content: () => {
        this.statusHistoryBody();
      },
      onDestinationShown: () => {
        if (this.hasShownOnce) {
          this.refresh();
        } else {
          this.hasShownOnce = true;
        }
      }
    })
  }

  @Builder
  statusHistoryBody() {
    Column() {
      if (this.isLoading) {
        Column() {
          OfficialSkeleton({ rowCount: 5, skeletonId: 'status_history.skeleton' })
        }
        .width('100%')
        .layoutWeight(1)
        .padding(OfficialTokens.size.gapM)
        .alignItems(HorizontalAlign.Start)
      } else if (this.rows.length === 0) {
        Column() {
          NoteEmptyState({
            title: '还没有历史读数',
            hint: '示例数据仅用于演示，可在状态面板或这里载入',
            actionLabel: this.isSeeding ? '正在载入，请稍候…' : '载入示例读数',
            dashed: true,
            onAction: () => {
              this.seed();
            }
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding({
          left: OfficialTokens.size.pageStart,
          right: OfficialTokens.size.pageEnd
        })
      } else {
        Scroll(this.pageScroller) {
          Column({ space: OfficialTokens.metric.gapMVp }) {
            if (this.undoId.length > 0) {
              OfficialListRow({
                roundTop: true,
                roundBottom: true
              }) {
                Row({ space: OfficialTokens.metric.gapVp }) {
                  Text(`已删除 ${this.undoDate}`)
                    .fontSize(OfficialTokens.font.bodyM)
                    .lineHeight(OfficialTokens.metric.lineBody)
                    .fontColor(OfficialTokens.color.textSecondary)
                  Blank()
                  Text('撤销')
                    .fontSize(OfficialTokens.font.bodyM)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(OfficialTokens.color.brand)
                    .constraintSize({ minHeight: OfficialTokens.size.touch })
                    .accessibilityText('撤销删除状态读数')
                    .onClick(() => {
                      this.undoDelete();
                    })
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)
              }
            }

            OfficialListCard() {
              ForEach(this.rows, (row: StatusRow, index: number) => {
                OfficialListRow({
                  rowId: `status_row_${row.id}`,
                  inGroup: true,
                  dividerTop: index > 0,
                  a11yText: row.date
                }) {
                  Column({ space: OfficialTokens.metric.gapVp }) {
                    StatusDayRow({ row: row })
                    if (row.revisions.length > 0) {
                      Text(this.expandedId === row.id ?
                        `更正 ${row.revisions.length} 次 · 收起原读数` :
                        `更正 ${row.revisions.length} 次 · 看原读数`)
                        .fontSize(OfficialTokens.font.bodyS)
                        .lineHeight(OfficialTokens.metric.lineNote)
                        .fontColor(OfficialTokens.color.brand)
                        .constraintSize({ minHeight: OfficialTokens.size.touch })
                        .onClick(() => {
                          this.expandedId = this.expandedId === row.id ? '' : row.id;
                        })
                      if (this.expandedId === row.id) {
                        ForEach(row.revisions, (revision: StatusRevision) => {
                          Column({ space: OfficialTokens.metric.tightGapVp }) {
                            Text(`${formatDateTime(revision.at)} 的原读数`)
                              .fontSize(OfficialTokens.font.bodyS)
                              .lineHeight(OfficialTokens.metric.lineNote)
                              .fontColor(OfficialTokens.color.textTertiary)
                              .width('100%')
                            Text(`睡眠 ${revision.sleepHours} 小时 · 运动 ${revision.exerciseCount} 次 · 报警 ${revision.alertCount} 次 · 判断 ${capacityText(revision.capacity)}`)
                              .fontSize(OfficialTokens.font.bodyM)
                              .lineHeight(OfficialTokens.metric.lineBody)
                              .fontColor(OfficialTokens.color.textSecondary)
                              .width('100%')
                            if (revision.note.length > 0) {
                              Text(revision.note)
                                .fontSize(OfficialTokens.font.bodyM)
                                .lineHeight(OfficialTokens.metric.lineBody)
                                .fontColor(OfficialTokens.color.textTertiary)
                                .width('100%')
                            }
                          }
                          .width('100%')
                          .padding(OfficialTokens.size.gapS)
                          .backgroundColor(OfficialTokens.color.secondary)
                          .borderRadius(OfficialTokens.radius.small)
                          .alignItems(HorizontalAlign.Start)
                        }, (revision: StatusRevision) => `${row.id}_${revision.at}`)
                      }
                    }
                    Row() {
                      Blank()
                      Text('删除')
                        .fontSize(OfficialTokens.font.bodyM)
                        .fontColor(OfficialTokens.color.warning)
                        .constraintSize({ minHeight: OfficialTokens.size.touch })
                        .accessibilityText(`删除 ${row.date} 的状态读数，可撤销`)
                        .onClick(() => {
                          this.deleteRow(row);
                        })
                    }
                    .width('100%')
                    .alignItems(VerticalAlign.Center)
                  }
                  .width('100%')
                  .alignItems(HorizontalAlign.Start)
                }
              }, (row: StatusRow) => `${row.id}_${this.listVersion}`)
            }
          }
          .width('100%')
          .padding({
            left: OfficialTokens.size.pageStart,
            right: OfficialTokens.size.pageEnd,
            top: OfficialTokens.size.gapM,
            bottom: OfficialTokens.size.pageEnd
          })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Transparent)
  }
}
