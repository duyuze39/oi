<div align="center">

# Oi (Outsourcing Intelligence)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/headline-dark.svg">
  <img alt="Grok Bot, Codex, and Claude Code quota running out fast?" src="assets/headline.svg" width="631">
</picture>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/solution-dark.svg">
  <img alt="Outsource the trivial work to other good-value APIs or token plans. Save the main agent's quota without affecting the final delivery." src="assets/solution.svg" width="487">
</picture>

[English](README.md) · [简体中文](README_CN.md)

[Why Oi](#why-oi) · [Quick start](#quick-start) · [Hosts](#host-packs) · [How it works](#how-a-delegated-task-runs) · [Presets](#presets)

[![CI](https://github.com/duyuze39/oi/actions/workflows/ci.yml/badge.svg)](https://github.com/duyuze39/oi/actions/workflows/ci.yml)
[![Python 3.8+](https://img.shields.io/badge/python-3.8%2B-blue.svg)](https://www.python.org/downloads/)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/highlight-dark.svg">
  <img alt="Oi. Trivial work outsourced. Save quota with a good-value API or Token Plan. Final delivery unaffected." src="assets/highlight.svg" width="960">
</picture>

</div>

## Why Oi

- **The main context stays short.** Logs, cleanup, translation, repetitive tests, and long drafts run on the other CLI. The main agent does not keep that bulk in its own context.
- **A short receipt comes back.** It states the outcome: whether the run finished, which files changed, and a brief summary.
- **One file, no dependencies.** [`bin/oi`](bin/oi) is a single Python 3 file and uses only the standard library.
- **Eighteen built-in presets.** The long work can run on a low-cost API, a monthly coding plan, or bundled credits such as the Gemini API / Google AI Pro.
- **The main agent still owns quality.** Outline, taste, and the final edit stay with it. Oi does the bulk.
- **Keys stay out of the output.** They do not appear in the receipt or in the saved results.

**Who it is for.** People who already work in a primary agent — [Grok Bot](hosts/grok-bot/README.md), [Google Antigravity](hosts/antigravity/README.md), [Claude Code, Codex CLI, or Cursor](hosts/claude-code/README.md), [OpenClaw, or any other terminal agent](hosts/generic/README.md) — and who already have a second account they would rather spend on logs, data cleanup, translation, repetitive tests, and long drafts.

```mermaid
flowchart LR
  A["Main agent"] -->|task.md| B[Oi]
  B --> C["Headless runner"]
  B -->|receipt| A
```

Current release: `v0.2.0` · [Changelog](CHANGELOG.md)

## Quick start

You need Python 3. A real task also needs an API key and that preset's runner on `PATH`. Most presets, including the example below, use `claude`.

`deepseek` is the shortest full example: runner `claude`, model `deepseek-flash`, endpoint `https://api.deepseek.com/anthropic`.

```bash
git clone https://github.com/duyuze39/oi.git
cd oi
export PATH="$HOME/.local/bin:$PATH"
bash scripts/install.sh --preset deepseek --host generic --api-key "$OI_API_KEY"
```

One task after that:

```bash
mkdir -p "$HOME/oi-demo"
cat > "$HOME/oi-demo/task.md" << 'EOF'
Create hello.md in this directory.
The file must contain the heading `# Hello from Oi` and nothing else.
Do not create any other files.
EOF

oi --dir "$HOME/oi-demo" --task-file "$HOME/oi-demo/task.md"
```

A run always prints a receipt. The skill tells the host to read `STATUS`, `CHANGED_FILES`, `SESSION_ID`, and `SUMMARY`. The command also prints `SUBTYPE`, `MODE`, `DURATION_SEC`, and `TURNS`. `TURNS` is the runner JSON field `num_turns` (`TURNS_NOTE` says so). It is not the same count as `--max-turns` (default 100). On the claude runner that flag caps Claude Code API round-trips. A successful `num_turns` can be higher than the cap; when Claude Code stops for max turns, `num_turns` is often the cap plus one. Oi prints that number unchanged. Shortened:

```text
STATUS: SUCCESS
PROVIDER: deepseek
RUNNER: claude
MODEL: deepseek-flash
TIER: standard
SESSION_ID: <id, or none when the runner returns none>
CHANGED_FILES:
- hello.md (<size> bytes)
FULL_RESULT_FILE: <work-dir>/.oi/last-result.md
SUMMARY:
<short result>
```

Read-only, no file writes:

```bash
oi --dir "$HOME/oi-demo" --mode readonly --prompt "List the files in this directory in one sentence."
```

<details>
<summary>Install details: no key yet, runner setup, and self-test</summary>

From a checkout, with no key and no install:

```bash
git clone https://github.com/duyuze39/oi.git
cd oi
python3 bin/oi --list-presets
python3 bin/oi --help
```

Export `OI_API_KEY` in this shell first (the installer also reads `STEP_PLAN_API_KEY` when `--api-key` is omitted). The key is written to `~/.config/oi/config.json` (mode `0600`) and is not printed. If neither variable is set, the installer still copies `oi` and the skill, runs `oi --show-config`, and skips the live self-test.

`--host generic` installs the neutral skill to `~/.agents/skills/oi/`. The same script copies `oi` to `~/.local/bin/oi` (and symlinks `~/bin/oi`). If `claude` is missing, the installer runs the hint stored in `bin/oi` (the Claude Code install script, then `npm install -g @anthropic-ai/claude-code`). Pass `--skip-runner-install` to skip that. Pass `--skip-self-test` to install without a live call.

When a real key and the runner are both present, the installer runs `oi --show-config` (no secrets) and `oi --self-test`. A passing self-test prints `STATUS: SELF_TEST_PASSED`.

New shells pick up `~/.local/bin` from the `PATH` snippet the installer appends to `~/.bashrc`, `~/.zshrc`, and `~/.profile`. Omitting `--host` selects `personal`, the alias of `grok-bot`. `openrouter` and `anthropic-compat` store no model id: pass `--model`, and for `anthropic-compat` also `--base-url`.

</details>

---

## Or hand the install to your agent

Paste this to an agent that can run a terminal. It should follow [`AGENT_INSTALL.md`](AGENT_INSTALL.md): a read-only preflight, then four choices (host, preset, tier and attribution, key now or later), then install and verify. The protocol tells the agent not to print `~/.config/oi/`.

```markdown
Please read `AGENT_INSTALL.md` in this repository and walk me through its 4 short setup questions to install and verify Oi: https://github.com/duyuze39/oi
```

Other wordings: [`prompts/main-bot-deploy.md`](prompts/main-bot-deploy.md). The same flags work with the single-file bundle [`dist/deploy-oi.sh`](dist/deploy-oi.sh), rebuilt by [`scripts/build-bundle.sh`](scripts/build-bundle.sh).

---

## Host packs

Install with `--host`. Each pack is a 14-line `SKILL.md` plus an on-demand `ADMIN.md`. Guides:

| `--host` | For | Installed path | Guide |
| :--- | :--- | :--- | :--- |
| `grok-bot` (alias `personal`, the installer default) | Grok Bot and similar personal agents. Urgent, one-line, and browser-login work stays with the host. | `~/.grok/skills/oi/`. If `~/agent-data/workflows` exists, the installer also syncs `~/agent-data/workflows/oi/`. | [hosts/grok-bot/README.md](hosts/grok-bot/README.md) |
| `antigravity` | Google Antigravity. Also installs the background dispatcher. Alias `workbench` installs the skill only, unless you add `--install-antigravity-agent`. | `~/.gemini/config/skills/oi/` and `~/.gemini/config/agents/oi/agent.md` | [hosts/antigravity/README.md](hosts/antigravity/README.md) |
| `claude-code` | Claude Code, Codex CLI, and Cursor. Optional two-line snippet for `~/.claude/CLAUDE.md`. | `~/.claude/skills/oi/` | [hosts/claude-code/README.md](hosts/claude-code/README.md) · [snippet](hosts/claude-code/claude-md-snippet.md) |
| `generic` | OpenClaw or any other terminal agent. `--skill-dir` adds another copy. | `~/.agents/skills/oi/` | [hosts/generic/README.md](hosts/generic/README.md) |

The three skill texts are [generic](hosts/generic/skills/oi/SKILL.md), [grok-bot](hosts/grok-bot/skills/oi/SKILL.md), and [antigravity](hosts/antigravity/skills/oi/SKILL.md). `claude-code` installs the generic text. When `~/.agents/skills` already exists, every host except `generic` also symlinks `~/.agents/skills/oi` to the primary skill directory. `generic` instead symlinks `~/.claude/skills/oi` when `~/.claude/skills` exists.

---

## How a delegated task runs

Every built-in preset defaults to tier `standard`. Change it with `oi --set-tier fast|standard|flagship`. `oi --show-config` prints the active `POLICY` string from `bin/oi`.

- **`fast`** — summaries, translation, data cleaning, format conversion, small scripts.
- **`standard`** — those chores finish from `CHANGED_FILES` and `SUMMARY`, without the main agent re-reading the whole input. Research and high-craft work (reports, plans, long HTML) follows three stages: the main agent writes structure and acceptance rules in `task.md`; Oi writes the draft under `--dir`; the main agent reviews and may send 2–3 concrete notes with `--resume <SESSION_ID>`, at most two rounds, then does the final polish.
- **`flagship`** — on a frontier backend you chose, Oi may also draft the initial structure. The main agent still does the light final pass.

`--mode` (default `full`):

- `full` — execute in the work directory. Running as root downgrades this to edit-approval plus an explicit tool allowlist.
- `edit` — edits only.
- `readonly` — inspection only.

Stdout is the receipt. The full body is also stored at `<work-dir>/.oi/last-result.md`, and the raw run (with stderr) at `.oi/last-run.json`. Secrets are replaced with `***REDACTED***`. Snapshot diffs skip `.git`, `node_modules`, `__pycache__`, `.venv`, and `.oi`.

Stop-loss exit codes: `10` auth, `11` rate limit, `12` model not found, `13` max turns (the receipt still suggests `--resume`, names the `--max-turns` budget that was used, and tells you to pass a higher `--max-turns` on that resume because the same budget can hit the cap again), `124` timeout, `2` config error. The skill tells the host to report `10` and `11` immediately. Harmless `[claude-code:unrecognized_model]` lines are dropped from `SUMMARY` and kept in `.oi/last-run.json`.

On the `claude` runner, a non-empty `base_url` removes `ANTHROPIC_API_KEY` from the child environment and sets `ANTHROPIC_DEFAULT_SONNET_MODEL`, `ANTHROPIC_DEFAULT_OPUS_MODEL`, `ANTHROPIC_DEFAULT_HAIKU_MODEL`, and `CLAUDE_CODE_SUBAGENT_MODEL` to the active model.

Attribution defaults to on for a new config. `oi --set-attribution off` turns the footer off. With it on, the skill credits `PROVIDER / MODEL` from the receipt.

Practical habits that match the skill:

- Write the metric, the edge case, and the output shape in `task.md`.
- Use `--resume` for two or three targeted fixes. If that resume follows a max-turns stop, pass a higher `--max-turns` than the budget in the hint; continuing with the same budget can hit the cap again. A long session still hits `--max-turns` (default 100) sooner than a new run that names the files. Receipt `TURNS` stays the runner's `num_turns`, not that budget.
- Keep the last review of high-craft output on the main agent.

---

## CLI

```bash
oi --version
oi --list-presets
oi --show-config
oi --self-test

oi --dir ./project --task-file ./project/task.md
oi --dir ./repo --mode readonly --prompt "..."
oi --dir ./project --resume <SESSION_ID> --prompt "..."

oi --set-model <NEW_MODEL>                 # probes first; --no-verify writes offline
oi --set-tier standard                     # fast | standard | flagship
oi --set-attribution on                    # or off
oi --use-profile <name>                    # change the saved default
oi --profile <name>                        # this invocation only
oi --configure-profile stepfun --preset stepfun-cn --api-key "<KEY>" --set-default
```

`--task-file` and `--prompt` are mutually exclusive. `--prompt -` reads stdin. Other defaults: `--timeout 600`, `--max-turns 100`, `--max-summary-chars 2500`, `--dir .`. `--max-turns` is an explicit override of that cap; Oi still stops when the cap is reached. On the claude runner it is passed through as Claude Code's `--max-turns`. Receipt `TURNS` is the runner's `num_turns` and is not rewritten to match the cap. `oi --configure-profile` can pass `--runner`, `--base-url`, `--model`, `--tier`, and `--auto-install-runner`.

---

## Presets

Eighteen presets ship in `bin/oi`. `oi --list-presets` prints runner, profile name, model, tier, and base URL. All of them default to tier `standard`. Several vendors have a `-global` twin with the same model and a different base URL: `stepfun-global`, `glm-global`, `kimi-global`, `minimax-global`, `qwen-global`.

| Preset | Runner | Base URL | Model stored by the preset |
| :--- | :--- | :--- | :--- |
| `deepseek` | `claude` | `https://api.deepseek.com/anthropic` | `deepseek-flash` |
| `google-gemini` | `gemini` | runner default | empty (preset text: Gemini CLI auto-routes Gemini 4; Gemini API / Google AI Pro credits) |
| `openrouter` | `claude` | `https://openrouter.ai/api` | empty (pass `--model`; preset text: Anthropic-compatible skin, 300+ models) |
| `openai-codex` | `codex` | runner default | empty (preset text: Codex CLI default, e.g. `gpt-6.1-sol`) |
| `anthropic` | `claude` | runner default | empty (preset text: CLI default, e.g. `claude-sonnet-5-5`) |
| `google-agy` | `agy` | runner default | empty (Antigravity CLI) |
| `stepfun-cn` | `claude` | `https://api.stepfun.com/step_plan` | `step-5` |
| `glm-cn` | `claude` | `https://open.bigmodel.cn/api/anthropic` | `glm-5.3` |
| `kimi-cn` | `claude` | `https://api.moonshot.cn/anthropic` | `kimi-k3.1-pro` |
| `minimax-cn` | `claude` | `https://api.minimaxi.com/anthropic` | `MiniMax-M4` |
| `qwen-cn` | `claude` | `https://coding.dashscope.aliyuncs.com/apps/anthropic` | `auto` |
| `volcengine-ark` | `claude` | `https://ark.cn-beijing.volces.com/api/coding` | `ark-code-latest` |
| `anthropic-compat` | `claude` | empty until you pass `--base-url` | empty until you pass `--model` |

`anthropic-compat` is the custom gateway preset (LiteLLM, Claude Code Router, One API, or any other Anthropic-compatible endpoint):

```bash
oi --configure-profile custom --preset anthropic-compat \
  --base-url "<URL>" --model "<MODEL>" --api-key "<KEY>" --set-default
```

Profiles sit side by side in the same `config.json`. `oi --use-profile <name>` switches the default. The name written for each preset (`deepseek`, `stepfun`, `google`, `openrouter`, `openai`, `anthropic`, `glm`, `kimi`, `minimax`, `qwen`, `ark`, `google-agy`, `custom`) is what `--list-presets` shows as `profile=`. A vendor's CN and global presets share that name, so configuring the other one replaces the same profile's base URL.

Runner install hints, used by the installer and by `oi --auto-install-runner`, are also in `bin/oi`:

| Runner | Hint |
| :--- | :--- |
| `claude` | `curl -fsSL https://claude.ai/install.sh \| bash` or `npm install -g @anthropic-ai/claude-code` |
| `codex` | `npm install -g @openai/codex` |
| `gemini` | `npm install -g @google/gemini-cli` |
| `agy` | `curl -fsSL https://antigravity.google/cli/install.sh \| bash` |

---

## Layout

```text
oi/
├── assets/                          # opening line and banner, light and dark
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
├── AGENT_INSTALL.md                 # 4-question install protocol for an agent
├── README.md                        # English
├── README_CN.md                     # Simplified Chinese
├── CHANGELOG.md
├── LICENSE                          # MIT
├── bin/oi                           # the CLI
├── hosts/
│   ├── grok-bot/                    # skill, ADMIN, workflows notes, sub-bot prompt
│   ├── antigravity/                 # skill, ADMIN, agents/oi/agent.md
│   ├── claude-code/                 # guide + optional CLAUDE.md snippet
│   └── generic/                     # neutral skill + ADMIN
├── prompts/main-bot-deploy.md
├── scripts/install.sh               # installer; presets are read from bin/oi
├── scripts/build-bundle.sh
├── dist/deploy-oi.sh                # single-file installer bundle
└── tests/test_oi.py
```

## Tests

```bash
bash scripts/build-bundle.sh
bash -n scripts/install.sh scripts/build-bundle.sh dist/deploy-oi.sh
python3 -m py_compile bin/oi tests/test_oi.py
python3 -m unittest discover -s tests -v
```

## License

Created by [Yuze DU (@duyuze39)](https://github.com/duyuze39).

[MIT License](LICENSE) © 2026 [Yuze DU](https://github.com/duyuze39)
