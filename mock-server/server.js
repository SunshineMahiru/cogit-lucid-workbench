'use strict';

const fs = require('fs');
const http = require('http');
const path = require('path');

const PORT = process.env.PORT ? Number(process.env.PORT) : 4523;

const FIXTURES = {
  '/stats-12m.json': 'stats-12m.json',
  '/calibration-exercises.json': 'calibration-exercises.json'
};

const PROMPTS = {
  week: [
    { id: 'pw_1', text: '这一周哪件事最消耗你？', category: 'energy' },
    { id: 'pw_2', text: '哪次判断事后被证明是对的？', category: 'judgement' },
    { id: 'pw_3', text: '如果重来一次，你会先确认什么？', category: 'action' }
  ],
  month: [
    { id: 'pm_1', text: '这个月反复出现的模式是什么？', category: 'pattern' },
    { id: 'pm_2', text: '哪条价值锚点被引用得最多？', category: 'anchor' },
    { id: 'pm_3', text: '下个月准备停止做什么？', category: 'action' }
  ]
};

function sendJson(response, status, payload) {
  const body = JSON.stringify(payload);
  response.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store'
  });
  response.end(body);
}

/** Serves one read-only fixture from docs/mock so charts work without public network. */
function sendFixture(response, name) {
  fs.readFile(path.join(__dirname, '..', 'docs', 'mock', name), 'utf8', (error, body) => {
    if (error) {
      sendJson(response, 500, { error: 'fixture unavailable' });
      return;
    }
    response.writeHead(200, {
      'Content-Type': 'application/json; charset=utf-8',
      'Cache-Control': 'no-store'
    });
    response.end(body);
  });
}

function readBody(request) {
  return new Promise((resolve) => {
    let body = '';
    request.on('data', (chunk) => {
      body += chunk;
    });
    request.on('end', () => {
      resolve(body);
    });
  });
}

function mockCandidates() {
  return {
    candidates: [
      {
        anchorId: '',
        gap: '本地模拟：解释里缺少可核对的时间点',
        prompt: '能否补一个具体日期、次数或时长？'
      },
      {
        anchorId: '',
        gap: '本地模拟：目前只有一种解释',
        prompt: '如果这条解释是错的，最可能错在哪一步？'
      }
    ]
  };
}

const server = http.createServer((request, response) => {
  const url = new URL(request.url, `http://localhost:${PORT}`);

  if (url.pathname === '/health') {
    sendJson(response, 200, { status: 'ok' });
    return;
  }

  if (FIXTURES[url.pathname] !== undefined) {
    sendFixture(response, FIXTURES[url.pathname]);
    return;
  }

  if (url.pathname === '/review-prompts') {
    const period = url.searchParams.get('period') === 'month' ? 'month' : 'week';
    sendJson(response, 200, { prompts: PROMPTS[period] });
    return;
  }

  if (request.method === 'POST' && url.pathname === '/llm/complete') {
    readBody(request).then(() => {
      sendJson(response, 200, {
        model: 'mock-local',
        content: JSON.stringify(mockCandidates())
      });
    });
    return;
  }

  if (request.method === 'POST' && url.pathname === '/v1/chat/completions') {
    readBody(request).then(() => {
      sendJson(response, 200, {
        model: 'mock-openai-compatible',
        choices: [{ message: { content: JSON.stringify(mockCandidates()) } }]
      });
    });
    return;
  }

  sendJson(response, 404, { error: 'not found' });
});

server.listen(PORT, '0.0.0.0', () => {
  console.log(`mock server listening on http://127.0.0.1:${PORT}`);
});
