import { AppTheme } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { curves } from '@kit.ArkUI';
import { reduceMotionOn } from '../theme/MotionState';

/** Rounded container; keeps surface, padding, radius and entrance motion in one place. */
@ComponentV2
export struct SectionCard {
  @BuilderParam content: () => void = this.emptyContent;
  @Param contentPadding: Length = AppTheme.spacing.card;
  /** Smallest card height, so a short body still matches the calibrated card size. */
  @Param minHeight: Length = 0;

  @Builder
  emptyContent() {
  }

  build() {
    Column() {
      this.content()
    }
    .width('100%')
    .padding(this.contentPadding)
    .constraintSize({ minHeight: this.minHeight })
    .backgroundColor(AppTheme.color.surface)
    .borderRadius(OfficialTokens.metric.radiusCardVp)
    .transition(reduceMotionOn() ? TransitionEffect.IDENTITY :
      TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 }))
        .animation({ curve: curves.springMotion(0.35, 0.9) }))
  }
}
