'use strict';

const assert = require('assert');
const Module = require('module');

// ReviewAgent 间接依赖 HttpClient 与 LlmSpendStore，两者在模块加载期就要 @kit 模块。
// 这里统一给空壳：本文件的用例全部在构造真实客户端或读取偏好之前就走回退分支。
const originalLoad = Module._load;
Module._load = function (request, parent, isMain) {
  if (request === '@kit.NetworkKit') {
    return {
      http: {
        createHttp: () => ({
          request: async () => {
            throw new Error('network disabled in tests');
          },
          destroy: () => {
          }
        })
      }
    };
  }
  if (request === '@kit.ArkData') {
    return {
      relationalStore: {
        SecurityLevel: { S1: 1, S2: 2, S3: 3, S4: 4 },
        RdbPredicates: class {
        },
        getRdbStore: async () => ({})
      }
    };
  }
  if (request.indexOf('@kit.') === 0) {
    return {};
  }
  return originalLoad.call(this, request, parent, isMain);
};
const { KeywordAnchorMatcher } = require('./out2/analysis/anchors/KeywordAnchorMatcher');
const { TemplateContradictionAnalyzer } = require('./out2/analysis/contradiction/TemplateContradictionAnalyzer');
const { parseContradictionCandidates } = require('./out2/analysis/contradiction/LlmContradictionAnalyzer');
const {
  CONTRADICTION_SYSTEM_PROMPT,
  buildContradictionUserPrompt
} = require('./out2/analysis/contradiction/LlmContradictionAnalyzer');
const { ReviewAgent } = require('./out2/review/ReviewAgent');
const { ChatService } = require('./out2/review/ChatService');
const { parseChatResponse, chatReplyFallback } = require('./out2/analysis/chat/ChatResponse');
const { CHAT_SYSTEM_PROMPT } = require('./out2/analysis/chat/ChatPrompt');
const { OpenAiCompatibleClient } = require('./out2/network/OpenAiCompatibleClient');
const { HttpError } = require('./out2/network/HttpClient');
const { ROUTES } = require('./out2/navigation/Routes');
const { TAB_ITEMS } = require('./out2/navigation/TabItems');
const { visibleCandidates, appendNote } = require('./out2/review/ChatCandidates');
const { defaultAppSettings } = require('./out2/settings/AppSettings');

let passed = 0;
const failures = [];

async function test(name, fn) {
  try {
    await fn();
    passed += 1;
  } catch (error) {
    failures.push(`${name}: ${error.message}`);
  }
}

(async () => {
  await test('锚点匹配按关键词重合排序', () => {
    const matcher = new KeywordAnchorMatcher();
    const anchors = [
      { id: 'a1', text: '先记录睡眠，再解释', source: '', order: 1 },
      { id: 'a2', text: '先行动，再评价', source: '', order: 2 }
    ];
    const matches = matcher.match('这周睡眠记录很少', anchors, 3);
    assert.strictEqual(matches[0].anchorId, 'a1');
    assert.ok(matches[0].score > 0);
  });

  await test('模板分析捕捉绝对化表述与缺失数字', async () => {
    const analyzer = new TemplateContradictionAnalyzer();
    const candidates = await analyzer.analyze({
      facts: '这周有 3 天睡不到 7 小时，周三临时改期两次',
      interpretation: '我总是状态差',
      anchors: []
    }, { now: Date.now() });
    assert.ok(candidates.length >= 2);
    assert.ok(candidates.some((item) => item.gap.includes('总是')));
    assert.ok(candidates.some((item) => item.gap.includes('数字')));
  });

  await test('空文本仍返回通用追问', async () => {
    const analyzer = new TemplateContradictionAnalyzer();
    const candidates = await analyzer.analyze({ facts: '', interpretation: '', anchors: [] }, { now: Date.now() });
    assert.strictEqual(candidates.length, 2);
  });

  await test('模型候选解析支持代码围栏并过滤坏项', () => {
    const parsed = parseContradictionCandidates('```json\n{"candidates":[{"anchorId":"a1","gap":"差距","prompt":"追问"},{"anchorId":"","gap":"","prompt":"空"}]}\n```');
    assert.strictEqual(parsed.length, 1);
    assert.strictEqual(parsed[0].anchorId, 'a1');
    assert.throws(() => parseContradictionCandidates('not json'));
  });

  await test('候选解析读取依据未知项与不确定度', () => {
    const parsed = parseContradictionCandidates(JSON.stringify({
      candidates: [{
        anchorId: 'a1', gap: '差距', prompt: '追问',
        basis: '事实里的数字', unknowns: '缺少日期', uncertainty: 'high'
      }]
    }));
    assert.strictEqual(parsed.length, 1);
    assert.strictEqual(parsed[0].basis, '事实里的数字');
    assert.strictEqual(parsed[0].unknowns, '缺少日期');
    assert.strictEqual(parsed[0].uncertainty, 'high');
  });

  await test('缺少依据字段时读作空', () => {
    const parsed = parseContradictionCandidates(JSON.stringify({
      candidates: [{ anchorId: '', gap: '差距', prompt: '追问' }]
    }));
    assert.strictEqual(parsed[0].basis, '');
    assert.strictEqual(parsed[0].unknowns, '');
    assert.strictEqual(parsed[0].uncertainty, '');
  });

  await test('非法不确定度读作空', () => {
    const parsed = parseContradictionCandidates(JSON.stringify({
      candidates: [{ anchorId: '', gap: '差距', prompt: '追问', uncertainty: 'certain' }]
    }));
    assert.strictEqual(parsed[0].uncertainty, '');
  });

  await test('模板候选带依据', async () => {
    const analyzer = new TemplateContradictionAnalyzer();
    const candidates = await analyzer.analyze({
      facts: '这周有 3 天睡不到 7 小时', interpretation: '我总是状态差', anchors: []
    }, { now: Date.now() });
    assert.ok(candidates.some((item) => (item.basis ?? '').length > 0));
    assert.ok(candidates.some((item) => (item.uncertainty ?? '').length > 0));
  });

  await test('系统提示禁止推断动机与关系结局', () => {
    assert.ok(CONTRADICTION_SYSTEM_PROMPT.includes('动机'));
    assert.ok(CONTRADICTION_SYSTEM_PROMPT.includes('关系结局'));
  });

  await test('用户提示重复边界约束', () => {
    const prompt = buildContradictionUserPrompt({
      facts: '事实', interpretation: '解释', anchors: [],
      factsLevel: 'analyzable', interpretationLevel: 'analyzable', relationForbidsAnalysis: false
    });
    assert.ok(prompt.includes('不要推断动机'));
  });

  const agentInput = () => ({
    facts: '这周有 3 天睡不到 7 小时',
    interpretation: '我总是状态差',
    anchors: [{ id: 'a1', text: '先记录睡眠，再解释', source: '', order: 1, level: 'analyzable' }],
    factsLevel: 'analyzable',
    interpretationLevel: 'analyzable',
    relationForbidsAnalysis: false
  });

  const settingsWith = (patch) => Object.assign(defaultAppSettings(), patch);

  const chatContext = () => ({
    items: [{ id: 'n1', kind: 'note', text: '这周有 3 天睡不到 7 小时', level: 'analyzable' }],
    relationForbidsAnalysis: false,
    relationInvolved: false,
    relationId: '',
    relationBoundary: ''
  });
  const chatHttp = (options) => {
    const opts = options || {};
    const calls = [];
    return {
      calls: calls,
      async postJson(url, body, timeout, headers) {
        calls.push({ url: url, body: body, headers: headers });
        if (opts.error) {
          throw opts.error;
        }
        return typeof opts.content === 'string' ? opts.content : '{}';
      }
    };
  };
  const chatStore = (options) => {
    const opts = options || {};
    const calls = { canAfford: 0, record: 0 };
    return {
      calls: calls,
      async canAfford() {
        calls.canAfford += 1;
        return opts.cannotAfford !== true;
      },
      async record() {
        calls.record += 1;
      },
      async load() {
        return { month: '2026-11', spentYuan: 0 };
      }
    };
  };
  const chatService = (provider, store, http) => new ChatService(
    settingsWith({ llmProvider: provider, llmMonthlyBudget: 30 }), store, null, () => http);
  const chatBody = (reply) => JSON.stringify(reply ?
    { reply: reply, candidates: [{ anchorId: '', gap: '差距', prompt: '追问' }] } :
    { candidates: [{ anchorId: '', gap: '差距', prompt: '追问' }] });
  const mockResponse = (payload) => JSON.stringify({ model: 'mock-local', content: payload });
  const modelResponse = (payload) => JSON.stringify({ choices: [{ message: { content: payload } }] });

  await test('模板模式下不进入预算与网络分支', async () => {
    const agent = new ReviewAgent(settingsWith({ llmProvider: 'template' }), null);
    const outcome = await agent.analyze(agentInput(), 1700000000000, true);
    assert.strictEqual(outcome.provider, 'template');
    assert.strictEqual(outcome.fellBack, false);
    assert.strictEqual(outcome.message, '离线模板');
    assert.ok(outcome.candidates.length >= 2);
  });

  await test('未确认发送范围时只能走模板', async () => {
    const agent = new ReviewAgent(settingsWith({ llmProvider: 'model', llmMonthlyBudget: 20 }), null);
    const outcome = await agent.analyze(agentInput(), 1700000000000);
    assert.strictEqual(outcome.provider, 'template');
    assert.strictEqual(outcome.fellBack, true);
    assert.ok(outcome.message.includes('确认'));
  });

  await test('预算为零时回退模板并标记 fellBack', async () => {
    const agent = new ReviewAgent(settingsWith({ llmProvider: 'model', llmMonthlyBudget: 0 }), null);
    const outcome = await agent.analyze(agentInput(), 1700000000000, true);
    assert.strictEqual(outcome.provider, 'template');
    assert.strictEqual(outcome.fellBack, true);
    assert.ok(outcome.message.includes('回退'));
  });

  await test('缺少密级字段时按不可分析处理并回退模板', async () => {
    const agent = new ReviewAgent(settingsWith({ llmProvider: 'model', llmMonthlyBudget: 20 }), null);
    const outcome = await agent.analyze({
      facts: '现场',
      interpretation: '解释',
      anchors: [{ id: 'a1', text: '锚点', source: '', order: 1 }]
    }, 1700000000000);
    assert.strictEqual(outcome.provider, 'template');
    assert.strictEqual(outcome.fellBack, true);
    assert.strictEqual(outcome.dropped.length, 3);
  });

  await test('模型模式缺少预算存储时回退模板', async () => {
    const agent = new ReviewAgent(settingsWith({ llmProvider: 'model', llmMonthlyBudget: 20 }), null);
    const outcome = await agent.analyze(agentInput(), 1700000000000, true);
    assert.strictEqual(outcome.provider, 'template');
    assert.strictEqual(outcome.fellBack, true);
    assert.ok(outcome.candidates.length >= 2);
  });

  await test('预算耗尽时回退模板', async () => {
    const store = {
      canAfford: async () => false,
      record: async () => {
      }
    };
    const agent = new ReviewAgent(settingsWith({ llmProvider: 'model', llmMonthlyBudget: 20 }), store);
    const outcome = await agent.analyze(agentInput(), 1700000000000, true);
    assert.strictEqual(outcome.provider, 'template');
    assert.strictEqual(outcome.fellBack, true);
  });

  await test('模板档不走网络与预算', async () => {
    const http = chatHttp({ content: chatBody('') });
    const store = chatStore();
    const outcome = await chatService('template', store, http).send('我总是状态差', [], chatContext(), 1, true);
    assert.strictEqual(http.calls.length, 0);
    assert.strictEqual(store.calls.record, 0);
    assert.strictEqual(outcome.provider, 'template');
  });

  await test('模板档候选来自离线分析', async () => {
    const outcome = await chatService('template', chatStore(), chatHttp({}))
      .send('我总是状态差', [], chatContext(), 1, true);
    assert.strictEqual(outcome.provider, 'template');
    assert.ok(outcome.candidates.some((item) => item.gap.includes('总是')));
  });

  await test('mock档走本地端点', async () => {
    const http = chatHttp({ content: mockResponse(chatBody('')) });
    const outcome = await chatService('mock', chatStore(), http).send('问一句', [], chatContext(), 1, true);
    assert.ok(http.calls[0].url.endsWith('/llm/complete'));
    assert.strictEqual(outcome.provider, 'mock');
  });

  await test('model档走兼容端点', async () => {
    const http = chatHttp({ content: modelResponse(chatBody('回应')) });
    const outcome = await chatService('model', chatStore(), http).send('问一句', [], chatContext(), 1, true);
    assert.ok(http.calls[0].url.endsWith('/chat/completions'));
    assert.strictEqual(outcome.reply, '回应');
  });

  await test('候选截断至三条', () => {
    const candidates = [0, 1, 2, 3, 4].map((index) => ({
      anchorId: '', gap: `差距${index}`, prompt: `追问${index}`
    }));
    const parsed = parseChatResponse(JSON.stringify({ reply: '回应', candidates: candidates }), '兜底');
    assert.strictEqual(parsed.candidates.length, 3);
  });

  await test('无reply时取档说明', () => {
    const parsed = parseChatResponse(chatBody(''), chatReplyFallback('mock'));
    assert.ok(parsed.reply.length > 0);
    assert.strictEqual(parsed.reply, chatReplyFallback('mock'));
  });

  await test('系统提示词含禁推断', () => {
    assert.ok(CHAT_SYSTEM_PROMPT.includes('不推断动机'));
    assert.ok(CHAT_SYSTEM_PROMPT.includes('最多三条'));
  });

  await test('Key为空不附Bearer', async () => {
    const http = chatHttp({
      content: JSON.stringify({ choices: [{ message: { content: '{"reply":"r","candidates":[]}' } }] })
    });
    const client = new OpenAiCompatibleClient('http://localhost:4523/v1', '', http);
    await client.complete({ model: 'm', messages: [], temperature: 0 });
    assert.strictEqual(http.calls[0].headers.Authorization, '');
  });

  await test('未确认非模板档回退', async () => {
    for (const provider of ['mock', 'model']) {
      const http = chatHttp({ content: chatBody('') });
      const outcome = await chatService(provider, chatStore(), http)
        .send('问一句', [], chatContext(), 1, false);
      assert.strictEqual(outcome.fellBack, true);
      assert.strictEqual(outcome.provider, 'template');
      assert.strictEqual(http.calls.length, 0);
    }
  });

  await test('超额回退模板', async () => {
    const http = chatHttp({ content: chatBody('回应') });
    const outcome = await chatService('model', chatStore({ cannotAfford: true }), http)
      .send('问一句', [], chatContext(), 1, true);
    assert.strictEqual(outcome.fellBack, true);
    assert.strictEqual(outcome.provider, 'template');
    assert.ok(outcome.message.includes('预算已用完'));
    assert.strictEqual(http.calls.length, 0);
  });

  await test('mock档不记账', async () => {
    const store = chatStore();
    await chatService('mock', store, chatHttp({ content: mockResponse(chatBody('')) }))
      .send('问一句', [], chatContext(), 1, true);
    assert.strictEqual(store.calls.record, 0);
  });

  await test('网络错误回退模板', async () => {
    const http = chatHttp({ error: new HttpError('offline', 500) });
    const outcome = await chatService('model', chatStore(), http).send('问一句', [], chatContext(), 1, true);
    assert.strictEqual(outcome.fellBack, true);
    assert.strictEqual(outcome.provider, 'template');
    assert.ok(outcome.message.includes('网络不可用'));
    assert.ok(outcome.candidates.length >= 1);
  });

  await test('401回退带设置提示', async () => {
    const http = chatHttp({ error: new HttpError('unauthorized', 401) });
    const outcome = await chatService('model', chatStore(), http).send('问一句', [], chatContext(), 1, true);
    assert.ok(outcome.message.includes('Key 无效或未配置'));
    assert.strictEqual(outcome.failure, 'auth');
  });

  await test('解析失败回退', async () => {
    const http = chatHttp({ content: modelResponse('not json') });
    const outcome = await chatService('model', chatStore(), http).send('问一句', [], chatContext(), 1, true);
    assert.strictEqual(outcome.fellBack, true);
    assert.ok(outcome.message.includes('无法解析'));
  });

  await test('预算存储不可用回退', async () => {
    const outcome = await chatService('model', null, chatHttp({ content: modelResponse(chatBody('回应')) }))
      .send('问一句', [], chatContext(), 1, true);
    assert.ok(outcome.message.includes('预算存储不可用'));
  });

  await test('回退仍产候选', async () => {
    const http = chatHttp({ content: modelResponse('not json') });
    const outcome = await chatService('model', chatStore(), http).send('问一句', [], chatContext(), 1, true);
    assert.ok(outcome.candidates.length >= 1);
  });

  await test('回退文案不催促', async () => {
    const banned = ['已连续', '快来', '差一点', '加油', '坚持', '别放弃', '今天也要', '打卡'];
    const messages = [];
    messages.push((await chatService('model', chatStore({ cannotAfford: true }), chatHttp({ content: chatBody('') }))
      .send('问', [], chatContext(), 1, true)).message);
    messages.push((await chatService('model', null, chatHttp({ content: chatBody('') }))
      .send('问', [], chatContext(), 1, true)).message);
    messages.push((await chatService('model', chatStore(), chatHttp({ error: new HttpError('offline', 500) }))
      .send('问', [], chatContext(), 1, true)).message);
    messages.push((await chatService('model', chatStore(), chatHttp({ error: new HttpError('denied', 403) }))
      .send('问', [], chatContext(), 1, true)).message);
    messages.push((await chatService('model', chatStore(), chatHttp({ content: modelResponse('not json') }))
      .send('问', [], chatContext(), 1, true)).message);
    for (const message of messages) {
      for (const word of banned) {
        assert.ok(!message.includes(word), `回退文案命中催促词 ${word}: ${message}`);
      }
    }
  });

  await test('忽略移除可见候选', () => {
    const candidates = [0, 1, 2].map((index) => ({ anchorId: '', gap: `差距${index}`, prompt: `追问${index}` }));
    const visible = visibleCandidates(candidates, ['1'], false);
    assert.strictEqual(visible.length, 2);
    assert.ok(!visible.some((item) => item.index === 1));
  });

  await test('全部恢复还原', () => {
    const candidates = [0, 1, 2].map((index) => ({ anchorId: '', gap: `差距${index}`, prompt: `追问${index}` }));
    assert.strictEqual(visibleCandidates(candidates, ['0', '2'], false).length, 1);
    assert.strictEqual(visibleCandidates(candidates, [], false).length, 3);
  });

  await test('接受追加整理区', () => {
    assert.strictEqual(appendNote('原文字', '候选文字'), '原文字\n候选文字');
  });

  await test('改写填入用编辑后文本', () => {
    assert.strictEqual(appendNote('原文字', '编辑后的文字'), '原文字\n编辑后的文字');
  });

  await test('对话路由常量存在', () => {
    assert.strictEqual(ROUTES.CHAT, 'chat');
  });

  await test('根位置键覆盖四个页签', () => {
    assert.strictEqual(TAB_ITEMS.length, 4);
    assert.deepStrictEqual(TAB_ITEMS.map((item) => item.key), ['trace', 'run', 'limit', 'mine']);
  });

  if (failures.length > 0) {
    console.error(`FAILED ${failures.length} / ${passed + failures.length}`);
    for (const failure of failures) {
      console.error(`  - ${failure}`);
    }
    process.exit(1);
  }
  console.log(`PASSED ${passed} / ${passed}`);
})();
