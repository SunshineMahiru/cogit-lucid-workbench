'use strict';

/**
 * 阶段 1 的隐私出口验证：buildAnalysisInput 是唯一允许决定「什么能离开本机」的地方。
 * 这里只测纯逻辑，不碰界面。
 */

const assert = require('assert');

let passed = 0;
const failures = [];

function test(name, fn) {
  try {
    fn();
    passed += 1;
  } catch (error) {
    failures.push(`${name}: ${error.message}`);
  }
}

function load() {
  const { buildAnalysisInput, filterConfirmedInput } = require('./out2/security/RequestBuilder');
  const { SecurityLevel } = require('./out2/model/SecurityLevel');
  return { buildAnalysisInput, filterConfirmedInput, SecurityLevel };
}

function makeInput(SecurityLevel, factsLevel, interpretationLevel, anchorLevels, relationForbids) {
  return {
    facts: '现场内容',
    interpretation: '解释内容',
    anchors: anchorLevels.map((level, index) => ({
      id: `a${index + 1}`,
      text: `锚点${index + 1}`,
      source: 'self',
      order: index,
      level: level
    })),
    factsLevel: factsLevel,
    interpretationLevel: interpretationLevel,
    relationForbidsAnalysis: relationForbids === true
  };
}

test('模板提供者剔除封存内容，不再原样放行', () => {
  const { buildAnalysisInput, SecurityLevel } = load();
  const input = makeInput(SecurityLevel, SecurityLevel.SEALED, SecurityLevel.SEALED, [SecurityLevel.SEALED], false);
  const result = buildAnalysisInput(input, 'template');
  assert.strictEqual(result.input.facts, '');
  assert.strictEqual(result.input.interpretation, '');
  assert.strictEqual(result.input.anchors.length, 0);
  assert.strictEqual(result.dropped.length, 3);
});

test('模板提供者放行仅本地与可分析内容', () => {
  const { buildAnalysisInput, SecurityLevel } = load();
  const input = makeInput(SecurityLevel, SecurityLevel.LOCAL_ONLY, SecurityLevel.ANALYZABLE, [SecurityLevel.LOCAL_ONLY, SecurityLevel.SEALED], false);
  const result = buildAnalysisInput(input, 'template');
  assert.strictEqual(result.input.facts, '现场内容');
  assert.strictEqual(result.input.interpretation, '解释内容');
  assert.strictEqual(result.input.anchors.length, 1);
  assert.strictEqual(result.dropped.length, 1);
});

test('禁止分析的关系在模板路径同样整条拦下', () => {
  const { buildAnalysisInput, SecurityLevel } = load();
  const input = makeInput(SecurityLevel, SecurityLevel.ANALYZABLE, SecurityLevel.ANALYZABLE, [SecurityLevel.ANALYZABLE], true);
  const result = buildAnalysisInput(input, 'template');
  assert.strictEqual(result.input.facts, '');
  assert.strictEqual(result.input.anchors.length, 0);
  assert.ok(result.dropped.some((item) => item.kind === 'relation'));
});

test('关系未确认时模板保留现场做离线整理但剔除关系上下文', () => {
  const { buildAnalysisInput, SecurityLevel } = load();
  const input = makeInput(SecurityLevel, SecurityLevel.ANALYZABLE, SecurityLevel.ANALYZABLE, [SecurityLevel.ANALYZABLE], false);
  input.relationInvolved = true;
  input.relationId = '';
  input.relationBoundary = '';
  const result = buildAnalysisInput(input, 'template');
  assert.strictEqual(result.input.facts, '现场内容');
  assert.strictEqual(result.input.relationInvolved, false);
  assert.strictEqual(result.input.relationId, '');
  assert.ok(result.dropped.some((item) => item.kind === 'relation'));
});

test('本地模拟只放行可分析内容', () => {
  const { buildAnalysisInput, SecurityLevel } = load();
  const input = makeInput(SecurityLevel, SecurityLevel.ANALYZABLE, SecurityLevel.LOCAL_ONLY, [SecurityLevel.ANALYZABLE, SecurityLevel.LOCAL_ONLY], false);
  const result = buildAnalysisInput(input, 'mock');
  assert.strictEqual(result.input.facts, '现场内容');
  assert.strictEqual(result.input.interpretation, '');
  assert.strictEqual(result.input.anchors.length, 1);
  assert.strictEqual(result.dropped.length, 2);
  assert.deepStrictEqual(result.dropped.map((item) => item.kind).sort(), ['anchor', 'interpretation']);
});

test('网络模型同样只放行可分析内容', () => {
  const { buildAnalysisInput, SecurityLevel } = load();
  const input = makeInput(SecurityLevel, SecurityLevel.LOCAL_ONLY, SecurityLevel.LOCAL_ONLY, [SecurityLevel.SEALED], false);
  const result = buildAnalysisInput(input, 'model');
  assert.strictEqual(result.input.facts, '');
  assert.strictEqual(result.input.interpretation, '');
  assert.strictEqual(result.input.anchors.length, 0);
  assert.strictEqual(result.dropped.length, 3);
});

test('禁止分析的关系整条拦下，与材料密级无关', () => {
  const { buildAnalysisInput, SecurityLevel } = load();
  const input = makeInput(SecurityLevel, SecurityLevel.ANALYZABLE, SecurityLevel.ANALYZABLE, [SecurityLevel.ANALYZABLE], true);
  const result = buildAnalysisInput(input, 'model');
  assert.strictEqual(result.input.facts, '');
  assert.strictEqual(result.input.interpretation, '');
  assert.strictEqual(result.input.anchors.length, 0);
  assert.strictEqual(result.dropped.length, 1);
  assert.strictEqual(result.dropped[0].kind, 'relation');
});

test('锚点缺省密级按仅本地处理', () => {
  const { buildAnalysisInput, SecurityLevel } = load();
  const input = {
    facts: '现场',
    interpretation: '解释',
    anchors: [{ id: 'a1', text: '没有密级的锚点', source: 'self', order: 0 }],
    factsLevel: SecurityLevel.ANALYZABLE,
    interpretationLevel: SecurityLevel.ANALYZABLE,
    relationForbidsAnalysis: false
  };
  const result = buildAnalysisInput(input, 'model');
  assert.strictEqual(result.input.anchors.length, 0);
  assert.strictEqual(result.dropped[0].kind, 'anchor');
});

test('被丢弃的条目不带正文', () => {
  const { buildAnalysisInput, SecurityLevel } = load();
  const input = {
    facts: 'MARKER_FACT_7f3a',
    interpretation: 'MARKER_INTERP_9c1b',
    anchors: [{ id: 'a1', text: 'MARKER_ANCHOR_2d8e', source: 'self', order: 0, level: SecurityLevel.SEALED }],
    factsLevel: SecurityLevel.SEALED,
    interpretationLevel: SecurityLevel.SEALED,
    relationForbidsAnalysis: false
  };
  const result = buildAnalysisInput(input, 'model');
  const serialized = JSON.stringify(result.dropped);
  assert.ok(!serialized.includes('MARKER_FACT_7f3a'), '丢弃记录里出现了现场正文');
  assert.ok(!serialized.includes('MARKER_INTERP_9c1b'), '丢弃记录里出现了解释正文');
  assert.ok(!serialized.includes('MARKER_ANCHOR_2d8e'), '丢弃记录里出现了锚点正文');
});

test('确认清单只保留选中项', () => {
  const { filterConfirmedInput, SecurityLevel } = load();
  const input = makeInput(SecurityLevel, SecurityLevel.ANALYZABLE, SecurityLevel.ANALYZABLE,
    [SecurityLevel.ANALYZABLE, SecurityLevel.ANALYZABLE], false);
  const filtered = filterConfirmedInput(input, ['facts', 'anchor:a2']);
  assert.strictEqual(filtered.facts, '现场内容');
  assert.strictEqual(filtered.interpretation, '');
  assert.strictEqual(filtered.anchors.length, 1);
  assert.strictEqual(filtered.anchors[0].id, 'a2');
});

test('清单全部移除后不发送正文', () => {
  const { filterConfirmedInput, SecurityLevel } = load();
  const input = makeInput(SecurityLevel, SecurityLevel.ANALYZABLE, SecurityLevel.ANALYZABLE,
    [SecurityLevel.ANALYZABLE], false);
  const filtered = filterConfirmedInput(input, []);
  assert.strictEqual(filtered.facts, '');
  assert.strictEqual(filtered.interpretation, '');
  assert.strictEqual(filtered.anchors.length, 0);
});

test('涉及他人未绑定关系时整条拦下', () => {
  const { buildAnalysisInput, SecurityLevel } = load();
  const input = makeInput(SecurityLevel, SecurityLevel.ANALYZABLE, SecurityLevel.ANALYZABLE, [], false);
  input.relationInvolved = true;
  input.relationId = '';
  input.relationBoundary = '只讨论我自己的反应';
  const result = buildAnalysisInput(input, 'model');
  assert.strictEqual(result.input.facts, '');
  assert.strictEqual(result.input.interpretation, '');
  assert.strictEqual(result.dropped[0].kind, 'relation');
  assert.ok(result.dropped[0].reason.includes('未绑定关系'));
});

test('涉及他人未写分析边界时整条拦下', () => {
  const { buildAnalysisInput, SecurityLevel } = load();
  const input = makeInput(SecurityLevel, SecurityLevel.ANALYZABLE, SecurityLevel.ANALYZABLE, [], false);
  input.relationInvolved = true;
  input.relationId = 'rl_1';
  input.relationBoundary = '';
  const result = buildAnalysisInput(input, 'model');
  assert.strictEqual(result.input.facts, '');
  assert.ok(result.dropped[0].reason.includes('分析边界'));
});

test('关系与分析边界齐备后才放行', () => {
  const { buildAnalysisInput, SecurityLevel } = load();
  const input = makeInput(SecurityLevel, SecurityLevel.ANALYZABLE, SecurityLevel.ANALYZABLE, [], false);
  input.relationInvolved = true;
  input.relationId = 'rl_1';
  input.relationBoundary = '只讨论我自己的反应';
  const result = buildAnalysisInput(input, 'model');
  assert.strictEqual(result.input.facts, '现场内容');
  assert.strictEqual(result.input.relationId, 'rl_1');
  assert.strictEqual(result.dropped.length, 0);
});

test('确认清单移除关系项后关系字段清空', () => {
  const { filterConfirmedInput, SecurityLevel } = load();
  const input = makeInput(SecurityLevel, SecurityLevel.ANALYZABLE, SecurityLevel.ANALYZABLE, [], false);
  input.relationInvolved = true;
  input.relationId = 'rl_1';
  input.relationBoundary = '只讨论我自己的反应';
  const filtered = filterConfirmedInput(input, ['facts']);
  assert.strictEqual(filtered.relationId, '');
  assert.strictEqual(filtered.relationBoundary, '');
});

function loadChat() {
  const { buildChatContext, CHAT_CONTEXT_CAP_CHARS } = require('./out2/security/ChatContext');
  const { SecurityLevel } = require('./out2/model/SecurityLevel');
  return { buildChatContext, CHAT_CONTEXT_CAP_CHARS, SecurityLevel };
}

function chatItem(SecurityLevel, id, kind, text, level, extra) {
  const item = { id: id, kind: kind, text: text, level: level };
  return Object.assign(item, extra || {});
}

function chatBase(items, patches) {
  return Object.assign({
    items: items,
    relationForbidsAnalysis: false,
    relationInvolved: false,
    relationId: '',
    relationBoundary: ''
  }, patches || {});
}

test('对方自述三档全排除', () => {
  const { buildChatContext, SecurityLevel } = loadChat();
  for (const provider of ['template', 'mock', 'model']) {
    const input = chatBase([
      chatItem(SecurityLevel, 'v1', 'voice', '对方原话', SecurityLevel.ANALYZABLE),
      chatItem(SecurityLevel, 'n1', 'note', '本人记录', SecurityLevel.ANALYZABLE)
    ]);
    const result = buildChatContext(input, provider, 6000);
    assert.ok(!result.allowed.some((item) => item.id === 'v1'), `${provider} 放行了对方自述`);
    assert.ok(result.dropped.some((item) => item.kind === 'voice' && item.id === 'v1'),
      `${provider} 丢弃记录缺少 voice`);
  }
});

test('自述排除与allowContext无关', () => {
  const { buildChatContext, SecurityLevel } = loadChat();
  for (const provider of ['template', 'mock', 'model']) {
    const input = chatBase([
      chatItem(SecurityLevel, 'v1', 'voice', '对方原话', SecurityLevel.ANALYZABLE,
        { allowContext: true, quoteScope: 'hidden' })
    ]);
    const result = buildChatContext(input, provider, 6000);
    assert.strictEqual(result.allowed.length, 0, `${provider} 放行了允许引用的自述`);
    assert.strictEqual(result.dropped[0].kind, 'voice');
  }
});

test('封存三档全排除', () => {
  const { buildChatContext, SecurityLevel } = loadChat();
  for (const provider of ['template', 'mock', 'model']) {
    const input = chatBase([
      chatItem(SecurityLevel, 's1', 'note', '封存记录', SecurityLevel.SEALED),
      chatItem(SecurityLevel, 's2', 'anchor', '封存锚点', SecurityLevel.SEALED),
      chatItem(SecurityLevel, 'n1', 'note', '可分析记录', SecurityLevel.ANALYZABLE)
    ]);
    const result = buildChatContext(input, provider, 6000);
    assert.deepStrictEqual(result.allowed.map((item) => item.id), ['n1'], `${provider} 放行了封存内容`);
    assert.strictEqual(result.dropped.filter((item) => item.reason.includes('封存')).length, 2);
  }
});

test('模型档只放行可分析', () => {
  const { buildChatContext, SecurityLevel } = loadChat();
  for (const provider of ['mock', 'model']) {
    const input = chatBase([
      chatItem(SecurityLevel, 'n1', 'note', '可分析记录', SecurityLevel.ANALYZABLE),
      chatItem(SecurityLevel, 'm1', 'material', '仅本地材料', SecurityLevel.LOCAL_ONLY)
    ]);
    const result = buildChatContext(input, provider, 6000);
    assert.deepStrictEqual(result.allowed.map((item) => item.id), ['n1'], `${provider} 放行了仅本地内容`);
    assert.strictEqual(result.dropped[0].kind, 'material');
    assert.strictEqual(result.dropped[0].reason, '不是可分析级');
  }
});

test('模板档放行仅本地', () => {
  const { buildChatContext, SecurityLevel } = loadChat();
  const input = chatBase([
    chatItem(SecurityLevel, 'n1', 'note', '仅本地记录', SecurityLevel.LOCAL_ONLY),
    chatItem(SecurityLevel, 'm1', 'material', '封存材料', SecurityLevel.SEALED)
  ]);
  const result = buildChatContext(input, 'template', 6000);
  assert.deepStrictEqual(result.allowed.map((item) => item.id), ['n1']);
  assert.strictEqual(result.dropped.length, 1);
});

test('禁分析关系整条拦下', () => {
  const { buildChatContext, SecurityLevel } = loadChat();
  for (const provider of ['template', 'mock', 'model']) {
    const input = chatBase([
      chatItem(SecurityLevel, 'n1', 'note', '可分析记录', SecurityLevel.ANALYZABLE),
      chatItem(SecurityLevel, 'a1', 'anchor', '可分析锚点', SecurityLevel.ANALYZABLE)
    ], { relationForbidsAnalysis: true });
    const result = buildChatContext(input, provider, 6000);
    assert.strictEqual(result.allowed.length, 0, `${provider} 未拦下禁止分析的关系`);
    assert.ok(result.dropped.some((item) => item.kind === 'relation'));
  }
});

test('关系未确认模型档拦下', () => {
  const { buildChatContext, SecurityLevel } = loadChat();
  for (const provider of ['mock', 'model']) {
    const items = [chatItem(SecurityLevel, 'n1', 'note', '可分析记录', SecurityLevel.ANALYZABLE)];
    const missingBoundary = chatBase(items, {
      relationInvolved: true, relationId: 'rl_1', relationBoundary: ''
    });
    const missingId = chatBase(items, {
      relationInvolved: true, relationId: '', relationBoundary: '只讨论我自己的反应'
    });
    assert.strictEqual(buildChatContext(missingBoundary, provider, 6000).allowed.length, 0,
      `${provider} 在边界为空时放行`);
    assert.strictEqual(buildChatContext(missingId, provider, 6000).allowed.length, 0,
      `${provider} 在未绑定关系时放行`);
  }
});

test('上限截断标记', () => {
  const { buildChatContext, SecurityLevel } = loadChat();
  const input = chatBase([
    chatItem(SecurityLevel, 'n1', 'note', 'a'.repeat(4000), SecurityLevel.ANALYZABLE),
    chatItem(SecurityLevel, 'n2', 'note', 'b'.repeat(4000), SecurityLevel.ANALYZABLE)
  ]);
  const result = buildChatContext(input, 'model', 6000);
  assert.strictEqual(result.allowed.length, 1);
  assert.strictEqual(result.truncated, true);
  assert.ok(result.chars <= 6000, '截断后字符数超过上限');
  assert.strictEqual(result.chars, 4000);
});

test('未超限不截断', () => {
  const { buildChatContext, SecurityLevel } = loadChat();
  const input = chatBase([
    chatItem(SecurityLevel, 'n1', 'note', 'a'.repeat(100), SecurityLevel.LOCAL_ONLY),
    chatItem(SecurityLevel, 'a1', 'anchor', 'b'.repeat(100), SecurityLevel.LOCAL_ONLY)
  ]);
  const result = buildChatContext(input, 'template', 6000);
  assert.strictEqual(result.truncated, false);
  assert.strictEqual(result.allowed.length, 2);
  assert.strictEqual(result.chars, 200);
});

test('丢弃项不带正文', () => {
  const { buildChatContext, SecurityLevel } = loadChat();
  const input = chatBase([
    chatItem(SecurityLevel, 'v1', 'voice', 'MARKER_VOICE_4a7c', SecurityLevel.ANALYZABLE),
    chatItem(SecurityLevel, 's1', 'note', 'MARKER_SEALED_1b9d', SecurityLevel.SEALED),
    chatItem(SecurityLevel, 'm1', 'material', 'MARKER_LOCAL_8e2f', SecurityLevel.LOCAL_ONLY)
  ]);
  const result = buildChatContext(input, 'model', 6000);
  const serialized = JSON.stringify(result.dropped);
  assert.ok(!serialized.includes('MARKER_VOICE_4a7c'), '丢弃记录里出现了对方自述');
  assert.ok(!serialized.includes('MARKER_SEALED_1b9d'), '丢弃记录里出现了封存正文');
  assert.ok(!serialized.includes('MARKER_LOCAL_8e2f'), '丢弃记录里出现了仅本地正文');
  for (const item of result.dropped) {
    for (const key of Object.keys(item)) {
      assert.ok(['kind', 'id', 'reason'].includes(key), `丢弃记录出现多余字段 ${key}`);
    }
  }
});

function loadPicked() {
  const { chatItemOfMaterial, mergePickedMaterials } = require('./out2/review/ChatMaterials');
  return { chatItemOfMaterial, mergePickedMaterials };
}

function pickedMaterial(id, text, level, interactionSource) {
  return {
    id: id,
    eventId: 'ev1',
    kind: 'scene',
    form: '',
    text: text,
    observedAt: 0,
    source: 'direct',
    sourceStance: '',
    interactionSource: interactionSource || '',
    level: level,
    revisionOf: '',
    deleted: false,
    createdAt: 0
  };
}

test('勾选材料进入下一轮可分析上下文', () => {
  const { buildChatContext, SecurityLevel } = loadChat();
  const { mergePickedMaterials } = loadPicked();
  const entry = [chatItem(SecurityLevel, 'n1', 'note', '入口记录', SecurityLevel.ANALYZABLE)];
  const merged = mergePickedMaterials(entry, [
    pickedMaterial('em_1', '勾选的现场', SecurityLevel.ANALYZABLE, '')
  ]);
  const result = buildChatContext(chatBase(merged), 'model', 6000);
  assert.ok(result.allowed.some((item) => item.id === 'em_1'), '勾选的可分析材料没有进入 allowed');
  assert.ok(result.allowed.some((item) => item.id === 'n1'), '入口记录被挤掉');
});

test('勾选对方自述材料仍被丢弃', () => {
  const { buildChatContext, SecurityLevel } = loadChat();
  const { mergePickedMaterials } = loadPicked();
  const merged = mergePickedMaterials([], [
    pickedMaterial('em_v1', '对方说过的话', SecurityLevel.ANALYZABLE, 'stated')
  ]);
  for (const provider of ['template', 'mock', 'model']) {
    const result = buildChatContext(chatBase(merged), provider, 6000);
    assert.ok(!result.allowed.some((item) => item.id === 'em_v1'), `${provider} 放行了对方自述材料`);
    assert.ok(result.dropped.some((item) => item.kind === 'voice' && item.id === 'em_v1'),
      `${provider} 丢弃记录缺少 voice`);
  }
});

test('勾选封存材料仍被丢弃', () => {
  const { buildChatContext, SecurityLevel } = loadChat();
  const { mergePickedMaterials } = loadPicked();
  const merged = mergePickedMaterials([], [
    pickedMaterial('em_s1', '封存现场', SecurityLevel.SEALED, '')
  ]);
  for (const provider of ['template', 'mock', 'model']) {
    const result = buildChatContext(chatBase(merged), provider, 6000);
    assert.strictEqual(result.allowed.length, 0, `${provider} 放行了封存材料`);
    assert.ok(result.dropped.some((item) => item.kind === 'material' && item.id === 'em_s1'),
      `${provider} 丢弃记录缺少封存材料`);
  }
});

test('未勾选材料时入口上下文不变', () => {
  const { buildChatContext, SecurityLevel } = loadChat();
  const { mergePickedMaterials } = loadPicked();
  const entry = [
    chatItem(SecurityLevel, 'n1', 'note', '入口记录', SecurityLevel.ANALYZABLE),
    chatItem(SecurityLevel, 'r1', 'material', '入口运行', SecurityLevel.LOCAL_ONLY)
  ];
  const merged = mergePickedMaterials(entry, []);
  assert.deepStrictEqual(merged, entry);
  const before = buildChatContext(chatBase(entry), 'model', 6000);
  const after = buildChatContext(chatBase(merged), 'model', 6000);
  assert.deepStrictEqual(after.allowed.map((item) => item.id), before.allowed.map((item) => item.id));
});

if (failures.length > 0) {
  console.error(`FAILED ${failures.length} / ${passed + failures.length}`);
  for (const failure of failures) {
    console.error(`  - ${failure}`);
  }
  process.exit(1);
}

console.log(`PASSED ${passed} / ${passed}`);
