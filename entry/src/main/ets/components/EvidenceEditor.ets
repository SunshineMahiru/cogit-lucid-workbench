import { OfficialTokens } from '../theme/OfficialTokens';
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
    return this.drafts[index].sourceType === source ? OfficialTokens.color.onBrand : OfficialTokens.color.textPrimary;
  }

  private sourceBackground(index: number, source: EvidenceSource): ResourceColor {
    return this.drafts[index].sourceType === source ? OfficialTokens.color.brand : OfficialTokens.color.secondary;
  }

  private effectColor(index: number, effect: EvidenceEffect): ResourceColor {
    return this.drafts[index].effect === effect ? OfficialTokens.color.onBrand : OfficialTokens.color.textPrimary;
  }

  private effectBackground(index: number, effect: EvidenceEffect): ResourceColor {
    return this.drafts[index].effect === effect ? OfficialTokens.color.brand : OfficialTokens.color.secondary;
  }

  build() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      ForEach(this.drafts, (draft: EvidenceDraft, index: number) => {
        Column({ space: OfficialTokens.metric.gapSVp }) {
          Scroll() {
            Row({ space: OfficialTokens.metric.gapSVp }) {
              ForEach(SOURCES, (source: EvidenceSource) => {
                Text(evidenceStyle(source).label)
                  .id(`${this.idPrefix}_source_${index}_${source}`)
                  .fontSize(OfficialTokens.font.bodyM)
                  .fontColor(this.sourceColor(index, source))
                  .backgroundColor(this.sourceBackground(index, source))
                  .padding({
                    left: OfficialTokens.size.gapM,
                    right: OfficialTokens.size.gapM
                  })
                  .constraintSize({ minHeight: OfficialTokens.metric.compactActionVp })
                  .textAlign(TextAlign.Center)
                  .borderRadius(OfficialTokens.metric.compactActionVp / 2)
                  .clickEffect({ level: ClickEffectLevel.LIGHT })
                  .onClick(() => {
                    this.replaceAt(index, { sourceType: source, note: draft.note, effect: draft.effect });
                  })
              }, (source: EvidenceSource) => source)
            }
          }
          .scrollable(ScrollDirection.Horizontal)
          .scrollBar(BarState.Off)
          .width('100%')

          Row({ space: OfficialTokens.metric.gapSVp }) {
            ForEach(EFFECTS, (effect: EvidenceEffect) => {
              Text(effectLabel(effect))
                .id(`${this.idPrefix}_effect_${index}_${effect}`)
                .fontSize(OfficialTokens.font.bodyM)
                .fontColor(this.effectColor(index, effect))
                .backgroundColor(this.effectBackground(index, effect))
                .padding({
                  left: OfficialTokens.size.gapM,
                  right: OfficialTokens.size.gapM
                })
                .constraintSize({ minHeight: OfficialTokens.metric.compactActionVp })
                .textAlign(TextAlign.Center)
                .borderRadius(OfficialTokens.metric.compactActionVp / 2)
                .clickEffect({ level: ClickEffectLevel.LIGHT })
                .onClick(() => {
                  this.replaceAt(index, { sourceType: draft.sourceType, note: draft.note, effect: effect });
                })
            }, (effect: EvidenceEffect) => effect)
            Blank().layoutWeight(1)
            Text('移除')
              .id(`${this.idPrefix}_remove_${index}`)
              .fontSize(OfficialTokens.font.bodyM)
              .fontColor(OfficialTokens.color.alert)
              .constraintSize({ minHeight: OfficialTokens.metric.compactActionVp })
              .padding({ left: OfficialTokens.size.gapS, right: OfficialTokens.size.gapS })
              .clickEffect({ level: ClickEffectLevel.LIGHT })
              .onClick(() => {
                this.onChange(this.drafts.filter((item: EvidenceDraft, at: number): boolean => at !== index));
              })
          }
          .width('100%')

          TextInput({ text: draft.note, placeholder: '这条证据具体是什么（可核对的内容）' })
            .id(`${this.idPrefix}_note_${index}`)
            .fontSize(OfficialTokens.font.bodyM)
            .padding(OfficialTokens.size.gapS)
            .backgroundColor(OfficialTokens.color.secondary)
            .borderRadius(OfficialTokens.radius.small)
            .onChange((value: string) => {
              this.replaceAt(index, { sourceType: draft.sourceType, note: value, effect: draft.effect });
            })
        }
        .width('100%')
        .padding(OfficialTokens.size.gapM)
        .backgroundColor(OfficialTokens.color.page)
        .borderRadius(OfficialTokens.radius.small)
        .alignItems(HorizontalAlign.Start)
      }, (draft: EvidenceDraft, index: number) => `${this.idPrefix}_${index}_${draft.sourceType}_${draft.effect}`)

      Text('添加一条证据')
        .id(`${this.idPrefix}_add`)
        .fontSize(OfficialTokens.font.bodyM)
        .fontWeight(FontWeight.Medium)
        .fontColor(OfficialTokens.color.brand)
        .constraintSize({ minHeight: OfficialTokens.size.touch })
        .padding({ left: OfficialTokens.size.gapS, right: OfficialTokens.size.gapS })
        .clickEffect({ level: ClickEffectLevel.LIGHT })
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