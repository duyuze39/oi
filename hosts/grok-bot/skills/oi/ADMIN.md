# Oi（Outsourcing Intelligence）运维与多厂商切换手册（仅按需读取）

**Oi** 是 **Outsourcing Intelligence（外包智能）** 的简称，代表把适合独立执行的分析、清洗、编码与长内容生产外包给第三方大模型无头执行，从而替主控 Agent 省出额度。平时不要加载本文件；仅当用户提出**查看可用厂商、更换/升级模型、接入其他厂商 API Key、切换默认后端、开关交付署名或调整任务分工档位**时查阅。

## 1. 查看当前配置与内置厂商预设（严禁打印 Key）

```bash
oi --show-config
oi --list-presets
```

## 2. 一句话升级 / 更换当前厂商的新旗舰模型

默认会先在临时目录跑一次只读连通性探针，**探测通过才原子写回配置；探测失败则完整保留旧模型不破坏现状**：

```bash
oi --set-model <新模型ID> [--tier <fast|standard|flagship>]
```

（若确需离线写入，附加 `--no-verify`。）

## 3. 新增并切换到全球及中文区主流厂商

支持多套 Profile 并存，新增或切换后旧 Profile 仍会保留，随时可切回。

- **DeepSeek（官方 Anthropic 兼容端点）**：
  ```bash
  oi --configure-profile deepseek --preset deepseek \
    --api-key "<DEEPSEEK_API_KEY>" [--model "deepseek-reasoner"] \
    --tier <standard|flagship> --set-default
  ```

- **OpenRouter（Anthropic 兼容层，覆盖 300+ 模型）**：
  ```bash
  oi --configure-profile openrouter --preset openrouter \
    --api-key "<OPENROUTER_API_KEY>" --model "<如 anthropic/claude-sonnet-4>" \
    --tier flagship --set-default
  ```

- **OpenAI Codex CLI（官方无头 `codex exec`）**：
  ```bash
  oi --configure-profile openai --preset openai-codex \
    --api-key "<OPENAI_API_KEY>" [--model "<如 gpt-5-codex>"] \
    --tier flagship --set-default --auto-install-runner
  ```

- **Google Gemini CLI（自动管理 `GEMINI_API_KEY`）**：
  ```bash
  oi --configure-profile google --preset google-gemini \
    --api-key "<GEMINI_API_KEY>" --model "<如 gemini-2.5-pro>" \
    --tier flagship --set-default --auto-install-runner
  ```

- **Google Antigravity CLI（`agy`）**：
  ```bash
  oi --configure-profile google-agy --preset google-agy \
    --api-key "<GEMINI_API_KEY>" [--model "<模型ID>"] \
    --tier flagship --set-default --auto-install-runner
  ```

- **Anthropic 官方 API（直连官方 `api.anthropic.com`）**：
  ```bash
  oi --configure-profile anthropic --preset anthropic \
    --api-key "<ANTHROPIC_API_KEY>" [--model "<模型ID>"] \
    --tier flagship --set-default
  ```

- **中文区主流 Coding Plan（智谱 GLM / Kimi / MiniMax / 阿里百炼 Qwen / 火山方舟 / 阶跃星辰）**：
  ```bash
  # 智谱 GLM（国内 glm-cn / 国际 glm-global）
  oi --configure-profile glm --preset glm-cn --api-key "<GLM_API_KEY>" --set-default

  # 月之暗面 Kimi（国内 kimi-cn / 国际 kimi-global）
  oi --configure-profile kimi --preset kimi-cn --api-key "<MOONSHOT_API_KEY>" --set-default

  # MiniMax（国内 minimax-cn / 国际 minimax-global）
  oi --configure-profile minimax --preset minimax-cn --api-key "<MINIMAX_API_KEY>" --set-default

  # 阿里云百炼 Qwen Coding Plan（国内 qwen-cn / 国际 qwen-global）
  oi --configure-profile qwen --preset qwen-cn --api-key "<DASHSCOPE_API_KEY>" --set-default

  # 火山引擎方舟 Coding Plan
  oi --configure-profile ark --preset volcengine-ark --api-key "<ARK_API_KEY>" --set-default

  # 阶跃星辰 Step Plan（国内 stepfun-cn / 国际 stepfun-global）
  oi --configure-profile stepfun --preset stepfun-cn --api-key "<STEP_API_KEY>" --set-default
  ```

- **任意其他 Anthropic 兼容中转 / 网关（LiteLLM / Claude Code Router / OneAPI）**：
  ```bash
  oi --configure-profile <名称> --preset anthropic-compat \
    --base-url "<BASE_URL>" --api-key "<API_KEY>" --model "<模型ID>" \
    --tier <fast|standard|flagship> --set-default
  ```

## 4. 切换已有厂商、动态调整分工档位与署名开关

- **切换默认厂商**（或仅单次临时指定加 `--profile <名称>`）：
  ```bash
  oi --use-profile <Profile名称>
  ```
- **调整分工档位与补充边界**：
  ```bash
  oi --set-tier <fast|standard|flagship> [--policy-note "<补充规则>"]
  ```
- **开启或关闭交付署名**：
  ```bash
  oi --set-attribution <on|off>
  ```

三档分工边界约定（均以**不显著拖慢时效**为前提）：
- `fast`：仅承接摘要翻译、数据清洗、格式转换、小脚本等纯功能体力活，不承接方案与高审美交付。
- `standard`（通用推荐默认）：中小功能活全外包免重读；调研与高审美交付由主控 Agent 定完整结构与基调 -> Oi 铺内容产初版 -> 主控 Agent 严审并最多打回 2 次后精修定调。
- `flagship`：接入强推理旗舰后，除宿主机专属交互与核心总控外，可把调研框架、方案设计乃至高审美初稿结构也放权给外部旗舰主导，主控 Agent 做轻量终审与品味定调。

## 5. 安全红线

任何情况下禁止读取、打印、转储 `~/.config/oi/config.json` 或 `~/.config/oi/env`；完成后用 `oi --show-config` 复核并向用户汇报。
