import { AppTheme } from '../theme/AppTheme';
import { EvidenceDraft, EvidenceEffect, EvidenceSource } from '../model/EvidenceItem';
import { effectLabel, evidenceStyle } from '../theme/EvidenceLanguage';

const SOURCES: EvidenceSource[] = ['practice', 'other_person', 'body', 'time', 'book', 'public', 'self_model'];
const EFFECTS: EvidenceEffect[] = ['supports', 'challenges', 'unclear'];

/**
 * Rows of source, effect and note. It never mutates the incoming array: every edit
 * emits a new list so the owner decides when to store it.
 */
@ComponentV2
export struct EvidenceEditor {
  @Param drafts: EvidenceDraft[] = [];
  @Param idPrefix: string = 'evidence';
  @Event onChange: (drafts: EvidenceDraft[]) => void = () => {};

  private replaceAt(index: number, draft: EvidenceDraft): void {
    const next = this.drafts.slice();
    next[index] = draft;
    this.onChange(next);
  }

  private sourceColor(index: number, source: EvidenceSource): ResourceColor {
    return this.drafts[index].sourceType === source ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary;
  }

  private sourceBackground(index: number, source: EvidenceSource): ResourceColor {
    return this.drafts[index].sourceType === source ? AppTheme.color.tint : AppTheme.color.chip;
  }

  private effectColor(index: number, effect: EvidenceEffect): ResourceColor {
    return this.drafts[index].effect === effect ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary;
  }

  private effectBackground(index: number, effect: EvidenceEffect): ResourceColor {
    return this.drafts[index].effect === effect ? AppTheme.color.tint : AppTheme.color.chip;
  }

  build() {
    Column({ space: AppTheme.spacing.s8 }) {
      ForEach(this.drafts, (draft: EvidenceDraft, index: number) => {
        Column({ space: AppTheme.spacing.s6 }) {
          Scroll() {
            Row({ space: AppTheme.spacing.s6 }) {
              ForEach(SOURCES, (source: EvidenceSource) => {
                Text(evidenceStyle(source).label)
                  .id(`${this.idPrefix}_source_${index}_${source}`)
                  .fontSize(AppTheme.font.caption)
                  .fontColor(this.sourceColor(index, source))
                  .backgroundColor(this.sourceBackground(index, source))
                  .padding({
                    left: AppTheme.spacing.s10,
                    right: AppTheme.spacing.s10,
                    top: AppTheme.spacing.s8,
                    bottom: AppTheme.spacing.s8
                  })
                  .borderRadius(AppTheme.radius.sm)
                  .onClick(() => {
                    this.replaceAt(index, { sourceType: source, note: draft.note, effect: draft.effect });
                  })
              }, (source: EvidenceSource) => source)
            }
          }
          .scrollable(ScrollDirection.Horizontal)
          .scrollBar(BarState.Off)
          .width('100%')

          Row({ space: AppTheme.spacing.s6 }) {
            ForEach(EFFECTS, (effect: EvidenceEffect) => {
              Text(effectLabel(effect))
                .id(`${this.idPrefix}_effect_${index}_${effect}`)
                .fontSize(AppTheme.font.caption)
                .fontColor(this.effectColor(index, effect))
                .backgroundColor(this.effectBackground(index, effect))
                .padding({
                  left: AppTheme.spacing.s10,
                  right: AppTheme.spacing.s10,
                  top: AppTheme.spacing.s8,
                  bottom: AppTheme.spacing.s8
                })
                .borderRadius(AppTheme.radius.sm)
                .onClick(() => {
                  this.replaceAt(index, { sourceType: draft.sourceType, note: draft.note, effect: effect });
                })
            }, (effect: EvidenceEffect) => effect)
            Blank().layoutWeight(1)
            Text('移除')
              .id(`${this.idPrefix}_remove_${index}`)
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.danger)
              .padding(AppTheme.spacing.s8)
              .onClick(() => {
                this.onChange(this.drafts.filter((item: EvidenceDraft, at: number): boolean => at !== index));
              })
          }
          .width('100%')

          TextInput({ text: draft.note, placeholder: '这条证据具体是什么（可核对的内容）' })
            .id(`${this.idPrefix}_note_${index}`)
            .fontSize(AppTheme.font.caption)
            .padding(AppTheme.spacing.s8)
            .backgroundColor(AppTheme.color.surfaceAlt)
            .borderRadius(AppTheme.radius.sm)
            .onChange((value: string) => {
              this.replaceAt(index, { sourceType: draft.sourceType, note: value, effect: draft.effect });
            })
        }
        .width('100%')
        .padding(AppTheme.spacing.s10)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .alignItems(HorizontalAlign.Start)
      }, (draft: EvidenceDraft, index: number) => `${this.idPrefix}_${index}_${draft.sourceType}_${draft.effect}`)

      Text('添加一条证据')
        .id(`${this.idPrefix}_add`)
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.primary)
        .padding(AppTheme.spacing.s8)
        .onClick(() => {
          const next = this.drafts.slice();
          next.push({ sourceType: 'practice', note: '', effect: 'supports' });
          this.onChange(next);
        })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}