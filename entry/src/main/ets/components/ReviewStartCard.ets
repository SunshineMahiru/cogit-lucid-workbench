import { OfficialTokens } from '../theme/OfficialTokens';
import { OfficialPrimaryButton } from './OfficialButtons';
import { RUN_ENTRIES, RunEntry, runEntryLabel } from '../model/RunTemplate';
import {
  StartCandidate,
  StartCandidates,
  actCandidates,
  candidateAt,
  claimCandidates,
  emptyStartCandidates,
  sceneCandidates
} from '../model/StartCandidates';
import { ReviewService } from '../review';
import { ExperienceMaterial } from '../model/ExperienceMaterial';
import { PlanService } from '../plan';
import { PlanItem } from '../model/PlanItem';
import { PredictionService, PredictionListItem, todayDateString } from '../prediction';
import { PredictionStatus } from '../model/PredictionStatus';

const SCENE_LIMIT = 8;

/**
 * The single card that starts a run: the current opening, the three equal openings and the one
 * primary action. Candidates belong to their opening and are read with the existing services;
 * tapping the tip swaps them, and a failed read keeps all three openings usable.
 */
@ComponentV2
export struct ReviewStartCard {
  /** Bumped by the host after a tab refresh; re-reads the three candidate sources. */
  @Param refreshToken: number = 0;
  @Event onStart: () => void = () => {
  };
  @Local candidates: StartCandidates = emptyStartCandidates();
  @Local loading: boolean = true;
  @Local failed: boolean = false;
  @Local turn: number = 0;

  aboutToAppear(): void {
    this.load();
  }

  @Monitor('refreshToken')
  onRefreshToken(): void {
    this.load();
  }

  private async load(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      this.loading = false;
      this.failed = true;
      return;
    }
    this.loading = true;
    this.failed = false;
    try {
      const materials: ExperienceMaterial[] = await (await ReviewService.open(context))
        .recentMaterials(50);
      const planService = await PlanService.open(context);
      let planTitle: string = '';
      let planItems: PlanItem[] = [];
      const plan = await planService.primaryPlan();
      if (plan !== null) {
        planTitle = plan.title;
        const node = await planService.currentNode(plan.id);
        if (node !== null) {
          planItems = await planService.listItems(node.id);
        }
      }
      const pending: PredictionListItem[] = await (await PredictionService.open(context))
        .list(PredictionStatus.PENDING);
      this.candidates = {
        scene: sceneCandidates(materials, SCENE_LIMIT),
        act: actCandidates(planItems, planTitle),
        claim: claimCandidates(pending, todayDateString())
      };
      this.turn = 0;
    } catch (error) {
      this.candidates = emptyStartCandidates();
      this.failed = true;
    } finally {
      this.loading = false;
    }
  }

  private listFor(entry: RunEntry): StartCandidate[] {
    if (entry === 'act') {
      return this.candidates.act;
    }
    if (entry === 'claim') {
      return this.candidates.claim;
    }
    return this.candidates.scene;
  }

  private current(entry: RunEntry): StartCandidate | null {
    return candidateAt(this.listFor(entry), this.turn);
  }

  /** The three openings keep the words of the design sheet. */
  private hint(entry: RunEntry): string {
    if (entry === 'act') {
      return '先写下准备做的决定';
    }
    if (entry === 'claim') {
      return '从一条到期判断开始';
    }
    return '从一段现场往回看';
  }

  private candidateMeta(entry: RunEntry): string {
    const candidate = this.current(entry);
    if (candidate === null) {
      return '';
    }
    return candidate.dateNote.length > 0 ? `${candidate.source} · ${candidate.dateNote}` : candidate.source;
  }

  /** A failed read retries; a ready list shows the next candidate. */
  private swap(): void {
    if (this.loading) {
      return;
    }
    if (this.failed) {
      this.load();
      return;
    }
    this.turn += 1;
  }

  private tipLabel(): string {
    return this.failed ? '材料没有读出来 · 点此重试' : '三种起手都可以换材料';
  }

  @Builder
  startRow(entry: RunEntry, divider: boolean) {
    Column() {
      if (divider) {
        Divider()
          .strokeWidth(OfficialTokens.metric.hairlineVp)
          .color(OfficialTokens.color.divider)
      }
      Column() {
        Row({ space: OfficialTokens.metric.gapVp }) {
          Text(runEntryLabel(entry))
            .fontSize(OfficialTokens.font.subtitleL)
            .fontWeight(FontWeight.Medium)
            .lineHeight(OfficialTokens.metric.lineSubtitle)
            .fontColor(OfficialTokens.color.textPrimary)
            .layoutWeight(1)
          if (this.loading) {
            Row()
              .width(OfficialTokens.metric.timeColumnVp)
              .height(OfficialTokens.size.gapM)
              .backgroundColor(OfficialTokens.color.skeleton)
              .borderRadius(OfficialTokens.radius.small)
          } else if (!this.failed && this.current(entry) !== null) {
            Text(this.candidateMeta(entry))
              .fontSize(OfficialTokens.font.bodyS)
              .lineHeight(OfficialTokens.metric.lineNote)
              .fontColor(OfficialTokens.color.textTertiary)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        Text(this.hint(entry))
          .fontSize(OfficialTokens.font.bodyM)
          .lineHeight(OfficialTokens.metric.lineBody)
          .fontColor(OfficialTokens.color.textSecondary)
          .width('100%')
      }
      .width('100%')
      .padding({ top: OfficialTokens.size.gapS, bottom: OfficialTokens.size.gapS })
      .alignItems(HorizontalAlign.Start)
    }
    .id(`run.start.${entry}`)
    .width('100%')
    .accessibilityText(`${runEntryLabel(entry)}，${this.hint(entry)}`)
    .clickEffect({ level: ClickEffectLevel.LIGHT })
    .onClick(() => {
      this.onStart();
    })
  }

  build() {
    Column({ space: OfficialTokens.metric.gapVp }) {
      Column({ space: OfficialTokens.metric.gapVp }) {
        Column({ space: OfficialTokens.metric.gapVp }) {
        Stack({ alignContent: Alignment.Center }) {
          Row()
            .width('100%')
            .height('100%')
            .backgroundColor(OfficialTokens.color.brand)
            .opacity(0.12)
            .borderRadius(OfficialTokens.radius.small)
          Text('现在')
            .fontSize(OfficialTokens.font.bodyS)
            .fontWeight(FontWeight.Medium)
            .lineHeight(OfficialTokens.metric.lineNote)
            .fontColor(OfficialTokens.color.brand)
        }
        .height(24)
        .width(56)

          Text('从一段现场开始')
            .id('review.home.title')
            .fontSize(OfficialTokens.font.titleM)
            .fontWeight(FontWeight.Bold)
            .lineHeight(OfficialTokens.metric.lineTitle)
            .fontColor(OfficialTokens.color.textPrimary)
            .width('100%')
            .margin({ top: OfficialTokens.size.gapS })

          Text('选择起手，应用会带上相关材料。')
            .fontSize(OfficialTokens.font.bodyM)
            .lineHeight(OfficialTokens.metric.lineBody)
            .fontColor(OfficialTokens.color.textSecondary)
            .width('100%')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        Column() {
          ForEach(RUN_ENTRIES, (entry: RunEntry, index: number) => {
            this.startRow(entry, index > 0)
          }, (entry: RunEntry) => entry)
        }
        .width('100%')

        OfficialPrimaryButton({
          label: '开始省察',
          buttonId: 'review.home.start',
          fill: true,
          onTap: () => {
            this.onStart();
          }
        })
          .width('100%')
          .margin({ top: OfficialTokens.metric.gapVp })
      }
      .width('100%')
      .padding({
        left: OfficialTokens.size.gapL,
        right: OfficialTokens.size.gapL,
        top: OfficialTokens.size.gapL,
        bottom: OfficialTokens.size.gapS
      })
      .backgroundColor(OfficialTokens.color.listCard)
      .borderRadius(OfficialTokens.radius.card)

      Text(this.tipLabel())
        .id('run.start.change')
        .fontSize(OfficialTokens.font.bodyS)
        .lineHeight(OfficialTokens.metric.lineNote)
        .fontColor(OfficialTokens.color.textTertiary)
        .width('100%')
        .height(OfficialTokens.metric.captureActionVp)
        .textAlign(TextAlign.Center)
        .accessibilityText(this.tipLabel())
        .clickEffect({ level: ClickEffectLevel.LIGHT })
        .onClick(() => {
          this.swap();
        })
    }
    .width('100%')
  }
}
