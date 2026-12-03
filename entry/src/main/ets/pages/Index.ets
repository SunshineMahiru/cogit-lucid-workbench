import { applyInk, applyTheme } from '../theme/AppTheme';
import { HdsNavigation } from '@kit.UIDesignKit';
import { FatigueService } from '../meta/FatigueService';
import { SelfReviewService } from '../meta/SelfReviewService';
import { SettingsStore } from '../settings';
import { OnboardingStore } from '../settings/OnboardingStore';
import { setReduceMotion } from '../theme/MotionState';
import { resourceManager } from '@kit.LocalizationKit';
import { WorkbenchShell } from './WorkbenchShell';
import { MinePage } from './MinePage';
import { ROUTES } from '../navigation/Routes';
import { TabKey, tabIndex } from '../navigation/TabItems';
import { activeTab, requestActiveTabRefresh, setActiveTab } from '../app/TabRefreshBus';
import { runBackHandler } from '../app/BackGuard';
import { PlaceholderPage } from './PlaceholderPage';
import { NoteEditPage } from './NoteEditPage';
import { NoteListPage } from './NoteListPage';
import { NoteDetailPage } from './NoteDetailPage';
import { TraceInfoPage } from './TraceInfoPage';
import { PredictionListPage } from './PredictionListPage';
import { PredictionDetailPage } from './PredictionDetailPage';
import { PredictionInfoPage } from './PredictionInfoPage';
import { AnalyticsPage } from './AnalyticsPage';
import { PlanListPage } from './PlanListPage';
import { PlanEditPage } from './PlanEditPage';
import { PlanDetailPage } from './PlanDetailPage';
import { PlanNodePage } from './PlanNodePage';
import { PlanLinkPickerPage } from './PlanLinkPickerPage';
import { PlanAttachPage } from './PlanAttachPage';
import { PredictionCreatePage } from './PredictionCreatePage';
import { PredictionSettlePage } from './PredictionSettlePage';
import { ReviewPage } from './ReviewPage';
import { ReviewAgentPage } from './ReviewAgentPage';
import { ChatPage } from './ChatPage';
import { WeeklySettlementPage } from './WeeklySettlementPage';
import { ReviewHistoryPage } from './ReviewHistoryPage';
import { ReviewDetailPage } from './ReviewDetailPage';
import { AnchorPage } from './AnchorPage';
import { ModelPage } from './ModelPage';
import { TensionPage } from './TensionPage';
import { CostPage } from './CostPage';
import { VowPage } from './VowPage';
import { GatePage } from './GatePage';
import { OtherPage } from './OtherPage';
import { ActPage } from './ActPage';
import { RulePage } from './RulePage';
import { LexiconPage } from './LexiconPage';
import { RunTemplatePage } from './RunTemplatePage';
import { FreeWritePage } from './FreeWritePage';
import { YearRingsPage } from './YearRingsPage';
import { QuietRoomPage } from './QuietRoomPage';
import { EncounterPage } from './EncounterPage';
import { ShapePickPage } from './ShapePickPage';
import { LetGoPage } from './LetGoPage';
import { TodayPage } from './TodayPage';
import { OnboardingPage } from './OnboardingPage';
import { RelationListPage } from './RelationListPage';
import { RelationDetailPage } from './RelationDetailPage';
import { StatusPage } from './StatusPage';
import { StatusHistoryPage } from './StatusHistoryPage';
import { StatusEditPage } from './StatusEditPage';
import { SettingsPage } from './SettingsPage';
import { IdentityEditPage } from './IdentityEditPage';
import { BackgroundApplyPage } from './BackgroundApplyPage';
import { PageBackgroundService } from '../settings/PageBackgroundService';

/** Entry page: Navigation owns the stack, the tab shell is its root content. */
@Entry
@ComponentV2
struct Index {
  @Local pathStack: NavPathStack = new NavPathStack();
  /** Selected main tab; owned here so the back press can return to the workbench. */
  @Local activeIndex: number = 0;
  /** One check per launch; returning from the guide never pushes it again. */
  private onboardingChecked: boolean = false;

  aboutToAppear(): void {
    try {
      const context = this.getUIContext().getHostContext();
      if (context !== undefined) {
        const configuration = context.resourceManager.getConfigurationSync();
        const dark = configuration.colorMode === resourceManager.ColorMode.DARK;
        applyTheme(dark);
        applyInk(context, dark);
        PageBackgroundService.recoverLegacyBackgrounds(context).catch(() => {
        });
        // The root page reads the motion switch once; every drawn animation reads this state.
        SettingsStore.open(context).then((store: SettingsStore) => {
          return store.load();
        }).then((settings) => {
          setReduceMotion(settings.reduceMotion);
        }).catch(() => {
        });
        // Startup is the first of the three places the app reads its own fatigue signal.
        FatigueService.reduceIfTriggered(context).then(() => {
          return SelfReviewService.review(context);
        }).catch(() => {
        });
      }
    } catch (error) {
    }
    setActiveTab(TabKey.TRACE);
  }

  /** Returning to the foreground refreshes the tab that is on screen. */
  onPageShow(): void {
    requestActiveTabRefresh();
  }

  /** First launch opens the three-screen guide; a seen guide never reopens by itself. */
  private checkOnboarding(): void {
    if (this.onboardingChecked) {
      return;
    }
    this.onboardingChecked = true;
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    OnboardingStore.open(context).then((store: OnboardingStore) => {
      return store.isSeen();
    }).then((seen: boolean) => {
      if (!seen) {
        this.pathStack.pushPathByName(ROUTES.ONBOARDING, null);
      }
    }).catch(() => {
      this.pathStack.pushPathByName(ROUTES.ONBOARDING, null);
    });
  }

  /**
   * Back inside a pushed page is left to the system. With an empty stack, a tab other than the
   * workbench is consumed here and returns there; on the workbench the system exits as before.
   */
  onBackPress(): boolean {
    if (this.pathStack.size() > 0) {
      return false;
    }
    if (runBackHandler()) {
      return true;
    }
    if (activeTab() !== TabKey.TRACE) {
      setActiveTab(TabKey.TRACE);
      this.activeIndex = tabIndex(TabKey.TRACE);
      return true;
    }
    return false;
  }

  @Builder
  pageMap(name: string) {
    this.pageContent(name)
  }

  @Builder
  pageContent(name: string) {
    if (name === ROUTES.NOTE_EDIT) {
      NoteEditPage()
    } else if (name === ROUTES.NOTE_LIST) {
      NoteListPage()
    } else if (name === ROUTES.NOTE_DETAIL) {
      NoteDetailPage()
    } else if (name === ROUTES.TRACE_INFO) {
      TraceInfoPage()
    } else if (name === ROUTES.PREDICTION_LIST) {
      PredictionListPage()
    } else if (name === ROUTES.PREDICTION_DETAIL) {
      PredictionDetailPage()
    } else if (name === ROUTES.PREDICTION_INFO) {
      PredictionInfoPage()
    } else if (name === ROUTES.ANALYTICS) {
      AnalyticsPage()
    } else if (name === ROUTES.PLAN) {
      PlanListPage()
    } else if (name === ROUTES.PLAN_EDIT) {
      PlanEditPage()
    } else if (name === ROUTES.PLAN_DETAIL) {
      PlanDetailPage()
    } else if (name === ROUTES.PLAN_NODE) {
      PlanNodePage()
    } else if (name === ROUTES.PLAN_LINK_PICKER) {
      PlanLinkPickerPage()
    } else if (name === ROUTES.PLAN_ATTACH) {
      PlanAttachPage()
    } else if (name === ROUTES.PREDICTION_CREATE) {
      PredictionCreatePage()
    } else if (name === ROUTES.PREDICTION_SETTLE) {
      PredictionSettlePage()
    } else if (name === ROUTES.REVIEW) {
      ReviewPage()
    } else if (name === ROUTES.REVIEW_AGENT) {
      ReviewAgentPage()
    } else if (name === ROUTES.CHAT) {
      ChatPage()
    } else if (name === ROUTES.REVIEW_WEEKLY) {
      WeeklySettlementPage()
    } else if (name === ROUTES.REVIEW_HISTORY) {
      ReviewHistoryPage()
    } else if (name === ROUTES.REVIEW_DETAIL) {
      ReviewDetailPage()
    } else if (name === ROUTES.VOW) {
      VowPage()
    } else if (name === ROUTES.GATE) {
      GatePage()
    } else if (name === ROUTES.OTHER) {
      OtherPage()
    } else if (name === ROUTES.ACT) {
      ActPage()
    } else if (name === ROUTES.RULE) {
      RulePage()
    } else if (name === ROUTES.LEXICON) {
      LexiconPage()
    } else if (name === ROUTES.RUN_TEMPLATE) {
      RunTemplatePage()
    } else if (name === ROUTES.FREE_WRITE) {
      FreeWritePage()
    } else if (name === ROUTES.YEAR_RINGS) {
      YearRingsPage()
    } else if (name === ROUTES.QUIET_ROOM) {
      QuietRoomPage()
    } else if (name === ROUTES.ENCOUNTER) {
      EncounterPage()
    } else if (name === ROUTES.SHAPE_PICK) {
      ShapePickPage()
    } else if (name === ROUTES.LET_GO) {
      LetGoPage()
    } else if (name === ROUTES.TODAY) {
      TodayPage()
    } else if (name === ROUTES.ONBOARDING) {
      OnboardingPage()
    } else if (name === ROUTES.COST) {
      CostPage()
    } else if (name === ROUTES.TENSION) {
      TensionPage()
    } else if (name === ROUTES.MODEL) {
      ModelPage()
    } else if (name === ROUTES.ANCHOR) {
      AnchorPage()
    } else if (name === ROUTES.RELATION) {
      RelationListPage()
    } else if (name === ROUTES.RELATION_DETAIL) {
      RelationDetailPage()
    } else if (name === ROUTES.STATUS) {
      StatusPage()
    } else if (name === ROUTES.STATUS_HISTORY) {
      StatusHistoryPage()
    } else if (name === ROUTES.STATUS_EDIT) {
      StatusEditPage()
    } else if (name === ROUTES.SETTINGS) {
      SettingsPage()
    } else if (name === ROUTES.MINE) {
      MinePage()
    } else if (name === ROUTES.IDENTITY_EDIT) {
      IdentityEditPage()
    } else if (name === ROUTES.BACKGROUND_APPLY) {
      BackgroundApplyPage()
    } else {
      PlaceholderPage({ title: '页面未实现', hint: name })
    }
  }

  build() {
    Stack() {
      HdsNavigation(this.pathStack) {
        WorkbenchShell({
          pathStack: this.pathStack,
          activeIndex: this.activeIndex,
          onActiveChange: (index: number) => {
            this.activeIndex = index;
          }
        })
      }
      .width('100%')
      .height('100%')
      .hideTitleBar(true)
      .mode(NavigationMode.Stack)
      .navDestination(this.pageMap)
      .onNavBarStateChange((isVisible: boolean) => {
        // Returning from a pushed page re-shows the tab shell; the active tab reloads its data.
        if (isVisible) {
          requestActiveTabRefresh();
        }
      })
      .backgroundColor(Color.Transparent)
    }
    .width('100%')
    .height('100%')
    .alignContent(Alignment.TopStart)
    .backgroundColor(Color.Transparent)
    .onAppear(() => {
      this.checkOnboarding();
    })
  }
}