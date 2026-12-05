# Oi — Outsourcing Intelligence

> **Save tokens on your primary AI subscription. Keep your smartest agent focused on architecture, taste, and user alignment — and outsource token-heavy grunt work through one zero-dependency CLI to low-cost APIs, monthly Coding Plans, or bonus API credits bundled with subscriptions like Google AI Pro.**

English | [简体中文](README_CN.md)

---

## Zero-Friction Setup: Just Send This Repo to Your Agent

You do not need to read shell scripts or configure environment variables by hand. Whether you use a **Personal Agent** like **Grok Bot**, a **coding / workbench agent** like **Antigravity, Claude Code, or Cursor**, or any other terminal-capable agent (such as **OpenClaw**), simply paste the prompt below. Your agent will read [`AGENT_INSTALL.md`](AGENT_INSTALL.md), inspect your environment silently, and guide you through **4 short multiple-choice questions** to finish a tailored setup:

```markdown
Please read `AGENT_INSTALL.md` in this repository, inspect my environment silently, and walk me through the 4 short setup questions to install and verify Oi (Outsourcing Intelligence) according to my preferred host style, backend provider/model, delegation tier, and attribution preference: https://github.com/duyuze39/oi
```

---

## Why Oi (Outsourcing Intelligence)?

When we work with a frontier Personal Agent or coding workbench (such as Grok, Claude, or Antigravity), two things drain your primary subscription tokens fast:
1. **High-token mechanical chores** — reading long logs, cleaning CSV/JSON datasets, translating files, writing repetitive unit tests, or scaffolding boilerplate HTML/scripts. Yet most people already have cheap compute available — whether via low-cost APIs, monthly Coding Plans, or bonus API credits included with subscriptions like Google AI Pro.
2. **Bloated skill prompts & multi-bot babysitting** — loading 200-line orchestration skills into every turn wastes context tokens before you even ask a question, while "agent chatrooms" often burn extra tokens negotiating control.

**Oi takes the opposite path:**
- **Single-file Python 3 stdlib engine (`bin/oi`)**: zero `pip` dependencies, atomic `0600` config storage, strict secret redaction across `stdout` and `.oi/` artifacts, and uniform structured receipts (`STATUS`, `CHANGED_FILES`, `SESSION_ID`, `SUMMARY`).
- **Progressive disclosure (~14-line `SKILL.md` + 0-cost `ADMIN.md`)**: only ~14 lines stay loaded in your main Agent's context window (routing gate, 3-step craft workflow, conditional attribution, stop-loss rules). Provider-switching and model-upgrade instructions live in `ADMIN.md` and are read only when you ask to reconfigure.
- **Your main Agent keeps editorial control**: Oi does not compete with your primary Agent. Your primary Agent decides *what* to build and *how* it should feel, delegates the bulk production to Oi, reviews the deliverable, and performs final polish.

---

## Supported Runners & Providers (4 Runners × 18 Presets)

Oi adapts **4 official headless CLI runners** (`claude`, `codex`, `gemini`, `agy`) and ships **18 built-in presets** covering major global and Chinese Coding Plan endpoints. You can keep multiple profiles in `~/.config/oi/config.json` and hot-swap anytime with `oi --use-profile <name>` or `--profile <name>`.

| Category | Preset ID | Runner | Base URL / Endpoint | Default Model | Recommended Tier |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Global / General** | `deepseek` | `claude` | `https://api.deepseek.com/anthropic` | `deepseek-chat` | `standard` |
| | `openrouter` | `claude` | `https://openrouter.ai/api` | *(user model)* | `flagship` |
| | `openai-codex` | `codex` | OpenAI official | *(runner default)* | `flagship` |
| | `google-gemini` | `gemini` | Google official | `gemini-2.5-pro` | `flagship` |
| | `google-agy` | `agy` | Antigravity CLI | *(runner default)* | `flagship` |
| | `anthropic` | `claude` | Anthropic official | *(runner default)* | `flagship` |
| **Coding Plans (CN & Global)** | `glm-cn` / `glm-global` | `claude` | `open.bigmodel.cn/api/anthropic` · `api.z.ai/api/anthropic` | `glm-4.7` | `standard` |
| | `kimi-cn` / `kimi-global` | `claude` | `api.moonshot.cn/anthropic` · `api.moonshot.ai/anthropic` | `kimi-k2-thinking` | `standard` |
| | `minimax-cn` / `minimax-global` | `claude` | `api.minimaxi.com/anthropic` · `api.minimax.io/anthropic` | `MiniMax-M4` | `standard` |
| | `qwen-cn` / `qwen-global` | `claude` | `coding.dashscope.aliyuncs.com/apps/anthropic` · `-intl` | `qwen3.7-plus` | `standard` |
| | `volcengine-ark` | `claude` | `https://ark.cn-beijing.volces.com/api/coding` | `ark-code-latest` | `standard` |
| | `stepfun-cn` / `stepfun-global` | `claude` | `api.stepfun.com/step_plan` · `api.stepfun.ai/step_plan` | `step-5` | `standard` |
| **Custom Gateway** | `anthropic-compat` | `claude` | Any custom Anthropic-compatible URL (LiteLLM / CCR / OneAPI) | *(user model)* | `standard` |

> **Compatibility safeguard**: Whenever a third-party `base_url` is active on the `claude` runner, `oi` automatically strips any cached `ANTHROPIC_API_KEY` (to avoid Anthropic OAuth credential conflicts) and pins `ANTHROPIC_DEFAULT_SONNET_MODEL`, `ANTHROPIC_DEFAULT_OPUS_MODEL`, `ANTHROPIC_DEFAULT_HAIKU_MODEL`, and `CLAUDE_CODE_SUBAGENT_MODEL` to your active model so internal sub-calls never 404.

---

## Architecture & Key Design Choices

### 1. Host Integration Packs (`hosts/`)
Different agents work at different tempos and scan different skill directories. Everything is organized symmetrically under `hosts/` and wired automatically via `--host`:
- **`grok-bot`** ([`hosts/grok-bot/`](hosts/grok-bot/README.md)): built for Personal Agents like **Grok Bot**. Enforces a strict **speed gate** (urgent, quick-answer, and browser-login tasks stay with the host Agent) and automatically syncs into Grok Bot's real scan directory `~/agent-data/workflows/oi/` when present.
- **`antigravity`** ([`hosts/antigravity/`](hosts/antigravity/README.md)): built for production IDEs like **Google Antigravity**, enabling parallel async outsourcing and automatically installing the background dispatcher subagent `~/.gemini/config/agents/oi/agent.md`.
- **`claude-code`** ([`hosts/claude-code/`](hosts/claude-code/README.md)): built for **Claude Code, Codex CLI, and Cursor**, installing the host-neutral 14-line skill into `~/.claude/skills/oi/` with an optional 2-line `CLAUDE.md` snippet.
- **`generic`** ([`hosts/generic/`](hosts/generic/README.md)): host-neutral setup for **OpenClaw** or any other terminal-capable Agent (`~/.agents/skills/oi/` or custom `--skill-dir`).

### 2. Three Dynamic Delegation Tiers (`--tier`)
- **`fast`**: mechanical chores only (summaries, translation, data cleaning, small scripts).
- **`standard`** *(default)*: mechanical work runs end-to-end without re-reading full inputs; research and high-craft deliverables follow the **Three-Stage Craft Loop**:
  1. Main Agent sets the outline, acceptance rules, and visual/editorial tone in `task.md`.
  2. Oi generates the full first draft cleanly in the target directory.
  3. Main Agent inspects aesthetics and logic, optionally sends back 2–3 concrete `--resume` annotations (at most 2 rounds), and applies final polish.
- **`flagship`**: when plugged into a frontier model, Oi may also propose initial research structures and draft layouts while your primary Agent performs lightweight final curation.

### 3. Safety, Sandboxing & Clean Receipts
- **Mode isolation**: `--mode full` (full workspace execution, automatically downgraded to `acceptEdits` + explicit tool allowlist when running as `root`), `--mode edit` (edit-only approval), and `--mode readonly` (strict read-only inspection).
- **Secret isolation & redaction**: keys live exclusively in `~/.config/oi/config.json` (`chmod 600`) and are scrubbed from `stdout`, `.oi/last-result.md`, and `.oi/last-run.json`.
- **Stop-loss exit codes**: `10` (`AUTH_ERROR`), `11` (`RATE_LIMITED`), `12` (`MODEL_NOT_FOUND`), `13` (`MAX_TURNS`, emitted with exact `--resume` hint), `124` (`TIMEOUT`). Harmless third-party CLI stderr warnings (such as `[claude-code:unrecognized_model]`) are filtered out of `SUMMARY` while preserved in `.oi/last-run.json`.

---

## Real-World Benchmark & Honest Lessons Learned

Before open-sourcing, we benchmarked Oi end-to-end against real coding & craft workloads on `stepfun / step-5`:

| Benchmark Task | Mode | Duration / Turns | Measured Outcome & Honest Takeaway |
| :--- | :--- | :--- | :--- |
| **`oi --self-test`** (probe + deliverable check) | `readonly` + `full` | **6.4s** | Probe `2.2s`, `demo_report.md` creation `4.2s`. |
| **Case 1: Cross-file code & config risk audit** | `readonly` | **25.9s** (4 turns) | `CHANGED_FILES: (none)` — strict read-only isolation verified; caught **3/3** planted subtle bugs/security risks. |
| **Case 2: Dirty CSV cleaning + 18 unit tests** | `full` | **49.7s** (13 turns) | Zero arithmetic/category errors across all 18 tests. **Lesson**: an ambiguous field in `task.md` (`valid_order_count` including/excluding refunds) led the worker to pick a plausible but unverified assumption — define edge semantics upfront! |
| **Case 1 + 2 parallel run** | concurrent | **82.6s** wall clock | Cleanly isolated workspaces and `.oi/` artifacts with zero secret leaks. |
| **Case 3: 825-line HTML Dashboard + `--resume` revision** | `full` -> `--resume` | **223.2s** (30 turns) -> **91.0s** (26 turns, `MAX_TURNS`) | Draft produced an 825-line responsive dashboard. During `--resume` revision, cached context grew to ~1.78M tokens and hit `MAX_TURNS` (exit `13`), though all 3 file edits landed cleanly on disk. Main Agent review also caught and fixed one boolean inversion bug (`chartData.hidden = !expanded`). |

**Two practical rules from this benchmark:**
1. Prefer a fresh focused `oi` invocation with exact line/file instructions over long `--resume` chains once context grows large.
2. Never skip final review on high-craft UI/analytics deliverables — Oi does the 90% heavy lifting, and a 30-second editorial check catches the last subtle logic flip.

---

## Manual Installation & CLI Quick Reference

If you prefer installing manually without an Agent:

```bash
# Clone & install (example: Grok Bot with DeepSeek)
git clone https://github.com/duyuze39/oi.git && cd oi
bash scripts/install.sh --preset deepseek --host grok-bot --api-key "<YOUR_API_KEY>"

# Or run the standalone single-file installer directly
bash dist/deploy-oi.sh --preset openrouter --host claude-code --model "anthropic/claude-sonnet-4" --api-key "<YOUR_API_KEY>"
bash dist/deploy-oi.sh --preset google-gemini --host antigravity --api-key "<YOUR_GEMINI_API_KEY>"
```

Daily & management commands:

```bash
oi --list-presets                                   # List all 18 built-in provider presets
oi --show-config                                    # Inspect active profile, model, tier & attribution (no secrets)
oi --self-test                                      # Run probe + deliverable verification

oi --dir ./project --task-file ./project/task.md    # Execute a task written in task.md
oi --dir ./repo --mode readonly --prompt "..."      # Strict read-only analysis
oi --dir ./project --resume <SESSION_ID> --prompt "..." # Resume or request targeted edits

oi --set-model <NEW_MODEL> [--tier flagship]        # Probe new model before atomically updating config
oi --configure-profile openai --preset openai-codex --api-key "<KEY>" --set-default --auto-install-runner
oi --use-profile deepseek                           # Switch default profile
oi --set-tier flagship --policy-note "..."          # Adjust delegation tier & custom policy
oi --set-attribution off                            # Toggle attribution footer (on / off)
```

---

## Directory Layout

```text
oi/
├── AGENT_INSTALL.md                 # 4-question interactive onboarding protocol for AI agents
├── README.md                        # English documentation (main)
├── README_CN.md                     # Simplified Chinese documentation
├── LICENSE                          # MIT License
├── bin/oi                           # Single-file Python 3 stdlib execution engine
├── hosts/                           # Symmetrical host integration packs
│   ├── grok-bot/                    # Personal Agent speed-gate skill + workflows guide
│   ├── antigravity/                 # Workbench parallel skill + background subagent agent.md
│   ├── claude-code/                 # Claude Code / Codex / Cursor guide + CLAUDE.md snippet
│   └── generic/                     # Host-neutral skill for OpenClaw & custom CLI agents
├── prompts/
│   └── main-bot-deploy.md           # Ready-to-send prompt templates for any AI agent
├── scripts/
│   ├── install.sh                   # Single-source installer reading presets from bin/oi
│   └── build-bundle.sh              # Bundles everything into dist/deploy-oi.sh
├── dist/deploy-oi.sh                # Self-contained single-file installer bundle
└── tests/test_oi.py                 # Full unit tests & sandboxed end-to-end verification
```

---

## Testing & Verification

```bash
bash scripts/build-bundle.sh
bash -n scripts/install.sh scripts/build-bundle.sh dist/deploy-oi.sh
python3 -m py_compile bin/oi tests/test_oi.py
python3 -m unittest discover -s tests -v
```

## Author & License

Created by [Yuze DU (@duyuze39)](https://github.com/duyuze39).

[MIT License](LICENSE) © 2026 [Yuze DU](https://github.com/duyuze39)
