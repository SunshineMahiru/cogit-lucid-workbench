<h1 align="center">cogit-lucid-workbench</h1>

<p align="center">将「记录 → 复盘 → 校准 → 锚点对照」的元认知循环固化为日常习惯的 HarmonyOS 本地应用。</p>

<p align="center">
  <a href="./README.md">English</a> | <a href="./README.zh-CN.md">简体中文</a>
</p>

<p align="center">
  <a href="./LICENSE"><img src="https://img.shields.io/badge/License-AGPL--3.0-22C55E?style=flat-square" alt="License: AGPL-3.0"></a>
  <img src="https://img.shields.io/badge/HarmonyOS-ArkTS-3776AB?style=flat-square" alt="HarmonyOS ArkTS">
  <img src="https://img.shields.io/badge/API-26-4B5563?style=flat-square" alt="API 26">
  <img src="https://img.shields.io/badge/version-1.0.0-F59E0B?style=flat-square" alt="Version 1.0.0">
</p>

## 项目简介

`cogit-lucid-workbench` 的名称由 cogit 与 lucid 组成。cogit 取自拉丁语 cogito（「我思」），语出笛卡尔《第一哲学沉思》的「Cogito, ergo sum」（我思故我在）；lucid 意为清醒、澄明。cogit 与 lucid 组合为「让思考澄明」。

本项目源于一次尝试，将元认知与存在主义两条思路固化为日常习惯。元认知即「对思考的思考」，指对自身认知过程的觉察与调节：先看清自己如何判断，再据此调整判断方式；存在主义则关注另一个问题：人没有预先给定的本性，通过自由与选择定义自我。若把选择交给处境、习俗或「我就是这样的人」，即为萨特所说的自欺。元认知提供记录与复核的方法论，存在主义解释这件事值得做的意义。

在功能上，两条思路分别对应记录与复盘。速记与预测在写下时即固定判断、置信度、理由与结算日；决策保留当时的选项与被选中的那一项。到期核对、按周复盘，并对照价值锚点检查当时的解释是否成立。当时的判断与后来的修订，都保留在记录中。

本项目为单模块 HarmonyOS 应用，桌面标签沿用仓库名，应用内四个根位置分别为「痕迹」「省察」「限度」「我的」，不另设产品标题。应用将日常注意到的事件、作出的决定与判断，以及事后复盘保存在本地数据库中，并在后续轮次继续使用。适用于已按周复盘、希望早先判断事后仍可核查的读者。

三项设计使其区别于一般日记：

- **预测一经保存即固定。** 判断、理由与结算日一次写定；结算分成立、未成立、部分成立、证据不足、无法判断五档，只有前两档进入命中率；事后修改以新版本追加，不覆写当时版本。
- **模型默认不参与。** 记录保存在设备本地数据库；仅当手动切换至本地模拟或模型档位时，复盘 Agent 才会读取，且发送前逐次确认清单。API Key 存放于系统资产库。
- **锚点可修订，旧版保留。** 修改锚点会生成新版本并写明原因，停用后不再出现在新复盘中，历史复盘仍引用当时版本。

界面仅提供中文。四个位置标题与页面标题经由词典（`settings/Terms.ts`）读取，桌面标签位于 `AppScope/resources/base/element/string.json`。

应用以四个位置打开：`痕迹`、`省察`、`限度`、`我的`，为四个等分页签，顺序固定。底部胶囊常驻，点击直接替换内容、不做滑入，记录详情页覆盖其上并可返回发起位置。`痕迹` 承载日期、一句速记、今日一签、最近痕迹、到期的门或刻字行与重读旧痕迹卡片；`省察` 为第二个页签，打开六区运行会话（导出与部分正文仍沿用「复盘」，同指一次运行）；`限度` 汇总身体读数、本周六维代价、尚未到期的门与监控强度行；`我的` 放置身份卡、四个快捷入口、由痕迹长成的图与分组入口。判断、对话、他者、全部痕迹、随便想想、年轮与我的等其余入口集中在 `痕迹` 的 `更多` 面板。

## 项目状态

当前版本覆盖方法所需的记录模块：速记与经验材料、预测与五档结算、六区复盘与可选 Agent、关系与他者、锚点版本、状态读数与身体证据、判断与模型版本、行动与规则，以及按时间封存的门；计划模块负责组织这些记录，包括目标、可选项目、七日节点与清单，支持暂停、恢复与逐项延续/暂停/舍弃。速记编辑分快速、普通、深入三档，快速只留正文与类型，切档不丢已填内容；未保存内容写入本机草稿，下次进入可继续上次草稿或重新开始。目标详情另提供结算日环、一周一格的节奏条、周/月视图、延续率折线与按模块区分的关联构成。设置页集中管理密级、模型授权、观察规则与导出清单；Markdown 导出按内容清单选择；备份按行导出，封存内容与背景图片默认不进入；数据看板读取本机统计，另提供可折叠的远端参考示例与校准练习。

记录保存在加密的 `relationalStore` 数据库中，共 53 张表。设备上无法打开数据库时，受影响的卡片与列表各自显示错误与重试，不会改写为明文库；仅当运行环境不提供 `relationalStore`（DevEco 预览器返回 801）时，痕迹、限度身体卡与数据看板才退回内存预览数据，且预览值不离开本次会话。

应用仅含一个模块，`targetSdkVersion` 与 `compatibleSdkVersion` 均为 26.0.0（API 26），设备类型声明 `phone`、`tablet`、`2in1`，浅色与深色两套配色跟随系统。代码含 53 个页面文件、76 个组件文件与 50 个路由名。设备测试 140 条用例、分布在 23 个文件；模拟器上 140 条全部通过。本地检查脚本覆盖纯函数与服务层，详见「测试」一节。已知限制：界面仅提供中文；远端参考与校准练习均为合成示例；模型档位需自备端点与 Key；页面背景图仍由设置保存，但当前外壳不渲染。

## 核心功能

| 功能 | 作用 |
|---|---|
| 预测日志 | 目标、判断、0–100 置信度、理由与结算日一次写定；结算时在成立、未成立、部分成立、证据不足、无法判断中选择一档。 |
| 命中率统计 | 只统计成立与未成立两档，并给出样本不足提示；最近六个月的逐月趋势由 `@ohos/mpchart` 绘制。 |
| 数据看板 | 六张本机统计卡：校准与命中率、期限与置信度分档、解释/现场比例、证据来源、纠正回应率、修订质量。每卡的说明、判定与口径默认收起在 `说明` 之后；底部另有一个默认折叠的远端参考图。 |
| 校准练习 | 数据看板中的 `校准练习` 通过同一条本机 Mock → Gitee → GitHub 链路载入合成题目，作答后对照题目结果给出说明；作答只存本机 Preferences，不进入导出，也不进入模型上下文。 |
| 四位置外壳 | `痕迹`、`省察`、`限度`、`我的` 共用一条悬浮胶囊底栏，为四个等分页签；`省察` 为第二个页签，打开省察会话。记录详情页覆盖底栏并返回发起位置。 |
| 一处痕迹 | 痕迹页保留日期、一句速记、来自本人旧痕迹的今日一签、最近三条痕迹、到期的门或刻字行，以及一条可回读的旧痕迹。 |
| 更多面板 | 判断、对话、他者、年轮、全部痕迹、随便想想与我的从 `更多` 打开；年轮与随便想想的开关关闭后，对应行直接从面板移除。 |
| 限度一眼 | 限度页同时给出身体卡、本周六维代价、仍被时间封住的门与监控强度行；每张卡独立失败与重试，预览运行时身体卡显示样例读数，其余卡片停在空态。 |
| 我的概览 | 身份卡、四个快捷入口、由痕迹长成的图，以及年轮、我的词典、数据看板、导出与备份、偶然相遇等分组入口；年轮与偶然相遇随开关出现或消失。 |
| 装饰开关 | 今日一签、年轮、偶然相遇、随便想想、安静房间与我的图均可关闭；关闭后入口离开控件树，而不只是置灰。 |
| 加密本地库 | 53 张表存放于加密的 `relationalStore` 数据库。无法打开时，各位置显示自己的失败态与重试，不会改写为明文库。 |
| 预览器回退 | 仅当运行环境不提供 `relationalStore`（DevEco 预览器返回 801）时，痕迹、身体卡与数据看板改读内存预览数据。 |
| 六区复盘 | 现场与既有行动、关系与主要矛盾、当前模型、多源校正、成本与动机、调节与修订；现场是保存下限，填写现场或引用一条材料即可保存，其余五区可留空，旧四步记录保持只读。 |
| 计划阶梯 | 目标、可选项目、七日节点与清单。同一时间仅有一个主目标；计划可暂停与恢复，结束节点时逐项选择延续、暂停或舍弃，并为该节点生成复盘草稿。 |
| 带上下文的对话 | `对话` 页按模板、本地模拟或模型档作答；可带上速记、材料、锚点与判断。切到本地模拟或模型档时，封存内容、仅本地文本与对方自述会被拦下，发送确认单会报出被排除的条数。 |
| 双向关联 | 计划节点可从六个模块中选择记录；六个模块的详情页也可将当前记录关联至任意节点。 |
| 披露层级 | 每条关系标注友好、真诚、透明之一，只说明能谈到哪一层；互动记录区分我的观察、对方明确陈述、共同实践与我的推测。 |
| 状态与身体证据 | 睡眠、运动、凌晨报警可标「不清楚」；另记身体信号、当下功能、情绪、环境、承受判断与功能/成本。观察规则可自定义并关闭。 |
| Markdown 导出 | 九段内容渲染为一份 Markdown：事件、决策、关系、预测、锚点、状态读数、复盘结果及其费用与证据、计划、私人概念。导出前按内容清单选择：可分析内容始终写入，仅本地、对方陈述原文、示例数据默认不写入，封存内容始终不写入。 |
| 备份与恢复 | 53 张表按行导出，身份与设置一并打包为 `.cogitbackup`；封存内容与背景图片默认不进入，恢复时封存行不被覆盖。 |
| 我的身份卡 | 头像、昵称、签名与自定义头衔集中在 `我的`，并提供身份编辑与设置入口。 |

## 架构

依赖方向自交互向下到存储：页面与视图调用领域服务，服务经 `db/` 读写，模型类型由各层共用。`analysis/` 存放不含设备 API 的纯规则，可单独验证；`network/` 只出现在复盘提示、模型档与两块远端样例的路径上；`app/` 存放跨页面刷新通道与数据库健康状态。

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

`network/` 不在这条主链上：复盘提示面板、模型档与两块远端样例会用到它；模板档不发起模型调用，只有提示面板仍可能尝试 Mock 主机。

- 页面采用 ArkTS 与状态管理 V2（`@ComponentV2`、`@Local`、`@Param`）；实体模型与服务采用普通 TypeScript。
- 路由由 `NavPathStack` 承载，50 个路由名集中于 `entry/src/main/ets/navigation/Routes.ts`；新增页面仅需在 `Index.pageMap` 中增加分支。当前含 53 个页面文件与 76 个可复用组件。
- `pages/Index.ets` 承载 `HdsNavigation`；`pages/WorkbenchShell.ets` 负责四位置 `HdsTabs` 外壳、省察页签与跟随系统深浅色的悬浮胶囊。
- `relationalStore` 为唯一事实源并已加密；`Preferences` 保存非敏感设置，模型密钥存放于系统资产库，Markdown 导出由 `fileIo` 写入。
- 运行时依赖仅 `@ohos/mpchart` 3.1.0-rc.0；图标使用系统字形，未引入图标包。
- `components/charts/` 在 mpchart 之上封装折线、柱状与饼图，热力图由 Canvas 绘制；`network/RemoteStatsRepository` 与 `network/ExerciseRepository` 先请求本机 Mock，再请求 Gitee，最后请求 GitHub。
- `preview/` 提供内存演示数据，作为预览器的附加路径；数据库可用时，没有页面会读取该数据。验收以模拟器或真机为准，不以预览器为准。
- `profile/` 支撑 `我的` 身份卡：昵称、签名、头衔三个文本字段与头像路径经由 Preferences 保存，头像图片单独走 320 方形图流程。

## 使用示例

`痕迹` 以日期、一句速记、今日一签、最近痕迹与重读卡片打开；`省察` 为第二个页签，打开运行会话；`限度` 汇总身体、代价与门三张卡，并在末尾给出监控强度行；`我的` 承载身份卡、快捷入口与分组入口。下文的四个名称均指根位置；记录详情页覆盖胶囊底栏，返回后回到发起它的位置。

### 写一条痕迹

1. 进入 `痕迹`，写一句话并点击 `记下`。
2. 这句话立即出现在 `最近痕迹` 中；上方的 `今日一签` 来自本人更早的痕迹，关闭开关或没有合格句子时不显示。
3. 点击某一行进入详情，或点击 `更多` → `全部痕迹` 浏览与筛选全部记录。

预期结果：保存的句子在切换位置与重启后仍保留；封存记录在列表里只显示密级与日期。

### 做一次省察

1. 点击 `省察` 页签，选择周运行或月运行。两个 Tab 各自保存草稿。
2. 按六个区依次填写：现场与既有行动、关系与主要矛盾、当前模型、多源校正、成本与动机、调节与修订。
3. 填写现场一区，或引用至少一条经验材料，即可保存；其余五区可留空，完全空白的运行不会写入。
4. 在关系与主要矛盾一区勾选真正用到的价值锚点，用它检验解释。
5. 运行菜单中，`本周结算` 打开周结算，`历史` 保留历次运行，`已放下` 列出被舍弃的运行。

### 查看限度

1. 进入 `限度`，身体卡、本周六维代价、门卡与监控强度行在同一屏。
2. 每张卡独立加载、独立失败：读取失败只在该卡显示 `没有读出来。` 与 `重试`，其他卡保留数据。
3. 在 DevEco 预览器中，身体卡显示样例读数，代价卡与门卡停在空态，不会永久显示骨架。
4. 点击 `监控强度` 打开「应用自身的强制程度」，在此调低监控强度。

### 使用我的

1. 进入 `我的`：身份卡、四个快捷入口（`速记`、`判断`、`计划`、`设置`）、由痕迹长成的图，以及分组入口。
2. `数据看板` 与 `导出与备份` 是两行独立入口：前者打开数据看板，后者打开设置页中的导出与备份。
3. `年轮` 与 `偶然相遇` 两行随设置中的开关出现或消失。
4. 点击身份卡上的 `编辑` 修改头像、昵称、签名与头衔。

### 把记录取出来

设置页（`设置`）→ `导出` 将整份记录写为 `cogit-export-YYYYMMDD-HHMM.md`，写入后立即弹出系统保存框，选定目录即完成另存；取消保存时，文件保留在沙箱内，页面仍报出文件名、字符数与条数，此后可点击 `分享` 发出。封存记录不写入文件；在 `我的词典` 中改过称呼的私人概念会在文末单列一节，没有改过则不出现。

## 运行截图

截图取自 Mate 70 Pro 模拟器，浅色与深色各一组，记录均为合成示例。

| 页面 | 浅色 | 深色 |
| :--- | :---: | :---: |
| **痕迹** | <img src="./docs/images/shell/trace-light.jpeg" width="300" alt="痕迹（浅色）：速记输入条与日期行，最近痕迹三条，一扇已关闭的门，重读旧痕迹卡片，以及四个位置的底栏"> | <img src="./docs/images/shell/trace-dark.jpeg" width="300" alt="痕迹（深色）：同样的输入条、最近痕迹、门与重读卡片，改用深色配色"> |
| **限度** | <img src="./docs/images/shell/limit-light.jpeg" width="300" alt="限度（浅色）：身体读数与睡眠越线提示，本周六个代价维度，以及两扇尚未到期的门"> | <img src="./docs/images/shell/limit-dark.jpeg" width="300" alt="限度（深色）：同样的身体读数、代价汇总与未到期的门，改用深色配色"> |
| **我的** | <img src="./docs/images/shell/mine-light.jpeg" width="300" alt="我的（浅色）：身份卡、速记判断计划设置四个快捷入口、由痕迹长成的图，以及年轮、我的词典、数据与导出三行"> | <img src="./docs/images/shell/mine-dark.jpeg" width="300" alt="我的（深色）：同样的四个快捷入口、年轮缩略图与三行入口，页面略微向上滚动，身份卡上沿被标题栏遮住"> |

## 快速安装

### 环境

- 已安装 HarmonyOS SDK 的 DevEco Studio，SDK 需包含 API 26（`targetSdkVersion` 与 `compatibleSdkVersion` 均为 26.0.0）。
- 一台 HarmonyOS 模拟器或真机；`deviceTypes` 声明 `phone`、`tablet` 与 `2in1`。
- 仅在使用本地 Mock 服务时需要安装 Node.js；下述 hvigor 命令使用 DevEco Studio 自带的 Node.js。

### 获取代码

```bash
git clone git@github.com:SunshineMahiru/cogit-lucid-workbench.git
cd cogit-lucid-workbench
```

镜像地址：`git@gitee.com:theangelnextdoor/cogit-lucid-workbench.git`。

### 安装依赖

在 DevEco Studio 中打开工程，等待 Sync 完成。运行时依赖为 `@ohos/mpchart` 3.1.0-rc.0；`@ohos/hypium` 与 `@ohos/hamock` 仅用于测试。三者均记录在 `oh-package.json5` 中。

亦可在项目根目录使用命令行构建：

```bash
node "<DevEco Studio>/tools/hvigor/bin/hvigorw.js" assembleHap --mode module -p product=default --no-daemon
```

需先将 `DEVECO_SDK_HOME`、`NODE_HOME`、`JAVA_HOME` 指向 DevEco 工具链。产物位于 `entry/build/default/outputs/default/`。仓库内的 profile 不含签名配置；缺少本地签名文件时，产出为 `entry-default-unsigned.hap`。

## 快速开始

1. 在 DevEco Studio 中打开工程，等待 Sync 完成。
2. 启动手机模拟器，或连接真机。
3. 选择 `entry` 模块运行。启用自动签名时，DevEco 使用调试证书签名；否则需先补充 `signing/signing.local.json`（见「签名」）。
4. 进入 `痕迹`，在速记输入框写入一行并点击 `记下`。同一编辑器也可由 `我的` → `速记` 进入。
5. 该句出现在 `最近痕迹`；点击 `更多` → `全部痕迹` 可浏览全部记录。
6. 进入 `我的` → `数据看板`；本机卡从实际记录渲染，无记录时使用内置样例。点击卡片 `说明` 可展开解释。

预期结果：一条痕迹同时出现在最近列表与完整列表中；今日一签在本人存在合格旧痕迹前保持隐藏。

DevEco 预览器是附加路径，不是本轮验收环境：它不提供 `relationalStore`，痕迹改读会话内速记，限度与数据看板退回预览或空态。查看真实数据请使用模拟器或真机。

## 配置

### Mock 服务与联调地址

复盘提示面板、复盘 Agent 与对话页的本地模拟档都请求 `mock-server/` 中的零依赖 Node 服务；两块看板 JSON 也先从这里取。

```bash
node mock-server/server.js
```

默认监听 `0.0.0.0:4523`；可通过环境变量修改端口：`PORT=8080 node mock-server/server.js`。

| 方法 | 路径 | 返回 |
|---|---|---|
| GET | `/health` | `{ "status": "ok" }` |
| GET | `/review-prompts?period=week` | `{ "prompts": [...] }`，`period=month` 换成月度提示 |
| GET | `/stats-12m.json` | `docs/mock/` 中的合成月度统计样例 |
| GET | `/calibration-exercises.json` | `docs/mock/` 中的合成校准练习 |
| POST | `/llm/complete` | 本地模拟档用的补全结果 |
| POST | `/v1/chat/completions` | OpenAI 兼容格式，读 `choices[0].message.content` |

请求地址有四种来源：

- 复盘提示：读取设置中的接口地址，去掉结尾的 `/v1` 作为 Mock 根地址。设置未修改时等于 `http://localhost:4523`。
- 复盘 Agent 的本地模拟：固定为 `http://localhost:4523/llm/complete`，定义在 `network/ApiConfig.ts` 中，修改设置不影响该路径。
- 对话页的本地模拟：从同一接口地址推导宿主机，修改设置即生效。
- 模型档：接口地址原样使用，客户端自行拼接 `/chat/completions`。

| 运行环境 | `localhost:4523` 能否直连 | 做法 |
|---|---|---|
| DevEco 预览器 | 可以 | 默认地址直接可用 |
| 模拟器 | 不可以，`127.0.0.1` 指向模拟器自身 | 执行 `hdc rport tcp:4523 tcp:4523`；转发后提示、两处本地模拟与两块 JSON 均可连接，也可将接口地址改为宿主机地址 |
| 真机 | 不可以 | 复盘提示依赖设置中的宿主机地址，未配置时退回三条本地提示；复盘 Agent 的本地模拟固定在 localhost，真机上请改用模型档；对话页的本地模拟与两块 JSON 跟随接口地址或其回退主机 |

注意事项：

- 明文 HTTP 默认关闭；`entry/src/main/resources/base/profile/network_config.json` 仅放行 `127.0.0.1` 与 `localhost`。真机如需通过 HTTP 访问 Mock，须将宿主机地址加入该文件，且不要提交此行改动。
- 超时分为三档：复盘提示 5 秒，本地模拟补全 8 秒，模型档 20 秒。
- `hdc rport` 仅在当前连接内有效，模拟器重启后需重新转发。

### 看板参考数据

六张数据看板卡从本机数据库计算；另有底部可折叠的 `远端参考` 与 `校准练习` 两块读取公开仓 `docs/mock/` 中的静态 JSON。无需密钥，默认折叠。

| 文件 | 内容 |
|---|---|
| `stats-12m.json` | 12 个月度点，加每个月一份明细：校准、结果、置信度、期限、读数、覆盖、睡眠分组、互动与时段格子 |
| `calibration-exercises.json` | 合成练习题：题干、五档概率选项、结果与说明 |

基础地址：

- Gitee：`https://gitee.com/theangelnextdoor/cogit-lucid-workbench/raw/main/docs/mock/`
- GitHub：`https://raw.githubusercontent.com/SunshineMahiru/cogit-lucid-workbench/main/docs/mock/`

`RemoteStatsRepository` 与 `ExerciseRepository` 先请求本机 Mock，再请求 Gitee，最后请求 GitHub，并附带跳过缓存的 `t` 参数。前者只驱动参考区的一张折线图，后者只填充练习区，均不参与六张本机卡的计算。三者均失败时，对应区块保留错误文案与重试入口。

### 身份卡

| 项 | 说明 |
|---|---|
| 入口 | `我的` → 身份卡上的 `编辑` |
| 字段 | 昵称最多 12 字，签名 24 字，头衔 8 字；头衔留空时显示为 `未命名`，昵称留空则不显示称呼 |
| 头像 | 相册、拍照或文件；居中裁切为 320×320 PNG，保存至 `${filesDir}/profile`，替换时删除旧图 |
| 存储 | Preferences 库 `cogit_profile`，四个字段均不涉及密钥 |
| 刷新 | `我的` 每次激活、以及身份编辑返回后自动重载 |

### 复盘 Agent 三档

| 档位 | 请求目标 | 说明 |
|---|---|---|
| 模板 | 不发起模型调用 | 默认档位；提示面板仍可能尝试 Mock 主机，失败时退回三条本地提示 |
| 本地模拟 | `http://localhost:4523/llm/complete` | 无需 Key。地址固定，真机上不可用；联调请使用模型档 |
| 模型 | `{接口地址}/chat/completions` | 需要接口地址、模型名与 API Key |

默认值：接口地址 `http://localhost:4523/v1`，月度预算 30 元，上限 500 元。模型名可选 `GLM-4.7-Flash` 与 `DeepSeek V4-Flash`，默认为前者。

API Key 保存至系统密钥库（Asset Store），Preferences 中留空。密钥库写入失败时保存直接报错，不会退回明文。Key 不进入导出。

预算为 0 时仅模板档可用：本地模拟与模型档均不发起请求，直接退回模板。费用按字符数估算并记入月度账本。预算用尽或请求失败时，本次复盘同样退回模板档。

### 密级

| 密级 | 新建记录的默认值 | 进入模型上下文 | 进入导出 |
|---|---|---|---|
| `analyzable` | 否 | 切到本地模拟或模型档后可以 | 是 |
| `local_only` | 是 | 否 | 勾选后 |
| `sealed` | 否 | 否 | 否 |

密级逐条记录单独选择。设置页的默认值仅作用于此后新建的记录，不回填已有数据。

### 签名

仓库跟踪的 `build-profile.json5` 有意保留空的 `signingConfigs`。构建时，`hvigorfile.ts` 检查 `signing/signing.local.json`，存在则读取并注入 `default` 签名配置。该文件与 `*.p12`、`*.cer`、`*.p7b` 均在忽略列表中，因此新克隆的仓库构建产物为未签名 HAP。

本地签名步骤：

1. 将 `docs/signing.local.example.json` 复制为 `signing/signing.local.json`。
2. 填写证书、profile、keystore 路径，以及 DevEco 生成的 `keyPassword` / `storePassword` 密文。文档中这几项为密文；除非本机 hvigor 版本接受明文，否则不要直接写入明文。
3. 重新构建，确认 `entry/build/default/outputs/default/` 下生成 `entry-default-signed.hap`。

### 导出

设置页将事件、决策、关系、预测、锚点、状态读数、复盘结果、计划与私人概念写为一份 Markdown，文件名形如 `cogit-export-20261027-0845.md`。点击 `导出并另存为` 弹出系统保存框，选定目录即完成另存；取消保存时，文件保留在沙箱的 `${filesDir}/exports`，此后仍可点击 `分享` 发出；该目录只保留最近十份导出，更早的会在下次导出时清理。

封存记录不写入文件。计划中指向封存记录的关联仅输出 `已封存记录` 占位。设置结束日的计划会多出一行 `结束：`。私人概念一节只列出改过称呼的条目，没有改过时不出现。

### 备份与恢复

| 项 | 说明 |
|---|---|
| 入口 | 设置 → `数据管理` → `备份并另存` / `恢复备份` |
| 备份产物 | 一个 `cogit-backup-<时间戳>.cogitbackup`，本质上是 JSON：按行记录导出、身份与头像、设置；`备份包含背景图片` 打开后才写入已保存的页面背景图 |
| 存到哪 | 生成后立即弹出系统保存框，选定目录即完成保存；取消时提示「已生成备份，但未另存」 |
| 恢复顺序 | 先校验版本与数据库文件，再为当前库保留一份 `pre-restore-*.db`，随后依次恢复数据库、身份、设置与备份中携带的背景图，最后通知当前分区刷新 |
| 不随备份走 | API Key。打包前该字段被清空，恢复时仅写入非密钥项，新设备上需重新填写 |

同一卡片还提供 `清空全部数据`：首次点击变为 `确认清空`，再次点击方才执行。清除范围为 53 张表的记录、设置、身份、背景图、沙箱内的导出与备份文件，以及本机保存的 API Key；已另存至手机目录的文件不受影响。

## 目录结构

```text
cogit-lucid-workbench/
├── AppScope/                       bundle 名、版本、桌面图标
├── entry/                          唯一的模块
│   ├── src/main/
│   │   ├── ets/
│   │   │   ├── entryability/       应用入口，同时打开数据库
│   │   │   ├── pages/              53 个页面文件；Index.ets 承载路由，WorkbenchShell.ets 承载四位置壳
│   │   │   ├── views/              位置视图与共用的列表、看板、统计主体
│   │   │   ├── components/         76 个可复用组件
│   │   │   │   └── charts/         折线、柱状、饼图封装与 Canvas 热力图
│   │   │   ├── navigation/         路由名与参数类型
│   │   │   ├── model/              实体类型、枚举、工厂与示例数据
│   │   │   ├── data/               首页快照辅助（旧工作台路径）
│   │   │   ├── app/                数据库健康状态、位置/首页/身份刷新总线与返回守卫
│   │   │   ├── preview/            预览器演示数据
│   │   │   ├── profile/            身份存储与头像流程
│   │   │   ├── note/               速记、模板、草稿与校验
│   │   │   ├── prediction/         预测与结算
│   │   │   ├── review/             省察流程与 Agent
│   │   │   ├── anchor/             价值锚点
│   │   │   ├── relation/           人物与关系
│   │   │   ├── status/             状态读数
│   │   │   ├── plan/               目标、周节点与可视化取值
│   │   │   ├── analysis/           规则、分析器与 LLM 适配器
│   │   │   ├── db/                 53 张表的建表语句、32 个 DAO、容错 JSON
│   │   │   ├── settings/           设置项、页面背景、密钥库与预算账本
│   │   │   ├── export/             Markdown 分段与文件写入
│   │   │   ├── network/            提示、统计与练习仓库、HTTP 与 LLM 客户端
│   │   │   └── theme/              设计令牌与系统配色映射
│   │   └── resources/              base 与 dark 两套资源，含网络配置
│   ├── src/test/                   Hypium 单元测试
│   └── src/ohosTest/               设备测试，含看板 UiTest 流程
├── mock-server/                    零依赖 Node Mock 服务
├── hvigor/                         构建器配置
├── signing/                        本地签名配置与材料（已忽略）
├── docs/                           截图、看板与练习 JSON、签名模板
├── build-profile.json5             SDK 版本、产物与构建模式
├── hvigorfile.ts                   构建脚本，本地存在签名配置时注入
├── oh-package.json5                依赖声明
├── code-linter.json5               静态检查规则
└── LICENSE                         AGPL-3.0
```

新增页面需改动三处：`navigation/Routes.ts` 中添加路由名，`pages/` 下放置页面文件，并在 `pages/Index.ets` 的 `pageMap` 中接入。新增根位置还需在 `navigation/TabItems.ts` 增加条目，并在 `pages/WorkbenchShell.ets` 增加内容块。

## 测试

用例分为三处：`entry/src/test` 的本地单测在电脑上运行，`entry/src/ohosTest` 的设备套件需安装至模拟器或手机，`.test/` 下的 Node 脚本先编译 TypeScript 源码，再不依赖 HarmonyOS 运行时验证领域层。

| 套件 | 文件 | 条数 | 覆盖 |
|---|---|---|---|
| 本地单测 | `src/test/*.test.ets` | 30 | 预测、费用、省察、计划与减法辅助；建表与载荷处理 |
| 设备 | `src/ohosTest/ets/test/*.test.ets` | 140（含 3 条流程用例） | 本地规则在设备上重跑，另覆盖记录、四个位置、数据看板、他者、计划、门与导出。模拟器结果：140 条全部通过 |
| 设备 · 流程 | `src/ohosTest/ets/test/UiFlow.test.ets` | 3（含在 140 内） | 痕迹可见、我的与设置模型档位、数据看板与返回 |
| Node 脚本 | `.test/check.js`、`service-check.js`、`export-check.js`、`agent-check.js`、`privacy-check.js` | 456 + 服务/导出/隐私/Agent | 日期与指标、费用账本、设置清洗、容错 JSON、服务层、导出与 Agent 回退；`plan-check.js` 单独运行计划工厂 |

本地单测：

```bash
node "<DevEco Studio>/tools/hvigor/bin/hvigorw.js" test -p module=entry --no-daemon
```

Node 脚本会先把 TypeScript 源码编译到 `.test/out2`，再逐个运行；无需模拟器，也无需执行 `ohpm` 安装：

```bash
tsc -p .test/tscheck/tsconfig.emit.json
node .test/check.js
node .test/service-check.js
node .test/export-check.js
node .test/agent-check.js
node .test/privacy-check.js
node .test/plan-check.js
```

设备套件需先安装应用包与测试包，再交由 `aa test` 执行：

```bash
node "<DevEco Studio>/tools/hvigor/bin/hvigorw.js" assembleHap --mode module -p module=entry@ohosTest -p product=default --no-daemon
hdc install -r entry/build/default/outputs/default/entry-default-signed.hap
hdc install -r entry/build/default/outputs/ohosTest/entry-ohosTest-signed.hap
hdc shell aa test -b com.sunshinemahiru.cogitlucid -m entry_test -s unittest OpenHarmonyTestRunner -w 10000
```

模拟器结果：`Tests run: 140, Failure: 0, Error: 0, Pass: 140`。

需要注意两点：`hvigorw test` 仅支持 Windows 与 macOS，Linux 暂不支持；`aa test` 未指定超时时默认为 5 秒，流程用例包含界面操作，因此需以 `-w 10000` 放宽至 10 秒。

## 文档

| 主题 | 内容 | 链接 |
|---|---|---|
| Mock 服务 | 端点、寻址方式，预览器与模拟器的区别 | [mock-server/README.md](./mock-server/README.md) |
| 本地签名模板 | `signing/signing.local.json` 的占位配置 | [docs/signing.local.example.json](./docs/signing.local.example.json) |

## 常见问题

**记录存放在哪里，是否会上传？**
53 张表均保存在本机 `relationalStore` 中，整库加密，密钥由系统托管。模板档不发起模型调用；复盘提示面板仍可能向配置的 Mock 主机请求提示，失败时退回本地三条。切换至模型档后，仅 `analyzable` 的文本会发送至所填接口地址。`sealed` 既不进入模型上下文，也不进入导出。

**更换手机时如何迁移记录？**
设置 → `数据管理` → `备份并另存`，得到一个 `.cogitbackup` 文件，内含按行导出的记录、身份与设置；打开 `备份包含背景图片` 时还会带上背景图。新设备安装应用后选择 `恢复备份`，恢复前会自动保留一份 `pre-restore-*.db`。API Key 不随备份迁移，需在新设备上重新填写。

**导出的 Markdown 位于何处？**
点击 `导出并另存为` 会弹出系统保存框，选定目录即可。取消保存时，文件保留在沙箱的 `${filesDir}/exports`，此后仍可点击 `分享` 发出；该目录只保留最近十份导出。

**预览器中显示演示数据，或报告数据库错误。**
DevEco 预览器不提供 `relationalStore`。预览器中痕迹读取会话内速记，限度身体卡显示样例读数，数据看板使用内存预览数据；真机上数据库不可用时，各卡片与列表显示各自的失败态与重试，而不是改写为明文库。查看真实记录请使用模拟器或真机。

**数据看板显示演示数据。**
六张卡从本机记录计算；本机没有可统计记录时使用内置合成样例，并标明为演示数据。底部 `远端参考` 读取 `docs/mock/` 下的 `stats-12m.json`，先请求本机 Mock，再请求 Gitee，最后请求 GitHub，只驱动它自己的折线图。`校准练习` 用同一条链路读取 `calibration-exercises.json`，作答只留在本机。

**模拟器无法连接 Mock 服务。**
模拟器中的 `127.0.0.1` 指向模拟器自身。先执行 `hdc rport tcp:4523 tcp:4523` 完成端口转发；真机则需在设置中将接口地址填写为宿主机地址。

**构建出的 HAP 无法安装。**
缺少本地签名文件时，`assembleHap` 产出 `entry-default-unsigned.hap`，无法安装。请参照 `docs/signing.local.example.json` 创建 `signing/signing.local.json`，或在 DevEco Studio 中配置签名后重新构建。仓库中的 `build-profile.json5` 有意不含签名信息。

**日志、预测和抽屉去哪了？**
外壳现在只有四个位置：痕迹、省察、限度、我的。判断、对话、他者、全部痕迹、随便想想与年轮从痕迹页的 `更多` 打开；数据看板与导出是「我的」页的两行入口；设置可由「我的」页的 `设置` 快捷入口进入。

**桌面名称与应用内标题。**
桌面标签 `cogit-lucid-workbench` 来自 `AppScope/resources/base/element/string.json`。应用内根标题为「痕迹」「省察」「限度」「我的」，经由词典读取；不另设产品标题，也不存在第二处品牌面。

**点击「拍一张」时报错。**
系统相机选择器需要设备安装相机应用；模拟器通常不包含相机应用，此时请改用相册或文件。

**页面背景设置没有效果。**
设置仍会保存图片与浓淡值，备份也可携带它们；但当前外壳的 `components/PageBackground.ets` 只绘制官方页面底色，不会画出已保存的图片。

**是否支持深色模式？**
支持。`theme/AppTheme.ets` 为浅色与深色各维护一套令牌；启动时读取系统设置，系统切换时重新应用。

**为何只有一个运行时依赖？**
图表由 `@ohos/mpchart` 绘制于原生 Canvas，未引入 Web 组件，也未引入第三方图标包；包体因此较小，同时避免素材授权问题。

## 贡献指南

欢迎参与本项目。如有新颖且实用的想法，或计划进行较大改动，请先在 issue 中说明；小修小补暂不建议直接提交 PR。

- 提交信息遵循 Conventional Commits：`type(scope): subject`，subject 使用英文，正文说明原因。
- 一个提交只做一件事。较大功能分为若干步骤，每一步均可单独验证。
- 代码注释使用英文；界面文案使用中文，与现有页面保持一致。
- 不引入第三方 UI 组件库，组件均在 `components/` 中自行实现。
- 新增页面需改动三处：`navigation/Routes.ts` 添加路由名，`pages/` 放置页面文件，`pages/Index.ets` 的 `pageMap` 中接入；新增根位置还需在 `navigation/TabItems.ts` 增加条目，并在 `pages/WorkbenchShell.ets` 增加内容块。
- 不要提交真实记录、包含真实姓名或头像的截图，以及 `.cogitbackup` 备份文件。演示数据请写入 `model/` 的示例数据。
- 签名材料、HAP 与日志均不进入提交，`.gitignore` 已覆盖。
- 提交 PR 前请执行 `code-linter.json5` 的规则、`assembleHap`，以及「测试」一节的用例，并在 PR 中说明验证方式。

`main` 为唯一开发分支，与 GitHub、Gitee 两个远端保持同步。issue 可在任一端提交，合并后由维护者同步。

## 许可证

本项目以 [GNU Affero 通用公共许可证第三版](./LICENSE) 发布。

AGPL 较 GPL 多一项要求：修改后的版本若通过网络对外提供服务，须向使用者提供修改后的源码；仅在本地使用时不涉及此条。

运行时依赖仅 `@ohos/mpchart`，采用 Apache License 2.0，许可证文本随依赖分发；`@ohos/hypium` 与 `@ohos/hamock` 仅用于测试，位于 `devDependencies`。

版权所有 (c) 2026 SunshineMahiru（曦昼Sunshine）。
