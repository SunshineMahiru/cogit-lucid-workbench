import { OfficialTokens } from '../theme/OfficialTokens';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard } from '../components/OfficialBlocks';
import { Run } from '../model/Run';
import { RunService } from '../run/RunService';
import { ROUTES } from '../navigation/Routes';

export const LET_GO_CANNOT_SAY: string[] = [
  '放下与完成同等保留，这里不显示舍弃率',
  '投入时长与原因是事实记录，不是失败记录'
];

function investedText(seconds: number): string {
  const total = Math.max(0, seconds);
  const minutes = Math.floor(total / 60);
  const rest = total % 60;
  if (minutes === 0) {
    return `${rest} 秒`;
  }
  return `${minutes} 分 ${rest} 秒`;
}

function dayText(at: number): string {
  const date = new Date(at);
  const month = date.getMonth() + 1;
  const day = date.getDate();
  return `${date.getFullYear()}-${month < 10 ? '0' : ''}${month}-${day < 10 ? '0' : ''}${day}`;
}

/** What the author let go of. Stopping is kept the same way finishing is. */
@ComponentV2
export struct LetGoPage {
  @Local rows: Run[] = [];
  @Local ready: boolean = false;

  aboutToAppear(): void {
    this.load();
  }

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.ready = true;
      return;
    }
    try {
      const service = await RunService.open(hostContext);
      this.rows = await service.letGo();
    } catch (error) {
      this.rows = [];
    } finally {
      this.ready = true;
    }
  }

  @Builder
  row(item: Run) {
    Column({ space: OfficialTokens.metric.gapSVp }) {
      Text(`${dayText(item.createdAt)} · 已投入 ${investedText(item.elapsedSeconds)}`)
        .fontSize(OfficialTokens.font.captionL)
        .lineHeight(OfficialTokens.metric.lineCaption)
        .fontColor(OfficialTokens.color.textSecondary)
        .width('100%')
      Text(item.discardReason.trim().length > 0 ? item.discardReason : '没有写原因，也可以。')
        .id(`let_go_reason_${item.id}`)
        .fontSize(OfficialTokens.font.bodyM)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textPrimary)
        .width('100%')
    }
    .id(`let_go_${item.id}`)
    .width('100%')
    .padding(OfficialTokens.size.gapM)
    .backgroundColor(OfficialTokens.color.page)
    .borderRadius(OfficialTokens.radius.small)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  body() {
    Scroll() {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        OfficialListCard() {
          Column({ space: OfficialTokens.metric.gapVp }) {
            Text('已放下')
              .fontSize(OfficialTokens.font.subtitleM)
              .fontWeight(FontWeight.Medium)
              .lineHeight(OfficialTokens.metric.lineSubtitle)
              .fontColor(OfficialTokens.color.textPrimary)
              .width('100%')
            if (this.ready && this.rows.length === 0) {
              Text('这里还没有东西。')
                .id('let_go_empty')
                .fontSize(OfficialTokens.font.captionL)
                .lineHeight(OfficialTokens.metric.lineCaption)
                .fontColor(OfficialTokens.color.textTertiary)
                .width('100%')
            }
            ForEach(this.rows, (item: Run) => {
              this.row(item)
            }, (item: Run) => item.id)
            ForEach(LET_GO_CANNOT_SAY, (line: string) => {
              Text(`· ${line}`)
                .fontSize(OfficialTokens.font.captionL)
                .lineHeight(OfficialTokens.metric.lineCaption)
                .fontColor(OfficialTokens.color.textTertiary)
                .width('100%')
            }, (line: string) => line)
          }
          .width('100%')
          .padding(OfficialTokens.size.gapL)
          .alignItems(HorizontalAlign.Start)
        }
      }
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

  build() {
    AppDestination({
      route: ROUTES.LET_GO,
      title: '已放下',
      content: () => {
        this.body();
      }
    })
  }
}