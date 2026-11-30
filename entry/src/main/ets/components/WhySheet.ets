import { AppTheme, LINE_HEIGHT } from '../theme/AppTheme';

/** The trace page's own copy for why one sentence is enough. */
export const WHY_TRACE_ONE_LINE = '写一句就够。多写的部分留给详情页。你写下的每个字只属于你，默认不出本机。';

/** Why the four tracks never merge into one. */
export const WHY_TRACKS_SEPARATE = '事实、感受、身体、既有行动各记各的。把感受写成事实，或把事实写成感受，都会让后面的判断看不见边界。';

/** Why the evidence class caps how strong a conclusion can become. */
export const WHY_LIMIT_EVIDENCE = '一条判断能有多强，取决于它背后证据的类别。自评、单次观察、他人转述都封顶。两个弱来源不叠加成一个强来源。';

/** Why two weak sources never add up to one strong source. */
export const WHY_WEAK_SOURCES = '两个弱来源不构成一个强来源。组合上限取最大值，不取和。证据类别决定结论能有多强，改不了这一点。';

/** Why the other person's words and my own account never share one record. */
export const WHY_OTHER_SEPARATE = '对方说过的话，与我这一侧的推断，从第一笔起就分开存放。对方自述默认不出本机，也不进入任何分析。';

/** Why a gate keeps its letters closed until its own day. */
export const WHY_TIME_KEEPS = '有些理解只能由未来的生命完成。把问题先立在这里，等到那天再回答。时间到之前，正文不显示；时间到之后，同一扇门换成敞开面。';

/** Why a ring grows wider for a busier week and never for a better one. */
export const WHY_RINGS_WIDTH = '中心是年初，最外是当下。圈宽由那一周写了多少长成，纹理由现场与感受的比例决定。空着的时候，图形仍然成立。';

/** Why the figure on the mine page grows only from the traces themselves. */
export const WHY_SHAPE_GROWS = '图只由痕迹的量与分布长成。空着的时候，图仍然成立。它不评价你，也不催你。';

/** Why a conversation starts on the template and asks before any switch. */
export const WHY_CHAT_TEMPLATE = '模板档离线可用，不发送任何内容。切到模拟或模型档时，先给你一份清单，逐项确认后才发送。';

/** One sheet, one short reason; the body stays under 120 characters. */
@ComponentV2
export struct WhySheet {
  @Param body: string = WHY_TRACE_ONE_LINE;
  /** Lines listed under the body, each prefixed with a middle dot. */
  @Param bullets: string[] = [];

  build() {
    Column({ space: AppTheme.spacing.s8 }) {
      Text('为什么')
        .fontSize(AppTheme.font.bodyStrong)
        .fontWeight(FontWeight.Bold)
        .lineHeight(LINE_HEIGHT.title)
        .fontColor(AppTheme.color.ink)
        .width('100%')
      Text(this.body)
        .fontSize(AppTheme.font.body)
        .lineHeight(LINE_HEIGHT.body)
        .fontColor(AppTheme.color.inkQuiet)
        .width('100%')
      ForEach(this.bullets, (line: string) => {
        Text(`· ${line}`)
          .fontSize(AppTheme.font.note)
          .lineHeight(LINE_HEIGHT.note)
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
      }, (line: string) => line)
    }
    .id('why.sheet')
    .width('100%')
    .padding({
      left: AppTheme.spacing.s16,
      right: AppTheme.spacing.s16,
      top: AppTheme.spacing.s16,
      bottom: AppTheme.spacing.s24
    })
    .alignItems(HorizontalAlign.Start)
  }
}
