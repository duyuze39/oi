# 零门槛部署 Prompt（发给你的任意 AI Agent）

## 方式 A（推荐）：直接把 GitHub 仓库地址发给 Agent，做 4 题选择题自动部署

将下面这段话直接发给你的 Grok Bot、Antigravity、Claude Code、OpenClaw 或任意带终端权限的 Agent：

```markdown
请阅读这个仓库里的 `AGENT_INSTALL.md`（或 clone 后读取），然后用「最多 4 个简短选择题」引导我完成 Oi (Outsourcing Intelligence，外包智能) 的个性化部署：先检查本机已有 CLI 与 Skills 目录，问清楚我的宿主偏好、后端厂商（DeepSeek / OpenRouter / OpenAI Codex / Google Gemini / GLM / Kimi / MiniMax / StepFun 等）、放权档位与署名偏好、以及 Key 注入方式，再一键安装并跑通 `oi --self-test`。仓库地址：https://github.com/duyuze39/oi
```

---

## 方式 B：上传单文件 `deploy-oi.sh` 离线/云电脑一键直装

> 把 [deploy-oi.sh](../dist/deploy-oi.sh) 上传给目标 Bot（或发到云电脑目录），按你选择的后端预设替换 `--preset` 与 `--api-key` 后发送：

```markdown
请直接执行我上传的 `deploy-oi.sh` 部署本地无头外包引擎 **Oi（Outsourcing Intelligence，外包智能）**，并在当前环境一次性打通全局生效：

1. 直接运行（不要自己重写脚本；可按实际需求替换 `--preset` 与 `--host`）：
   bash deploy-oi.sh --preset <deepseek|openrouter|openai-codex|google-gemini|glm-cn|kimi-cn|minimax-cn|stepfun-cn|...> --host <personal|workbench|generic> --api-key "<你的 API Key>"
2. 核查当前环境实际生效的全局 Skills 目录与共享指令文件位置（例如 `~/.grok/skills/`、`~/.gemini/config/skills/`、`~/.claude/skills/` 或 `~/.agents/skills/`）：
   - 若实际扫描目录与安装脚本默认路径不同，将生成的 `oi` 目录（含常驻 14 行 `SKILL.md` 与按需运维手册 `ADMIN.md`）软链或同步过去，确保所有会话都能发现；
   - 若存在跨会话共享的全局指令文件，在征得我确认后末尾幂等追加 2 行极简触发引导（按 `SKILL.md` 路由外包并在 `ATTRIBUTION=on` 时注明 `PROVIDER / MODEL`，换模型/厂商按需读 `ADMIN.md`，严禁碰 `~/.config/oi/` 密钥）。
3. 全程严禁读取、打印或回显 `~/.config/oi/` 下的任何密钥。

完成后只简洁汇报：底层 Runner 与 `oi` 路径、自检最终模型与端点、已打通的全局 Skill 路径，以及是否还需要我在 UI 里手动确认的最小一步。
```
