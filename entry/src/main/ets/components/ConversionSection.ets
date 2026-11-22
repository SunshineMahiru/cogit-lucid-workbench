import { AppTheme } from '../theme/AppTheme';
import { SectionCard } from './SectionCard';
import { ChoiceChip } from './ChoiceChip';
import { TextButton } from './TextButton';
import { PredictionService } from '../prediction/PredictionService';
import { ClaimConversion, OtherInput, otherInputText } from '../model/ClaimConversion';
import { CONVERSION_CANNOT_SAY, TYPE_LABEL_NOTICE, needsConversion } from '../analysis/claim/Conversion';
import { ClaimScope } from '../model/ClaimScope';

const OTHER_INPUTS: OtherInput[] = ['stated', 'not_provided'];

/** The way out after the strength gate stops an assertion: five steps into a hypothesis. */
@ComponentV2
export struct ConversionSection {
  @Require @Param claimId: string;
  @Require @Param scope: ClaimScope;
  @Local conversion: ClaimConversion | null = null;
  @Local typeLabel: string = '';
  @Local notice: string = '';

  aboutToAppear(): void {
    this.load();
  }

  @Monitor('claimId')
  onClaimChange(): void {
    this.conversion = null;
    this.notice = '';
    this.load();
  }

  private async load(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.claimId.length === 0) {
      return;
    }
    try {
      const service = await PredictionService.open(hostContext);
      this.conversion = await service.conversionFor(this.claimId);
      const detail = await service.find(this.claimId);
      this.typeLabel = detail === null ? '' : (detail.typeLabel ?? '');
    } catch (error) {
      this.conversion = null;
    }
  }

  private async start(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await PredictionService.open(hostContext);
      this.conversion = await service.startConversion(this.claimId);
      this.notice = '';
    } catch (error) {
      this.getUIContext().getPromptAction().showToast({ message: '打开向导失败' });
    }
  }

  private async save(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined || this.conversion === null) {
      return;
    }
    try {
      const service = await PredictionService.open(hostContext);
      const verdict = await service.saveConversion(this.conversion);
      this.notice = verdict.accepted ? '已转为假设，进入校准统计。' : verdict.reason;
    } catch (error) {
      this.getUIContext().getPromptAction().showToast({ message: '保存失败' });
    }
  }

  private async saveTypeLabel(): Promise<void> {
    const hostContext = this.getUIContext().getHostContext();
    if (hostContext === undefined) {
      return;
    }
    try {
      const service = await PredictionService.open(hostContext);
      await service.setTypeLabel(this.claimId, this.typeLabel);
      this.notice = '类型标记已记下，它不提升强度上限。';
    } catch (error) {
      this.getUIContext().getPromptAction().showToast({ message: '保存失败' });
    }
  }

  @Builder
  wizard() {
    if (this.conversion !== null) {
      TextInput({ text: this.conversion.observedScope, placeholder: '一、观察对象与资料范围' })
        .id('conversion_scope')
        .fontSize(AppTheme.font.caption)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          if (this.conversion !== null) {
            this.conversion.observedScope = value;
          }
        })
      TextInput({ text: this.conversion.alternative, placeholder: '二、至少一条其他解释' })
        .id('conversion_alternative')
        .fontSize(AppTheme.font.caption)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          if (this.conversion !== null) {
            this.conversion.alternative = value;
          }
        })
      Text('三、对方是否提供信息')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(OTHER_INPUTS, (value: OtherInput) => {
          ChoiceChip({
            label: otherInputText(value),
            chipId: `conversion_other_${value}`,
            selected: this.conversion?.otherInput === value,
            onTap: () => {
              if (this.conversion !== null) {
                this.conversion.otherInput = value;
              }
            }
          })
        }, (value: OtherInput) => `${value}_${this.conversion?.otherInput === value ? 1 : 0}`)
      }
      .width('100%')
      if (this.conversion.otherInput === 'stated') {
        TextInput({ text: this.conversion.otherVoiceId, placeholder: '对方自述的 id' })
          .id('conversion_voice')
          .fontSize(AppTheme.font.caption)
          .padding(AppTheme.spacing.s8)
          .backgroundColor(AppTheme.color.surfaceAlt)
          .borderRadius(AppTheme.radius.sm)
          .onChange((value: string) => {
            if (this.conversion !== null) {
              this.conversion.otherVoiceId = value;
            }
          })
      }
      TextInput({ text: this.conversion.criterion, placeholder: '四、可检验形式' })
        .id('conversion_criterion')
        .fontSize(AppTheme.font.caption)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          if (this.conversion !== null) {
            this.conversion.criterion = value;
          }
        })
      TextInput({ text: this.conversion.dueAt, placeholder: '期限 YYYY-MM-DD' })
        .id('conversion_due')
        .fontSize(AppTheme.font.caption)
        .padding(AppTheme.spacing.s8)
        .backgroundColor(AppTheme.color.surfaceAlt)
        .borderRadius(AppTheme.radius.sm)
        .onChange((value: string) => {
          if (this.conversion !== null) {
            this.conversion.dueAt = value;
          }
        })
      ChoiceChip({
        label: this.conversion.reachConfirmed ? '五、已确认结论范围' : '五、确认结论范围',
        chipId: 'conversion_reach',
        selected: this.conversion.reachConfirmed,
        onTap: () => {
          if (this.conversion !== null) {
            this.conversion.reachConfirmed = !this.conversion.reachConfirmed;
          }
        }
      })
      TextButton({
        label: '保存转换',
        buttonId: 'conversion_save',
        onTap: () => {
          this.save();
        }
      })
      Text(this.conversion.status === 'converted' ? '已是假设。' : '仍是草稿，可以一直不改写。')
        .fontSize(AppTheme.font.caption)
        .fontColor(AppTheme.color.textMuted)
        .width('100%')
    }
  }

  build() {
    SectionCard() {
      Column({ space: AppTheme.spacing.s8 }) {
        Text('改写成可以检验的假设')
          .fontSize(AppTheme.font.bodyStrong)
          .fontColor(AppTheme.color.text)
          .width('100%')
        if (needsConversion(this.scope)) {
          Text('这条主张目前只是线索。要不要把它改写成可以检验的假设？')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textSecondary)
            .width('100%')
          if (this.conversion === null) {
            TextButton({
              label: '现在改写',
              buttonId: 'conversion_start',
              onTap: () => {
                this.start();
              }
            })
          }
          this.wizard()
        } else {
          Text('这个范围不需要转换，证据矩阵直接给出上限。')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .width('100%')
        }
        TextInput({ text: this.typeLabel, placeholder: '类型标记（可空）' })
          .id('conversion_type_label')
          .fontSize(AppTheme.font.caption)
          .padding(AppTheme.spacing.s8)
          .backgroundColor(AppTheme.color.surfaceAlt)
          .borderRadius(AppTheme.radius.sm)
          .onChange((value: string) => {
            this.typeLabel = value;
          })
        TextButton({
          label: '记下类型标记',
          buttonId: 'conversion_type_save',
          muted: true,
          onTap: () => {
            this.saveTypeLabel();
          }
        })
        Text(TYPE_LABEL_NOTICE)
          .fontSize(AppTheme.font.caption)
          .fontColor(AppTheme.color.textMuted)
          .width('100%')
        if (this.notice.length > 0) {
          Text(this.notice)
            .id('conversion_notice')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.warning)
            .width('100%')
        }
        ForEach(CONVERSION_CANNOT_SAY, (line: string) => {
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