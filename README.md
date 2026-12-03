<h1 align="center">cogit-lucid-workbench</h1>

<p align="center">A local-first HarmonyOS workbench that turns the metacognition loop — record, review, calibrate, check against anchors — into a daily habit.</p>

<p align="center">
  <a href="./README.md">English</a> | <a href="./README.zh-CN.md">简体中文</a>
</p>

<p align="center">
  <a href="./LICENSE"><img src="https://img.shields.io/badge/License-AGPL--3.0-22C55E?style=flat-square" alt="License: AGPL-3.0"></a>
  <img src="https://img.shields.io/badge/HarmonyOS-ArkTS-3776AB?style=flat-square" alt="HarmonyOS ArkTS">
  <img src="https://img.shields.io/badge/API-26-4B5563?style=flat-square" alt="API 26">
  <img src="https://img.shields.io/badge/version-1.0.0-F59E0B?style=flat-square" alt="Version 1.0.0">
</p>

## Overview

`cogit-lucid-workbench` joins cogit and lucid. cogit is the Latin cogito (I think), the word at the centre of Descartes's "Cogito, ergo sum" (I think, therefore I am) in *Meditations on First Philosophy*; lucid means clear and luminous. Put together, they read as making thinking clear.

The project began as an attempt to turn two lines of thought into a daily habit: metacognition and existentialism. Metacognition is thinking about thinking — noticing how you judge, then adjusting how you judge. Existentialism asks a different question: people have no pre-given nature and define themselves through freedom and choice, and handing that choice to circumstance, custom, or "this is just who I am" is what Sartre called bad faith. Metacognition supplies the method of recording and review; existentialism explains why the exercise is worth doing.

In the app, the two lines map onto recording and review. Notes and predictions freeze the judgment, confidence, reason and settlement date at the moment of writing; a decision keeps its options and the choice made. When the date arrives the judgment is checked, and the weekly review tests the explanation against the value anchors. What was judged then, and what changed later, both stay in the record.

cogit-lucid-workbench is a single-module HarmonyOS application. The launcher keeps the repository name; inside the app the four root positions are titled 痕迹, 省察, 限度 and 我的, with no separate product title. It keeps what you noticed, decided and predicted, plus how you reviewed it, in a local database, and carries those records into the next round; it suits people who already review their weeks and want earlier judgments to stay checkable.

Three choices set it apart from a journal:

- **A prediction freezes on save.** Target, judgment, confidence, reason, and settlement date are written once. Settlement records one of five outcomes, and only a hit or a miss enters the hit rate; a later edit appends a version instead of overwriting the call that was made.
- **The model stays opt-in.** Records sit in the on-device database. The review agent reads them only after you switch to mock or model mode, and every send asks you to confirm the scope first. The API key is kept in the system asset store.
- **An anchor is revised, never overwritten.** Editing an anchor writes a new version with a stated reason and retires the old one; a retired version stops appearing in new reviews, while past reviews keep the version they quoted.

The interface is Chinese only. The four position titles and the page titles read through the lexicon (`settings/Terms.ts`), and the launcher label comes from `AppScope/resources/base/element/string.json`.

The app opens on a four-position shell: `痕迹`, `省察`, `限度` and `我的`, four equal tabs in that fixed order. The floating capsule stays visible, a tap swaps the content without a slide, and record pages push over it. `痕迹` carries the date, one-line capture, today's line, the recent traces, a due gate or letter line and the reread card; `省察` is the second tab and opens the six-zone session (some export headings still read 复盘); `限度` gathers the body readings, the six cost dimensions, the gates still outside their date and the monitor-strength line; `我的` holds the identity card, four shortcuts, the figure grown from the year's traces and the grouped entries. Every other entry — predictions, chat, the other person, all traces, free writing, rings and the mine position — lives in the `更多` sheet of 痕迹.

## Project status

The build covers the record modules the method needs — notes with experience materials, predictions and five settlement outcomes, six-zone reviews with an optional agent, relations and the other person, versioned anchors, status readings, claims and model versions, acts and rules, and time-sealed gates — plus plans that organise them: a goal, optional projects, seven-day nodes, and a checklist. Reviews can record one main decision with reason, action, commitment, relation, and look-back date; old four-step reviews stay read-only. The goal page adds a deadline ring, a one-square-per-week rhythm strip, week and month views, a carry-over line, and a split of linked records by module. Settings carry security levels, model tiers and observation rules, Markdown export writes the chosen record set, backup and restore hand a `.cogitbackup` file to the system save dialog, and the analytics cards compute local statistics; an optional collapsed reference can load the synthetic remote sample, and a calibration-practice block loads synthetic exercises.

Records live in an encrypted `relationalStore` database (53 tables). If the store cannot be opened on a device, the affected cards and lists show their own error and retry state instead of writing plaintext; only runs without `relationalStore` — the DevEco Previewer reports code 801 — fall back to the in-memory preview data, and preview values stay inside the session.

The app is one module, targets and requires API 26 (`targetSdkVersion` and `compatibleSdkVersion` 26.0.0), declares `phone`, `tablet` and `2in1` as device types, and ships a light and a dark palette that follow the system colour mode. The tree holds 53 page files, 76 component files and 50 route names. The device suite has 140 cases across 23 files; all 140 pass on the emulator. The local check scripts cover the pure functions and services, and both are described under Tests. Known limits: the interface is Chinese only, the optional remote samples are synthetic, model modes need your own endpoint and key, and page-background pictures are stored by settings but not rendered by the current shell.

## Features

| Feature | What it gives you |
|---|---|
| Frozen prediction log | Target, judgment, confidence 0-100, reason, and a settlement date written once; settlement records one of five outcomes, and only hit or miss enters the rate. |
| Hit-rate statistics | Overall rate and a six-month monthly trend drawn with `@ohos/mpchart`; only hit and miss enter the rate, and the other outcomes are listed separately. |
| Analytics cards | Six local cards answer the review questions: calibration and hit rate, horizon and confidence buckets, explanation-to-scene ratio, evidence sources, correction response, and revision quality. Each card's explanation, verdict and footnote stay collapsed behind `说明`; an optional remote reference chart is collapsed at the bottom. |
| Calibration practice | A `校准练习` block in the analytics dashboard loads synthetic exercises through the same mock → Gitee → GitHub chain and scores each answer against the stated outcome; attempts stay in Preferences and never enter an export or a model request. |
| Four-position shell | `痕迹`, `省察`, `限度` and `我的` share one floating capsule as four equal tabs; `省察` is the second tab and opens the session. Record pages cover the bar and return to the position that opened them. |
| One trace surface | The trace position keeps the date, one-line capture, today's line from the author's own old traces, the latest three traces, a due gate or letter line, and one older record to reread. |
| More sheet | Predictions, chat, the other person, rings, the full trace list, free writing and the mine position open from `更多`; the rings and free-writing rows leave the sheet when their switch is off. |
| Limit at a glance | The limit position reads the body card, the six cost dimensions for the week, the gates still sealed by time and the monitor-strength line; each card fails and retries on its own, and a preview run fills the body card with sample readings and leaves the rest on their empty state. |
| Mine at a glance | The identity card, four shortcuts, the figure grown from the year's traces, and rows for rings, the lexicon, the analytics dashboard and export sit on `我的`; the rings and encounter rows follow their switches. |
| Decoration switches | Daily line, rings, encounter, free thinking, quiet room and the mine figure can each be turned off; a closed entry leaves the control tree instead of turning grey. |
| Encrypted local store | All 53 tables live in an encrypted `relationalStore` database. If the store cannot be opened, each surface shows its own failure state with a retry instead of writing plaintext. |
| Previewer fallback | Only where `relationalStore` is missing — the DevEco Previewer reports code 801 — traces, the body card and the analytics cards read the in-memory preview store. |
| Six-zone review | Scene and existing action, relation and main contradiction, current model, multi-source correction, cost and motivation, adjustment and revision. The scene zone is the lower bound: fill it, or cite at least one material, and the review can be saved; the other five zones stay optional. Anchors are ticked in the relation zone. Old four-step reviews stay read-only. |
| Plan ladder | A goal, an optional project group, seven-day nodes, and a checklist. Only one goal is primary; closing a node carries unfinished items into the next week and writes a review draft. The goal page adds a deadline ring, a one-square-per-week rhythm strip, week and month views, a carry-over rate line, and a link split by module. |
| Chat with context | A `对话` page answers in the template, mock or model tier; notes, materials, anchors and claims can ride along. On a mock or model call, sealed records, local-only text and the other person's words are dropped, and the confirm sheet reports how many items were excluded. |
| Two-way record links | A plan node picks records from the six linkable modules, and each of those detail pages can attach itself to a plan node. |
| Disclosure tiers | Each relation carries a friendly, sincere, or transparent tier that sets how far a statement may travel; an interaction entry records whether it is your observation, the other person's stated words, a joint practice, or your inference. |
| Threshold readings | By default, sleep below 6.5 hours, zero exercise, or one late-night alert raises a flag on the status panel; the sleep and alert thresholds are configurable. |
| Markdown export | Nine sections render into one Markdown file — events, decisions, relations, predictions, anchors, status readings, reviews with their costs and evidence, plans, and private concepts — written to the sandbox first and then handed to the system save dialog; plan links to sealed records print a placeholder instead of their titles. |
| Backup and restore | Rows, identity and settings travel in one `.cogitbackup`, with page backgrounds only when the backup switch is on; sealed records stay on the device, the current database is copied aside before a restore, and the API key never enters the bundle. |
| Mine identity card | Avatar, nickname, signature, and a hand-written title sit in `我的`, with entries for the identity editor and settings. |

## Architecture

The dependency direction runs from interaction down to storage. Pages and views call domain services; services read and write through `db/`; model types are shared by every layer. `analysis/` holds pure rules with no device APIs, so it can be tested on its own. `network/` sits on the prompt, model-tier and remote-sample paths. `app/` holds cross-page buses for refresh events and the database health state.

```mermaid
flowchart TB
  subgraph interaction["Interaction"]
    surface["pages · views · components · navigation"]
  end
  subgraph domain["Domain"]
    services["note · prediction · review · anchor<br/>relation · status · plan · gate · act · rule"]
    rules["analysis — pure rules"]
  end
  subgraph records["Records"]
    store["db — 53 tables, 32 DAOs<br/>settings · export"]
  end
  subgraph model["Model"]
    types["entity types · enums · factories"]
  end
  network["network — prompt, model and sample paths"]

  surface --> services
  services --> store
  store --> types
  rules -.-> services
  network -.-> services
```

`network/` sits outside this flow: it serves the review-prompt panel, the model tiers and the two remote sample fetches. The template tier makes no model call; only the prompt panel may still try the mock host.

- ArkTS pages with state management V2 (`@ComponentV2`, `@Local`, `@Param`); entity models and services in plain TypeScript.
- Navigation with `NavPathStack`; 50 route names live in `entry/src/main/ets/navigation/Routes.ts`, and a new page only adds a branch to `Index.pageMap`. The tree holds 53 page files and 76 reusable components.
- `pages/Index.ets` hosts `HdsNavigation`; `pages/WorkbenchShell.ets` owns the four-position `HdsTabs` shell, the `省察` tab that opens the review session, and the translucent capsule that follows the system light and dark mode.
- `relationalStore` is the single source of truth and is encrypted; `Preferences` keeps non-secret options, the model key sits in the system asset service, and `fileIo` writes the Markdown export.
- `@ohos/mpchart` 3.1.0-rc.0 is the only runtime dependency. Icons come from system glyphs rather than an icon pack.
- `components/charts/` wraps mpchart for lines, bars, and pies, and draws the heatmaps on Canvas. `network/RemoteStatsRepository` and `network/ExerciseRepository` read their JSON from the local mock first, then Gitee, then GitHub.
- `preview/` supplies in-memory demo data as a supplementary Previewer path; no page reads it while the database is available. Acceptance runs on an emulator or a real device, not the Previewer.
- `profile/` backs the identity card in `我的`: nickname, signature and title are three text fields stored through Preferences alongside the avatar path, while the avatar image runs a separate 320 px square pipeline.

## Usage Example

`痕迹` opens with the date, one-line capture, today's line, the latest traces and the reread card. `省察`, the second tab, opens the review session; `限度` gathers the body, cost and gate cards; `我的` holds the identity card, the shortcuts and the grouped entries. In the steps below those four names refer to the root positions; record pages open over the capsule and return to the position that opened them.

### Write one trace

1. Open `痕迹`, type one sentence and tap `记下`.
2. The sentence appears at once under `最近痕迹`. The `今日一签` line above it comes from the author's own older traces and disappears when the switch is off or no line qualifies.
3. Tap a row to open its detail, or tap `更多` → `全部痕迹` to browse and filter the full list.

Expected result: a saved line survives the tab switch and a restart; a sealed record shows only its level and date in the list.

### Run one review

1. Tap `省察`, the second tab. Pick week or month; each tab keeps its own draft.
2. Work through the six zones: scene and existing action, relation and main contradiction, current model, multi-source correction, cost and motivation, adjustment and revision.
3. Fill the scene zone, or cite at least one material, to enable saving; the other five zones stay optional, and an entirely blank review is not saved.
4. In the relation zone, tick the value anchors that apply and check the explanation against them.
5. From the run menu, `本周结算` opens the weekly settlement, `历史` keeps past sessions, and `已放下` lists the abandoned runs.

### Read the limit

1. Open `限度`; the body card, the six cost dimensions, the gate card and the monitor-strength line sit on one screen.
2. Each card loads and fails on its own: a failed read shows `没有读出来。` with its own `重试`, while the other cards keep their data.
3. In the DevEco Previewer the body card shows sample readings and the cost and gate cards settle on their empty state; no card stays on a skeleton.
4. Tap `监控强度` to open the app's own demand level and lower it.

### Use the mine position

1. Open `我的`: the identity card, four shortcuts (`速记`, `判断`, `计划`, `设置`), the figure grown from the year's traces, then the grouped entries.
2. `数据看板` and `导出与备份` are separate rows; the first opens the analytics dashboard, the second the settings page where export and backup live.
3. The rows for `年轮` and `偶然相遇` follow their switches in settings and leave the page when turned off.
4. Tap `编辑` on the identity card to change the avatar, nickname, signature and title.

### Take the records out

Settings → `导出` writes the whole record set to `cogit-export-YYYYMMDD-HHMM.md`, then opens the system save dialog so it can be copied to a folder you pick; cancel that dialog and the file stays in the sandbox, with the name, character count and record count still shown, and `分享` can send it out later. Sealed records are left out, a plan link to a sealed record prints `已封存记录`, and a plan with an end date adds one `结束：` line. A private-concepts section appears at the end only after you have renamed at least one term in `我的词典`.

## Screens

Captured on a Mate 70 Pro emulator, light and dark; every record is synthetic.

| Screen | Light | Dark |
| :--- | :---: | :---: |
| **Trace** | <img src="./docs/images/shell/trace-light.jpeg" width="300" alt="Trace in light mode: the capture bar, a date line, three recent traces, a closed gate line, the reread card, and the four-position bar"> | <img src="./docs/images/shell/trace-dark.jpeg" width="300" alt="Trace in dark mode: the same capture bar, recent traces, gate line and reread card on the dark palette"> |
| **Limit** | <img src="./docs/images/shell/limit-light.jpeg" width="300" alt="Limit in light mode: body readings with the sleep line flagged, the six cost dimensions for the week, and two gates still outside their date"> | <img src="./docs/images/shell/limit-dark.jpeg" width="300" alt="Limit in dark mode: the same body readings, cost totals and open gates on the dark palette"> |
| **Mine** | <img src="./docs/images/shell/mine-light.jpeg" width="300" alt="Mine in light mode: the identity card, four shortcuts, the figure grown from the year's traces, and three rows for rings, the lexicon, and data with export"> | <img src="./docs/images/shell/mine-dark.jpeg" width="300" alt="Mine in dark mode: the same shortcuts, year figure and three rows, with the identity card clipped under the title bar on the dark palette"> |

## Quick Install

### Requirements

- DevEco Studio with the HarmonyOS SDK that contains API 26 (`targetSdkVersion` and `compatibleSdkVersion` 26.0.0).
- A HarmonyOS emulator or a device. `deviceTypes` declares `phone`, `tablet` and `2in1`.
- Node.js only if you want the local mock server. The hvigor command below uses the Node.js bundled with DevEco Studio.

### Get the code

```bash
git clone git@github.com:SunshineMahiru/cogit-lucid-workbench.git
cd cogit-lucid-workbench
```

A mirror is served from `git@gitee.com:theangelnextdoor/cogit-lucid-workbench.git`.

### Install dependencies

Open the project in DevEco Studio and let Sync finish. The runtime dependency is `@ohos/mpchart` 3.1.0-rc.0; `@ohos/hypium` and `@ohos/hamock` are dev-only for tests. All three are declared in `oh-package.json5`.

A command line build is possible from the project root:

```bash
node "<DevEco Studio>/tools/hvigor/bin/hvigorw.js" assembleHap --mode module -p product=default --no-daemon
```

Point `DEVECO_SDK_HOME`, `NODE_HOME`, and `JAVA_HOME` at the DevEco toolchain first. Artifacts land in `entry/build/default/outputs/default/`. The tracked profile has no signing config, so a build without a local signing file produces `entry-default-unsigned.hap`.

## Quick Start

1. Open the project in DevEco Studio and wait for Sync to finish.
2. Start a phone emulator or connect a phone.
3. Select the `entry` module and run. DevEco signs with the debug certificate when automatic signing is on; otherwise add `signing/signing.local.json` first (see Signing).
4. Open `痕迹`, write one line in the capture bar, and tap `记下`. The same editor is reachable from `我的` → `速记`.
5. The line appears under `最近痕迹`; tap `更多` → `全部痕迹` to browse everything.
6. Open `我的` → `数据看板`; the local cards render from your records, or from built-in samples while the device has none. Tap `说明` on a card to read its explanation.

Expected result: one trace appears both in the recent list and in the full list, and the today's line above the list stays hidden until the author has an eligible older trace.

The DevEco Previewer is a supplementary path, not the acceptance environment: it has no `relationalStore`, so traces read the in-session capture store and the limit and analytics cards fall back to their preview or empty state. Use an emulator or a device to verify real data.

## Configuration

### Mock server and endpoint routing

The review prompt panel, the local mock completion tier, the chat page's mock tier, and the two JSON fixtures all read from the zero-dependency Node server in `mock-server/`.

```bash
node mock-server/server.js
```

It listens on `0.0.0.0:4523`. Change the port through the environment: `PORT=8080 node mock-server/server.js`.

| Method | Path | Response |
|---|---|---|
| GET | `/health` | `{ "status": "ok" }` |
| GET | `/review-prompts?period=week` | `{ "prompts": [...] }`; `period=month` returns monthly prompts |
| GET | `/stats-12m.json` | The synthetic twelve-month stats fixture from `docs/mock/` |
| GET | `/calibration-exercises.json` | The synthetic calibration exercises from `docs/mock/` |
| POST | `/llm/complete` | Mock completion used by the local mock mode |
| POST | `/v1/chat/completions` | OpenAI-compatible; the app reads `choices[0].message.content` |

Request URLs come from four places:

- Review prompts: read the base URL in settings, drop a trailing `/v1`, and the rest is the mock root. With untouched settings that is `http://localhost:4523`.
- Review agent's local mock: fixed at `http://localhost:4523/llm/complete` in `network/ApiConfig.ts`; settings do not affect this path.
- Chat page's local mock: derives its host from the same base URL, so it follows the setting.
- Model mode: the base URL is used as it stands, and the client appends `/chat/completions`.

| Environment | Reaches `localhost:4523` | What to do |
|---|---|---|
| DevEco Previewer | Yes | The default URL works |
| Emulator | No, `127.0.0.1` is the emulator itself | `hdc rport tcp:4523 tcp:4523`, which carries prompts, both mock tiers and the fixtures; pointing the base URL at the host works too |
| Phone | No | Prompts follow the host address in settings and fall back to three local ones when none is set. The review agent's local mock is fixed to localhost, so use model mode there; the chat page's mock and the two fixtures follow the base URL or their fallback hosts |

Worth knowing:

- Cleartext HTTP is off by default. `entry/src/main/resources/base/profile/network_config.json` allows `127.0.0.1` and `localhost` only. A phone reaching the mock server over HTTP needs its host address added there; keep that line out of commits.
- Timeouts differ per call: 5 seconds for prompts, 8 for the local mock completion, 20 for model mode.
- `hdc rport` lasts for the current connection; run it again after an emulator restart.

### Analytics reference data

The six analytics cards compute from the local database. Two optional blocks read the static JSON in `docs/mock/` of the public repository: the collapsed `远端参考` chart and the `校准练习` list. No key is involved.

| File | Content |
|---|---|
| `stats-12m.json` | Twelve monthly points, plus one detail block per month: calibration, outcomes, confidence, horizon, readings, coverage, sleep buckets, interactions, and activity cells |
| `calibration-exercises.json` | Synthetic exercises: prompt, five probability choices, outcome, and an explanation |

Base URLs:

- Gitee: `https://gitee.com/theangelnextdoor/cogit-lucid-workbench/raw/main/docs/mock/`
- GitHub: `https://raw.githubusercontent.com/SunshineMahiru/cogit-lucid-workbench/main/docs/mock/`

`RemoteStatsRepository` and `ExerciseRepository` try the local mock first, then Gitee, then GitHub, adding a cache-busting `t` parameter. The first feeds one line chart in the reference block; the second fills the practice block. Neither touches the six local cards. If all three hosts fail, the block keeps its error text and a retry action.

### Identity card

| Item | Detail |
|---|---|
| Entry | `我的` → `编辑` on the identity card |
| Fields | Nickname up to 12 characters, signature 24, title 8; an empty title falls back to `未命名`, while an empty nickname stays empty |
| Avatar | Gallery, camera, or the file picker; centre-cropped to a 320×320 PNG in `${filesDir}/profile`; replacing it deletes the previous file |
| Storage | Preferences store `cogit_profile`; none of the fields is secret |
| Refresh | The card reloads whenever `我的` becomes active and after the editor returns |

### Review agent modes

| Mode | What it calls | Notes |
|---|---|---|
| Template | No model call | Default. The prompt panel may still try the mock host and falls back to three local prompts |
| Local mock | `http://localhost:4523/llm/complete` | No key required. The address is fixed, so this mode cannot reach a host from a phone; use model mode there |
| Model | `{base URL}/chat/completions` | Needs a base URL, a model name, and an API key |

Defaults: base URL `http://localhost:4523/v1`, monthly budget 30 yuan, capped at 500. The model picker offers `GLM-4.7-Flash` and `DeepSeek V4-Flash`, the former by default.

The API key goes into the system asset store, and the Preferences entry stays empty. If the asset store cannot be written, saving fails instead of falling back to plaintext. The key never enters an export.

Budget 0 leaves template mode as the only option: local mock and model mode both skip the request and fall back. Cost is estimated from character counts and recorded in a monthly ledger. An exhausted budget or a failed request falls back the same way.

### Security levels

| Level | Default for new records | Enters LLM context | Enters export |
|---|---|---|---|
| `analyzable` | No | Yes, in mock or model mode | Yes |
| `local_only` | Yes | No | On request |
| `sealed` | No | No | No |

A level is chosen per record. The default in settings applies to records created after the change; it does not rewrite what already exists.

### Signing

The tracked `build-profile.json5` keeps `signingConfigs` empty on purpose. At build time, `hvigorfile.ts` looks for `signing/signing.local.json` and injects the `default` signing config when the file is there. That file, along with `*.p12`, `*.cer`, and `*.p7b`, sits in the ignore list, so a fresh clone builds an unsigned HAP.

To sign locally:

1. Copy `docs/signing.local.example.json` to `signing/signing.local.json`.
2. Fill in the certificate, profile, and keystore paths, plus the DevEco-encrypted `keyPassword` / `storePassword` values. Those two are ciphertext in the documented format; keep them that way unless the local hvigor version happens to accept plaintext.
3. Build again and check for `entry-default-signed.hap` under `entry/build/default/outputs/default/`.

### Export

Settings writes one Markdown file covering events, decisions, relations, predictions, anchors, status readings, review results, plans, and private concepts, named like `cogit-export-20261027-0845.md`. `导出并另存为` opens the system save dialog and copies the file to the folder you pick; cancel it and the file stays in `${filesDir}/exports`, where `分享` can still send it out; only the ten newest exports are kept, and older ones are removed on the next export.

Sealed records are dropped. A plan link that points at a sealed record prints `已封存记录` in place of a title. A plan with an end date gets an extra `结束：` line. The private-concepts section lists only the terms you renamed and disappears when you have renamed none.

### Backup and restore

| Item | Detail |
|---|---|
| Entry | Settings → `数据管理` → `备份并另存` / `恢复备份` |
| What a backup is | A `cogit-backup-<timestamp>.cogitbackup` file: JSON carrying every table's rows, the identity and avatar, and settings; stored page-background files join only when `备份包含背景图片` is on. Rows at the `sealed` level are left out, and a restore keeps the sealed rows already on the device |
| Saving it | A system save dialog opens straight away; pick a folder. Cancel it and the app reports `已生成备份，但未另存` |
| Restore order | Version and database are validated, the current database is copied to `pre-restore-*.db`, then database, identity and settings come back, followed by any backgrounds the bundle carries, and the open tab refreshes |
| Left out | The API key. The field is emptied before packing and the restore writes non-secret options only, so enter it again on the new phone |

The same card holds `清空全部数据`: the first tap turns it into `确认清空`, and the second one deletes. It wipes every row in the 53 tables, settings, identity, background pictures, the exported and backup files inside the sandbox, and the API key; files already saved elsewhere on the device are left alone.

## Project Layout

```text
cogit-lucid-workbench/
├── AppScope/                       bundle name, version, launcher icon
├── entry/                          the only module
│   ├── src/main/
│   │   ├── ets/
│   │   │   ├── entryability/       app entry, opens the database
│   │   │   ├── pages/              53 page files; Index.ets holds the route table and WorkbenchShell.ets the four-position shell
│   │   │   ├── views/              position views and shared list and analytics bodies
│   │   │   ├── components/         76 reusable pieces
│   │   │   │   └── charts/         line, bar, pie wrappers, Canvas heatmap
│   │   │   ├── navigation/         route names and parameter types
│   │   │   ├── model/              entity types, enums, factories, demo data
│   │   │   ├── data/               home snapshot helpers for the retired workbench
│   │   │   ├── app/                database health, tab/home/identity refresh buses, back guard
│   │   │   ├── preview/            demo data for the previewer
│   │   │   ├── profile/            identity store and avatar pipeline
│   │   │   ├── note/               quick notes, templates, drafts, checks
│   │   │   ├── prediction/         predictions and settlement
│   │   │   ├── review/             review flow and the agent
│   │   │   ├── anchor/             value anchors
│   │   │   ├── relation/           people and relations
│   │   │   ├── status/             status readings
│   │   │   ├── plan/               goals, week nodes, chart inputs
│   │   │   ├── analysis/           rules, analyzers, date and metric helpers, LLM adapters
│   │   │   ├── db/                 53 table statements, 32 DAOs, tolerant JSON
│   │   │   ├── settings/           options, backgrounds, asset-store key, budget ledger
│   │   │   ├── export/             Markdown sections and the file writer
│   │   │   ├── network/            prompt, stats and exercise repositories, HTTP, LLM clients
│   │   │   └── theme/              font, radius and spacing scales, system colour mapping
│   │   └── resources/              base and dark resource sets, network config
│   ├── src/test/                   Hypium unit tests
│   └── src/ohosTest/               device tests, including the analytics UiTest flow
├── mock-server/                    zero-dependency Node mock server
├── hvigor/                         builder config
├── signing/                        local signing config and material (ignored)
├── docs/                           screenshots, dashboard and exercise JSON, signing template
├── build-profile.json5             SDK versions, product, build modes
├── hvigorfile.ts                   build script that injects local signing
├── oh-package.json5                dependencies
├── code-linter.json5               static check rules
└── LICENSE                         AGPL-3.0
```

A new page touches three places: add the name in `navigation/Routes.ts`, drop the page file into `pages/`, and wire it into `pageMap` in `pages/Index.ets`. A new root position also needs an entry in `navigation/TabItems.ts` and a content block in `pages/WorkbenchShell.ets`.

## Tests

Cases live in three places: `entry/src/test` holds local unit tests that run on the computer, `entry/src/ohosTest` holds a device suite that needs an emulator or a phone, and `.test/` holds plain Node scripts that compile the TypeScript sources and exercise the domain layer without any HarmonyOS runtime.

| Suite | File | Cases | Covers |
|---|---|---|---|
| Local unit | `src/test/*.test.ets` | 30 | Prediction, cost, review, plan and subtraction helpers; schema checks; payload handling |
| Device | `src/ohosTest/ets/test/*.test.ets` | 140 (the 3 flow cases included) | The same local rules on device, plus records, the four positions, analytics, other, plans, gates and export. Emulator result: 140 pass |
| Device · flow | `src/ohosTest/ets/test/UiFlow.test.ets` | 3 (subset of the 140) | Trace root visible, mine and settings model tiers, analytics dashboard and return |
| Node scripts | `.test/check.js`, `service-check.js`, `export-check.js`, `agent-check.js`, `privacy-check.js` | 456 + service/export/privacy/agent | Date and metric helpers, cost ledger, settings sanitising, tolerant JSON, services, export and review agent fallbacks; `plan-check.js` runs the plan factories separately |

Local unit tests:

```bash
node "<DevEco Studio>/tools/hvigor/bin/hvigorw.js" test -p module=entry --no-daemon
```

The Node scripts compile the TypeScript sources into `.test/out2` first, then run each file; they need no emulator and no `ohpm` install:

```bash
tsc -p .test/tscheck/tsconfig.emit.json
node .test/check.js
node .test/service-check.js
node .test/export-check.js
node .test/agent-check.js
node .test/privacy-check.js
node .test/plan-check.js
```

The device suite needs both HAPs installed before `aa test` can take over:

```bash
node "<DevEco Studio>/tools/hvigor/bin/hvigorw.js" assembleHap --mode module -p module=entry@ohosTest -p product=default --no-daemon
hdc install -r entry/build/default/outputs/default/entry-default-signed.hap
hdc install -r entry/build/default/outputs/ohosTest/entry-ohosTest-signed.hap
hdc shell aa test -b com.sunshinemahiru.cogitlucid -m entry_test -s unittest OpenHarmonyTestRunner -w 10000
```

Emulator result: `Tests run: 140, Failure: 0, Error: 0, Pass: 140`.

Two things that trip people up: `hvigorw test` runs on Windows and macOS only, not on Linux; and `aa test` defaults to a 5 second timeout, which the flow cases outrun, so `-w 10000` raises it to ten.

## Documentation

| Topic | What it covers | Link |
|---|---|---|
| Mock server | Endpoints, addressing, and the previewer versus emulator note | [mock-server/README.md](./mock-server/README.md) |
| Signing template | Placeholder config for `signing/signing.local.json` | [docs/signing.local.example.json](./docs/signing.local.example.json) |

## FAQ

**Where do records live, and do they leave the device?**
All 53 tables sit in the local `relationalStore`, encrypted as a whole with a key the system manages. Template mode makes no model call; the review prompt panel may still request prompts from the configured mock host and fall back to local ones. Once model mode is on, only `analyzable` text reaches the base URL you entered. `sealed` records enter neither the model context nor an export.

**How do I move records to a new phone?**
Settings → `数据管理` → `备份并另存` produces a `.cogitbackup` file carrying row-level records, the identity and settings, plus background pictures when that switch is on. Install the app on the new phone and pick `恢复备份`; a `pre-restore-*.db` copy is kept before anything is overwritten. The API key does not travel with the backup, so enter it again.

**Where does the exported Markdown go?**
`导出并另存为` opens the system save dialog, and the file lands in whatever folder you pick. Cancel the dialog and it stays in `${filesDir}/exports`, where `分享` can still send it out; the folder keeps the ten newest exports.

**The previewer shows demo data or a database error.**
The DevEco previewer does not provide `relationalStore`. In the previewer, traces read the in-session capture store, the limit body card shows sample readings, and the analytics cards use the in-memory preview data. On a device without a working store, each card and list shows its own failure state with a retry instead of writing plaintext. Use an emulator or a device to see real records.

**The analytics cards show example data.**
The six cards compute from local records; while the device has none they use built-in synthetic samples and label them as demo data. The optional `远端参考` block reads `docs/mock/stats-12m.json` from the local mock first, then Gitee, then GitHub, and only feeds its own line chart. `校准练习` fetches `docs/mock/calibration-exercises.json` the same way and keeps your answers on the device.

**The emulator cannot reach the mock server.**
`127.0.0.1` inside the emulator is the emulator itself. Run `hdc rport tcp:4523 tcp:4523` to forward the port; on a phone, put the host address into the base URL in settings instead.

**The built HAP will not install.**
Without a local signing file, `assembleHap` produces `entry-default-unsigned.hap`, which the device refuses. Create `signing/signing.local.json` from `docs/signing.local.example.json`, or configure signing in DevEco Studio, then rebuild. The tracked `build-profile.json5` carries no signing config on purpose.

**Where did the logs, predictions and drawer go?**
The shell now has four positions: 痕迹, 省察, 限度 and 我的. Predictions, chat, the other person, the full trace list, free writing and rings open from `更多` on 痕迹; the analytics dashboard and export are rows on 我的; settings opens from the `设置` shortcut on 我的.

**The launcher name and the in-app titles.**
The launcher label `cogit-lucid-workbench` comes from `AppScope/resources/base/element/string.json`. Inside the app the root titles are 痕迹, 省察, 限度 and 我的, read through the lexicon; there is no separate product title or a second branding surface.

**The camera option fails right away.**
The system camera picker needs a camera application on the device. Emulators usually ship without one, so use the gallery or the file picker there.

**The page background setting has no visible effect.**
Settings still stores a picture and a strength value, and a backup can carry them, but `components/PageBackground.ets` paints the official page colour on every page in the current shell; the stored picture is not drawn.

**Is dark mode supported?**
Yes. `theme/AppTheme.ets` carries a light and a dark palette; the app reads the system mode at launch and re-applies it when the system setting changes.

**Why only one runtime dependency?**
Charts are drawn on native canvas through `@ohos/mpchart`. No web view and no third-party icon pack, which keeps the HAP small and avoids asset licensing.

## Contributing

For any change, open an issue first so the direction is agreed before the work happens; this includes small patches for now.

- Commit messages follow Conventional Commits: an English subject in `type(scope): subject` form with a body explaining the reason.
- One logical change per commit. A larger feature is split into steps that can each be verified on their own.
- Comments are in English; interface copy is in Chinese, matching the existing pages.
- No third-party UI kit — components live in `components/` and are written here.
- A new page touches three places: the name in `navigation/Routes.ts`, the file in `pages/`, and `pageMap` in `pages/Index.ets`.
- Do not commit real records, screenshots showing a real name or avatar, or `.cogitbackup` files. Demo content belongs in the sample data under `model/`.
- Signing material, HAPs and logs stay out of commits; `.gitignore` already covers them.
- Before a pull request, run the rules in `code-linter.json5`, run `assembleHap`, run the suites from the Tests section, and say in the pull request how you verified the change.

`main` is the only development branch and Gitee is a mirror. Send pull requests to GitHub; the maintainer syncs them across after merging.

## License

Released under the [GNU Affero General Public License v3.0](./LICENSE).

AGPL adds one obligation on top of GPL: if a modified version is offered to users over a network, its source has to be made available to them too. Running it locally does not trigger that.

Copyright (c) 2026 SunshineMahiru (曦昼Sunshine).

The only runtime dependency is `@ohos/mpchart`, licensed under Apache License 2.0, whose text ships with the package. `@ohos/hypium` and `@ohos/hamock` are test-only and stay in `devDependencies`.
