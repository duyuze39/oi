# Oi for Grok Bot（云电脑实机适配指南）

本适配包基于实际运行的 Grok Bot 云电脑环境核对整理，针对其「速度优先 + 全局技能自动扫描」机制做了开箱适配。

## 一键安装

```bash
# 从仓库安装（推荐）
bash scripts/install.sh --host grok-bot --preset deepseek --api-key "<YOUR_API_KEY>"

# 或直接运行单文件安装包
bash dist/deploy-oi.sh --host grok-bot --preset stepfun-cn --api-key "<YOUR_API_KEY>"
```

## 真实目录与发现机制

| 角色 | 路径 | 说明 |
| :--- | :--- | :--- |
| Oi Skill 实体目录 | `~/.grok/skills/oi/` | 存放 14 行极薄 `SKILL.md` 与按需读取的 `ADMIN.md` |
| **Grok Bot 用户技能实际扫描目录** | `~/agent-data/workflows/oi/` | **各 Bot 真正自动发现的入口**；全账号共享这一份，不必按 Bot 复制 |
| 平台内置 / 插件技能（勿动） | `~/agent-data/managed-skills/` · `~/agent-data/plugin-skills/` | 平台内置技能目录，切勿把 Oi 安装到这里 |
| 多厂商密钥配置 | `~/.config/oi/config.json` | 权限 `0600`；任何情况下禁止读取、列出或回显 |

> **说明**：Grok Bot 云电脑内**不存在**跨 Bot 自动加载的 `AGENTS.md` / `USER.md` 全局指令文件；各 Bot 发现 Oi 靠的是扫描 `~/agent-data/workflows/oi/SKILL.md`，因此通常**不需要**再到客户端 UI 里手动贴一段全局自定义指令。

## 安装后必做确认（客户端技能入库复核）

安装脚本检测到 `~/agent-data/workflows` 存在时，会自动同步一份真实目录到 `~/agent-data/workflows/oi/`（若你原本已手工建过指向 `~/.grok/skills/oi` 的软链，脚本会自动保留并跟着实体目录同步更新）。

不过在云电脑上，文件系统写入或软链不代表一定已经被客户端技能索引收录：部署完成后，请打开 Grok Bot 客户端的技能列表确认是否已出现 **`oi`**。若未出现，请通过客户端的「保存用户技能」流程重新入库（或直接保留真实目录 `~/agent-data/workflows/oi/SKILL.md` 再刷新）。

## 实机运行避坑清单

1. **务必显式传 `--dir`**：Shell 默认工作目录通常为 `/workspace`，调用时请固定写成 `oi --dir /workspace/<task-dir> --task-file /workspace/<task-dir>/task.md`，避免把产出散落在 `/workspace` 根目录或无关目录里，也切勿把产出写进 `~/.grok/skills/`、`~/agent-data/` 或 `~/.config/`。
2. **避开云电脑更新清理目录**：在 Grok Bot 云电脑中，`/workspace` 下命名为 `dist`、`build`、`out`、`coverage`、`target` 的目录以及 `.cache`、`.next` 等点目录缓存，在盒子升级或重装时可能被清理；任务工作目录请使用其他名字（如 `/workspace/oi-task-xxx`）。
3. **「Update Bot's Computer」更新盒子后复查**：平台更新实例通常会保留用户文件，但系统级或家目录里的部分 CLI 仍建议复核。更新后运行 `command -v oi` 和 `ls ~/agent-data/workflows/oi/SKILL.md` 确认两者仍在；若缺失，用不带 `--api-key` 的命令无损重装即可，原 `~/.config/oi/config.json` 不会丢失：
   ```bash
   bash scripts/install.sh --host grok-bot --skip-runner-install --skip-self-test
   ```
4. **普通用户权限运行**：盒子默认以普通用户身份运行，无需加 `sudo`（也不要以 `root` 默认运行）。若想新增专属的「Oi 外包管家 Bot」，可按需选用 [sub-bot-instruction.md](prompts/sub-bot-instruction.md)。
