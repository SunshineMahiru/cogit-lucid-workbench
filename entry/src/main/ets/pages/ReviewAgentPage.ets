import { Anchor } from '../model/Anchor';
import { SecurityLevel } from '../model/SecurityLevel';
import { SettingsStore } from '../settings/SettingsStore';
import { AppTheme } from '../theme/AppTheme';
import { roleLineHeight } from '../theme/SurfaceSpec';
import { AppDestination } from '../components/AppDestination';
import { SectionCard } from '../components/SectionCard';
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
  reviewAgentBody() {
      Scroll() {
        Column({ space: 12 }) {
          Text('先写事实与解释，再让 Agent 找差距；结果只作提示，不替代你的判断。')
            .fontSize(AppTheme.font.body)
            .lineHeight(roleLineHeight('body'))
            .fontColor(AppTheme.color.textSecondary)
            .width('100%')

          SectionCard() {
            Column({ space: 6 }) {
              Text('事实')
                .fontSize(AppTheme.font.body)
                .fontColor(AppTheme.color.textSecondary)
                .width('100%')
              TextArea({ text: this.facts, placeholder: '实际发生了什么？只写可核对的部分' })
                .height(96)
                .backgroundColor(AppTheme.color.surfaceAlt)
                .onChange((value: string) => {
                  this.facts = value;
                })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          SectionCard() {
            Column({ space: 6 }) {
              Text('解释')
                .fontSize(AppTheme.font.body)
                .fontColor(AppTheme.color.textSecondary)
                .width('100%')
              TextArea({ text: this.interpretation, placeholder: '我当时怎么解释这些事？' })
                .height(96)
                .backgroundColor(AppTheme.color.surfaceAlt)
                .onChange((value: string) => {
                  this.interpretation = value;
                })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          SectionCard() {
            Column({ space: 6 }) {
              Text(`参考锚点 ${this.anchors.length} 条`)
                .fontSize(AppTheme.font.body)
                .fontColor(AppTheme.color.textSecondary)
                .width('100%')
              if (this.anchors.length === 0) {
                Text('暂无锚点，Agent 只会基于事实与解释给提示')
                  .fontSize(AppTheme.font.caption)
                  .fontColor(AppTheme.color.textMuted)
                  .width('100%')
              } else {
                ForEach(this.anchors, (anchor: Anchor) => {
                  Text(`· ${anchor.text}`)
                    .fontSize(AppTheme.font.bodyStrong)
                    .lineHeight(roleLineHeight('body'))
                    .fontColor(AppTheme.color.text)
                    .width('100%')
                }, (anchor: Anchor) => anchor.id)
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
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

          SectionCard() {
            Column({ space: 6 }) {
              Text('整理结果')
                .fontSize(AppTheme.font.body)
                .fontColor(AppTheme.color.textSecondary)
                .width('100%')
              TextArea({ text: this.notes, placeholder: '填入的提示会追加到这里，可再改写' })
                .height(140)
                .backgroundColor(AppTheme.color.surfaceAlt)
                .onChange((value: string) => {
                  this.notes = value;
                })
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
        }
        .width('100%')
        .padding(AppTheme.spacing.page)
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .backgroundColor(Color.Transparent)
  }
}
