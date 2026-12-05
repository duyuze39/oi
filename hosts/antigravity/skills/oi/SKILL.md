---
name: oi
description: Outsourcing Intelligence（外包智能，简称 Oi）：将不显著拖慢时效的执行与长内容生产委派给本机 oi 自定义子智能体或 ~/.local/bin/oi 引擎，节省主对话额度。
---

本技能调用 **Oi（Outsourcing Intelligence，外包智能）**，在 Antigravity 中优先派发 `oi` 自定义子智能体在后台异步并行执行（也可直调 `~/.local/bin/oi`）：

1. **不路由闸门（优先直出）**：几句话能直接答完、极小局部修改（路由反而明显拖慢当前节奏），或强依赖浏览器/顶层架构直觉的活，Antigravity 主代理直接处理；其余独立产出活均可积极外包并行执行。
2. **路由分工**（若回执 `TIER` 非 `standard`，按 `oi --show-config` 的 `POLICY` 放权）：
   - **功能/生产活**（资料或代码总结、翻译、数据清洗、建表、独立脚本与模块、测试补写）：需求落 `task.md`，派 `oi` 跑（纯读加 `--mode readonly`），看 `CHANGED_FILES` 与 `SUMMARY` 即交付，不重读全文。
   - **高审美/核心交付活**（调研、方案、高审美 HTML/UI 或精修长文）：Antigravity 先定完整结构与审美基调写进 `task.md` -> 派 `oi` 铺内容产初版 -> Antigravity 严审逻辑、代码与审美（HTML 可用 `browser` 预览）并精修定调；不 OK 用 `--resume <SESSION_ID>` 给 2～3 条批注打回，**最多 2 次**，再不行由主代理接管。
3. **交付署名**：当 `oi --show-config` 中 `ATTRIBUTION` 为 `on` 时，按回执 `PROVIDER / MODEL` 动态注明（功能活：`Oi 执行引擎：<PROVIDER> / <MODEL>`；交付活：`由 Antigravity 定结构与终审定调，Oi（<PROVIDER> / <MODEL>）完成内容生产`）；若为 `off` 则静默交付。
4. **止损安全**：退出码 `11`（限流）/`10`（鉴权）严禁重试立刻汇报；`13` 最多 `--resume` 一次；严禁读取或泄露 `~/.config/oi/`。
5. **低频运维**：仅当用户要求换模型、换厂商（DeepSeek/OpenRouter/Codex/Gemini/GLM/Kimi/MiniMax 等）、开关署名或改分工档位时，再读同目录 `ADMIN.md`。
