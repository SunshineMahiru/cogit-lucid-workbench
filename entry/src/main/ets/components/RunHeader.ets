import { AppTheme } from '../theme/AppTheme';
import { RunBreadth, RunDepth, Situation, stepRemainingSeconds } from '../analysis/run/Scheduler';
import { reduceMotionOn } from '../theme/MotionState';
import { timerBarSpec, timerBreath } from '../theme/Motion';

const SITUATIONS: Situation[] = ['task', 'relation', 'mixed'];

/** Persistent run bar: what this session is about, how deep, how long is left, and the stop key. */
@ComponentV2
export struct RunHeader {
  @Param situation: Situation = 'task';
  @Param depth: RunDepth = 'deep';
  @Param breadth: RunBreadth = 'full';
  @Param elapsedSeconds: number = 0;
  @Param budgetSeconds: number = 0;
  @Param remaining: number = 1;
  /** This step's share of the budget and the seconds already spent in it. */
  @Param stepShareSeconds: number = 0;
  @Param stepElapsedSeconds: number = 0;
  @Param loweredByBody: boolean = false;
  @Param idPrefix: string = 'run';
  /** The author may run without a visible clock; the terminate key stays either way. */
  @Param showTimer: boolean = true;
  @Param paused: boolean = false;
  @Event onSituation: (value: Situation) => void = () => {};
  @Event onTerminate: () => void = () => {};
  @Event onRest: () => void = () => {};
  @Event onResume: () => void = () => {};

  private situationText(value: Situation): string {
    if (value === 'task') {
      return '任务';
    }
    if (value === 'relation') {
      return '关系';
    }
    return '混合';
  }

  private depthText(): string {
    const deep = this.depth === 'deep' ? '深层' : '表层';
    const wide = this.breadth === 'full' ? '全面' : '局部';
    return `${deep} · ${wide}`;
  }

  private clock(): string {
    if (this.budgetSeconds <= 0) {
      return '未设预算';
    }
    const left = Math.max(0, this.budgetSeconds - this.elapsedSeconds);
    const minutes = Math.floor(left / 60);
    const seconds = left % 60;
    return `${minutes}:${seconds < 10 ? '0' : ''}${seconds}`;
  }

  private barWidth(): string {
    return `${Math.round(Math.min(1, Math.max(0, this.remaining)) * 100)}%`;
  }

  private stepLeft(): number {
    return stepRemainingSeconds(this.stepShareSeconds, this.stepElapsedSeconds);
  }

  private stepClock(): string {
    const left = this.stepLeft();
    const minutes = Math.floor(left / 60);
    const seconds = left % 60;
    return `${minutes}:${seconds < 10 ? '0' : ''}${seconds}`;
  }

  private stepBarWidth(): string {
    if (this.stepShareSeconds <= 0) {
      return '0%';
    }
    return `${Math.round(Math.min(1, this.stepLeft() / this.stepShareSeconds) * 100)}%`;
  }

  private chipColor(value: Situation): ResourceColor {
    return value === this.situation ? AppTheme.color.primaryDeep : AppTheme.color.textSecondary;
  }

  private chipBackground(value: Situation): ResourceColor {
    return value === this.situation ? AppTheme.color.tint : AppTheme.color.chip;
  }

  private timerLineColor(): ResourceColor {
    return timerBarSpec().lineKey === 'ink' ? AppTheme.color.ink : AppTheme.color.text;
  }

  private timerTrackColor(): ResourceColor {
    return timerBarSpec().trackKey === 'heatEmpty' ? AppTheme.color.heatEmpty : AppTheme.color.track;
  }

  private timerBreathing(): boolean {
    return timerBreath(this.remaining, reduceMotionOn());
  }

  build() {
    Column({ space: AppTheme.spacing.s6 }) {
      Row({ space: AppTheme.spacing.s6 }) {
        ForEach(SITUATIONS, (value: Situation) => {
          Text(this.situationText(value))
            .id(`${this.idPrefix}_situation_${value}`)
            .fontSize(AppTheme.font.caption)
            .fontColor(this.chipColor(value))
            .backgroundColor(this.chipBackground(value))
            .padding({
              left: AppTheme.spacing.s10,
              right: AppTheme.spacing.s10,
              top: AppTheme.spacing.s8,
              bottom: AppTheme.spacing.s8
            })
            .borderRadius(AppTheme.radius.sm)
            .onClick(() => {
              this.onSituation(value);
            })
        }, (value: Situation) => value)
        Blank().layoutWeight(1)
        Text(this.depthText())
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
      }
      .width('100%')

      Row({ space: AppTheme.spacing.s8 }) {
        if (this.showTimer) {
          Text(this.clock())
            .fontSize(AppTheme.font.bodyStrong)
            .fontColor(AppTheme.color.text)
          Stack({ alignContent: Alignment.Start }) {
            Row()
              .width('100%')
              .height(6)
              .backgroundColor(this.timerTrackColor())
              .borderRadius(AppTheme.radius.xs)
              .id(`${this.idPrefix}_timer_track`)
            Row()
              .width(this.barWidth())
              .height(6)
              .backgroundColor(this.timerLineColor())
              .borderRadius(AppTheme.radius.xs)
              .opacity(this.timerBreathing() ? 0.55 : 1)
              .animation({
                duration: this.timerBreathing() ? 900 : 0,
                curve: Curve.EaseInOut,
                iterations: this.timerBreathing() ? -1 : 1,
                playMode: PlayMode.Alternate
              })
              .id(`${this.idPrefix}_timer_bar`)
          }
          .layoutWeight(1)
        } else {
          Text('这次不看时间')
            .id(`${this.idPrefix}_no_timer`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
          Blank().layoutWeight(1)
        }
        if (this.paused) {
          Text('继续')
            .id(`${this.idPrefix}_resume`)
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.primary)
            .textAlign(TextAlign.Center)
            .height(AppTheme.spacing.touch)
            .constraintSize({ minWidth: AppTheme.spacing.touch })
            .onClick(() => {
              this.onResume();
            })
        } else {
          Text('休息')
            .id(`${this.idPrefix}_rest`)
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.textSecondary)
            .textAlign(TextAlign.Center)
            .height(AppTheme.spacing.touch)
            .constraintSize({ minWidth: AppTheme.spacing.touch })
            .onClick(() => {
              this.onRest();
            })
        }
        Text('够了')
          .id(`${this.idPrefix}_terminate`)
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.primary)
          .padding(AppTheme.spacing.s10)
          .onClick(() => {
            this.onTerminate();
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (this.showTimer && this.budgetSeconds > 0 && this.stepShareSeconds > 0) {
        Row({ space: AppTheme.spacing.s8 }) {
          Text(`这一步 ${this.stepClock()}`)
            .id(`${this.idPrefix}_step_budget`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
          Stack({ alignContent: Alignment.Start }) {
            Row()
              .width('100%')
              .height(4)
              .backgroundColor(AppTheme.color.track)
              .borderRadius(AppTheme.radius.xs)
            Row()
              .width(this.stepBarWidth())
              .height(4)
              .backgroundColor(AppTheme.color.primary)
              .borderRadius(AppTheme.radius.xs)
          }
          .id(`${this.idPrefix}_step_bar`)
          .layoutWeight(1)
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        if (this.stepLeft() <= 0) {
          Text('这一步的预算用完了。')
            .id(`${this.idPrefix}_step_done`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
        }
      }

      if (this.loweredByBody) {
        Text('身体读数紧张，已默认降一档并减半预算；可以改回去。')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
    }
    .width('100%')
    .padding(AppTheme.spacing.s12)
    .backgroundColor(AppTheme.color.surface)
    .borderRadius(AppTheme.radius.md)
    .alignItems(HorizontalAlign.Start)
  }
}