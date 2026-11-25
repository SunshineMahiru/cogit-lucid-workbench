import { AppTheme, FONT_WEIGHT, LINE_HEIGHT } from '../theme/AppTheme';
import { showFeedback } from '../components/Feedback';
import { HdsNavigationMenuItemOptions, TextStyleMode } from '@kit.UIDesignKit';
import { ROLE_LINE_HEIGHT, roleLineHeight, surfaceStyle } from '../theme/SurfaceSpec';
import { formatMonthDayTime } from '../analysis/time/DateTime';
import { AppDestination } from '../components/AppDestination';
import {
  NoteDetail,
  NoteListItem,
  QuickNoteService,
  materialFormText,
  materialSourceText,
  securityLevelText
} from '../note';
import { ExperienceMaterial, MaterialKind } from '../model/ExperienceMaterial';
import { DELETED_NOTE_TITLE } from '../note/NoteListMapper';
import { ChatEntryParams, NoteDetailParams, NoteEditParams, PlanAttachParams } from '../navigation/RouteParams';
import { PlanLinkModule } from '../model/PlanLinkModule';
import { ROUTES } from '../navigation/Routes';
import { NoteEmptyState } from '../components/NoteEmptyState';
import { ScalePanel } from '../components/ScalePanel';
import { formSupportsText } from '../analysis/evidence/FormEvidence';
import { TrackService } from '../note/TrackService';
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
  @Local revisions: NoteListItem[] = [];
  @Local showRevisions: boolean = false;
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
      this.showRevisions = false;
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

  private openAttach(): void {
    if (this.detail === null || this.navStack === null) {
      return;
    }
    const params: PlanAttachParams = {
      module: PlanLinkModule.NOTE,
      targetId: this.detail.id,
      label: this.detail.title
    };
    this.navStack.pushPathByName(ROUTES.PLAN_ATTACH, params);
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

  /** Carries this note into a conversation; the note body is the only context item. */
  private openChat(): void {
    if (this.detail === null || this.navStack === null) {
      return;
    }
    const params: ChatEntryParams = { kind: 'note', id: this.detail.id };
    this.navStack.pushPathByName(ROUTES.CHAT, params);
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

  /** Loads the chain once, then toggles the read-only history list. */
  private async toggleRevisions(): Promise<void> {
    if (this.showRevisions) {
      this.showRevisions = false;
      return;
    }
    const detail = this.detail;
    if (detail === null || this.isPreview) {
      return;
    }
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await QuickNoteService.open(hostContext);
      this.revisions = await service.listRevisions(detail.id);
      this.showRevisions = true;
    } catch (error) {
      showFeedback(this.getUIContext(), '历史版本加载失败');
    }
  }

  private openRevision(noteId: string): void {
    if (this.navStack === null || this.detail === null || noteId === this.detail.id) {
      return;
    }
    const params: NoteDetailParams = { noteId: noteId };
    this.navStack.pushPathByName(ROUTES.NOTE_DETAIL, params);
  }

  /** Materials kept with the note; a copy of the body is shown as its kind only. */
  private noteMaterials(): ExperienceMaterial[] {
    const detail = this.detail;
    if (detail === null || detail.materials === undefined) {
      return [];
    }
    return detail.materials;
  }

  /** Materials of one track, in the order they were written. */
  private trackMaterials(kind: MaterialKind): ExperienceMaterial[] {
    return this.noteMaterials().filter((item: ExperienceMaterial): boolean =>
      item.kind === kind && !this.isBodyEcho(item));
  }

  private trackMeta(material: ExperienceMaterial): string {
    return `${materialSourceText(material.source)} · ${materialFormText(material.form)} · ` +
      `${securityLevelText(material.level)}`;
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
    const wide = kind === 'feeling' ? AppTheme.spacing.s16 : AppTheme.spacing.s10;
    return { left: wide, right: wide, top: wide, bottom: wide };
  }

  private trackBackground(kind: MaterialKind): ResourceColor {
    if (kind === 'feeling' || kind === 'scene') {
      return Color.Transparent;
    }
    return AppTheme.color.surfaceTint;
  }

  private trackBorder(kind: MaterialKind): BorderOptions {
    if (kind === 'scene') {
      return { width: 0.5, color: AppTheme.color.border };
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
              // A fact leads with its time and says that it is a fact; the hairline alone carries no meaning.
              Row({ space: AppTheme.spacing.s8 }) {
                Text(formatMonthDayTime(material.observedAt))
                  .id('trace.detail.fact.stamp')
                  .fontSize(AppTheme.font.caption)
                  .fontWeight(FONT_WEIGHT.caption)
                  .fontColor(AppTheme.color.inkQuiet)
                Text('事实')
                  .id('trace.detail.fact.label')
                  .fontSize(AppTheme.font.caption)
                  .fontWeight(FONT_WEIGHT.caption)
                  .fontColor(AppTheme.color.inkQuiet)
              }
              .width('100%')
            }
            Text(this.trackMeta(material))
              .fontSize(AppTheme.font.caption)
              .fontWeight(FONT_WEIGHT.caption)
              .fontColor(AppTheme.color.inkQuiet)
              .width('100%')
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
            } else {
              Text(material.text)
                .fontSize(AppTheme.font.bodyStrong)
                .fontWeight(FONT_WEIGHT.bodyStrong)
                .lineHeight(this.trackLineHeight(kind))
                .fontColor(AppTheme.color.ink)
                .width('100%')
            }
            Text(`它能支持什么：${formSupportsText(material.form)}`)
              .fontSize(AppTheme.font.caption)
              .fontWeight(FONT_WEIGHT.caption)
              .fontColor(AppTheme.color.inkQuiet)
              .width('100%')
            if (this.trackGap(material).length > 0) {
              Text(this.trackGap(material))
                .fontSize(AppTheme.font.caption)
                .fontWeight(FONT_WEIGHT.caption)
                .fontColor(AppTheme.color.inkQuiet)
                .width('100%')
            }
            if (kind === 'existing_action') {
              this.actionReason(material)
            }
          }
          .id(`note_track_${material.id}`)
          .width('100%')
          .padding(this.trackPadding(kind))
          .backgroundColor(this.trackBackground(kind))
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

  /** True when this material only repeats the body, so the card text would be duplication. */
  private isBodyEcho(material: ExperienceMaterial): boolean {
    const detail = this.detail;
    if (detail === null) {
      return false;
    }
    const body = detail.content.trim();
    return body.length > 0 && material.text.trim() === body;
  }

  private editMenuItems(): Array<HdsNavigationMenuItemOptions> {
    if (this.isLoading || this.missing || this.isDeleted || this.detail === null) {
      return [];
    }
    return [
      { content: { label: '编辑', type: TextStyleMode.NORMAL, componentId: 'note_detail_menu_edit', action: () => { this.openEdit(); } } },
      { content: { label: '计划', type: TextStyleMode.NORMAL, componentId: 'note_detail_menu_plan', action: () => { this.openAttach(); } } },
      { content: { label: '对话', type: TextStyleMode.NORMAL, componentId: 'note.detail.chat', action: () => { this.openChat(); } } },
      { content: { label: '删除', type: TextStyleMode.NORMAL, componentId: 'note_detail_menu_delete', action: () => { this.confirmDelete(); } } }
    ];
  }

  @Builder
  deleteMenu() {
    Text('删除')
      .fontSize(AppTheme.font.subtitle)
      .fontColor(AppTheme.color.danger)
      .padding({ left: AppTheme.spacing.s12, right: AppTheme.spacing.s16 })
      .onClick(() => {
        this.confirmDelete();
      })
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

  build() {
    AppDestination({
      route: 'note_detail',
      title: '速记详情',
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
        Column() {
          LoadingProgress()
            .width(32)
            .height(32)
            .color(AppTheme.color.primary)
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor(Color.Transparent)
      } else if (this.missing || this.detail === null) {
        Column() {
          NoteEmptyState({
            title: '记录不存在',
            hint: '可能已经被删除',
            actionLabel: '返回',
            onAction: () => {
              if (this.navStack !== null) {
                this.navStack.pop();
              }
            }
          })
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor(Color.Transparent)
      } else if (this.isDeleted) {
        Column({ space: 12 }) {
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
          Column({ space: 12 }) {
            Row({ space: 8 }) {
              Text(this.detail.type)
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.primary)
                .padding({ left: AppTheme.spacing.s6, right: AppTheme.spacing.s6, top: AppTheme.spacing.s2, bottom: AppTheme.spacing.s2 })
                .backgroundColor(AppTheme.color.tint)
                .borderRadius(AppTheme.radius.sm)
              Text(this.detail.timeLabel)
                .fontSize(AppTheme.font.body)
                .fontColor(AppTheme.color.textMuted)
              Blank()
              Text(securityLevelText(this.detail.level))
                .fontSize(AppTheme.font.body)
                .fontColor(AppTheme.color.textSecondary)
            }
            .width('100%')

            Row({ space: 8 }) {
              Text(this.detail.title)
                .fontSize(AppTheme.font.headline)
                .fontWeight(FontWeight.Bold)
                .fontColor(AppTheme.color.text)
                .layoutWeight(1)
              if (this.currentVersion() > 1) {
                Text(`v${this.currentVersion()}`)
                  .fontSize(AppTheme.font.caption)
                  .fontColor(AppTheme.color.primaryDeep)
                  .padding({ left: AppTheme.spacing.s6, right: AppTheme.spacing.s6, top: AppTheme.spacing.s2, bottom: AppTheme.spacing.s2 })
                  .backgroundColor(AppTheme.color.tint)
                  .borderRadius(AppTheme.radius.sm)
              }
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            if (this.isRevision()) {
              Text(`本版基于 v${this.baseVersion()} 修订`)
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.textMuted)
                .width('100%')
            }

            if (this.detail.tags.length > 0) {
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(this.detail.tags, (tag: string) => {
                  Text(tag)
                    .fontSize(AppTheme.font.body)
                    .fontColor(AppTheme.color.primaryDeep)
                    .padding({ left: AppTheme.spacing.s8, right: AppTheme.spacing.s8, top: AppTheme.spacing.s4, bottom: AppTheme.spacing.s4 })
                    .backgroundColor(AppTheme.color.tint)
                    .borderRadius(AppTheme.radius.md)
                    .margin({ right: AppTheme.spacing.s6, bottom: AppTheme.spacing.s6 })
                }, (tag: string) => tag)
              }
              .width('100%')
            }

            Text(this.detail.content)
              .fontSize(AppTheme.font.subtitle)
              .lineHeight(roleLineHeight('body'))
              .fontColor(AppTheme.color.text)
              .width('100%')

            if (!this.isPreview && (this.isRevision() || this.currentVersion() > 1)) {
              Column({ space: 6 }) {
                Text(this.showRevisions ? '收起历史版本' : '历史版本')
                  .fontSize(AppTheme.font.bodyStrong)
                  .fontColor(AppTheme.color.primaryDeep)
                  .padding({ top: AppTheme.spacing.s4, bottom: AppTheme.spacing.s4 })
                  .id('note_revision_toggle')
                  .onClick(() => {
                    this.toggleRevisions();
                  })
                if (this.showRevisions) {
                  ForEach(this.revisions, (item: NoteListItem) => {
                    Column({ space: 2 }) {
                      Text(`v${item.version ?? 1} · ${item.timeLabel}`)
                        .fontSize(AppTheme.font.caption)
                        .fontColor(AppTheme.color.textMuted)
                        .width('100%')
                      Text(item.summary)
                        .fontSize(AppTheme.font.body)
                        .fontColor(AppTheme.color.text)
                        .maxLines(2)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .width('100%')
                    }
                    .width('100%')
                    .padding(AppTheme.spacing.s10)
                    .backgroundColor(AppTheme.color.surfaceTint)
                    .borderRadius(AppTheme.radius.md)
                    .alignItems(HorizontalAlign.Start)
                    .id(`note_revision_${item.id}`)
                    .onClick(() => {
                      this.openRevision(item.id);
                    })
                  }, (item: NoteListItem) => `${item.id}_${item.version ?? 1}`)
                }
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            if (this.noteMaterials().length > 0) {
              Column({ space: AppTheme.spacing.s10 }) {
                Text('四轨并列保存，不互相转写')
                  .fontSize(AppTheme.font.bodyStrong)
                  .fontColor(AppTheme.color.textSecondary)
                  .width('100%')
                if (this.ratio !== null) {
                  Text(this.ratioText())
                    .fontSize(AppTheme.font.caption)
                    .fontColor(AppTheme.color.textMuted)
                    .width('100%')
                  if (this.ratio.notice.length > 0) {
                    Text(this.ratio.notice)
                      .id('note_track_notice')
                      .fontSize(AppTheme.font.caption)
                      .fontColor(AppTheme.color.warning)
                      .width('100%')
                  }
                  ForEach(this.ratio.cannotSay, (line: string) => {
                    Text(`· ${line}`)
                      .fontSize(AppTheme.font.caption)
                      .fontColor(AppTheme.color.textMuted)
                      .width('100%')
                  }, (line: string) => line)
                }
                GridRow({
                  columns: 12,
                  gutter: { x: AppTheme.spacing.s12, y: AppTheme.spacing.s12 },
                  breakpoints: { value: GRID_BREAKPOINTS }
                }) {
                  GridCol({ span: splitSpansFor('tracks') }) {
                    this.trackBlock('scene', '事实')
                  }
                  GridCol({ span: splitSpansFor('tracks') }) {
                    this.trackBlock('feeling', '感受')
                  }
                  GridCol({ span: splitSpansFor('tracks') }) {
                    this.trackBlock('body', '身体')
                  }
                  GridCol({ span: splitSpansFor('tracks') }) {
                    this.trackBlock('existing_action', '我当时已经做了什么')
                  }
                }
                .width('100%')
                this.trackBlock('interpretation', '解释')
                this.trackBlock('unclassified', '未分类')
              }
              .width('100%')
              .margin({ top: AppTheme.spacing.s12 })
              .alignItems(HorizontalAlign.Start)
            }
          }
          // The whole record is one open face: meta, title, body, revisions and the four tracks.
          .id('trace.detail')
          .width('100%')
          .constraintSize({ maxWidth: contentMaxWidth() })
          .padding(AppTheme.spacing.s12)
          .backgroundColor(AppTheme.color.surface)
          .borderRadius(surfaceStyle('open').radius)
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
