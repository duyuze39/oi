# Oi for Generic / Other Terminal Agents（通用宿主适配指南）

适用于 **OpenClaw** 或任意其他支持本地终端与 Markdown Skill 的自建 Agent。安装脚本会将宿主中立版的 14 行 `SKILL.md` 与 `ADMIN.md` 装入 `~/.agents/skills/oi/`，并支持用 `--skill-dir` 指定任意自定义目录。

## 一键安装

```bash
# 标准通用安装（落盘到 ~/.agents/skills/oi/）
bash scripts/install.sh --host generic --preset deepseek --api-key "<YOUR_API_KEY>"

# 同时指定任意额外或自定义 Skill 目录
bash dist/deploy-oi.sh --host generic --skill-dir "/path/to/your-agent/skills" --preset openai-codex --api-key "<YOUR_OPENAI_KEY>"
```
