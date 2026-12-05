# Oi for Google Antigravity（工作台并行适配指南）

本适配包针对 Google Antigravity 这类产出型 IDE 工作台设计，在不显著拖慢节奏的前提下支持异步并行外包与后台派单子智能体。

## 一键安装

使用 `--host antigravity` 会同时安装两样东西：
1. 工作台定制版 14 行 `SKILL.md` 与 `ADMIN.md` 到 `~/.gemini/config/skills/oi/`（并在 `~/.agents/skills` 存在时自动建软链）；
2. 后台派单子智能体定义 `agent.md` 到 `~/.gemini/config/agents/oi/agent.md`，供 Antigravity 主代理异步并发委派重体量任务。

```bash
# 从仓库安装（以 DeepSeek 为例）
bash scripts/install.sh --host antigravity --preset deepseek --api-key "<YOUR_API_KEY>"

# 或运行单文件安装包（以 Google Gemini CLI 为例，盘活 Google AI Pro 附赠额度）
bash dist/deploy-oi.sh --host antigravity --preset google-gemini --api-key "<YOUR_GEMINI_API_KEY>"
```

*(若在通用参数里使用旧别名 `--host workbench`，仅安装 Skill；显式附加 `--install-antigravity-agent` 才会一并写入 `agent.md`。)*

## 沙箱放行说明

如果 Antigravity 工作台开启了严格终端命令拦截（Strict / Default sandbox），首次派单执行 `oi` 时若被终端审批拦截，请在 Antigravity 设置界面手动将 `command(oi)` 加入允许列表；**不要让 Agent 擅自修改宿主安全配置**。
