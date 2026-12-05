---
name: oi
description: Outsourcing Intelligence（外包智能，简称 Oi）：将非紧急且耗额度的执行与长内容生产外包给本地多厂商无头引擎 oi，节省主控 Agent 额度。
---

本技能调用 **Oi（Outsourcing Intelligence，外包智能）** 命令行引擎 `oi`，专责承接非紧急的第三方模型外包任务：

1. **不路由闸门（优先直出）**：紧急、用户催「快一点」、几句话能秒答，或依赖浏览器登录态/外部消息/战略直觉的活，主控 Agent 直接办，绝不路由。
2. **路由分工**（仅非紧急且耗额度的活；若回执 `TIER` 非 `standard`，按 `oi --show-config` 的 `POLICY` 放权）：
   - **功能活**（中小总结/翻译/数据清洗/建表/小脚本）：需求写进 `task.md`，跑 `oi --dir <目录> --task-file <目录>/task.md`（纯读加 `--mode readonly`），看 `CHANGED_FILES` 与 `SUMMARY` 即交付，不重读全文。
   - **交付活**（调研/方案/高审美 HTML 或长文）：主控 Agent 先定完整结构与审美基调写进 `task.md` -> `oi` 铺内容产初版 -> 主控 Agent 严审合理性与审美（HTML 预览观感）并亲自精修定调；不 OK 用 `--resume <SESSION_ID>` 给 2～3 条具体批注打回，**最多 2 次**，再不行由主控接管。
3. **交付署名**：当 `oi --show-config` 中 `ATTRIBUTION` 为 `on` 时，按回执 `PROVIDER / MODEL` 动态注明（功能活：`Oi 执行引擎：<PROVIDER> / <MODEL>`；交付活：`由主控 Agent 定结构与终审定调，Oi（<PROVIDER> / <MODEL>）完成内容生产`）；若为 `off` 则静默交付。
4. **止损安全**：退出码 `11`（限流）/`10`（鉴权）严禁重试立刻汇报；`13` 最多 `--resume` 一次；严禁读取或泄露 `~/.config/oi/`。
5. **低频运维**：仅当用户要求**换模型、换厂商（DeepSeek/OpenRouter/Codex/Gemini/GLM/Kimi/MiniMax 等）、开关署名或改分工档位**时，再读同目录 `ADMIN.md`。
