import { OfficialTokens } from '../theme/OfficialTokens';
import { AppDestination } from '../components/AppDestination';
import { TextButton } from '../components/TextButton';
import { OfficialListCard, OfficialListRow, OfficialSectionTitle } from '../components/OfficialBlocks';
import { OfficialPrimaryButton } from '../components/OfficialButtons';
import { BusinessError } from '@kit.BasicServicesKit';
import { ROUTES } from '../navigation/Routes';
import { ReviewRouteParams } from '../navigation/RouteParams';
import { OnboardingStore } from '../settings/OnboardingStore';
import { DEMO_SEED_MATERIAL_ID, DEMO_SEED_SCENE_TEXT, DemoSeedService } from '../settings/DemoSeedService';
import { DbHelper } from '../db/DbHelper';
import { isDatabaseUnsupported } from '../app/AppHealth';
import { PrivacyCell, PrivacyMatrix, privacyMatrix, termExplanation, whatLines } from '../settings/Onboarding';

const LEVELS: string[] = ['local', 'analyzable', 'public'];
const PROVIDERS: string[] = ['template', 'mock', 'model'];

/** First-run guide: what the app is, one walked run, and what leaves the device. */
@ComponentV2
export struct OnboardingPage {
  @Local screen: string = 'what';
  @Local matrix: PrivacyMatrix = privacyMatrix();
  @Local dbBlocked: boolean = false;
  @Local dbReason: string = '';
  @Local seenError: string = '';
  @Local pendingWalk: boolean = false;
  @Local walkReady: boolean = false;
  @Local walkSeedFailed: boolean = false;
  @Local walkRunning: boolean = false;
  @Local returnedFromWalk: boolean = false;
  private navStack: NavPathStack | null = null;
  private store: OnboardingStore | null = null;
  private launchedWalk: boolean = false;
  private walkSampleLoaded: boolean = false;

  aboutToAppear(): void {
    this.checkDatabase();
  }

  private async checkDatabase(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.dbBlocked = true;
      this.dbReason = '预览器里不能载入示例，模拟器与真机可以走一次。';
      return;
    }
    try {
      await DbHelper.init(context);
    } catch (error) {
      const failure = error as BusinessError;
      this.dbBlocked = true;
      this.dbReason = isDatabaseUnsupported(failure.code ?? 0) ?
        '预览器里不能载入示例，模拟器与真机可以走一次。' : '本地数据库现在打不开，走一次暂不可用。';
    }
  }

  private next(): void {
    if (this.screen === 'what') {
      this.screen = 'walk';
    } else if (this.screen === 'walk') {
      this.screen = 'privacy';
    }
  }

  private prev(): void {
    if (this.screen === 'privacy') {
      this.screen = 'walk';
    } else if (this.screen === 'walk') {
      this.screen = 'what';
    }
  }

  private async finish(thenWalk: boolean): Promise<void> {
    this.pendingWalk = thenWalk;
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.seenError = '没有可用的应用上下文，这次说明没有记下。';
      return;
    }
    try {
      if (this.store === null) {
        this.store = await OnboardingStore.open(context);
      }
      await this.store.markSeen();
      this.seenError = '';
      this.leave(thenWalk);
    } catch (error) {
      const failure = error as BusinessError;
      this.seenError = failure.message ?? '这次说明没有记下，下次启动仍会出现。';
    }
  }

  /** Loads the synthetic sample before opening the walked run; a failure still opens an empty scene. */
  private async startWalk(): Promise<void> {
    if (this.dbBlocked || this.walkRunning) {
      return;
    }
    this.walkRunning = true;
    this.walkSeedFailed = false;
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.walkSeedFailed = true;
      this.walkSampleLoaded = false;
    } else {
      try {
        const service = await DemoSeedService.open(context);
        await service.seedDemoSamples();
        this.walkReady = true;
        this.walkSampleLoaded = true;
      } catch (error) {
        this.walkSeedFailed = true;
        this.walkSampleLoaded = false;
      }
    }
    this.walkRunning = false;
    await this.finish(true);
  }

  private leave(thenWalk: boolean): void {
    if (this.navStack === null) {
      return;
    }
    if (thenWalk && !this.dbBlocked) {
      this.launchedWalk = true;
      const params: ReviewRouteParams | null = this.walkSampleLoaded ? {
        walkSample: true,
        walkScene: DEMO_SEED_SCENE_TEXT,
        walkMaterialId: DEMO_SEED_MATERIAL_ID
      } : null;
      this.navStack.pushPathByName(ROUTES.REVIEW, params);
      return;
    }
    this.navStack.pop();
  }

  private cellFor(level: string, provider: string): PrivacyCell {
    const found = this.matrix.cells.find((cell: PrivacyCell) =>
      cell.level === level && cell.provider === provider);
    return found ?? { level: level, provider: provider, scope: '', label: '' };
  }

  private levelLabel(level: string): string {
    if (level === 'local') {
      return '只存本机';
    }
    if (level === 'analyzable') {
      return '可送入分析';
    }
    return '可公开副本';
  }

  @Builder
  whatScreen() {
    Column({ space: OfficialTokens.metric.gapMVp }) {
      Text('这是什么')
        .id('onboard.what.title')
        .fontSize(OfficialTokens.font.titleM)
        .fontWeight(FontWeight.Bold)
        .fontColor(OfficialTokens.color.textPrimary)
        .lineHeight(OfficialTokens.metric.lineTitle)
        .width('100%')
      OfficialListCard() {
        ForEach(whatLines(), (line: string, index: number) => {
          OfficialListRow({
            inGroup: true,
            dividerTop: index > 0
          }) {
            Text(line)
              .id(`onboard.what.line.${index}`)
              .fontSize(OfficialTokens.font.bodyM)
              .lineHeight(OfficialTokens.metric.lineBody)
              .fontColor(OfficialTokens.color.textPrimary)
              .width('100%')
          }
        }, (line: string) => line)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  walkScreen() {
    Column({ space: OfficialTokens.metric.gapMVp }) {
      Text('走一次')
        .fontSize(OfficialTokens.font.titleM)
        .fontWeight(FontWeight.Bold)
        .fontColor(OfficialTokens.color.textPrimary)
        .lineHeight(OfficialTokens.metric.lineTitle)
        .width('100%')
      Text('用一组合成示例走一遍，看看一次检查从哪里开始、在哪里停。')
        .fontSize(OfficialTokens.font.bodyM)
        .lineHeight(OfficialTokens.metric.lineBody)
        .fontColor(OfficialTokens.color.textPrimary)
        .width('100%')
      Text(termExplanation('review'))
        .id('onboard.term.review')
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textSecondary)
        .width('100%')
      if (this.walkReady) {
        Text('合成示例：这一组材料只用于演示，可以直接改成你自己的现场。')
          .id('onboard.walk.sample')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
      }
      if (this.walkSeedFailed) {
        Text('示例没有载入，可以直接写一句现场。')
          .id('onboard.walk.seedFailed')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
      }
      if (this.dbBlocked) {
        Text(this.dbReason)
          .id('onboard.walk.blocked')
          .fontSize(OfficialTokens.font.bodyS)
          .lineHeight(OfficialTokens.metric.lineNote)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
      }
      OfficialPrimaryButton({
        label: this.dbBlocked ? '走一次暂不可用' :
          (this.walkRunning ? '正在载入，请稍候…' : (this.returnedFromWalk ? '再走一次' : '走一次')),
        buttonId: 'onboard.walk.start',
        allowsTap: !this.dbBlocked && !this.walkRunning,
        onTap: () => {
          this.startWalk();
        }
      })
      if (this.returnedFromWalk) {
        TextButton({
          label: '重新走一次',
          buttonId: 'onboard.walk.restart',
          muted: true,
          onTap: () => {
            this.startWalk();
          }
        })
      }
      TextButton({
        label: '暂时不试，先看隐私',
        buttonId: 'onboard.walk.skip',
        muted: true,
        onTap: () => {
          this.next();
        }
      })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  privacyScreen() {
    Column({ space: OfficialTokens.metric.gapMVp }) {
      Text('什么会离开本机')
        .fontSize(OfficialTokens.font.titleM)
        .fontWeight(FontWeight.Bold)
        .fontColor(OfficialTokens.color.textPrimary)
        .lineHeight(OfficialTokens.metric.lineTitle)
        .width('100%')
      Text(termExplanation('security'))
        .id('onboard.term.security')
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textSecondary)
        .width('100%')
      Text(termExplanation('provider'))
        .id('onboard.term.provider')
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textSecondary)
        .width('100%')
      Column({ space: OfficialTokens.metric.gapVp }) {
        Column() {
          ForEach(LEVELS, (level: string) => {
            OfficialSectionTitle({ title: this.levelLabel(level) })
            OfficialListCard() {
              ForEach(PROVIDERS, (provider: string, index: number) => {
                OfficialListRow({
                  inGroup: true,
                  dividerTop: index > 0
                }) {
                  Column({ space: OfficialTokens.metric.tightGapVp }) {
                    Text(this.cellFor(level, provider).label)
                      .fontSize(OfficialTokens.font.bodyM)
                      .lineHeight(OfficialTokens.metric.lineBody)
                      .fontColor(OfficialTokens.color.textPrimary)
                      .width('100%')
                    Text(this.cellFor(level, provider).scope)
                      .fontSize(OfficialTokens.font.bodyS)
                      .lineHeight(OfficialTokens.metric.lineNote)
                      .fontColor(OfficialTokens.color.textSecondary)
                      .width('100%')
                  }
                  .id(`onboard.privacy.cell.${level}.${provider}`)
                  .width('100%')
                  .alignItems(HorizontalAlign.Start)
                }
              }, (provider: string) => provider)
            }
          }, (level: string) => level)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        OfficialListRow({
          roundTop: true,
          roundBottom: true
        }) {
          Column({ space: OfficialTokens.metric.gapVp }) {
            Text('封存记录不进入矩阵：封存内容不参与聚合与导出。')
              .id('onboard.privacy.sealed')
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .width('100%')
            Text(this.matrix.voice)
              .id('onboard.privacy.voice')
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textSecondary)
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
      }
      .id('onboard.privacy.matrix')
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  navBar() {
    Row({ space: OfficialTokens.metric.gapVp }) {
      TextButton({
        label: '跳过',
        buttonId: 'onboard.skip',
        muted: true,
        onTap: () => {
          this.finish(false);
        }
      })
      Blank()
      if (this.screen !== 'what') {
        TextButton({
          label: '上一步',
          buttonId: 'onboard.prev',
          muted: true,
          onTap: () => {
            this.prev();
          }
        })
      }
      if (this.screen === 'privacy') {
        OfficialPrimaryButton({
          label: '开始使用',
          buttonId: 'onboard.done',
          onTap: () => {
            this.finish(false);
          }
        })
      } else {
        OfficialPrimaryButton({
          label: '下一步',
          buttonId: 'onboard.next',
          onTap: () => {
            this.next();
          }
        })
      }
    }
    .width('100%')
    .padding({
      left: OfficialTokens.size.pageStart,
      right: OfficialTokens.size.pageEnd,
      top: OfficialTokens.size.gapS,
      bottom: OfficialTokens.size.gapL
    })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  body() {
    Column() {
      Scroll() {
        Column({ space: OfficialTokens.metric.gapMVp }) {
          if (this.screen === 'what') {
            this.whatScreen()
          } else if (this.screen === 'walk') {
            this.walkScreen()
          } else {
            this.privacyScreen()
          }
          if (this.seenError.length > 0) {
            Text(this.seenError)
              .fontSize(OfficialTokens.font.bodyS)
              .fontColor(OfficialTokens.color.textPrimary)
              .lineHeight(OfficialTokens.metric.lineNote)
              .width('100%')
            TextButton({
              label: '重试',
              buttonId: 'onboard.retry',
              muted: true,
              onTap: () => {
                this.finish(this.pendingWalk);
              }
            })
          }
        }
        .width('100%')
        .padding({
          left: OfficialTokens.size.pageStart,
          right: OfficialTokens.size.pageEnd,
          top: OfficialTokens.size.gapL,
          bottom: OfficialTokens.size.gapL
        })
        .alignItems(HorizontalAlign.Start)
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)

      this.navBar()
    }
    .width('100%')
    .height('100%')
  }

  build() {
    AppDestination({
      route: ROUTES.ONBOARDING,
      hideTitleBar: true,
      content: () => {
        this.body();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
      },
      onDestinationShown: () => {
        // Coming back from the walked run returns to the walk screen so it can be replayed.
        if (this.launchedWalk) {
          this.launchedWalk = false;
          this.returnedFromWalk = true;
          this.screen = 'walk';
        }
      }
    })
  }
}