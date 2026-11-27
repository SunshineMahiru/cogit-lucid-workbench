import { AppTheme, FONT_WEIGHT, LINE_HEIGHT, sheetHex } from '../theme/AppTheme';
import { showFeedback } from '../components/Feedback';
import { HdsNavigationMenuItemOptions, TextStyleMode } from '@kit.UIDesignKit';
import { ROLE_LINE_HEIGHT } from '../theme/SurfaceSpec';
import { SurfaceFace } from '../theme/Surface';
import { formatMonthDayTime } from '../analysis/time/DateTime';
import { AppDestination } from '../components/AppDestination';
import {
  NoteDetail,
  QuickNoteService,
  materialSourceText,
  securityLevelText
} from '../note';
import { ExperienceMaterial, MaterialKind } from '../model/ExperienceMaterial';
import { SecurityLevel } from '../model/SecurityLevel';
import { DELETED_NOTE_TITLE } from '../note/NoteListMapper';
import { NoteDetailParams, NoteEditParams } from '../navigation/RouteParams';
import { ROUTES } from '../navigation/Routes';
import { ScalePanel } from '../components/ScalePanel';
import { TrackService } from '../note/TrackService';
import { WHY_TRACKS_SEPARATE, WhySheet } from '../components/WhySheet';
import { ActionReasonService } from '../note/ActionReasonService';
import { ACTION_REASON_NOTICE, actionReasonGap } from '../analysis/note/ActionReason';
import { TextButton } from '../components/TextButton';
import { TrackRatio } from '../analysis/note/TrackRatio';
import { previewStore } from '../preview/PreviewStore';
import { notifyHomeRefresh } from '../app/HomeRefreshBus';
import { DELETE_UNDO_WINDOW_MS } from '../note/QuickNoteService';
import { reduceMotionOn } from '../theme/MotionState';
import { deleteMotion } from '../theme/Motion';
import { GRID_BREAKPOINTS, contentMaxWidth, splitSpansFor } from '../theme/Breakpoints';

/** Read-only view of one stored note. */
@ComponentV2
export struct NoteDetailPage {
  @Local detail: NoteDetail | null = null;
  @Local isLoading: boolean = true;
  @Local missing: boolean = false;
  @Local isDeleted: boolean = false;
  @Local isPreview: boolean = false;
  @Local ratio: TrackRatio | null = null;
  @Local whyVisible: boolean = false;
  @Local pendingUndoId: string = '';
  @Local reasonFor: string = '';
  @Local reasonDraft: string = '';
  private navStack: NavPathStack | null = null;
  private undoTimer: number = -1;
  private undoing: boolean = false;

  aboutToDisappear(): void {
    // Back navigation leaves the delete in place; only the pending pop must not fire later.
    this.cancelUndoTimer();
  }

  private async load(noteId: string): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      this.loadPreview(noteId);
      return;
    }
    try {
      const service = await QuickNoteService.open(hostContext);
      this.detail = await service.findNote(noteId);
      if (this.detail === null) {
        this.isDeleted = false;
      } else {
        this.isDeleted = await service.isDeleted(noteId);
      }
      this.missing = this.detail === null;
      const tracks = await TrackService.open(hostContext);
      this.ratio = await tracks.ratioFor(noteId);
    } catch (error) {
      this.loadPreview(noteId);
    } finally {
      this.isLoading = false;
    }
  }

  private ratioText(): string {
    if (this.ratio === null) {
      return '';
    }
    const forward = this.ratio.feltToInterpretation;
    const backward = this.ratio.interpretationToFelt;
    if (forward + backward === 0) {
      return '这条记录还没有轨间往返。';
    }
    const share = this.ratio.ratio === null ? '没有回程，比值留空' :
      `往返比 ${this.ratio.ratio.toFixed(1)}`;
    return `感受→解释 ${forward} 次，解释→感受 ${backward} 次；${share}。`;
  }

  /** Nothing to observe yet stays off the first screen. */
  private hasMoves(): boolean {
    return this.ratio !== null &&
      (this.ratio.feltToInterpretation + this.ratio.interpretationToFelt) > 0;
  }

  private loadPreview(noteId: string): void {
    this.isPreview = true;
    this.detail = previewStore.findNote(noteId);
    this.isDeleted = false;
    this.missing = this.detail === null;
    this.isLoading = false;
  }

  private confirmDelete(): void {
    if (this.isPreview || this.detail === null) {
      showFeedback(this.getUIContext(), '演示模式下不能删除速记');
      return;
    }
    this.getUIContext().showAlertDialog({
      title: '删除这条速记？',
      message: '删除后 5 秒内可撤销。',
      primaryButton: {
        value: '继续保留',
        action: () => {
        }
      },
      secondaryButton: {
        value: '删除',
        action: () => {
          this.deleteNote();
        }
      }
    });
  }

  private async deleteNote(): Promise<void> {
    if (this.detail === null) {
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      showFeedback(this.getUIContext(), '运行环境未就绪');
      return;
    }
    try {
      const service = await QuickNoteService.open(hostContext);
      await service.delete(this.detail.id);
      notifyHomeRefresh();
      this.isDeleted = true;
      this.pendingUndoId = this.detail.id;
      this.startUndoTimer(this.detail.id);
    } catch (error) {
      showFeedback(this.getUIContext(), '删除失败，请重试');
    }
  }

  private startUndoTimer(noteId: string): void {
    this.cancelUndoTimer();
    this.undoTimer = setTimeout(() => {
      this.undoTimer = -1;
      if (this.pendingUndoId === noteId) {
        this.pendingUndoId = '';
      }
      if (this.navStack !== null) {
        this.navStack.pop(true);
      }
    }, DELETE_UNDO_WINDOW_MS);
  }

  private cancelUndoTimer(): void {
    if (this.undoTimer !== -1) {
      clearTimeout(this.undoTimer);
      this.undoTimer = -1;
    }
  }

  private async undoPendingDelete(): Promise<void> {
    const noteId = this.pendingUndoId;
    if (noteId.length === 0 || this.undoing) {
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      showFeedback(this.getUIContext(), '恢复失败');
      return;
    }
    this.undoing = true;
    try {
      const service = await QuickNoteService.open(hostContext);
      const restored = await service.undoDelete(noteId);
      if (!restored) {
        showFeedback(this.getUIContext(), '恢复失败');
        return;
      }
      this.cancelUndoTimer();
      this.pendingUndoId = '';
      notifyHomeRefresh();
      showFeedback(this.getUIContext(), '已恢复');
      await this.load(noteId);
    } catch (error) {
      showFeedback(this.getUIContext(), '恢复失败');
    } finally {
      this.undoing = false;
    }
  }

  private openEdit(): void {
    if (this.detail === null || this.navStack === null || this.isDeleted) {
      return;
    }
    const params: NoteEditParams = { templateId: null, noteId: this.detail.id };
    this.navStack.pushPathByName(ROUTES.NOTE_EDIT, params, () => {
      if (this.detail !== null) {
        this.load(this.detail.id);
      }
    });
  }

  /** Revision number of the open row; an original note is v1. */
  private currentVersion(): number {
    return this.detail === null ? 1 : (this.detail.version ?? 1);
  }

  /** True when this row revises an earlier note. */
  private isRevision(): boolean {
    return this.detail !== null && (this.detail.revisionOf ?? '').length > 0;
  }

  /** Version this revision was written from. */
  private baseVersion(): number {
    const version = this.currentVersion();
    return version > 1 ? version - 1 : 1;
  }

  /** The evidence page reads the same note by id and owns the revision chain. */
  private openInfo(): void {
    if (this.detail === null || this.navStack === null) {
      return;
    }
    const params: NoteDetailParams = { noteId: this.detail.id };
    this.navStack.pushPathByName(ROUTES.TRACE_INFO, params);
  }

  /** Materials kept with the note; the four tracks are the whole first screen. */
  private noteMaterials(): ExperienceMaterial[] {
    const detail = this.detail;
    if (detail === null || detail.materials === undefined) {
      return [];
    }
    return detail.materials;
  }

  /** Materials of one track, in the order they were written. */
  private trackMaterials(kind: MaterialKind): ExperienceMaterial[] {
    return this.noteMaterials().filter((item: ExperienceMaterial): boolean => item.kind === kind);
  }

  private hasAnyTrack(): boolean {
    return this.trackMaterials('scene').length + this.trackMaterials('feeling').length +
      this.trackMaterials('body').length + this.trackMaterials('existing_action').length > 0;
  }

  /** Where the record's materials came from, as one line. */
  private sourceText(): string {
    const seen: string[] = [];
    this.noteMaterials().forEach((item: ExperienceMaterial) => {
      const label = materialSourceText(item.source);
      if (seen.indexOf(label) < 0) {
        seen.push(label);
      }
    });
    return seen.length > 0 ? seen.join(' · ') : '直接经历';
  }

  /** How long after the observation the text was written; empty when it was immediate. */
  private trackGap(material: ExperienceMaterial): string {
    const gap = material.createdAt - material.observedAt;
    if (gap < 60000) {
      return '';
    }
    const minutes = Math.round(gap / 60000);
    if (minutes < 60) {
      return `写下时距现场 ${minutes} 分钟`;
    }
    const hours = Math.round(minutes / 60);
    if (hours < 48) {
      return `写下时距现场 ${hours} 小时`;
    }
    return `写下时距现场 ${Math.round(hours / 24)} 天`;
  }

  /** Feeling breathes, fact is set tight, the other two tracks keep the body height. */
  private trackLineHeight(kind: MaterialKind): number {
    if (kind === 'feeling') {
      return ROLE_LINE_HEIGHT.feeling;
    }
    if (kind === 'scene') {
      return ROLE_LINE_HEIGHT.fact;
    }
    return LINE_HEIGHT.body;
  }

  private trackPadding(kind: MaterialKind): Padding {
    const side = kind === 'feeling' ? AppTheme.spacing.s8 : AppTheme.spacing.s10;
    return { left: side, right: side, top: AppTheme.spacing.s10, bottom: AppTheme.spacing.s10 };
  }

  private trackBorder(kind: MaterialKind): BorderOptions {
    if (kind === 'scene') {
      return { width: { bottom: 0.5 }, color: AppTheme.color.border };
    }
    return { width: 0 };
  }

  /** The action stands first; its reason follows with the gap between the two writings. */
  @Builder
  actionReason(material: ExperienceMaterial) {
    if (actionReasonGap(material).length > 0) {
      Text(actionReasonGap(material))
        .id(`note_action_gap_${material.id}`)
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textSecondary)
        .width('100%')
    }
    if ((material.reasonText ?? '').trim().length > 0) {
      Text(material.reasonText ?? '')
        .id(`note_action_reason_${material.id}`)
        .fontSize(AppTheme.font.body)
        .fontColor(AppTheme.color.textSecondary)
        .width('100%')
    } else {
      Text(ACTION_REASON_NOTICE)
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
    }
    if (this.reasonFor === material.id) {
      TextInput({ text: this.reasonDraft, placeholder: '当时为什么这么做' })
        .id('note_action_reason_input')
        .fontSize(AppTheme.font.caption)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          this.reasonDraft = value;
        })
      TextButton({
        label: '记下理由',
        buttonId: 'note_action_reason_save',
        onTap: () => {
          this.saveReason(material.id);
        }
      })
    } else {
      TextButton({
        label: (material.reasonText ?? '').trim().length > 0 ? '改这句理由' : '补一句理由',
        buttonId: `note_action_reason_open_${material.id}`,
        muted: true,
        onTap: () => {
          this.reasonFor = material.id;
          this.reasonDraft = material.reasonText ?? '';
        }
      })
    }
  }

  private async saveReason(materialId: string): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await ActionReasonService.open(hostContext);
      await service.write(materialId, this.reasonDraft);
      this.reasonFor = '';
      this.reasonDraft = '';
      if (this.detail !== null) {
        await this.load(this.detail.id);
      }
    } catch (error) {
      showFeedback(this.getUIContext(), '没有记下，请重试');
    }
  }

  @Builder
  trackBlock(kind: MaterialKind, title: string) {
    if (this.trackMaterials(kind).length > 0) {
      Column({ space: AppTheme.spacing.s6 }) {
        Text(title)
          .fontSize(AppTheme.font.caption)
          .fontWeight(FONT_WEIGHT.caption)
          .fontColor(AppTheme.color.inkQuiet)
          .width('100%')
        ForEach(this.trackMaterials(kind), (material: ExperienceMaterial) => {
          Column({ space: AppTheme.spacing.s4 }) {
            if (kind === 'scene') {
              // A fact leads with its time; the hairline closes the block without a second colour.
              Row({ space: AppTheme.spacing.s8 }) {
                Text(formatMonthDayTime(material.observedAt))
                  .id('trace.detail.fact.stamp')
                  .fontSize(AppTheme.font.caption)
                  .fontWeight(FONT_WEIGHT.caption)
                  .fontColor(AppTheme.color.inkQuiet)
                if (this.trackGap(material).length > 0) {
                  Text(this.trackGap(material))
                    .fontSize(AppTheme.font.caption)
                    .fontWeight(FONT_WEIGHT.caption)
                    .fontColor(AppTheme.color.inkQuiet)
                }
              }
              .width('100%')
            }
            if (kind === 'scene') {
              Text(material.text)
                .id('trace.detail.fact.body')
                .fontSize(AppTheme.font.body)
                .fontWeight(FONT_WEIGHT.body)
                .lineHeight(this.trackLineHeight(kind))
                .fontColor(AppTheme.color.ink)
                .width('100%')
            } else if (kind === 'feeling') {
              Text(material.text)
                .id('trace.detail.feeling')
                .fontSize(AppTheme.font.bodyStrong)
                .fontWeight(FONT_WEIGHT.bodyStrong)
                .lineHeight(this.trackLineHeight(kind))
                .fontColor(AppTheme.color.ink)
                .width('100%')
            } else if (kind === 'body') {
              Row() {
                Text(material.text)
                  .id('trace.detail.body.reading')
                  .fontSize(AppTheme.font.reading)
                  .fontWeight(FONT_WEIGHT.reading)
                  .lineHeight(LINE_HEIGHT.reading)
                  .fontColor(AppTheme.color.ink)
                  .width(200)
                  .textAlign(TextAlign.End)
              }
              .width('100%')
              .justifyContent(FlexAlign.End)
            } else {
              Text(material.text)
                .fontSize(AppTheme.font.bodyStrong)
                .fontWeight(FONT_WEIGHT.bodyStrong)
                .lineHeight(this.trackLineHeight(kind))
                .fontColor(AppTheme.color.ink)
                .width('100%')
            }
            if (kind === 'existing_action') {
              this.actionReason(material)
            }
          }
          .id(`note_track_${material.id}`)
          .width('100%')
          .padding(this.trackPadding(kind))
          .borderRadius(AppTheme.radius.md)
          .border(this.trackBorder(kind))
          .alignItems(HorizontalAlign.Start)
          if (kind === 'scene') {
            ScalePanel({ sceneId: material.id })
          }
        }, (material: ExperienceMaterial) => material.id)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }

  private editMenuItems(): Array<HdsNavigationMenuItemOptions> {
    if (this.isLoading || this.missing || this.isDeleted || this.detail === null) {
      return [];
    }
    return [
      { content: { label: '编辑', type: TextStyleMode.NORMAL, componentId: 'note_detail_menu_edit', action: () => { this.openEdit(); } } },
      { content: { label: '删除', type: TextStyleMode.NORMAL, componentId: 'note_detail_menu_delete', action: () => { this.confirmDelete(); } } }
    ];
  }

  @Builder
  noteDetailPageBody() {
    Stack({ alignContent: Alignment.Bottom }) {
      this.noteDetailBody();
      if (this.pendingUndoId.length > 0) {
        this.undoBar();
      }
    }
    .width('100%')
    .height('100%')
    .bindSheet($$this.whyVisible, this.whySheet(), {
      height: 220,
      detents: [220],
      detentSelection: 220,
      dragBar: true,
      backgroundColor: sheetHex()
    })
  }

  @Builder
  undoBar() {
    Column() {
      Row({ space: AppTheme.spacing.s8 }) {
        Text('已删除')
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.textSecondary)
        Blank()
        Text('撤销')
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.primary)
          .padding({
            left: AppTheme.spacing.s12,
            right: AppTheme.spacing.s12,
            top: AppTheme.spacing.s6,
            bottom: AppTheme.spacing.s6
          })
          .accessibilityText('撤销删除速记')
          .id('note_undo_action')
          .onClick(() => {
            this.undoPendingDelete();
          })
      }
      .id('note_undo_bar')
      .width('100%')
      .padding({
        left: AppTheme.spacing.s16,
        right: AppTheme.spacing.s12,
        top: AppTheme.spacing.s10,
        bottom: AppTheme.spacing.s10
      })
      .backgroundColor(AppTheme.color.surface)
      .borderRadius(AppTheme.radius.md)
    }
    .width('100%')
    .padding({
      left: AppTheme.spacing.s16,
      right: AppTheme.spacing.s16,
      bottom: AppTheme.spacing.s16
    })
    .alignItems(HorizontalAlign.Center)
  }

  /** The deleted face closes over the old one; the undo entry follows it. */
  private deletedTransition(): TransitionEffect {
    const motion = deleteMotion(reduceMotionOn());
    if (motion.durationMs === 0) {
      return TransitionEffect.IDENTITY;
    }
    return TransitionEffect.OPACITY
      .combine(TransitionEffect.scale({ x: 0.97, y: 0.97 }))
      .animation({ duration: motion.durationMs, curve: Curve.EaseOut });
  }

  private goBack(): void {
    if (this.navStack !== null) {
      this.navStack.pop();
    }
  }

  @Builder
  skeletonLine(width: string) {
    Row()
      .width(width)
      .height(2)
      .backgroundColor(AppTheme.color.border)
      .borderRadius(1)
  }

  @Builder
  loadingBody() {
    Column({ space: AppTheme.spacing.s16 }) {
      this.skeletonLine('60%')
      this.skeletonLine('40%')
      this.skeletonLine('72%')
    }
    .width('100%')
    .padding(AppTheme.spacing.s16)
    .alignItems(HorizontalAlign.Start)
  }

  /** One open face holds the four tracks; the line under them is the only evidence remark. */
  @Builder
  trackSummary() {
    SurfaceFace({ form: 'open', nodeId: 'trace.tracks', contentPadding: AppTheme.spacing.s12 }) {
      Column({ space: AppTheme.spacing.s10 }) {
        GridRow({
          columns: 12,
          gutter: { x: AppTheme.spacing.s12, y: AppTheme.spacing.s12 },
          breakpoints: { value: GRID_BREAKPOINTS }
        }) {
          if (this.trackMaterials('scene').length > 0) {
            GridCol({ span: splitSpansFor('tracks') }) {
              this.trackBlock('scene', '事实')
            }
          }
          if (this.trackMaterials('feeling').length > 0) {
            GridCol({ span: splitSpansFor('tracks') }) {
              this.trackBlock('feeling', '感受')
            }
          }
          if (this.trackMaterials('body').length > 0) {
            GridCol({ span: splitSpansFor('tracks') }) {
              this.trackBlock('body', '身体')
            }
          }
          if (this.trackMaterials('existing_action').length > 0) {
            GridCol({ span: splitSpansFor('tracks') }) {
              this.trackBlock('existing_action', '既有行动')
            }
          }
        }
        .width('100%')

        if (!this.hasAnyTrack()) {
          Text(this.detail !== null ? this.detail.content : '')
            .fontSize(AppTheme.font.body)
            .lineHeight(LINE_HEIGHT.body)
            .fontColor(AppTheme.color.ink)
            .width('100%')
        }

        if (this.hasMoves()) {
          Text(this.ratioText())
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.inkQuiet)
            .width('100%')
        }
        if (this.ratio !== null && this.ratio.notice.length > 0) {
          Text(this.ratio.notice)
            .id('note_track_notice')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.warning)
            .width('100%')
        }

        Row() {
          Blank()
          TextButton({
            label: '为什么',
            buttonId: 'trace.detail.why',
            muted: true,
            onTap: () => {
              this.whyVisible = true;
            }
          })
        }
        .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .accessibilityText('四轨并列保存，不互相转写')
    }
  }

  /** Source and level in one line; the evidence page carries what each of them means. */
  @Builder
  sourceRow(level: SecurityLevel) {
    Row({ space: AppTheme.spacing.s8 }) {
      Text(this.sourceText())
        .fontSize(AppTheme.font.caption)
        .fontWeight(FONT_WEIGHT.caption)
        .fontColor(AppTheme.color.inkQuiet)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
      Text(securityLevelText(level))
        .fontSize(AppTheme.font.caption)
        .fontWeight(FONT_WEIGHT.caption)
        .fontColor(AppTheme.color.inkQuiet)
      SymbolGlyph($r('sys.symbol.chevron_forward'))
        .fontSize(16)
        .fontColor([AppTheme.color.inkQuiet])
    }
    .id('trace.info.entry')
    .width('100%')
    .height(AppTheme.spacing.touch)
    .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s12 })
    .alignItems(VerticalAlign.Center)
    .onClick(() => {
      this.openInfo();
    })
  }

  @Builder
  versionRow() {
    Row({ space: AppTheme.spacing.s8 }) {
      Text(`v${this.currentVersion()}`)
        .fontSize(AppTheme.font.caption)
        .fontWeight(FONT_WEIGHT.caption)
        .fontColor(AppTheme.color.inkQuiet)
      if (this.isRevision()) {
        Text(`基于 v${this.baseVersion()}`)
          .fontSize(AppTheme.font.caption)
          .fontWeight(FONT_WEIGHT.caption)
          .fontColor(AppTheme.color.inkQuiet)
      }
      Blank()
      TextButton({
        label: '编辑',
        buttonId: 'note_detail_version_edit',
        muted: true,
        onTap: () => {
          this.openEdit();
        }
      })
    }
    .width('100%')
    .height(AppTheme.spacing.touch)
    .padding({ left: AppTheme.spacing.s16, right: AppTheme.spacing.s8 })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  whySheet() {
    Column() {
      WhySheet({ body: WHY_TRACKS_SEPARATE })
    }
    .width('100%')
    .backgroundColor(sheetHex())
    .borderRadius({ topLeft: AppTheme.radius.sheet, topRight: AppTheme.radius.sheet })
  }

  build() {
    AppDestination({
      route: ROUTES.NOTE_DETAIL,
      title: '痕迹',
      content: () => {
        this.noteDetailPageBody();
      },
      menuItems: this.editMenuItems(),
      onDestinationReady: (context: NavDestinationContext) => {
        this.navStack = context.pathStack;
        if (context.pathInfo.param === undefined) {
          this.isLoading = false;
          this.missing = true;
          return;
        }
        const params = context.pathInfo.param as NoteDetailParams;
        this.load(params.noteId);
      }
    })
  }

  @Builder
  noteDetailBody() {
    if (this.isLoading) {
      this.loadingBody()
    } else if (this.missing || this.detail === null) {
      Column() {
        Row({ space: AppTheme.spacing.s8 }) {
          Text('这条记录不存在。')
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.ink)
            .layoutWeight(1)
          TextButton({
            label: '返回',
            buttonId: 'note_detail_back',
            muted: true,
            onTap: () => {
              this.goBack();
            }
          })
        }
        .width('100%')
        .padding(AppTheme.spacing.s16)
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .backgroundColor(Color.Transparent)
    } else if (this.isDeleted) {
      Column({ space: AppTheme.spacing.s12 }) {
        Text(DELETED_NOTE_TITLE)
          .fontSize(AppTheme.font.headline)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppTheme.color.text)
          .width('100%')
        Text(this.detail.timeLabel)
          .fontSize(AppTheme.font.body)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
      .width('100%')
      .height('100%')
      .padding(AppTheme.spacing.s20)
      .alignItems(HorizontalAlign.Start)
      .backgroundColor(Color.Transparent)
      .transition(this.deletedTransition())
    } else {
      Scroll() {
        Column({ space: AppTheme.spacing.s12 }) {
          this.trackSummary()
          SurfaceFace({ form: 'open', contentPadding: 0 }) {
            this.sourceRow(this.detail.level)
          }
          SurfaceFace({ form: 'open', contentPadding: 0 }) {
            this.versionRow()
          }
        }
        .id('trace.detail')
        .width('100%')
        .constraintSize({ maxWidth: contentMaxWidth() })
        .padding({
          left: AppTheme.spacing.s16,
          right: AppTheme.spacing.s16,
          top: AppTheme.spacing.s12,
          bottom: AppTheme.spacing.s24
        })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
      .backgroundColor(Color.Transparent)
    }
  }
}
