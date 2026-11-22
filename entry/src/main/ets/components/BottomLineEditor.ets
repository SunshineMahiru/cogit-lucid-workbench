import { AppTheme } from '../theme/AppTheme';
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
      return AppTheme.color.textSecondary;
    }
    return verdict === 'crossed' ? AppTheme.color.danger : AppTheme.color.primaryDeep;
  }

  private verdictBackground(key: BottomLineKey, verdict: BottomLineVerdict): ResourceColor {
    if (this.lineOf(key).verdict !== verdict) {
      return AppTheme.color.chip;
    }
    return verdict === 'crossed' ? AppTheme.color.dangerSurface : AppTheme.color.tint;
  }

  build() {
    Column({ space: AppTheme.spacing.s8 }) {
      Text('底线五项')
        .fontSize(AppTheme.font.bodyStrong)
        .fontColor(AppTheme.color.text)
        .width('100%')
      Text(this.required ? '涉及他者或面向公开，五项必填；越线项必须写说明。' :
        '越线项必须写说明；涉及他者或面向公开时五项必填。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
      ForEach(BOTTOM_LINES, (key: BottomLineKey) => {
        Column({ space: AppTheme.spacing.s4 }) {
          Text(bottomLineLabel(key))
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.text)
            .width('100%')
          Row({ space: AppTheme.spacing.s6 }) {
            Text('未越')
              .id(`bottom_${key}_pass`)
              .fontSize(AppTheme.font.caption)
              .fontColor(this.verdictColor(key, 'pass'))
              .backgroundColor(this.verdictBackground(key, 'pass'))
              .padding(AppTheme.spacing.s8)
              .borderRadius(AppTheme.radius.sm)
              .onClick(() => {
                this.onVerdict(key, 'pass');
              })
            Text('越线')
              .id(`bottom_${key}_crossed`)
              .fontSize(AppTheme.font.caption)
              .fontColor(this.verdictColor(key, 'crossed'))
              .backgroundColor(this.verdictBackground(key, 'crossed'))
              .padding(AppTheme.spacing.s8)
              .borderRadius(AppTheme.radius.sm)
              .onClick(() => {
                this.onVerdict(key, 'crossed');
              })
            if (this.lineOf(key).verdict === 'unmarked') {
              Text('未标注')
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.textMuted)
                .padding(AppTheme.spacing.s8)
            }
          }
          .width('100%')
          if (this.lineOf(key).verdict === 'crossed') {
            TextInput({ text: this.lineOf(key).note, placeholder: '越线说明（必填）' })
              .id(`bottom_${key}_note`)
              .fontSize(AppTheme.font.caption)
              .padding(AppTheme.spacing.s8)
              .backgroundColor(AppTheme.color.surfaceAlt)
              .borderRadius(AppTheme.radius.sm)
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