import { AppTheme, FONT_WEIGHT } from '../theme/AppTheme';
import { RunBreadth, RunDepth, Situation, stepRemainingSeconds } from '../analysis/run/Scheduler';
import { reduceMotionOn } from '../theme/MotionState';
import { timerBarSpec, timerBreath } from '../theme/Motion';
import { roleLineHeight } from '../theme/SurfaceSpec';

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
    return value === this.situation ? AppTheme.color.ink : AppTheme.color.inkQuiet;
  }

  private chipBackground(value: Situation): ResourceColor {
    return value === this.situation ? AppTheme.color.surface : Color.Transparent;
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
    Column() {
      RelativeContainer() {
        Column({ space: AppTheme.spacing.s2 }) {
          Row({ space: AppTheme.spacing.s4 }) {
            ForEach(SITUATIONS, (value: Situation) => {
              Text(this.situationText(value))
                .id(`${this.idPrefix}_situation_${value}`)
                .fontSize(AppTheme.font.caption)
                .fontWeight(FONT_WEIGHT.caption)
                .lineHeight(roleLineHeight('label'))
                .fontColor(this.chipColor(value))
                .backgroundColor(this.chipBackground(value))
                .padding({
                  left: AppTheme.spacing.s8,
                  right: AppTheme.spacing.s8,
                  top: AppTheme.spacing.s6,
                  bottom: AppTheme.spacing.s6
                })
                .borderRadius(AppTheme.radius.sm)
                .onClick(() => {
                  this.onSituation(value);
                })
            }, (value: Situation) => value)
          }
          Text(this.depthText())
            .fontSize(AppTheme.font.caption)
            .fontWeight(FONT_WEIGHT.caption)
            .lineHeight(roleLineHeight('label'))
            .fontColor(AppTheme.color.inkQuiet)
        }
        .id(`${this.idPrefix}_left`)
        .constraintSize({ maxWidth: '40%' })
        .alignItems(HorizontalAlign.Start)
        .alignRules({
          left: { anchor: '__container__', align: HorizontalAlign.Start },
          center: { anchor: '__container__', align: VerticalAlign.Center }
        })

        if (this.showTimer) {
          Text(this.clock())
            .id(`${this.idPrefix}_clock`)
            .fontSize(AppTheme.font.reading)
            .fontWeight(FONT_WEIGHT.reading)
            .lineHeight(roleLineHeight('reading'))
            .fontColor(AppTheme.color.ink)
            .textAlign(TextAlign.Center)
            .constraintSize({ minWidth: 56 })
            .alignRules({
              middle: { anchor: '__container__', align: HorizontalAlign.Center },
              center: { anchor: '__container__', align: VerticalAlign.Center }
            })
        } else {
          Text('这次不看时间')
            .id(`${this.idPrefix}_no_timer`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.inkQuiet)
            .alignRules({
              middle: { anchor: '__container__', align: HorizontalAlign.Center },
              center: { anchor: '__container__', align: VerticalAlign.Center }
            })
        }

        Row({ space: AppTheme.spacing.s4 }) {
          if (this.paused) {
            Row() {
              SymbolGlyph($r('sys.symbol.play_fill'))
                .fontSize(20)
                .fontColor([AppTheme.color.inkQuiet])
            }
            .id(`${this.idPrefix}_resume`)
            .width(AppTheme.spacing.touch)
            .height(AppTheme.spacing.touch)
            .justifyContent(FlexAlign.Center)
            .accessibilityText('继续')
            .onClick(() => {
              this.onResume();
            })
          } else {
            Row() {
              SymbolGlyph($r('sys.symbol.pause_fill'))
                .fontSize(20)
                .fontColor([AppTheme.color.inkQuiet])
            }
            .id(`${this.idPrefix}_rest`)
            .width(AppTheme.spacing.touch)
            .height(AppTheme.spacing.touch)
            .justifyContent(FlexAlign.Center)
            .accessibilityText('休息')
            .onClick(() => {
              this.onRest();
            })
          }
          Row() {
            SymbolGlyph($r('sys.symbol.xmark'))
              .fontSize(20)
              .fontColor([AppTheme.color.ink])
          }
          .id(`${this.idPrefix}_terminate`)
          .width(AppTheme.spacing.touch)
          .height(AppTheme.spacing.touch)
          .justifyContent(FlexAlign.Center)
          .accessibilityText('够了')
          .onClick(() => {
            this.onTerminate();
          })
        }
        .alignRules({
          right: { anchor: '__container__', align: HorizontalAlign.End },
          center: { anchor: '__container__', align: VerticalAlign.Center }
        })
      }
      .width('100%')
      .height(60)
      .padding({
        left: AppTheme.spacing.s16,
        right: AppTheme.spacing.s16,
        top: AppTheme.spacing.s6,
        bottom: AppTheme.spacing.s6
      })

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
              .backgroundColor(AppTheme.color.heatEmpty)
            Row()
              .width(this.stepBarWidth())
              .height(4)
              .backgroundColor(this.timerLineColor())
          }
          .id(`${this.idPrefix}_step_bar`)
          .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16, bottom: AppTheme.spacing.s8 })
        .alignItems(VerticalAlign.Center)
        if (this.stepLeft() <= 0) {
          Text('这一步的预算用完了。')
            .id(`${this.idPrefix}_step_done`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.inkQuiet)
            .width('100%')
            .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16 })
        }
      }

      if (this.loweredByBody) {
        Text('身体读数紧张，已默认降一档并减半预算；可以改回去。')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
          .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s16, bottom: AppTheme.spacing.s8 })
      }

      if (this.showTimer && this.budgetSeconds > 0) {
        Stack({ alignContent: Alignment.Start }) {
          Row()
            .width('100%')
            .height(6)
            .backgroundColor(this.timerTrackColor())
            .id(`${this.idPrefix}_timer_track`)
          Row()
            .width(this.barWidth())
            .height(6)
            .backgroundColor(this.timerLineColor())
            .opacity(this.timerBreathing() ? 0.55 : 1)
            .animation({
              duration: this.timerBreathing() ? 900 : 0,
              curve: Curve.EaseInOut,
              iterations: this.timerBreathing() ? -1 : 1,
              playMode: PlayMode.Alternate
            })
            .id(`${this.idPrefix}_timer_bar`)
        }
        .width('100%')
        .height(6)
      }
    }
    .width('100%')
    .backgroundColor(AppTheme.color.page)
    .alignItems(HorizontalAlign.Start)
  }
}