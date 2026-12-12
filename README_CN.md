<div align="center">

# Oi（Outsourcing Intelligence，外包智能）

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/headline-cn-dark.svg">
  <img alt="Grok Bot、Codex、Claude Code 额度用得飞快？" src="assets/headline-cn.svg" width="497">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/solution-cn-dark.svg">
  <img alt="把琐碎工作外包给其他物美价廉的 API 或者 Token Plan，节省主 Agent 额度，还不影响最终交付效果。" src="assets/solution-cn.svg" width="670">
</picture>

[English](README.md) · [简体中文](README_CN.md)

[为什么用 Oi](#为什么用-oi) · [快速开始](#快速开始) · [宿主适配](#宿主适配包) · [工作方式](#一次外包怎么跑) · [预设](#预设)

[![CI](https://github.com/duyuze39/oi/actions/workflows/ci.yml/badge.svg)](https://github.com/duyuze39/oi/actions/workflows/ci.yml)
[![Python 3.8+](https://img.shields.io/badge/python-3.8%2B-blue.svg)](https://www.python.org/downloads/)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/highlight-cn-dark.svg">
  <img alt="Oi。琐碎工作外包出去。用平价 API 或 Token Plan 省额度。最终交付不受影响。" src="assets/highlight-cn.svg" width="960">
</picture>

</div>

## 为什么用 Oi

- **主上下文保持短。** 长日志、清洗、翻译、重复测试和长文初稿都交给另一个 CLI 去跑，主控不用把这些长内容留在自己的上下文里。
- **拿回来的是一张短回执。** 上面是结果：完成与否、改了哪些文件、一段简短摘要。
- **一个文件，零依赖。** [`bin/oi`](bin/oi) 是单个 Python 3 文件，只用标准库。
- **内置 18 个预设。** 这些长工作可以接到平价 API、包月 Coding Plan，或 Gemini API / Google AI Pro 这类订阅附赠额度。
- **质量仍由主控 Agent 把关。** 结构、审美和最后一版留在主控。Oi 负责把量大的部分跑完。
- **密钥不出现在输出里。** 回执里看不到，保存下来的结果里也看不到。

**给谁用。** 已经在用主控 Agent 的人：[Grok Bot](hosts/grok-bot/README.md)、[Google Antigravity](hosts/antigravity/README.md)、[Claude Code、Codex CLI 或 Cursor](hosts/claude-code/README.md)、[OpenClaw 或其他能跑终端的 Agent](hosts/generic/README.md)。你手里还有另一套账号，更适合拿去读长日志、清洗数据、翻译、补重复测试、铺长文初稿。

```mermaid
flowchart LR
  A["主控 Agent"] -->|task.md| B[Oi]
  B --> C["无头 runner"]
  B -->|回执| A
```

当前版本：`v0.2.0` · [更新日志](CHANGELOG.md)

## 快速开始

需要 Python 3。真正派一次任务还需要对应预设的 API Key，以及该预设的 runner 在 `PATH` 里。下面的例子和多数预设一样，用的是 `claude`。

`deepseek` 是最短的完整例子：runner `claude`，模型 `deepseek-flash`，端点 `https://api.deepseek.com/anthropic`。

```bash
git clone https://github.com/duyuze39/oi.git
cd oi
export PATH="$HOME/.local/bin:$PATH"
bash scripts/install.sh --preset deepseek --host generic --api-key "$OI_API_KEY"
```

接着派一个最小任务：

```bash
mkdir -p "$HOME/oi-demo"
cat > "$HOME/oi-demo/task.md" << 'EOF'
Create hello.md in this directory.
The file must contain the heading `# Hello from Oi` and nothing else.
Do not create any other files.
EOF

oi --dir "$HOME/oi-demo" --task-file "$HOME/oi-demo/task.md"
```

每次运行都会打出回执。技能要求宿主看 `STATUS`、`CHANGED_FILES`、`SESSION_ID` 和 `SUMMARY`。命令还会打印 `SUBTYPE`、`MODE`、`DURATION_SEC` 和 `TURNS`。`TURNS` 是 runner JSON 的 `num_turns`（回执里的 `TURNS_NOTE` 会写明这一点），和 `--max-turns`（默认 100）不是同一计数。在 claude runner 上，这个参数限制的是 Claude Code 的 API 往返。成功时 `num_turns` 可以高于该上限；因轮次上限停下时，`num_turns` 常常是上限加一。Oi 不会改写这个数字。下面是截短后的样子：

```text
STATUS: SUCCESS
PROVIDER: deepseek
RUNNER: claude
MODEL: deepseek-flash
TIER: standard
SESSION_ID: <id，runner 没返回时是 none>
CHANGED_FILES:
- hello.md (<size> bytes)
FULL_RESULT_FILE: <工作目录>/.oi/last-result.md
SUMMARY:
<短摘要>
```

只读、不写文件：

```bash
oi --dir "$HOME/oi-demo" --mode readonly --prompt "List the files in this directory in one sentence."
```

<details>
<summary>安装细节：先不填 Key、runner 怎么装、自检</summary>

克隆之后，不装、不填 Key，也可以先看预设和参数：

```bash
git clone https://github.com/duyuze39/oi.git
cd oi
python3 bin/oi --list-presets
python3 bin/oi --help
```

先在当前 shell 里导出 `OI_API_KEY`（省略 `--api-key` 时，安装脚本也会读 `STEP_PLAN_API_KEY`）。Key 写入 `~/.config/oi/config.json`（权限 `0600`），过程不回显。两个变量都没设置时，安装脚本仍会拷贝 `oi` 和技能、运行 `oi --show-config`，并跳过在线自检。

`--host generic` 把中立版技能装到 `~/.agents/skills/oi/`。同一条脚本把 `oi` 拷到 `~/.local/bin/oi`，并做 `~/bin/oi` 软链。如果找不到 `claude`，安装脚本会执行 `bin/oi` 里写好的安装提示（Claude Code 安装脚本，失败再 `npm install -g @anthropic-ai/claude-code`）。不想自动装 runner 就加 `--skip-runner-install`。不想在安装时打一次在线调用就加 `--skip-self-test`。

Key 和 runner 都在时，安装脚本会跑 `oi --show-config`（不含密钥）和 `oi --self-test`。自检通过时会打印 `STATUS: SELF_TEST_PASSED`。

新开的 shell 会从安装脚本追加到 `~/.bashrc`、`~/.zshrc`、`~/.profile` 的 `PATH` 片段里找到 `~/.local/bin`。不写 `--host` 时默认是 `personal`，也就是 `grok-bot` 的别名。`openrouter` 和 `anthropic-compat` 不预存模型名：请加 `--model`；`anthropic-compat` 还要加 `--base-url`。

</details>

---

## 或者把安装交给 Agent

把下面这段话发给一个能跑终端的 Agent。它应按 [`AGENT_INSTALL.md`](AGENT_INSTALL.md) 做：只读预检，然后四个选择题（宿主、预设、档位与署名、Key 现在给还是稍后自己配），再安装并验收。协议要求它不要打印 `~/.config/oi/`。

```markdown
请先阅读这个仓库里的 `AGENT_INSTALL.md`，再用其中的 4 个简短选择题引导我完成 Oi 的安装与验收：https://github.com/duyuze39/oi
```

其他现成说法见 [`prompts/main-bot-deploy.md`](prompts/main-bot-deploy.md)。同一套参数也可以跑单文件包 [`dist/deploy-oi.sh`](dist/deploy-oi.sh)，由 [`scripts/build-bundle.sh`](scripts/build-bundle.sh) 重新打包。

---

## 宿主适配包

用 `--host` 选择。每个包都是 14 行 `SKILL.md` 加一份按需阅读的 `ADMIN.md`。说明：

| `--host` | 面向 | 安装位置 | 指南 |
| :--- | :--- | :--- | :--- |
| `grok-bot`（别名 `personal`，安装脚本默认值） | Grok Bot 一类 Personal Agent。紧急、一两句能答完、以及依赖浏览器登录态的事留在主控。 | `~/.grok/skills/oi/`。若存在 `~/agent-data/workflows`，还会同步到 `~/agent-data/workflows/oi/`。 | [hosts/grok-bot/README.md](hosts/grok-bot/README.md) |
| `antigravity` | Google Antigravity。同时安装后台派单子智能体。别名 `workbench` 只装技能，除非再加 `--install-antigravity-agent`。 | `~/.gemini/config/skills/oi/` 与 `~/.gemini/config/agents/oi/agent.md` | [hosts/antigravity/README.md](hosts/antigravity/README.md) |
| `claude-code` | Claude Code、Codex CLI、Cursor。可选地把两行规则追加到 `~/.claude/CLAUDE.md`。 | `~/.claude/skills/oi/` | [hosts/claude-code/README.md](hosts/claude-code/README.md) · [片段](hosts/claude-code/claude-md-snippet.md) |
| `generic` | OpenClaw 或其他终端 Agent。`--skill-dir` 可以再装一份到自定义目录。 | `~/.agents/skills/oi/` | [hosts/generic/README.md](hosts/generic/README.md) |

三份技能正文： [通用](hosts/generic/skills/oi/SKILL.md)、[grok-bot](hosts/grok-bot/skills/oi/SKILL.md)、[antigravity](hosts/antigravity/skills/oi/SKILL.md)。`claude-code` 安装的是通用版正文。若 `~/.agents/skills` 已经存在，除 `generic` 外的宿主还会把 `~/.agents/skills/oi` 软链到主技能目录。`generic` 则在 `~/.claude/skills` 存在时软链 `~/.claude/skills/oi`。

---

## 一次外包怎么跑

内置预设的默认档位都是 `standard`。用 `oi --set-tier fast|standard|flagship` 修改。`oi --show-config` 会打印 `bin/oi` 里该档位的 `POLICY` 原文。

- **`fast`** — 摘要、翻译、数据清洗、格式转换、小脚本。
- **`standard`** — 这类活看 `CHANGED_FILES` 和 `SUMMARY` 即可交付，主控不重读全文。调研和高审美交付（报告、方案、长 HTML）走三段：主控把结构和验收标准写进 `task.md`；Oi 在 `--dir` 里产初稿；主控审阅，必要时用 `--resume <SESSION_ID>` 打回 2～3 条具体批注，最多两轮，再亲自定稿。
- **`flagship`** — 你特意接了旗舰后端时，Oi 也可以起草最初的结构。主控仍做轻量终审。

`--mode`（默认 `full`）：

- `full` — 在工作目录里执行。以 root 运行时会降为「允许编辑 + 显式工具白名单」。
- `edit` — 只放行编辑。
- `readonly` — 只读检查。

stdout 就是回执。全文另外落在 `<工作目录>/.oi/last-result.md`，原始运行（含 stderr）在 `.oi/last-run.json`。密钥会被换成 `***REDACTED***`。目录快照对比会跳过 `.git`、`node_modules`、`__pycache__`、`.venv` 和 `.oi`。

止损退出码：`10` 鉴权失败，`11` 限流，`12` 模型不存在，`13` 达到轮次上限（回执仍建议 `--resume`，写明本次用过的 `--max-turns`，并要求续跑时传入更高的 `--max-turns`，因为沿用相同预算可能再次达到上限），`124` 超时，`2` 配置错误。技能要求宿主遇到 `10` 和 `11` 立即汇报、不要自动重试。无害的 `[claude-code:unrecognized_model]` 会从 `SUMMARY` 里滤掉，原始 stderr 仍留在 `.oi/last-run.json`。

`claude` runner 上，只要 `base_url` 非空，子进程环境会去掉 `ANTHROPIC_API_KEY`，并把 `ANTHROPIC_DEFAULT_SONNET_MODEL`、`ANTHROPIC_DEFAULT_OPUS_MODEL`、`ANTHROPIC_DEFAULT_HAIKU_MODEL`、`CLAUDE_CODE_SUBAGENT_MODEL` 设成当前模型。

新配置的署名默认开启。`oi --set-attribution off` 关掉页脚。开启时，技能按回执里的 `PROVIDER / MODEL` 署名。

和技能一致的用法：

- 把口径、边界和输出格式写进 `task.md`。
- `--resume` 用来做两到三次针对性修改。如果上一次是因为轮次上限停下的，续跑时要传入比提示里更高的 `--max-turns`；沿用相同预算可能再次达到上限。会话拉得很长时，仍会比「新开一次并写明文件」更早撞上 `--max-turns`（默认 100）。回执 `TURNS` 始终是 runner 的 `num_turns`，不是那份预算。
- 高审美结果的最后一遍留在主控 Agent。

---

## 命令

```bash
oi --version
oi --list-presets
oi --show-config
oi --self-test

oi --dir ./project --task-file ./project/task.md
oi --dir ./repo --mode readonly --prompt "..."
oi --dir ./project --resume <SESSION_ID> --prompt "..."

oi --set-model <新模型>                    # 先做连通性探针；--no-verify 则离线写入
oi --set-tier standard                     # fast | standard | flagship
oi --set-attribution on                    # 或 off
oi --use-profile <名称>                    # 改保存的默认 Profile
oi --profile <名称>                        # 只影响这一次
oi --configure-profile stepfun --preset stepfun-cn --api-key "<KEY>" --set-default
```

`--task-file` 和 `--prompt` 互斥。`--prompt -` 从标准输入读。其他默认值：`--timeout 600`、`--max-turns 100`、`--max-summary-chars 2500`、`--dir .`。`--max-turns` 仍是显式可覆盖的上限，到达上限时 Oi 会停下。在 claude runner 上，它会原样传给 Claude Code 的 `--max-turns`。回执 `TURNS` 是 runner 的 `num_turns`，不会被改写成与上限相同。`oi --configure-profile` 还可以带 `--runner`、`--base-url`、`--model`、`--tier` 和 `--auto-install-runner`。

---

## 预设

`bin/oi` 内置 18 个预设。`oi --list-presets` 会打印 runner、Profile 名、模型、档位和 base URL。档位默认都是 `standard`。下面几家有同模型、不同端点的 `-global` 预设：`stepfun-global`、`glm-global`、`kimi-global`、`minimax-global`、`qwen-global`。

| 预设 | Runner | Base URL | 预设里写入的模型 |
| :--- | :--- | :--- | :--- |
| `deepseek` | `claude` | `https://api.deepseek.com/anthropic` | `deepseek-flash` |
| `google-gemini` | `gemini` | runner 默认 | 空（预设说明：Gemini CLI 自动路由 Gemini 4；可用 Gemini API / Google AI Pro 额度） |
| `openrouter` | `claude` | `https://openrouter.ai/api` | 空（请传 `--model`；预设说明：Anthropic 兼容层，300+ 模型） |
| `openai-codex` | `codex` | runner 默认 | 空（预设说明：Codex CLI 默认，例如 `gpt-6.1-sol`） |
| `anthropic` | `claude` | runner 默认 | 空（预设说明：CLI 默认，例如 `claude-sonnet-5-5`） |
| `google-agy` | `agy` | runner 默认 | 空（Antigravity CLI） |
| `stepfun-cn` | `claude` | `https://api.stepfun.com/step_plan` | `step-5` |
| `glm-cn` | `claude` | `https://open.bigmodel.cn/api/anthropic` | `glm-5.3` |
| `kimi-cn` | `claude` | `https://api.moonshot.cn/anthropic` | `kimi-k3.1-pro` |
| `minimax-cn` | `claude` | `https://api.minimaxi.com/anthropic` | `MiniMax-M4` |
| `qwen-cn` | `claude` | `https://coding.dashscope.aliyuncs.com/apps/anthropic` | `auto` |
| `volcengine-ark` | `claude` | `https://ark.cn-beijing.volces.com/api/coding` | `ark-code-latest` |
| `anthropic-compat` | `claude` | 空，直到你传 `--base-url` | 空，直到你传 `--model` |

`anthropic-compat` 用来接自定义网关（LiteLLM、Claude Code Router、One API，或其他 Anthropic 兼容端点）：

```bash
oi --configure-profile custom --preset anthropic-compat \
  --base-url "<URL>" --model "<MODEL>" --api-key "<KEY>" --set-default
```

多套 Profile 放在同一份 `config.json` 里。`oi --use-profile <名称>` 切换默认。每个预设写入的名字（`deepseek`、`stepfun`、`google`、`openrouter`、`openai`、`anthropic`、`glm`、`kimi`、`minimax`、`qwen`、`ark`、`google-agy`、`custom`）就是 `--list-presets` 里的 `profile=`。同一家的国内站和国际站共用这个名字，再配置另一个会覆盖同一 Profile 的 base URL。

安装脚本和 `oi --auto-install-runner` 使用的 runner 安装提示也在 `bin/oi` 里：

| Runner | 提示 |
| :--- | :--- |
| `claude` | `curl -fsSL https://claude.ai/install.sh \| bash`，或 `npm install -g @anthropic-ai/claude-code` |
| `codex` | `npm install -g @openai/codex` |
| `gemini` | `npm install -g @google/gemini-cli` |
| `agy` | `curl -fsSL https://antigravity.google/cli/install.sh \| bash` |

---

## 目录

```text
oi/
├── assets/                          # 开头一句和横幅，浅色与深色
│   ├── headline.svg
│   ├── headline-dark.svg
│   ├── headline-cn.svg
│   ├── headline-cn-dark.svg
│   ├── solution.svg
│   ├── solution-dark.svg
│   ├── solution-cn.svg
│   ├── solution-cn-dark.svg
│   ├── highlight.svg
│   ├── highlight-dark.svg
│   ├── highlight-cn.svg
│   └── highlight-cn-dark.svg
├── AGENT_INSTALL.md                 # 给 Agent 的 4 题安装协议
├── README.md                        # 英文
├── README_CN.md                     # 简体中文
├── CHANGELOG.md
├── LICENSE                          # MIT
├── bin/oi                           # CLI
├── hosts/
│   ├── grok-bot/                    # 技能、ADMIN、workflows 说明、子 Bot 提示
│   ├── antigravity/                 # 技能、ADMIN、agents/oi/agent.md
│   ├── claude-code/                 # 指南 + 可选 CLAUDE.md 片段
│   └── generic/                     # 中立技能 + ADMIN
├── prompts/main-bot-deploy.md
├── scripts/install.sh               # 安装脚本；预设从 bin/oi 读取
├── scripts/build-bundle.sh
├── dist/deploy-oi.sh                # 单文件安装包
└── tests/test_oi.py
```

## 测试

```bash
bash scripts/build-bundle.sh
bash -n scripts/install.sh scripts/build-bundle.sh dist/deploy-oi.sh
python3 -m py_compile bin/oi tests/test_oi.py
python3 -m unittest discover -s tests -v
```

## 许可

作者：[Yuze DU (@duyuze39)](https://github.com/duyuze39)

基于 [MIT License](LICENSE) 开源 © 2026 [Yuze DU](https://github.com/duyuze39)
