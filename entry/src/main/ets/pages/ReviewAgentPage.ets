import { Anchor } from '../model/Anchor';
import { SecurityLevel } from '../model/SecurityLevel';
import { SettingsStore } from '../settings/SettingsStore';
import { OfficialTokens } from '../theme/OfficialTokens';
import { AppDestination } from '../components/AppDestination';
import { OfficialListCard, OfficialListRow, OfficialSectionTitle } from '../components/OfficialBlocks';
import { ReviewAgentPanel } from '../components/ReviewAgentPanel';
import { ReviewService } from '../review';
import { PREVIEW_ANCHORS } from '../preview/PreviewData';

/** Standalone agent workspace; the same panel is embedded in the contradiction step. */
@ComponentV2
export struct ReviewAgentPage {
  @Local facts: string = '';
  @Local interpretation: string = '';
  @Local notes: string = '';
  @Local anchors: Anchor[] = [];
  /** Level of the typed text; no material is cited on this page, so the author sets it directly. */
  @Local bodyLevel: SecurityLevel = SecurityLevel.LOCAL_ONLY;

  aboutToAppear(): void {
    this.loadAnchors();
    this.loadLevel();
  }

  private async loadLevel(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const store = await SettingsStore.open(hostContext);
      const settings = await store.load();
      this.bodyLevel = settings.defaultLevel;
    } catch (error) {
      this.bodyLevel = SecurityLevel.LOCAL_ONLY;
    }
  }

  private async loadAnchors(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.anchors = PREVIEW_ANCHORS.slice(0, 3);
      return;
    }
    try {
      const service = await ReviewService.open(hostContext);
      this.anchors = await service.loadAnchors(3);
    } catch (error) {
      this.anchors = PREVIEW_ANCHORS.slice(0, 3);
    }
  }

  private appendNotes(text: string): void {
    const current = this.notes.trim();
    this.notes = current.length > 0 ? `${current}\n${text}` : text;
  }

  build() {
    AppDestination({
      route: 'review_agent',
      title: '复盘 Agent',
      content: () => {
        this.reviewAgentBody();
      }
    })
  }

  @Builder
  bodyLabel(label: string) {
    Text(label)
      .fontSize(OfficialTokens.font.bodyS)
      .lineHeight(OfficialTokens.metric.lineNote)
      .fontColor(OfficialTokens.color.textSecondary)
      .width('100%')
  }

  @Builder
  reviewAgentBody() {
    Scroll() {
      Column({ space: OfficialTokens.metric.gapMVp }) {
        OfficialListRow({
          roundTop: true,
          roundBottom: true
        }) {
          Text('先写事实与解释，再让 Agent 找差距；结果只作提示，不替代你的判断。')
            .fontSize(OfficialTokens.font.bodyS)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
        }

        OfficialListCard() {
          OfficialListRow({
            inGroup: true
          }) {
            Column({ space: OfficialTokens.metric.gapVp }) {
              this.bodyLabel('事实')
              TextArea({ text: this.facts, placeholder: '实际发生了什么？只写可核对的部分' })
                .fontSize(OfficialTokens.font.bodyM)
                .height(96)
                .backgroundColor(OfficialTokens.color.secondary)
                .onChange((value: string) => {
                  this.facts = value;
                })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          OfficialListRow({
            inGroup: true,
            dividerTop: true
          }) {
            Column({ space: OfficialTokens.metric.gapVp }) {
              this.bodyLabel('解释')
              TextArea({ text: this.interpretation, placeholder: '我当时怎么解释这些事？' })
                .fontSize(OfficialTokens.font.bodyM)
                .height(96)
                .backgroundColor(OfficialTokens.color.secondary)
                .onChange((value: string) => {
                  this.interpretation = value;
                })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
        }

        Column() {
          OfficialSectionTitle({ title: `参考锚点 ${this.anchors.length} 条` })
        }
        .width('100%')

        OfficialListCard() {
          if (this.anchors.length === 0) {
            OfficialListRow({
              inGroup: true
            }) {
              Text('暂无锚点，Agent 只会基于事实与解释给提示')
                .fontSize(OfficialTokens.font.bodyS)
                .lineHeight(OfficialTokens.metric.lineNote)
                .fontColor(OfficialTokens.color.textTertiary)
                .width('100%')
            }
          } else {
            ForEach(this.anchors, (anchor: Anchor, index: number) => {
              OfficialListRow({
                inGroup: true,
                dividerTop: index > 0
              }) {
                Text(anchor.text)
                  .fontSize(OfficialTokens.font.bodyM)
                  .lineHeight(OfficialTokens.metric.lineBody)
                  .fontColor(OfficialTokens.color.textPrimary)
                  .width('100%')
              }
            }, (anchor: Anchor) => anchor.id)
          }
        }

        ReviewAgentPanel({
          facts: this.facts,
          interpretation: this.interpretation,
          anchors: this.anchors,
          factsLevel: this.bodyLevel,
          interpretationLevel: this.bodyLevel,
          maxLevel: SecurityLevel.ANALYZABLE,
          onInsert: (text: string) => {
            this.appendNotes(text);
          }
        })

        OfficialListRow({
          roundTop: true,
          roundBottom: true
        }) {
          Column({ space: OfficialTokens.metric.gapVp }) {
            this.bodyLabel('整理结果')
            TextArea({ text: this.notes, placeholder: '填入的提示会追加到这里，可再改写' })
              .fontSize(OfficialTokens.font.bodyM)
              .height(140)
              .backgroundColor(OfficialTokens.color.secondary)
              .onChange((value: string) => {
                this.notes = value;
              })
          }
          .width('100%')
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
}
