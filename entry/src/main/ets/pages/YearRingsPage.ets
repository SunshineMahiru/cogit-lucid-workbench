import { AppTheme } from '../theme/AppTheme';
import { AppDestination } from '../components/AppDestination';
import { SectionCard } from '../components/SectionCard';
import { TextButton } from '../components/TextButton';
import { YearRingsChart } from '../components/charts/YearRingsChart';
import { DbHelper } from '../db/DbHelper';
import { ExperienceMaterialDao } from '../db/dao/ExperienceMaterialDao';
import { Ring, RINGS_CANNOT_SAY, YearRings, buildRings, materialsInWeek, ringsNotice } from '../analysis/note/Rings';
import { ExperienceMaterial } from '../model/ExperienceMaterial';
import { NoteDetailParams } from '../navigation/RouteParams';
import { ROUTES } from '../navigation/Routes';

/** The shape a year of traces grew into; nothing here rates it. */
@ComponentV2
export struct YearRingsPage {
  @Local data: YearRings | null = null;
  @Local year: number = new Date().getFullYear();
  @Local picked: Ring | null = null;
  @Local weekRows: ExperienceMaterial[] = [];
  @Local isLoading: boolean = true;
  private yearMaterials: ExperienceMaterial[] = [];
  private navStack: NavPathStack | null = null;

  aboutToAppear(): void {
    this.load();
  }

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.data = buildRings([], this.year);
      this.isLoading = false;
      return;
    }
    try {
      const store = await DbHelper.init(hostContext);
      const materials = await new ExperienceMaterialDao(store).queryYear(this.year);
      this.yearMaterials = materials;
      this.data = buildRings(materials, this.year);
    } catch (error) {
      this.data = buildRings([], this.year);
    } finally {
      this.isLoading = false;
    }
  }

  private async shiftYear(delta: number): Promise<void> {
    this.year += delta;
    this.picked = null;
    this.isLoading = true;
    await this.load();
  }

  private pickedText(): string {
    if (this.picked === null) {
      return '点任一圈看那一周。';
    }
    if (this.picked.count === 0) {
      return `${this.picked.weekStart} 那一周没有记录，它仍然在圈上。`;
    }
    return `${this.picked.weekStart} 那一周 ${this.picked.count} 条：现场 ${this.picked.sceneCount}、感受 ${this.picked.feltCount}。`;
  }

  private summaryText(): string {
    if (this.data === null) {
      return '';
    }
    return `${this.year} 年共 ${this.data.total} 条痕迹，分布在 ${this.data.rings.length} 圈上。`;
  }

  @Builder
  body() {
    Scroll() {
      Column({ space: AppTheme.spacing.s12 }) {
        SectionCard() {
          Column({ space: AppTheme.spacing.s8 }) {
            Text('年轮')
              .fontSize(AppTheme.font.bodyStrong)
              .fontColor(AppTheme.color.text)
              .width('100%')
            Text('中心是年初，最外是当下。圈宽由那一周写了多少长成，纹理由现场与感受的比例决定。')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
            Row({ space: AppTheme.spacing.s8 }) {
              TextButton({
                label: '上一年',
                buttonId: 'rings_prev_year',
                muted: true,
                onTap: () => {
                  this.shiftYear(-1);
                }
              })
              Text(`${this.year}`)
                .fontSize(AppTheme.font.bodyStrong)
                .fontColor(AppTheme.color.text)
              TextButton({
                label: '下一年',
                buttonId: 'rings_next_year',
                muted: true,
                onTap: () => {
                  this.shiftYear(1);
                }
              })
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
            if (this.isLoading) {
              LoadingProgress().width(28).height(28).color(AppTheme.color.primary)
            } else {
              YearRingsChart({
                data: this.data,
                idPrefix: 'rings_canvas',
                onPick: (ring: Ring) => {
                  this.picked = ring;
                  this.weekRows = materialsInWeek(this.yearMaterials, this.year, ring.week);
                }
              })
            }
            Text(this.summaryText())
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textSecondary)
              .width('100%')
            Text(this.pickedText())
              .id('rings_picked')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textSecondary)
              .width('100%')
            ForEach(this.weekRows, (item: ExperienceMaterial) => {
              Column({ space: AppTheme.spacing.s2 }) {
                Text(item.text)
                  .fontSize(AppTheme.font.body)
                  .fontColor(AppTheme.color.text)
                  .width('100%')
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .id(`rings_week_${item.id}`)
              .width('100%')
              .constraintSize({ minHeight: AppTheme.spacing.touch })
              .padding(AppTheme.spacing.s8)
              .backgroundColor(AppTheme.color.surfaceAlt)
              .borderRadius(AppTheme.radius.sm)
              .alignItems(HorizontalAlign.Start)
              .onClick(() => {
                if (this.navStack !== null) {
                  const params: NoteDetailParams = { noteId: item.eventId };
                  this.navStack.pushPathByName(ROUTES.NOTE_DETAIL, params);
                }
              })
            }, (item: ExperienceMaterial) => item.id)
            if (this.data !== null && ringsNotice(this.data).length > 0) {
              Text(ringsNotice(this.data))
                .id('rings_notice')
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.textMuted)
                .width('100%')
            }
            ForEach(RINGS_CANNOT_SAY, (line: string) => {
              Text(`· ${line}`)
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.textMuted)
                .width('100%')
            }, (line: string) => line)
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
      }
      .width('100%')
      .padding(AppTheme.spacing.page)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
    .backgroundColor(Color.Transparent)
  }

  build() {
    AppDestination({
      route: 'year_rings',
      title: '年轮',
      content: () => {
        this.body();
      },
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
      }
    })
  }
}