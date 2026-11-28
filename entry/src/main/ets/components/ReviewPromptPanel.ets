import { AppTheme } from '../theme/AppTheme';
import { OfficialTokens } from '../theme/OfficialTokens';
import { roleLineHeight } from '../theme/SurfaceSpec';
import { SectionCard } from './SectionCard';
import { ReviewPeriod } from '../model/ReviewPeriod';
import {
  API_BASE_URL,
  HttpClient,
  HttpReviewPromptRepository,
  ReviewPrompt,
  ReviewPromptRepository
} from '../network';
import { SettingsStore } from '../settings';
import { isEmulatorDevice } from '../network/DeviceMode';

const STATE_LOADING = 'loading';
const STATE_READY = 'ready';
const STATE_EMPTY = 'empty';
const STATE_ERROR = 'error';
const STATE_LOCAL = 'local';

const LOCAL_PROMPTS: ReviewPrompt[] = [
  { id: 'local_1', text: '这一周哪件事最消耗你？', category: 'energy' },
  { id: 'local_2', text: '哪次判断事后被证明是对的？', category: 'judgement' },
  { id: 'local_3', text: '如果重来一次，你会先确认什么？', category: 'action' }
];

/** Fetches review prompts with explicit loading, empty, error and ready states. */
@ComponentV2
export struct ReviewPromptPanel {
  @Param period: ReviewPeriod = ReviewPeriod.WEEK;
  @Event onDismiss: () => void = () => {};
  @Event onRefuse: () => void = () => {};
  /** Fired once when the panel is actually rendered, so exposure can be counted. */
  @Event onShown: () => void = () => {};
  /** Fired with the question id each time one is put in front of the author. */
  @Event onAsk: (promptKey: string) => void = () => {};
  @Local promptIndex: number = 0;
  @Local refusedIds: string[] = [];
  @Local state: string = 'loading';
  @Local prompts: ReviewPrompt[] = [];
  @Local isRealDevice: boolean = false;
  @Local hasConfiguredHost: boolean = false;
  private repository: ReviewPromptRepository = new HttpReviewPromptRepository();

  aboutToAppear(): void {
    this.onShown();
    this.prepareRepository();
  }

  private visiblePrompts(): ReviewPrompt[] {
    return this.prompts.filter((prompt: ReviewPrompt) => !this.refusedIds.includes(prompt.id));
  }

  /** Refusing records the question id so it is never shown again, on any page. */
  private async refuseCurrent(): Promise<void> {
    const visible = this.visiblePrompts();
    if (visible.length === 0) {
      return;
    }
    const current = visible[this.promptIndex % visible.length];
    this.refusedIds = this.refusedIds.concat([current.id]);
    this.promptIndex = 0;
    this.onRefuse();
    this.announceCurrent();
    const context = this.getUIContext().getHostContext();
    if (context !== undefined) {
      const store = await SettingsStore.open(context);
      await store.saveRefusedPrompts(this.refusedIds);
    }
  }

  private async prepareRepository(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (context !== undefined) {
      this.isRealDevice = !isEmulatorDevice();
      try {
        const store = await SettingsStore.open(context);
        const settings = await store.load();
        this.refusedIds = await store.loadRefusedPrompts();
        const base = mockBaseFrom(settings.llmBaseUrl);
        this.hasConfiguredHost = base.length > 0 && !isLoopbackBase(base);
        if (base.length > 0) {
          this.repository = new HttpReviewPromptRepository(new HttpClient(), base);
        }
      } catch (error) {
      }
    }
    if (this.isRealDevice && !this.hasConfiguredHost) {
      this.prompts = LOCAL_PROMPTS;
      this.state = STATE_LOCAL;
      this.announceCurrent();
      return;
    }
    this.load();
  }

  /** Records which question was shown, so repeats of the same one can be counted. */
  private announceCurrent(): void {
    const visible = this.visiblePrompts();
    if (visible.length === 0) {
      return;
    }
    this.onAsk(visible[this.promptIndex % visible.length].id);
  }

  private async load(): Promise<void> {
    this.state = STATE_LOADING;
    try {
      const prompts = await this.repository.fetch(this.period);
      this.prompts = prompts;
      this.state = prompts.length > 0 ? STATE_READY : STATE_EMPTY;
    } catch (error) {
      this.prompts = LOCAL_PROMPTS;
      this.state = STATE_LOCAL;
    }
    this.announceCurrent();
  }

  build() {
    SectionCard() {
      Column({ space: 8 }) {
        Row() {
          Text('本期提示')
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.textSecondary)
          Blank()
          Text('忽略')
            .fontSize(AppTheme.font.caption)
            .fontColor(AppTheme.color.textMuted)
            .padding({ left: AppTheme.spacing.s6, right: AppTheme.spacing.s6 })
            .onClick(() => {
              this.onDismiss();
            })
          Text(this.state === STATE_ERROR ? 'Mock 未连接' :
            (this.state === STATE_LOCAL ? '本地示例' : '本地 Mock'))
            .fontSize(AppTheme.font.caption)
            .fontColor(this.state === STATE_ERROR ? AppTheme.color.danger : AppTheme.color.textMuted)
        }
        .width('100%')

        if (this.state === STATE_LOADING) {
          Row({ space: 6 }) {
            LoadingProgress()
              .width(OfficialTokens.size.tabIcon)
              .height(OfficialTokens.size.tabIcon)
              .color(AppTheme.color.primary)
            Text('正在获取提示…')
              .fontSize(AppTheme.font.body)
              .fontColor(AppTheme.color.textMuted)
          }
        } else if (this.state === STATE_ERROR) {
          Column({ space: 4 }) {
            Row({ space: 8 }) {
              Text('提示加载失败')
                .fontSize(AppTheme.font.body)
                .fontColor(AppTheme.color.danger)
              Blank()
              Text('重试')
                .fontSize(AppTheme.font.body)
                .fontColor(AppTheme.color.primary)
                .onClick(() => {
                  this.load();
                })
            }
            .width('100%')
            Text(this.isRealDevice && !this.hasConfiguredHost ?
              '真机不自动猜地址；请在设置里填写宿主机局域网地址后重试' :
              `先启动 mock-server，确认 ${API_BASE_URL}/review-prompts 可访问`)
              .fontSize(AppTheme.font.caption)
              .lineHeight(roleLineHeight('note'))
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
            Text('当前显示本地回退提示')
              .fontSize(AppTheme.font.caption)
              .fontColor(AppTheme.color.textMuted)
              .width('100%')
            ForEach(this.prompts, (prompt: ReviewPrompt) => {
              Text(`· ${prompt.text}`)
                .fontSize(AppTheme.font.bodyStrong)
                .lineHeight(roleLineHeight('body'))
                .fontColor(AppTheme.color.text)
                .width('100%')
            }, (prompt: ReviewPrompt) => prompt.id)
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        } else if (this.state === STATE_EMPTY) {
          Text('暂无提示，稍后再试')
            .fontSize(AppTheme.font.body)
            .fontColor(AppTheme.color.textMuted)
        } else {
          if (this.state === STATE_LOCAL) {
            Row({ space: 8 }) {
              Text('当前离线，以下为内置示例提示')
                .fontSize(AppTheme.font.caption)
                .lineHeight(roleLineHeight('note'))
                .fontColor(AppTheme.color.textMuted)
                .layoutWeight(1)
              Text('重试连接')
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.primary)
                .onClick(() => {
                  this.load();
                })
            }
            .width('100%')
          }
          if (this.visiblePrompts().length > 0) {
            Text(this.visiblePrompts()[this.promptIndex % this.visiblePrompts().length].text)
              .fontSize(AppTheme.font.bodyStrong)
              .lineHeight(roleLineHeight('body'))
              .fontColor(AppTheme.color.text)
              .width('100%')
            Row({ space: 12 }) {
              Text('拒绝回答')
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.textSecondary)
                .onClick(() => {
                  this.refuseCurrent();
                })
              Text('换一个')
                .fontSize(AppTheme.font.caption)
                .fontColor(AppTheme.color.primary)
                .onClick(() => {
                  this.promptIndex += 1;
                })
            }
            .width('100%')
          }
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }
}

function mockBaseFrom(baseUrl: string): string {
  let value = baseUrl.trim();
  if (value.endsWith('/v1')) {
    value = value.slice(0, value.length - 3);
  }
  if (value.endsWith('/')) {
    value = value.slice(0, value.length - 1);
  }
  return value;
}

function isLoopbackBase(baseUrl: string): boolean {
  const value = baseUrl.toLowerCase();
  return value.includes('localhost') || value.includes('127.0.0.1') || value.includes('[::1]');
}
