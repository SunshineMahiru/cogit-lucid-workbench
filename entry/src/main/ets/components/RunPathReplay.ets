import { AppTheme } from '../theme/AppTheme';
import { RunEndKind, RunExtension, RunPathStep, pathOrder, runEndText } from '../model/Run';

const STEP_LABELS: string[] = ['现场', '关系', '模型', '证据', '代价', '调节'];

/**
 * Replay of one run: the order actually walked, how long each step took, and how the
 * session ended. It reports facts and never ranks one route above another.
 */
@ComponentV2
export struct RunPathReplay {
  @Param path: RunPathStep[] = [];
  @Param extensions: RunExtension[] = [];
  @Param elapsedSeconds: number = 0;
  @Param budgetSeconds: number = 0;
  @Param endKind: RunEndKind = 'saved';
  @Param idPrefix: string = 'replay';
  @Local open: boolean = false;

  private stepLabel(step: number): string {
    return step >= 0 && step < STEP_LABELS.length ? STEP_LABELS[step] : `${step}`;
  }

  private orderText(): string {
    const order = pathOrder(this.path);
    if (order.length === 0) {
      return '这次没有记录到跳转';
    }
    const parts: string[] = [];
    for (const step of order) {
      parts.push(this.stepLabel(step));
    }
    return parts.join(' → ');
  }

  private dwellFor(step: number): number {
    let total = 0;
    for (const visit of this.path) {
      if (visit.step === step) {
        total += Math.max(0, visit.leftAt - visit.enteredAt);
      }
    }
    return total;
  }

  private clock(seconds: number): string {
    const minutes = Math.floor(seconds / 60);
    const rest = seconds % 60;
    return minutes > 0 ? `${minutes} 分 ${rest} 秒` : `${rest} 秒`;
  }

  private budgetText(): string {
    if (this.budgetSeconds <= 0) {
      return '未设预算';
    }
    return `预算 ${this.clock(this.budgetSeconds)}`;
  }

  build() {
    Column({ space: AppTheme.spacing.s6 }) {
      Row() {
        Text(`这次${runEndText(this.endKind)} · 投入 ${this.clock(this.elapsedSeconds)}`)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textSecondary)
          .layoutWeight(1)
        Text(this.open ? '收起' : '路径回放')
          .id(`${this.idPrefix}_toggle`)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.primary)
          .padding(AppTheme.spacing.s8)
          .onClick(() => {
            this.open = !this.open;
          })
      }
      .width('100%')

      if (this.open) {
        Text(this.orderText())
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.text)
          .width('100%')
        ForEach(pathOrder(this.path), (step: number) => {
          Row({ space: AppTheme.spacing.s8 }) {
            Text(this.stepLabel(step))
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textSecondary)
              .layoutWeight(1)
            Text(this.clock(this.dwellFor(step)))
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
          }
          .width('100%')
        }, (step: number) => `${this.idPrefix}_step_${step}`)
        Text(`${this.budgetText()} · 追加 ${this.extensions.length} 次`)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
        ForEach(this.extensions, (item: RunExtension) => {
          Text(`· 第 ${item.atSecond} 秒追加：${item.reason}`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
        }, (item: RunExtension) => `${this.idPrefix}_ext_${item.atSecond}`)
        Text('路径只记录这次怎么走的，不评价哪条路线更好。')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}