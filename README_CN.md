# Oi（Outsourcing Intelligence，外包智能）

> **节省主力 AI 订阅的 Token 消耗。让最聪明的主控 Agent 专心做结构设计、审美把关与用户对齐；把高消耗的机械体力活，通过一个零依赖的外包引擎交给平价 API、包月 Coding Plan，或 Google AI Pro 等订阅附赠的 API 额度。**

[English](README.md) | 简体中文

---

## 零门槛上手：把仓库地址直接发给你的 Agent

你不需要自己读脚本、配环境变量或记参数。无论是像 **Grok Bot** 这样的 **Personal Agent**，还是 **Antigravity、Claude Code、Cursor** 这类编程与产出型 Agent（以及 OpenClaw 等其他具备终端权限的 Agent），只要把下面这段话直接发给它就行。它会自动读取 [`AGENT_INSTALL.md`](AGENT_INSTALL.md)，先静默检查环境里的已有 CLI 和 Skills 目录，再用 **4 个简短选择题**牵引你完成个性化部署并跑通自检：

```markdown
请先阅读这个仓库里的 `AGENT_INSTALL.md`，静默检查我当前机器的 CLI 与全局 Skills 目录，再用里面的「4 个简短选择题」引导我按宿主风格、后端厂商/模型、放权档位和署名偏好完成 Oi (Outsourcing Intelligence) 的部署与 `oi --self-test` 自检：https://github.com/duyuze39/oi
```

---

## 为什么叫 Oi，以及为什么不做看护式多 Bot？

用过几周主控 Agent（无论是 Personal Agent，还是 Antigravity 这类产出型工作台）就会发现一个共同的矛盾：真正耗掉你额度的，往往不是最需要思考力的那几步拍板，而是反复读长日志、清洗几千行脏数据、写重复单元测试、或者先搭出一套 800 行 HTML 页面骨架这类**体量大但确定性高**的「生产体力活」。其实很多人手里并不缺便宜好用的算力——无论是平价 API、包月 Coding Plan，还是像 Google AI Pro 这类 AI 订阅顺手附赠的 API 额度，都很适合拿来分担重体力活、替主力订阅省 Token，只是大家懒得为每个模型单独维护一套繁琐的本地工程和 Prompt。

市面上也有重型多 Agent 编排框架或 MCP 路由网关，但它们经常带来另一个麻烦：为了省额度，先得往主 Agent 的上下文里塞进几百行规则，或者养一群互相对话、相互请示的看护式 Bot，结果沟通本身就吃掉了大量 Token 和时间。**Oi（Outsourcing Intelligence，外包智能）** 选了一条极致克制的路：它是一个纯 Python 3 标准库实现的无头外包执行引擎，把执行权限、目录快照、密钥隔离、断点续跑与错误止损全部收进单文件 `bin/oi`；而常驻在主 Agent 脑子里的规则卡片只有 **14 行**，换模型、接新厂商的手册则完全不常驻，只有在你明确提出「换模型 / 接 Key / 调档」时才按需翻开。主控 Agent 依然掌握唯一的总编辑权和人类对齐标准，Oi 只安静地当一个「派得出、收得回、不出乱」的本地外包团队。

---

## 主流后端与无限扩展接入

Oi 底层复用 **4 个官方无头 CLI 内核**（`claude`、`codex`、`gemini`、`agy`），在同一套 `~/.config/oi/config.json`（权限 `0600`）里管理多套账号，随时用 `oi --use-profile <名称>` 或 `--profile <名称>` 切换。

**1. 全球主流与官方 CLI**

| Preset ID | 底层 Runner | 接入方式 | 默认 / 跟随模型 |
| :--- | :--- | :--- | :--- |
| `deepseek` | `claude` | `https://api.deepseek.com/anthropic` | `deepseek-flash` |
| `google-gemini` | `gemini` | Google Gemini CLI（兼容 Gemini API / Google AI Pro 附赠额度） | *跟随 CLI 默认 `Auto`（自动路由 Gemini 4 系列）* |
| `openrouter` | `claude` | `https://openrouter.ai/api`（聚合数百模型） | *按需指定，如 `anthropic/claude-sonnet-5-5`* |
| `openai-codex` | `codex` | OpenAI 官方 `codex exec` | *跟随 CLI 默认（如 `gpt-6.1-sol`）* |
| `anthropic` | `claude` | Anthropic 官方 API | *跟随 CLI 默认（如 `claude-sonnet-5-5`）* |

**2. 中文区热门 Coding Plan**

| Preset ID | 底层 Runner | 接入端点（另有对应 `-global` 国际站预设） | 默认 / 滚动模型 |
| :--- | :--- | :--- | :--- |
| `stepfun-cn` | `claude` | `https://api.stepfun.com/step_plan` | `step-5` |
| `glm-cn` | `claude` | `https://open.bigmodel.cn/api/anthropic` | `glm-5.3` |
| `kimi-cn` | `claude` | `https://api.moonshot.cn/anthropic` | `kimi-k3.1-pro` |
| `minimax-cn` | `claude` | `https://api.minimaxi.com/anthropic` | `MiniMax-M4` |
| `qwen-cn` | `claude` | `https://coding.dashscope.aliyuncs.com/apps/anthropic` | `auto`（官方自动路由） |
| `volcengine-ark` | `claude` | `https://ark.cn-beijing.volces.com/api/coding` | `ark-code-latest` |

- **不限于内置列表**：任何兼容 Anthropic 协议的平台或自建中转（LiteLLM / Claude Code Router / One API）都可以直接用 `--preset anthropic-compat --base-url "<URL>" --model "<MODEL>"` 接入；中文区厂商如使用国际站，也可直接选用 `stepfun-global`、`glm-global`、`kimi-global`、`minimax-global`、`qwen-global`（运行 `oi --list-presets` 查看全部 18 种内置预设）。
- **全员默认 `standard` 档位**：保持「主控定结构与审美 → Oi 铺内容 → 主控终审精修」的外包定位；纯机械快模型可随时用 `oi --set-tier fast` 收紧，只有接入顶级旗舰且刻意想把调研框架或页面骨架一并放权时再主动执行 `oi --set-tier flagship`。
- **可选高级 Runner**：除上述主力入口外，还保留了 `google-agy` 预设以支持通过 Google Antigravity CLI（`agy`）做无头执行。

针对第三方接入 Claude Code 时最常见的坑，`oi` 在子进程环境层做了两件实打实的兜底处理：只要开启自定义 `base_url`，就会自动清除可能冲突的原生 `ANTHROPIC_API_KEY`，并把 `ANTHROPIC_DEFAULT_SONNET_MODEL`、`ANTHROPIC_DEFAULT_OPUS_MODEL`、`ANTHROPIC_DEFAULT_HAIKU_MODEL` 和 `CLAUDE_CODE_SUBAGENT_MODEL` 一并对齐到当前模型，防止第三方网关因为不认识默认 Claude 子模型名而返回 404。

---

## 核心架构与协作设计

### 一、按宿主开箱适配的极薄 Skill（≤ 15 行常驻）

同样叫外包，Personal Agent 和本地 IDE 编程工作台的节奏完全不同，扫描技能的路径也各不相同。仓库把各宿主配置对称收纳在 `hosts/` 目录下，安装脚本通过 `--host` 精准匹配（低频配置命令全部收进按需翻阅的 `ADMIN.md`，日常零常驻消耗）：

- **`grok-bot`**（[`hosts/grok-bot/`](hosts/grok-bot/README.md)）：面向 **Grok Bot** 等 Personal Agent，内置「速度与紧急度闸门」（用户催快一点、几句话能秒答、或依赖浏览器登录态的活绝不外包）。安装器若检测到云电脑扫描根目录 `~/agent-data/workflows/`，会自动同步一份 `oi/` 过去实现跨 Bot 自动发现（无需寻找不存在的全局 `AGENTS.md`）。
- **`antigravity`**（[`hosts/antigravity/`](hosts/antigravity/README.md)）：面向 **Google Antigravity** 产出型工作台，在不显著拖慢时效前提下支持异步并行产出，并默认附带安装后台派单子智能体定义 `~/.gemini/config/agents/oi/agent.md`。
- **`claude-code`**（[`hosts/claude-code/`](hosts/claude-code/README.md)）：面向 **Claude Code / Codex CLI / Cursor** 等开发 Agent，将通用 14 行规则装至 `~/.claude/skills/oi/`，并附可选的 `CLAUDE.md` 2 行触发片段。
- **`generic`**（[`hosts/generic/`](hosts/generic/README.md)）：面向 **OpenClaw** 或其他任意终端 Agent 的通用中立版，默认装入 `~/.agents/skills/oi/`，并支持 `--skill-dir` 指定任意自定义目录。

### 二、动态三档放权与高审美三段式把关

并非所有外部模型都有同样的判断力。`oi` 允许为每个 Profile 设定不同分工档位：`fast` 只接翻译、清洗、格式转换等纯机械活；默认的 **`standard`** 对中小功能活全外包免重读全文，遇到调研报告、方案设计和高审美 HTML/UI 交付件时，严格走「**主控先定结构与审美基调 -> Oi 铺内容产初版 -> 主控严审并用 `--resume` 最多打回 2 次、再亲自精修定调**」的三段式节奏；接入旗舰后端时则可切到 `flagship`，把调研框架和初稿结构设计也一并放权。交付时是否附上 `Oi（PROVIDER / MODEL）` 透明署名，也可通过 `--set-attribution on|off` 随时开关。

### 三、沙箱隔离、密钥脱敏与洁净回执

每次派单执行都会在目标目录记录快照（自动忽略 `.git`、`.oi`、`node_modules`、`__pycache__`），明确列出新增和修改的文件字节数，而 `stdout` 只返回精简摘要并将完整内容落盘 `.oi/last-result.md`。所有真实密钥都只保存在 `0600` 权限的 `~/.config/oi/config.json` 内，在结果返回、日志保存乃至报错路径中被统一替换为 `***REDACTED***`。遇到 `10`（鉴权失败）或 `11`（限流）直接止损汇报不重试；以 `root` 身份在容器里运行 `--mode full` 时会自动降权为安全编辑白名单模式；类似 Claude Code 接入第三方模型时打印的 `[claude-code:unrecognized_model]` 无害警告，也会被自动过滤出主摘要（同时在 `.oi/last-run.json` 保留原始 stderr 供排障）。

---

## 实战避坑守则

- **关键口径写死在 `task.md` 里**：统计定义、边界条件或输出格式如果不写明，外包模型会自行选一种自洽假设落地，事后返工反而更耗时间。
- **大改宁可新开任务，不硬拖超长 `--resume`**：`--resume` 适合 2～3 条小批注的轻量打回；一旦对话轮次已深，新开一次写明目标文件和改动位置的任务更稳、更省 Token，也不易撞上轮次上限。
- **高审美与核心交付保留主控终审**：让 Oi 低成本把工作推到 90 分，最后花几十秒由主控 Agent 复核逻辑细节和视觉观感，是整套方案性价比最高的使用姿势。

---

## 手动安装与日常命令速查

如果你习惯自己敲终端命令：

```bash
# 方式 1：克隆仓库安装（示例：Grok Bot 接入 DeepSeek）
git clone https://github.com/duyuze39/oi.git && cd oi
bash scripts/install.sh --preset deepseek --host grok-bot --api-key "<你的 API Key>"

# 方式 2：直接运行全自包含单文件安装包（示例：OpenRouter，或 Antigravity 盘活 Gemini 额度）
bash dist/deploy-oi.sh --preset openrouter --host claude-code --model "anthropic/claude-sonnet-5-5" --api-key "<你的 API Key>"
bash dist/deploy-oi.sh --preset google-gemini --host antigravity --api-key "<你的 Gemini Key>"
```

常用运维与派单命令：

```bash
oi --list-presets                                   # 查看全部 18 种内置主流厂商预设
oi --show-config                                    # 无敏查看激活 Profile、模型、档位与署名开关
oi --self-test                                      # 运行双步端到端自检

oi --dir ./work --task-file ./work/task.md          # 标准写任务执行
oi --dir ./repo --mode readonly --prompt "..."      # 严格只读巡检
oi --dir ./work --resume <SESSION_ID> --prompt "..."# 带批注返工或断点续跑

oi --set-model <新模型ID>                           # 先只读探针验证通过，再原子写回模型配置
oi --configure-profile stepfun --preset stepfun-cn --api-key "<KEY>" --set-default
oi --use-profile deepseek                           # 在已配置好的多个厂商间一键切换
oi --set-tier fast --policy-note "..."              # 按需调整分工档位（fast / standard / flagship）
oi --set-attribution off                            # 随时开启/关闭结果署名（on / off）
```

---

## 目录结构

```text
oi/
├── AGENT_INSTALL.md                 # 专供 AI Agent 读取的「4 题无脑部署牵引协议」
├── README.md                        # 英文主文档
├── README_CN.md                     # 简体中文完整文档
├── CHANGELOG.md                     # 版本更新日志
├── LICENSE                          # MIT 开源许可证
├── bin/oi                           # 纯 Python 3 标准库核心执行引擎
├── hosts/                           # 对称的宿主开箱适配包
│   ├── grok-bot/                    # Personal Agent 速度闸门版 Skill + workflows 实机指南
│   ├── antigravity/                 # 并行工作台版 Skill + 后台派单子智能体 agent.md
│   ├── claude-code/                 # Claude Code / Codex / Cursor 指南 + 可选 CLAUDE.md 片段
│   └── generic/                     # 通用中立宿主版 Skill（适配 OpenClaw 及其他 Agent）
├── prompts/
│   └── main-bot-deploy.md           # 发给任意 Agent 的现成零门槛部署 Prompt
├── scripts/
│   ├── install.sh                   # 直接读取 bin/oi 预设的唯一真相源安装脚本
│   └── build-bundle.sh              # 一键打包生成单文件 dist/deploy-oi.sh
├── dist/deploy-oi.sh                # 自动生成的可移植单文件安装脚本
└── tests/test_oi.py                 # 全量单元测试与隔离沙箱端到端验收
```

---

## 本地打包与测试校验

```bash
bash scripts/build-bundle.sh
bash -n scripts/install.sh scripts/build-bundle.sh dist/deploy-oi.sh
python3 -m py_compile bin/oi tests/test_oi.py
python3 -m unittest discover -s tests -v
```

## 作者与开源协议

当前版本：`v0.2.0` · [更新日志](CHANGELOG.md)

作者：[Yuze DU (@duyuze39)](https://github.com/duyuze39)

基于 [MIT License](LICENSE) 开源 © 2026 [Yuze DU](https://github.com/duyuze39)
