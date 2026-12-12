# Changelog

All notable user-facing changes to **Oi (Outsourcing Intelligence)** are documented in this file.

## [Unreleased]

- **README**: centered first screen, light and dark banners, in-page links, and a short quick start. The previous install notes stay in a collapsed section.
- **Higher default turn budget**: `--max-turns` now defaults to 100 (still an explicit override; the run still stops at the cap). On the claude runner this remains Claude Code's API round-trip limit.
- **MAX_TURNS resume hint**: the receipt still suggests `--resume`, names the `--max-turns` budget that was used, and tells the caller to pass a higher `--max-turns` on that resume.
- **Receipt counting**: `TURNS` stays the runner JSON field `num_turns` (`TURNS_NOTE` says it is not the same count as `--max-turns`). The reported number is not rewritten to match the cap.

## [0.2.0] - 2026-12-05

- **Symmetrical `hosts/` integration packs**: consolidated host-specific skills, prompts, and guides under `hosts/grok-bot/`, `hosts/antigravity/`, `hosts/claude-code/`, and `hosts/generic/`.
- **Real-world Grok Bot support**: added `--host grok-bot` (automatically syncing `~/agent-data/workflows/oi/` when present) alongside `--host antigravity` and `--host claude-code`.
- **Streamlined presets & updated defaults**: unified all 18 built-in presets to default to the `standard` delegation tier, brought StepFun (`stepfun-cn`/`stepfun-global`) forward, refreshed default model IDs (e.g. `deepseek-flash`, `glm-5.3`, `kimi-k3.1-pro`, `MiniMax-M4`), and let CLI-managed backends (`google-gemini`, `openai-codex`, `anthropic`) follow upstream defaults automatically.
- **Versioning & concise docs**: added `oi --version`, `VERSION` field in `oi --show-config`, and distilled practical rules of thumb in README.

## [0.1.0] - 2026-12-05

- Initial open-source release of **Oi (Outsourcing Intelligence)**: zero-dependency Python 3 stdlib engine (`bin/oi`) supporting `claude`, `codex`, `gemini`, and `agy` runners, multi-profile `0600` config storage, attribution toggle (`--set-attribution`), 4-question interactive onboarding (`AGENT_INSTALL.md`), and self-contained bundle `dist/deploy-oi.sh`.
