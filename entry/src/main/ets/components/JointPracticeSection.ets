import { AppTheme } from '../theme/AppTheme';
import { showFeedback } from './Feedback';
import { SectionCard } from './SectionCard';
import { ChoiceChip } from './ChoiceChip';
import { TextButton } from './TextButton';
import { OtherService } from '../other/OtherService';
import { notifyOtherRecords } from '../other/OtherRecordSignal';
import {
  OtherRequestKind,
  OtherSectionKind,
  OtherSectionRequestListener,
  listenOtherSectionRequests,
  publishOtherSection,
  stopListeningOtherSectionRequests
} from '../other/OtherSectionFeed';
import { JointPractice, MODE_SOURCES, ModeSource, modeSourceLabel } from '../model/JointPractice';
import { JOINT_CANNOT_SAY, otherInputUnknown } from '../analysis/other/JointPractice';

/** Doing something together, with the participation mode taken from the other side. */
@ComponentV2
export struct JointPracticeSection {
  @Require @Param otherId: string;
  @Local practices: JointPractice[] = [];
  @Local selected: JointPractice | null = null;
  @Local task: string = '';
  @Local notice: string = '';
  private requestListener: OtherSectionRequestListener =
    (kind: OtherRequestKind, section: OtherSectionKind, otherId: string, targetId: string): void => {
      if (otherId !== this.otherId) {
        return;
      }
      if (kind === 'load') {
        if (section === 'joint') {
          this.load();
        }
      } else if (section === 'joint' && targetId.length > 0) {
        const item = this.practices.find((row: JointPractice): boolean => row.id === targetId);
        if (item !== undefined) {
          this.selected = item;
          this.notice = '';
        }
      }
    };

  aboutToAppear(): void {
    listenOtherSectionRequests(this.requestListener);
    this.load();
  }

  aboutToDisappear(): void {
    stopListeningOtherSectionRequests(this.requestListener);
  }

  @Monitor('otherId')
  onOtherChange(): void {
    this.selected = null;
    this.task = '';
    this.notice = '';
    this.load();
  }

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.otherId.length === 0) {
      this.practices = [];
      publishOtherSection('joint', this.otherId, [], [], this.practices, false);
      return;
    }
    try {
      const service = await OtherService.open(hostContext);
      this.practices = await service.joints(this.otherId);
      publishOtherSection('joint', this.otherId, [], [], this.practices, false);
    } catch (error) {
      publishOtherSection('joint', this.otherId, [], [], [], true);
    }
  }

  private async start(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.task.trim().length === 0) {
      this.notice = '先写下一起做什么。';
      return;
    }
    try {
      const service = await OtherService.open(hostContext);
      const practice = await service.startJoint(this.otherId, this.task);
      this.task = '';
      this.notice = '';
      await this.load();
      this.selected = practice;
      notifyOtherRecords(this.otherId);
    } catch (error) {
      showFeedback(this.getUIContext(), '建立共同实践失败');
    }
  }

  private async save(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.selected === null) {
      return;
    }
    try {
      const service = await OtherService.open(hostContext);
      const verdict = await service.saveJoint(this.selected);
      this.notice = verdict.accepted ? '已保存。' : verdict.reason;
      if (verdict.accepted) {
        await this.load();
      }
    } catch (error) {
      showFeedback(this.getUIContext(), '保存失败');
    }
  }

  @Builder
  editor() {
    if (this.selected !== null) {
      TextInput({ text: this.selected.participationMode, placeholder: '对方可接受的参与方式' })
        .id('joint_mode')
        .fontSize(AppTheme.font.caption)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.participationMode = value;
          }
        })
      Text('这个方式从哪来')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(MODE_SOURCES, (value: ModeSource) => {
          ChoiceChip({
            label: modeSourceLabel(value),
            chipId: `joint_mode_source_${value}`,
            selected: this.selected?.modeSource === value,
            onTap: () => {
              if (this.selected !== null) {
                this.selected.modeSource = value;
                this.notice = '';
              }
            }
          })
        }, (value: ModeSource) => `${value}_${this.selected?.modeSource === value ? 1 : 0}`)
      }
      .width('100%')
      Text('不能由我推断对方愿意怎样参与。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
      TextInput({ text: this.selected.myInput, placeholder: '我投入了什么' })
        .id('joint_my_input')
        .fontSize(AppTheme.font.caption)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.myInput = value;
          }
        })
      TextInput({ text: this.selected.otherInput, placeholder: '对方投入了什么（可留空）' })
        .id('joint_other_input')
        .fontSize(AppTheme.font.caption)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.otherInput = value;
          }
        })
      if (otherInputUnknown(this.selected)) {
        Text('对方投入留空：不知道就是不知道。')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
      }
      TextArea({ text: this.selected.outcome, placeholder: '实际结果' })
        .id('joint_outcome')
        .fontSize(AppTheme.font.caption)
        .height(72)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.outcome = value;
          }
        })
      TextInput({ text: this.selected.myCost, placeholder: '我付出的代价' })
        .id('joint_my_cost')
        .fontSize(AppTheme.font.caption)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.myCost = value;
          }
        })
      TextInput({ text: this.selected.otherCost, placeholder: '对方付出的代价（可留空）' })
        .id('joint_other_cost')
        .fontSize(AppTheme.font.caption)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          if (this.selected !== null) {
            this.selected.otherCost = value;
          }
        })
      TextButton({
        label: '保存共同实践',
        buttonId: 'joint_save',
        emphasized: true,
        onTap: () => {
          this.save();
        }
      })
    }
  }

  build() {
    SectionCard() {
      Column({ space: AppTheme.spacing.s8 }) {
        Text('共同实践')
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.text)
          .width('100%')
        Text('与对方一起做什么。这是从观察者转为参与者的位置。')
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
        TextInput({ text: this.task, placeholder: '一起做什么' })
          .id('joint_task')
          .fontSize(AppTheme.font.caption)
          .padding(AppTheme.spacing.s8)
          .backgroundColor(AppTheme.color.surfaceAlt)
          .borderRadius(AppTheme.radius.sm)
          .onChange((value: string) => {
            this.task = value;
          })
        TextButton({
          label: '建立',
          buttonId: 'joint_start',
          onTap: () => {
            this.start();
          }
        })
        this.editor()
        if (this.notice.length > 0) {
          Text(this.notice)
            .id('joint_notice')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.warning)
            .width('100%')
        }
        ForEach(JOINT_CANNOT_SAY, (line: string) => {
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
}