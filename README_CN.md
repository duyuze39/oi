# Oi（Outsourcing Intelligence，外包智能）

> **让最聪明的主控 Agent 专心做结构设计、审美把关与人类对齐；把高消耗的机械体力活，通过一个零依赖的本地外包引擎甩给你手里闲置的第三方 API 或 Coding Plan。**

[English](README.md) | 简体中文

---

## 零门槛上手：把仓库地址直接发给你的 Agent

你不需要自己读脚本、配环境变量或记参数。只要把下面这段话直接发给你的 **Grok Bot、Antigravity、Claude Code、OpenClaw、Cursor** 或任何带终端权限的 Agent，它就会自动读取 [`AGENT_INSTALL.md`](AGENT_INSTALL.md)，先静默检查本机已有 CLI 和 Skills 目录，再用 **4 个简短选择题**牵引你完成个性化部署并跑通自检：

```markdown
请先阅读这个仓库里的 `AGENT_INSTALL.md`，静默检查我当前机器的 CLI 与全局 Skills 目录，再用里面的「4 个简短选择题」引导我按宿主风格、后端厂商/模型、放权档位和署名偏好完成 Oi (Outsourcing Intelligence) 的部署与 `oi --self-test` 自检：https://github.com/duyuze39/oi
```

---

## 为什么叫 Oi，以及为什么不做看护式多 Bot？

用过几周主控 Agent（无论是个人对话助理，还是 Antigravity 这类产出型工作台）就会发现一个共同的矛盾：真正耗掉你额度的，往往不是最需要思考力的那几步拍板，而是反复读长日志、清洗几千行脏数据、写重复单元测试、或者先搭出一套 800 行 HTML 页面骨架这类**体量大但确定性高**的「生产体力活」。很多时候你手里明明还有闲置的 DeepSeek、OpenRouter、OpenAI Codex、Gemini 或国内各大 Coding Plan 额度，却懒得为每个模型单独维护一套繁琐的本地工程和 Prompt。

市面上也有重型多 Agent 编排框架或 MCP 路由网关，但它们经常带来另一个麻烦：为了省额度，先得往主 Agent 的上下文里塞进几百行规则，或者养一群互相对话、相互请示的看护式 Bot，结果沟通本身就吃掉了大量 Token 和时间。**Oi（Outsourcing Intelligence，外包智能）** 选了一条极致克制的路：它是一个纯 Python 3 标准库实现的无头外包执行引擎，把执行权限、目录快照、密钥隔离、断点续跑与错误止损全部收进单文件 `bin/oi`；而常驻在主 Agent 脑子里的规则卡片只有 **14 行**，换模型、接新厂商的手册则完全不常驻，只有在你明确提出「换模型 / 接 Key / 调档」时才按需翻开。主控 Agent 依然掌握唯一的总编辑权和人类对齐标准，Oi 只安静地当一个「派得出、收得回、不出乱」的本地外包团队。

---

## 全球及中文区主流厂商全覆盖（4 大 Runner × 18 种预设）

Oi 底层直接复用 **4 个官方无头 CLI 内核**（`claude`、`codex`、`gemini`、`agy`），并在同一套 `~/.config/oi/config.json`（文件权限 `0600`）里内置 **18 种主流厂商预设**。你可以同时配置多家账号，平时用 `oi --use-profile <名称>` 一键切换，或者在单次调用时加 `--profile <名称>` 临时点将。

| 分类 | Preset ID | 底层 Runner | 端点 / 接入方式 | 默认模型 | 推荐档位 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **全球主力后端** | `deepseek` | `claude` | `https://api.deepseek.com/anthropic` | `deepseek-chat` | `standard` |
| | `openrouter` | `claude` | `https://openrouter.ai/api` | *（按需指定模型）* | `flagship` |
| | `openai-codex` | `codex` | OpenAI 官方 `codex exec` | *（跟随 Runner 默认）* | `flagship` |
| | `google-gemini` | `gemini` | Google Gemini CLI 官方 | `gemini-2.5-pro` | `flagship` |
| | `google-agy` | `agy` | Google Antigravity CLI | *（跟随 Runner 默认）* | `flagship` |
| | `anthropic` | `claude` | Anthropic 官方 API | *（跟随 Runner 默认）* | `flagship` |
| **中文区主流 Coding Plan** | `glm-cn` / `glm-global` | `claude` | `open.bigmodel.cn/api/anthropic` · `api.z.ai/api/anthropic` | `glm-4.7` | `standard` |
| | `kimi-cn` / `kimi-global` | `claude` | `api.moonshot.cn/anthropic` · `api.moonshot.ai/anthropic` | `kimi-k2-thinking` | `standard` |
| | `minimax-cn` / `minimax-global` | `claude` | `api.minimaxi.com/anthropic` · `api.minimax.io/anthropic` | `MiniMax-M4` | `standard` |
| | `qwen-cn` / `qwen-global` | `claude` | `coding.dashscope.aliyuncs.com/apps/anthropic` · `-intl` | `qwen3.7-plus` | `standard` |
| | `volcengine-ark` | `claude` | `https://ark.cn-beijing.volces.com/api/coding` | `ark-code-latest` | `standard` |
| | `stepfun-cn` / `stepfun-global` | `claude` | `api.stepfun.com/step_plan` · `api.stepfun.ai/step_plan` | `step-5` | `standard` |
| **自定义兼容网关** | `anthropic-compat` | `claude` | 任意 Anthropic 兼容端点（LiteLLM / CCR / OneAPI） | *（按需指定）* | `standard` |

针对第三方接入 Claude Code 时最常见的坑，`oi` 在子进程环境层做了两件实打实的兜底处理：只要开启自定义 `base_url`，就会自动清除可能冲突的原生 `ANTHROPIC_API_KEY`，并把 `ANTHROPIC_DEFAULT_SONNET_MODEL`、`ANTHROPIC_DEFAULT_OPUS_MODEL`、`ANTHROPIC_DEFAULT_HAIKU_MODEL` 和 `CLAUDE_CODE_SUBAGENT_MODEL` 一并对齐到当前模型，防止第三方网关因为不认识默认 Claude 子模型名而返回 404。

---

## 核心架构与协作设计

### 一、按宿主性格分流的极薄 Skill（≤ 15 行常驻）

同样叫外包，对话式个人助理和 IDE 产出工作台的节奏完全不同。安装脚本通过 `--host` 提供三种经过实测精简的 Skill 模板：面向 Grok Bot、OpenClaw 等个人助手的 **`personal`** 版把「速度与紧急度闸门」放在第一条——用户催快一点、几句话能答完、或依赖浏览器登录态的活绝不外包；面向 Antigravity 等工作台的 **`workbench`** 版则允许在不显著拖慢时效前提下后台异步并行产出，并支持一键附装后台派单子智能体定义；而 **`generic`** 版则去除了特定宿主命名，方便放进 Claude Code、Cursor 或自建 Agent 体系中。低频使用的配置命令全部收进同目录 `ADMIN.md`，日常对话零常驻消耗。

### 二、动态三档放权与高审美三段式把关

并非所有外部模型都有同样的判断力。`oi` 允许为每个 Profile 设定不同分工档位：`fast` 只接翻译、清洗、格式转换等纯机械活；默认的 **`standard`** 对中小功能活全外包免重读全文，遇到调研报告、方案设计和高审美 HTML/UI 交付件时，严格走「**主控先定结构与审美基调 -> Oi 铺内容产初版 -> 主控严审并用 `--resume` 最多打回 2 次、再亲自精修定调**」的三段式节奏；接入旗舰后端时则可切到 `flagship`，把调研框架和初稿结构设计也一并放权。交付时是否附上 `Oi（PROVIDER / MODEL）` 透明署名，也可通过 `--set-attribution on|off` 随时开关。

### 三、沙箱隔离、密钥脱敏与洁净回执

每次派单执行都会在目标目录记录快照（自动忽略 `.git`、`.oi`、`node_modules`、`__pycache__`），明确列出新增和修改的文件字节数，而 `stdout` 只返回精简摘要并将完整内容落盘 `.oi/last-result.md`。所有真实密钥都只保存在 `0600` 权限的 `~/.config/oi/config.json` 内，在结果返回、日志保存乃至报错路径中被统一替换为 `***REDACTED***`。遇到 `10`（鉴权失败）或 `11`（限流）直接止损汇报不重试；以 `root` 身份在容器里运行 `--mode full` 时会自动降权为安全编辑白名单模式；类似 Claude Code 接入第三方模型时打印的 `[claude-code:unrecognized_model]` 无害警告，也会被自动过滤出主摘要（同时在 `.oi/last-run.json` 保留原始 stderr 供排障）。

---

## 真机实测 Benchmark 与诚实避坑实录

为了确认外包到底靠不靠谱，我们在本机基于 `stepfun / step-5` 做了一轮覆盖只读排雷、脏数据清洗与高审美重型交付件的完整真机实测。数据不加滤镜，好坏如实汇报如下：

| 实测场景 | 权限模式 | 耗时 / 轮次 | 实测结果与可复用教训 |
| :--- | :--- | :--- | :--- |
| **`oi --self-test`**（双步自检） | `readonly` + `full` | **6.4s** | 连通探针 `2.2s`，`demo_report.md` 落盘验收 `4.2s`。 |
| **Case 1：只读跨文件排雷** | `readonly` | **25.9s**（4 轮） | `CHANGED_FILES: (none)` 零越界改写，精准揪出全部 **3/3** 预设隐蔽隐患。 |
| **Case 2：脏数据清洗 + 18 项单测** | `full` | **49.7s**（13 轮） | 金额汇总与品类口径 **0 误差**，18 项单元测试全过。**暴露教训**：任务书对『有效订单数是否含退款』未写死定义，外包模型会自行挑选一种自洽假设落地；关键统计口径必须在 `task.md` 里写清。 |
| **Case 1 + Case 2 并发执行** | 双路并发 | **82.6s** 总墙钟 | 工作区隔离与 `.oi/` 状态互不踩踏，全程零密钥泄漏。 |
| **Case 3：825 行高审美 HTML Dashboard + `--resume` 返工** | `full` -> `--resume` | 初版 **223.2s**（30 轮）-> 返工 **91.0s**（26 轮撞 `MAX_TURNS`） | 初版产出完整交互式 825 行单页看板。使用 `--resume` 返工 3 条细节批注时，修改全部成功写盘，但因多轮会话缓存上下文滚动至约 1.78M Token 并反复自检，在 26 轮触及默认轮次上限（退出码 `13`）；且主控代理终审时揪出并顺手修平了一处 `chartData.hidden = !expanded` 布尔反转 Bug。 |

这两条真实教训直接沉淀成了 Oi 的使用守则：第一，当需要多处精修或原任务轮次已经很深时，**新开一次带精确文件路径与行号的任务，比硬拖 `--resume` 更省时间也更稳**；第二，高审美交付件务必坚持主控代理做最后一次终审与微调，Oi 负责帮你用低成本推到 90 分，最后那 10 分的审美和细节直觉交给主代理自己收尾最划算。

---

## 手动安装与日常命令速查

如果你习惯自己敲终端命令：

```bash
# 方式 1：克隆仓库安装（示例：接入 DeepSeek，personal 宿主风格）
git clone https://github.com/duyuze39/oi.git && cd oi
bash scripts/install.sh --preset deepseek --host personal --api-key "<你的 API Key>"

# 方式 2：直接运行全自包含单文件安装包（示例：接入 OpenRouter 或 OpenAI Codex）
bash dist/deploy-oi.sh --preset openrouter --model "anthropic/claude-sonnet-4" --api-key "<你的 API Key>"
bash dist/deploy-oi.sh --preset openai-codex --host workbench --api-key "<你的 OpenAI Key>" --install-antigravity-agent
```

常用运维与派单命令：

```bash
oi --list-presets                                   # 查看全部 18 种内置主流厂商预设
oi --show-config                                    # 无敏查看激活 Profile、模型、档位与署名开关
oi --self-test                                      # 运行双步端到端自检

oi --dir ./work --task-file ./work/task.md          # 标准写任务执行
oi --dir ./repo --mode readonly --prompt "..."      # 严格只读巡检
oi --dir ./work --resume <SESSION_ID> --prompt "..."# 带批注返工或断点续跑

oi --set-model <新模型ID> [--tier flagship]          # 先只读探针验证通过，再原子写回模型配置
oi --configure-profile glm --preset glm-cn --api-key "<KEY>" --set-default
oi --use-profile deepseek                           # 在已配置好的多个厂商间一键切换
oi --set-tier flagship --policy-note "..."          # 调整任务放权档位与自定义边界
oi --set-attribution off                            # 随时开启/关闭结果署名（on / off）
```

---

## 目录结构

```text
oi/
├── AGENT_INSTALL.md                 # 专供 AI Agent 读取的「4 题无脑部署牵引协议」
├── README.md                        # 英文主文档
├── README_CN.md                     # 简体中文完整文档
├── LICENSE                          # MIT 开源许可证
├── bin/oi                           # 纯 Python 3 标准库核心执行引擎
├── skills/oi/
│   ├── SKILL.md                     # ≤ 15 行常驻卡片（personal 个人助理速度闸门版）
│   ├── SKILL.generic.md             # ≤ 15 行常驻卡片（通用中立宿主版）
│   └── ADMIN.md                     # 0 常驻按需运维手册（换模型/接厂商/开关署名）
├── antigravity/
│   ├── skills/oi/{SKILL.md,ADMIN.md}# Antigravity 并行产出工作台定制版 Skill 与手册
│   └── agents/oi/agent.md           # 可选安装的 Antigravity 后台派单子智能体定义
├── prompts/
│   ├── main-bot-deploy.md           # 发给任意 Agent 的现成零门槛部署 Prompt
│   └── sub-bot-instruction.md       # 极简 2 行子 Bot / 管家 Bot 指令模板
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

作者：[Yuze DU (@duyuze39)](https://github.com/duyuze39)

基于 [MIT License](LICENSE) 开源 © 2026 [Yuze DU](https://github.com/duyuze39)
