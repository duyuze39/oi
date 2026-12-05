# Oi for Claude Code / Codex CLI / Cursor

本适配目录面向 **Claude Code、OpenAI Codex CLI、Cursor** 等本地终端开发与编程 Agent，安装通用中立版 14 行 `SKILL.md` 与 `ADMIN.md` 到 `~/.claude/skills/oi/`（并在 `~/.agents/skills` 存在时建立兼容软链）。

## 一键安装

```bash
# 从仓库安装（以 DeepSeek 为例，把繁重体力活分流出去省下主力订阅额度）
bash scripts/install.sh --host claude-code --preset deepseek --api-key "<YOUR_API_KEY>"

# 或通过单文件安装包接入 OpenRouter / OpenAI Codex / 智谱 GLM 等
bash dist/deploy-oi.sh --host claude-code --preset openrouter --model "anthropic/claude-sonnet-5-5" --api-key "<YOUR_API_KEY>"
```

## 可选：在 `~/.claude/CLAUDE.md` 追加极简触发规则

如果你的日常开发习惯是靠 `CLAUDE.md` 自动提醒协作边界，可以把 [claude-md-snippet.md](claude-md-snippet.md) 里的 2 行规则追加进用户级 `~/.claude/CLAUDE.md`（也可交由你的 Agent 征求确认后写入）。
