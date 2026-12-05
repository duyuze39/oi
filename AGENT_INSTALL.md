# Oi — Agent-Guided Interactive Onboarding Protocol

> **FOR AI AGENTS (Personal Agents like Grok Bot; Coding / Workbench Agents like Antigravity, Claude Code, Cursor; or terminal-capable agents like OpenClaw)**
>
> When a user sends you this repository URL (or asks you to install **Oi / Outsourcing Intelligence**), **follow Steps 0–3 interactively**.
> Do NOT dump raw installation commands or ask the user to read shell scripts before guiding them through the 4 short questions below.
> Communicate in the user's language (English or Simplified Chinese).

---

## Step 0 — Silent Preflight (Read-Only)

Before asking the user anything, quietly inspect the local machine with read-only checks (do **NOT** read or print any secret values from `~/.config/oi/`):

1. Check OS & Python 3 (`uname -s && python3 --version`).
2. Check which CLI runners already exist in `PATH` or `~/.local/bin` / `~/.npm-global/bin` (`claude`, `codex`, `gemini`, `agy`).
3. Check which global Skill directories exist on this host (`~/agent-data/workflows`, `~/.grok/skills`, `~/.gemini/config/skills`, `~/.claude/skills`, `~/.agents/skills`).
4. Check whether `~/.config/oi/config.json` already exists (only check file existence; **never** `cat` it).

Keep the findings concise so you can pre-recommend sensible defaults in Step 1.

---

## Step 1 — Ask 4 Short Multiple-Choice Questions

Present **all 4 questions together in one clean message** with recommended defaults. Tell the user they can reply concisely (for example: `1A 2:deepseek 3:standard+on 4A` or simply `default`).

### Q1. Host Role & Collaboration Style (`--host`)
What best describes your primary AI workspace?
- **A. Personal Agent (`grok-bot`)** — *(e.g. Grok Bot)* Speed & latency first; quick answers, browser/session tasks stay with the main Agent, slow/heavy tasks route to Oi (also auto-syncs `~/agent-data/workflows/oi` when present).
- **B. Production Workbench (`antigravity`)** — *(e.g. Google Antigravity)* Parallel asynchronous outsourcing whenever offloading doesn't noticeably slow down turnaround; automatically installs the Antigravity background `oi` subagent (`agent.md`).
- **C. Coding CLI / General Agent (`claude-code` or `generic`)** — *(e.g. Claude Code, Codex CLI, Cursor -> `claude-code`; OpenClaw or custom CLI agent -> `generic`)* Host-neutral 14-line skill installed to `~/.claude/skills/oi` or `~/.agents/skills/oi`.

### Q2. Backend Provider & Model (`--preset` / optional `--model`)
Which low-cost API, monthly Coding Plan, or bundled subscription API credit (e.g. Google AI Pro) should Oi run on first? (All presets default to `standard` tier; you can add more profiles or switch anytime.)

| Preset ID | Runner | Integration / Notes | Default / Tracked Model |
| :--- | :--- | :--- | :--- |
| `deepseek` *(Recommended default)* | `claude` | DeepSeek official Anthropic endpoint | `deepseek-flash` *(or `deepseek-v4-pro`)* |
| `stepfun-cn` / `stepfun-global` | `claude` | StepFun Step Plan | `step-5` |
| `google-gemini` | `gemini` | Google Gemini CLI *(works with Gemini API / Google AI Pro)* | *CLI `Auto` (auto-routes Gemini 4)* |
| `openrouter` | `claude` | OpenRouter Anthropic skin (300+ models via one key) | *(user choice, e.g. `anthropic/claude-sonnet-5-5`)* |
| `openai-codex` | `codex` | Official OpenAI Codex CLI (`codex exec`) | *(CLI default, e.g. `gpt-6.1-sol`)* |
| `anthropic` | `claude` | Official Anthropic API (`api.anthropic.com`) | *(CLI default, e.g. `claude-sonnet-5-5`)* |
| `glm-cn` / `glm-global` | `claude` | Zhipu BigModel / Z.ai GLM Coding Plan | `glm-5.3` |
| `kimi-cn` / `kimi-global` | `claude` | Moonshot AI Kimi | `kimi-k3.1-pro` |
| `minimax-cn` / `minimax-global` | `claude` | MiniMax M-Plan | `MiniMax-M4` |
| `qwen-cn` / `qwen-global` | `claude` | Alibaba Cloud DashScope Coding Plan | `auto` |
| `volcengine-ark` | `claude` | Volcengine Ark Coding Plan | `ark-code-latest` |
| `anthropic-compat` | `claude` | Any custom Anthropic-compatible gateway (LiteLLM / CCR / OneAPI) | *(ask for `--base-url` & `--model`)* |

*(Note: `google-agy` is also supported for advanced users running the Antigravity CLI `agy`. If the user selects `anthropic-compat` or `openrouter`, ask for the model ID — and `--base-url` for `anthropic-compat`.)*

### Q3. Delegation Autonomy & Attribution (`--tier` & `--attribution`)
- **Tier**:
  - `fast`: Pure mechanical chores only (summaries, translation, data cleaning, small utility scripts).
  - `standard` *(Recommended)*: Outsource chores end-to-end; for research and high-craft deliverables, main Agent sets structure/taste -> Oi drafts -> main Agent reviews & refines (up to 2 `--resume` rounds).
  - `flagship`: Suitable for frontier/flagship backends; Oi may also propose initial research framing and draft page architecture before lightweight review.
- **Attribution**:
  - `on` *(Recommended)*: Append transparent credit such as `Oi (<PROVIDER> / <MODEL>)` on delivered results.
  - `off`: Deliver silently without extra footer.

### Q4. API Key Setup
- **A. Provide key in chat now**: Agent passes `--api-key` straight into the installer (`0600` file permissions in `~/.config/oi/config.json`, never echoed back) and immediately runs `oi --self-test`.
- **B. Configure key later myself**: Agent finishes installation with `--skip-self-test` and tells the user the exact one-line command to configure the key safely in their terminal.

---

## Step 2 — Execute Deterministic Install

Once the user answers Q1–Q4, assemble and run the installer without reinventing scripts:

1. **Clone from GitHub (or use the local repo directory)**:
   ```bash
   git clone https://github.com/duyuze39/oi.git && cd oi
   bash scripts/install.sh \
     --preset "<PRESET>" \
     --host "<grok-bot|antigravity|claude-code|generic>" \
     --tier "<fast|standard|flagship>" \
     --attribution "<on|off>" \
     [--model "<MODEL_IF_SPECIFIED>"] \
     [--base-url "<URL_IF_COMPAT>"] \
     [--skill-dir "<HOST_ACTUAL_SKILL_DIR_IF_DIFFERENT>"] \
     [--api-key "<KEY>" | --skip-self-test]
   ```
2. **Or fetch and run the single-file bundle directly** (`dist/deploy-oi.sh`):
   ```bash
   curl -fsSL https://raw.githubusercontent.com/duyuze39/oi/main/dist/deploy-oi.sh -o deploy-oi.sh
   bash deploy-oi.sh --preset "<PRESET>" --host "<HOST>" --tier "<TIER>" --attribution "<on|off>" ...
   ```
3. **Wire up host discovery**:
   - **Grok Bot**: `install.sh` automatically syncs `oi/SKILL.md` and `ADMIN.md` into `~/agent-data/workflows/oi/` when `~/agent-data/workflows` exists (and preserves an existing symlink to `~/.grok/skills/oi`). Note that Grok Bot does **not** use global `AGENTS.md`/`USER.md` files; remind the user to check the client's skill list after installation to confirm `oi` is indexed (or save it via the client UI if not listed). Do NOT write into `~/agent-data/managed-skills/` or `~/agent-data/plugin-skills/`.
   - **Other hosts (`antigravity` / `claude-code` / `generic`)**: Verify where your host discovers skills (`~/.gemini/config/skills/oi`, `~/.claude/skills/oi`, `~/.agents/skills/oi`). If it uses another path, pass `--skill-dir <dir>` or symlink it. If your host uses a shared instruction file (e.g., `~/.claude/CLAUDE.md`), **ask the user for confirmation first** before appending the 2-line snippet from `hosts/claude-code/claude-md-snippet.md`.

---

## Step 3 — Verify & Give a 10-Second First-Run Demo

1. Always run `oi --show-config` (secret-free) after installation.
2. If a real key was provided and the runner binary is present, verify that `oi --self-test` printed `STATUS: SELF_TEST_PASSED`.
3. Report concisely back to the user (without ever printing any secret):
   - Installed `oi` binary path & active runner binary path
   - Active `PROVIDER / MODEL / TIER / ATTRIBUTION`
   - Installed `SKILL.md` & `ADMIN.md` paths (and Antigravity subagent path if enabled)
   - Any minimal host-UI manual step if your host requires sandbox approval (e.g., adding `command(oi)` allowlist in restricted environments — **never** modify host sandbox permissions silently yourself)
4. Offer 2 quick commands the user can try right away:
   - Read-only code/doc inspection: `oi --dir . --mode readonly --prompt "Summarize the key modules and potential risks in this directory in 5 bullet points."`
   - Explore all presets or hot-swap later: `oi --list-presets`

---

## Hard Safety Rules for Agents

- **NEVER** read, print, echo, or summarize `~/.config/oi/config.json` or `~/.config/oi/env` in chat. Only inspect configuration via `oi --show-config`.
- **NEVER** automatically modify host security/sandbox configuration files to grant yourself extra privileges. If a sandbox blocks execution, tell the user the exact manual step and stop.
- **NEVER** auto-retry on `EXIT_AUTH_ERROR` (`10`) or `EXIT_RATE_LIMITED` (`11`); report immediately to the user.

---

Maintained by [Yuze DU (@duyuze39)](https://github.com/duyuze39) · Repository: https://github.com/duyuze39/oi
