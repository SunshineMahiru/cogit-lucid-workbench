import { AppTheme, canvasArgb, offThemeChanged, onThemeChanged, THEME_FALLBACK } from '../../theme/AppTheme';
import { SectionCard } from '../../components/SectionCard';
import { ChartPoint } from '../../components/charts/ChartModels';
import { SimpleBarChart } from '../../components/charts/SimpleBarChart';

/** Link counts by module; the page turns link rows into chart points. */
@ComponentV2
export struct LinkCompositionCard {
  @Param points: ChartPoint[] = [];
  @Param total: number = 0;
  /** Bumped on a mode flip so the bar colour is recomputed from the tokens. */
  @Local themeTick: number = 0;
  private themeListener: () => void = (): void => {
    this.themeTick += 1;
  };

  aboutToAppear(): void {
    onThemeChanged(this.themeListener);
  }

  aboutToDisappear(): void {
    offThemeChanged(this.themeListener);
  }

  private barColor(): number {
    return canvasArgb(AppTheme.color.primary, this.getUIContext().getHostContext(),
      THEME_FALLBACK.brand, THEME_FALLBACK.brandDark);
  }

  build() {
    SectionCard() {
      Column({ space: 8 }) {
        Row() {
          Text('关联构成')
            .fontSize(AppTheme.font.bodyStrong)
            .fontColor(AppTheme.color.textSecondary)
          Blank()
          Text(`共 ${this.total} 条`)
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
        }
        .width('100%')

        if (this.total === 0) {
          Text('还没有关联记录；在周节点里挑几条挂上来。')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
        } else {
          SimpleBarChart({
            points: this.points,
            color: this.barColor(),
            maxValue: 0,
            horizontal: true,
            chartHeight: 150,
            themeTick: this.themeTick
          })
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }
}
