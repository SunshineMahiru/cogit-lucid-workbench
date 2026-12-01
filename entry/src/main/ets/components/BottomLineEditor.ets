import { OfficialTokens } from '../theme/OfficialTokens';
import { BOTTOM_LINES, BottomLine, BottomLineKey, BottomLineVerdict, bottomLineLabel } from '../model/Act';

/** The five lines, each with its own verdict and the note a crossing requires. */
@ComponentV2
export struct BottomLineEditor {
  @Require @Param lines: BottomLine[];
  @Require @Param required: boolean;
  @Event onVerdict: (key: BottomLineKey, verdict: BottomLineVerdict) => void = () => {
  };
  @Event onNote: (key: BottomLineKey, note: string) => void = () => {
  };

  private lineOf(key: BottomLineKey): BottomLine {
    const found = this.lines.find((item: BottomLine): boolean => item.key === key);
    return found ?? { key: key, verdict: 'unmarked', note: '' };
  }

  private verdictColor(key: BottomLineKey, verdict: BottomLineVerdict): ResourceColor {
    if (this.lineOf(key).verdict !== verdict) {
      return OfficialTokens.color.textSecondary;
    }
    return verdict === 'crossed' ? OfficialTokens.color.onBrand : OfficialTokens.color.onEmphasize;
  }

  private verdictBackground(key: BottomLineKey, verdict: BottomLineVerdict): ResourceColor {
    if (this.lineOf(key).verdict !== verdict) {
      return OfficialTokens.color.secondary;
    }
    return verdict === 'crossed' ? OfficialTokens.color.alert : OfficialTokens.color.emphasize;
  }

  build() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Text('底线五项')
        .fontSize(OfficialTokens.font.bodyL)
        .fontWeight(FontWeight.Medium)
        .fontColor(OfficialTokens.color.textPrimary)
        .width('100%')
      Text(this.required ? '涉及他者或面向公开，五项必填；越线项必须写说明。' :
        '越线项必须写说明；涉及他者或面向公开时五项必填。')
        .fontSize(OfficialTokens.font.bodyS)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')
      ForEach(BOTTOM_LINES, (key: BottomLineKey) => {
        Column({ space: OfficialTokens.metric.gapSVp }) {
          Text(bottomLineLabel(key))
            .fontSize(OfficialTokens.font.bodyM)
            .fontColor(OfficialTokens.color.textPrimary)
            .width('100%')
          Row({ space: OfficialTokens.metric.gapVp }) {
            Text('未越')
              .id(`bottom_${key}_pass`)
              .fontSize(OfficialTokens.font.bodyS)
              .fontColor(this.verdictColor(key, 'pass'))
              .backgroundColor(this.verdictBackground(key, 'pass'))
              .padding(OfficialTokens.size.gapS)
              .borderRadius(OfficialTokens.radius.small)
              .onClick(() => {
                this.onVerdict(key, 'pass');
              })
            Text('越线')
              .id(`bottom_${key}_crossed`)
              .fontSize(OfficialTokens.font.bodyS)
              .fontColor(this.verdictColor(key, 'crossed'))
              .backgroundColor(this.verdictBackground(key, 'crossed'))
              .padding(OfficialTokens.size.gapS)
              .borderRadius(OfficialTokens.radius.small)
              .onClick(() => {
                this.onVerdict(key, 'crossed');
              })
            if (this.lineOf(key).verdict === 'unmarked') {
              Text('未标注')
                .fontSize(OfficialTokens.font.bodyS)
                .fontColor(OfficialTokens.color.textTertiary)
                .padding(OfficialTokens.size.gapS)
            }
          }
          .width('100%')
          if (this.lineOf(key).verdict === 'crossed') {
            TextInput({ text: this.lineOf(key).note, placeholder: '越线说明（必填）' })
              .id(`bottom_${key}_note`)
              .fontSize(OfficialTokens.font.bodyM)
              .padding(OfficialTokens.size.gapS)
              .backgroundColor(OfficialTokens.color.secondary)
              .borderRadius(OfficialTokens.radius.small)
              .onChange((value: string) => {
                this.onNote(key, value);
              })
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }, (key: BottomLineKey) => `${key}_${this.lineOf(key).verdict}`)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}
