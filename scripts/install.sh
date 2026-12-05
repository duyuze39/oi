#!/usr/bin/env bash
set -euo pipefail

# Oi (Outsourcing Intelligence，外包智能) 多厂商、多宿主一键安装脚本
# 从 bin/oi 单一真相源动态读取内置预设，支持：
#   - 18 种全球及中文区主流厂商预设（--preset）
#   - 4 类宿主开箱适配（--host grok-bot|antigravity|claude-code|generic，兼容 personal|workbench）
#   - 3 档放权策略（--tier）与交付署名开关（--attribution on|off）
#   - 100% 向后兼容旧版 --region / --skip-claude-install 等参数

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

API_KEY="${OI_API_KEY:-${STEP_PLAN_API_KEY:-}}"
API_KEY_SET=0
if [[ -n "$API_KEY" ]]; then
  API_KEY_SET=1
fi

PRESET=""
PROFILE_NAME=""
REGION=""
BASE_URL=""
BASE_URL_SET=0
MODEL=""
MODEL_SET=0
TIER=""
HOST_TYPE="personal"
CUSTOM_SKILL_DIR=""
ATTRIBUTION=""
INSTALL_AGY_AGENT=0
SKIP_RUNNER_INSTALL=0
SKIP_SELF_TEST=0
FORCE_ENV=0

usage() {
  cat <<'EOF'
用法: install.sh [选项]

选项:
  --preset <PRESET>           选择内置厂商预设（如 deepseek, openrouter, openai-codex, google-gemini,
                              google-agy, anthropic, glm-cn, kimi-cn, minimax-cn, qwen-cn,
                              volcengine-ark, stepfun-cn, anthropic-compat 等；可用 oi --list-presets 查看）
  --profile <NAME>            自定义 config.json 中的 Profile 名称（默认取预设推荐名）
  --api-key <KEY>             传入 API Key（也可通过环境变量 OI_API_KEY 传入）
  --base-url <URL>            显式指定 base_url（覆盖预设端点）
  --model <MODEL>             显式指定默认模型 ID（覆盖预设模型）
  --tier <fast|standard|flagship>
                              覆盖默认任务分工档位
  --host <grok-bot|antigravity|claude-code|generic|personal|workbench>
                              安装适配宿主的 SKILL.md 风格（默认 personal）：
                                grok-bot / personal     -> ~/.grok/skills/oi（若存在 ~/agent-data/workflows 则自动同步）
                                antigravity / workbench -> ~/.gemini/config/skills/oi（antigravity 默认附带安装 agent.md）
                                claude-code             -> ~/.claude/skills/oi（通用中立版）
                                generic                 -> ~/.agents/skills/oi（通用中立版）
  --skill-dir <DIR>           额外安装 SKILL.md 与 ADMIN.md 到指定目录
  --attribution <on|off>      设置默认交付署名开关（默认新配置为 on）
  --install-antigravity-agent 同时安装 Antigravity 后台子智能体定义 (~/.gemini/config/agents/oi/agent.md)
  --region <cn|global>        [兼容旧参数] 映射为 stepfun-cn / stepfun-global
  --skip-runner-install       跳过自动安装缺失的底层 CLI Runner（--skip-claude-install 等价）
  --skip-claude-install       --skip-runner-install 的兼容别名
  --skip-self-test            安装后跳过端到端联机自检
  --force-env                 强制覆写目标 Profile 的已有配置
  -h, --help                  显示此帮助信息
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --preset)
      [[ $# -ge 2 ]] || { echo "错误: --preset 缺少参数值" >&2; exit 2; }
      PRESET="$2"
      shift 2
      ;;
    --profile)
      [[ $# -ge 2 ]] || { echo "错误: --profile 缺少参数值" >&2; exit 2; }
      PROFILE_NAME="$2"
      shift 2
      ;;
    --api-key)
      [[ $# -ge 2 ]] || { echo "错误: --api-key 缺少参数值" >&2; exit 2; }
      API_KEY="$2"
      API_KEY_SET=1
      shift 2
      ;;
    --region)
      [[ $# -ge 2 ]] || { echo "错误: --region 缺少参数值" >&2; exit 2; }
      REGION="$2"
      shift 2
      ;;
    --base-url)
      [[ $# -ge 2 ]] || { echo "错误: --base-url 缺少参数值" >&2; exit 2; }
      BASE_URL="$2"
      BASE_URL_SET=1
      shift 2
      ;;
    --model)
      [[ $# -ge 2 ]] || { echo "错误: --model 缺少参数值" >&2; exit 2; }
      MODEL="$2"
      MODEL_SET=1
      shift 2
      ;;
    --tier)
      [[ $# -ge 2 ]] || { echo "错误: --tier 缺少参数值" >&2; exit 2; }
      TIER="$2"
      shift 2
      ;;
    --host)
      [[ $# -ge 2 ]] || { echo "错误: --host 缺少参数值" >&2; exit 2; }
      HOST_TYPE="$2"
      shift 2
      ;;
    --skill-dir)
      [[ $# -ge 2 ]] || { echo "错误: --skill-dir 缺少参数值" >&2; exit 2; }
      CUSTOM_SKILL_DIR="$2"
      shift 2
      ;;
    --attribution)
      [[ $# -ge 2 ]] || { echo "错误: --attribution 缺少参数值" >&2; exit 2; }
      ATTRIBUTION="$2"
      shift 2
      ;;
    --install-antigravity-agent)
      INSTALL_AGY_AGENT=1
      shift
      ;;
    --skip-runner-install|--skip-claude-install)
      SKIP_RUNNER_INSTALL=1
      shift
      ;;
    --skip-self-test)
      SKIP_SELF_TEST=1
      shift
      ;;
    --force-env)
      FORCE_ENV=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "未知参数: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

case "$HOST_TYPE" in
  grok-bot|personal|antigravity|workbench|claude-code|generic) ;;
  *)
    echo "错误: --host 仅支持 grok-bot、antigravity、claude-code、generic（及兼容别名 personal、workbench），当前为: $HOST_TYPE" >&2
    exit 2
    ;;
esac

if [[ -n "$TIER" ]]; then
  case "$TIER" in
    fast|standard|flagship) ;;
    *)
      echo "错误: --tier 仅支持 fast、standard 或 flagship，当前为: $TIER" >&2
      exit 2
      ;;
  esac
fi

if [[ -n "$ATTRIBUTION" ]]; then
  case "$ATTRIBUTION" in
    on|off) ;;
    *)
      echo "错误: --attribution 仅支持 on 或 off，当前为: $ATTRIBUTION" >&2
      exit 2
      ;;
  esac
fi

if [[ -n "$REGION" && "$REGION" != "cn" && "$REGION" != "global" ]]; then
  echo "错误: --region 仅支持 cn 或 global，当前为: $REGION" >&2
  exit 2
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "错误: 系统未检测到 python3，请先安装 Python 3。" >&2
  exit 1
fi

SRC_OI="$ROOT_DIR/bin/oi"
SRC_SKILL_GROK="$ROOT_DIR/hosts/grok-bot/skills/oi/SKILL.md"
SRC_ADMIN_GROK="$ROOT_DIR/hosts/grok-bot/skills/oi/ADMIN.md"
SRC_SKILL_AGY="$ROOT_DIR/hosts/antigravity/skills/oi/SKILL.md"
SRC_ADMIN_AGY="$ROOT_DIR/hosts/antigravity/skills/oi/ADMIN.md"
SRC_AGY_AGENT="$ROOT_DIR/hosts/antigravity/agents/oi/agent.md"
SRC_SKILL_GENERIC="$ROOT_DIR/hosts/generic/skills/oi/SKILL.md"
SRC_ADMIN_GENERIC="$ROOT_DIR/hosts/generic/skills/oi/ADMIN.md"

for req_file in \
  "$SRC_OI" \
  "$SRC_SKILL_GROK" \
  "$SRC_ADMIN_GROK" \
  "$SRC_SKILL_AGY" \
  "$SRC_ADMIN_AGY" \
  "$SRC_AGY_AGENT" \
  "$SRC_SKILL_GENERIC" \
  "$SRC_ADMIN_GENERIC"; do
  if [[ ! -f "$req_file" ]]; then
    echo "错误: 找不到源文件: $req_file" >&2
    exit 1
  fi
done

export PATH="$HOME/.local/bin:$HOME/bin:$HOME/.npm-global/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"

CFG_DIR="$HOME/.config/oi"
CFG_FILE="$CFG_DIR/config.json"
LEGACY_ENV_FILE="$CFG_DIR/env"
mkdir -p "$CFG_DIR"
chmod 700 "$CFG_DIR"

echo "[1/6] 解析预设并更新多厂商配置 ~/.config/oi/config.json..."
RESOLVED_META="$(
  python3 - \
    "$SRC_OI" \
    "$CFG_FILE" \
    "$LEGACY_ENV_FILE" \
    "$PRESET" \
    "$PROFILE_NAME" \
    "$REGION" \
    "$BASE_URL" \
    "$BASE_URL_SET" \
    "$MODEL" \
    "$MODEL_SET" \
    "$TIER" \
    "$API_KEY" \
    "$API_KEY_SET" \
    "$ATTRIBUTION" \
    "$FORCE_ENV" <<'PY'
import importlib.machinery
import importlib.util
import json
import os
import sys
import tempfile
from pathlib import Path

(
    src_oi,
    cfg_path_str,
    legacy_env_str,
    preset_arg,
    profile_arg,
    region_arg,
    base_url_arg,
    base_url_set_arg,
    model_arg,
    model_set_arg,
    tier_arg,
    api_key_arg,
    api_key_set_arg,
    attr_arg,
    force_env_arg,
) = sys.argv[1:16]

loader = importlib.machinery.SourceFileLoader("oi_src", src_oi)
spec = importlib.util.spec_from_loader("oi_src", loader)
assert spec is not None
oi_mod = importlib.util.module_from_spec(spec)
sys.modules["oi_src"] = oi_mod
loader.exec_module(oi_mod)

presets = oi_mod.PROVIDER_PRESETS
cfg_file = Path(cfg_path_str)
legacy_env_file = Path(legacy_env_str)

base_url_set = base_url_set_arg == "1"
model_set = model_set_arg == "1"
api_key_set = api_key_set_arg == "1"
force_env = force_env_arg == "1"

existing_cfg = {}
if cfg_file.is_file():
    try:
        loaded = json.loads(cfg_file.read_text(encoding="utf-8"))
        if isinstance(loaded, dict):
            existing_cfg = loaded
    except (OSError, json.JSONDecodeError):
        existing_cfg = {}

existing_profiles = (
    dict(existing_cfg["profiles"])
    if isinstance(existing_cfg.get("profiles"), dict)
    else {}
)
existing_default = str(existing_cfg.get("default_profile") or "").strip()
existing_attr = (
    True
    if existing_cfg.get("attribution") is None
    else bool(existing_cfg.get("attribution"))
)

explicit_backend = bool(preset_arg or region_arg or profile_arg or base_url_set)

if preset_arg:
    if preset_arg not in presets:
        sys.stderr.write(
            f"错误: 未知 --preset '{preset_arg}'，可选: {', '.join(sorted(presets.keys()))}\n"
        )
        sys.exit(2)
    chosen_preset = preset_arg
    default_prof_name = presets[chosen_preset]["profile_name"]
elif region_arg:
    chosen_preset = "stepfun-cn" if region_arg == "cn" else "stepfun-global"
    default_prof_name = "stepfun"
elif existing_profiles and not force_env:
    target_existing = profile_arg or existing_default or next(iter(existing_profiles))
    chosen_preset = ""
    default_prof_name = target_existing
elif base_url_set:
    chosen_preset = "anthropic-compat"
    default_prof_name = "custom"
elif legacy_env_file.is_file():
    chosen_preset = "stepfun-cn"
    default_prof_name = "stepfun"
else:
    chosen_preset = "deepseek"
    default_prof_name = presets[chosen_preset]["profile_name"]

target_profile = (profile_arg or default_prof_name).strip() or "default"
prev_prof = (
    dict(existing_profiles[target_profile])
    if isinstance(existing_profiles.get(target_profile), dict)
    else {}
)

if chosen_preset:
    meta = presets[chosen_preset]
    base_data = {
        "runner": meta["runner"],
        "base_url": meta["base_url"],
        "api_key": "",
        "model": meta["model"],
        "tier": meta["tier"],
        "policy_note": prev_prof.get("policy_note", ""),
    }
elif prev_prof:
    base_data = dict(prev_prof)
else:
    meta = presets["deepseek"]
    base_data = {
        "runner": meta["runner"],
        "base_url": meta["base_url"],
        "api_key": "",
        "model": meta["model"],
        "tier": meta["tier"],
        "policy_note": "",
    }

prev_key = str(prev_prof.get("api_key") or "").strip()
if oi_mod.is_placeholder_token(prev_key) and legacy_env_file.is_file() and target_profile == "stepfun":
    leg = oi_mod.parse_env_file(legacy_env_file)
    leg_tok = leg.get("ANTHROPIC_AUTH_TOKEN", "")
    if not oi_mod.is_placeholder_token(leg_tok):
        prev_key = leg_tok

should_update_profile = (
    not cfg_file.is_file()
    or force_env
    or explicit_backend
    or api_key_set
    or model_set
    or bool(tier_arg)
    or oi_mod.is_placeholder_token(prev_key)
)

final_attr = existing_attr if not attr_arg else (attr_arg == "on")

if should_update_profile or (attr_arg and final_attr != existing_attr):
    if should_update_profile:
        if base_url_set:
            base_data["base_url"] = base_url_arg.strip()
        if model_set:
            base_data["model"] = model_arg.strip()
        if tier_arg:
            base_data["tier"] = tier_arg.strip()
        if api_key_set and api_key_arg.strip():
            base_data["api_key"] = api_key_arg.strip()
        elif not oi_mod.is_placeholder_token(prev_key):
            base_data["api_key"] = prev_key
        existing_profiles[target_profile] = oi_mod.normalize_profile(base_data)

    if not existing_profiles:
        existing_profiles[target_profile] = oi_mod.normalize_profile(base_data)

    if explicit_backend or not existing_default or existing_default not in existing_profiles:
        out_default = target_profile
    else:
        out_default = existing_default

    out_cfg = {
        "version": 2,
        "default_profile": out_default,
        "attribution": final_attr,
        "profiles": existing_profiles,
    }
    oi_mod.save_json_config(cfg_file, out_cfg)
    active_prof = out_cfg["profiles"][out_default]
    status_msg = (
        f"已写入配置: {cfg_file} (权限 600，默认 Profile: {out_default}，"
        f"Runner: {active_prof['runner']}，端点: {active_prof['base_url'] or '(default)'}，"
        f"模型: {active_prof['model'] or '(runner-default)'}，档位: {active_prof['tier']}，"
        f"署名: {'on' if final_attr else 'off'})"
    )
else:
    os.chmod(cfg_file, 0o600)
    out_default = existing_default or target_profile
    active_prof = existing_profiles[out_default]
    status_msg = f"检测到已有有效配置，已保留: {cfg_file}（默认 Profile: {out_default}，Runner: {active_prof['runner']}）"

sys.stderr.write(f"  {status_msg}\n")
hint = oi_mod.RUNNER_INSTALL_HINTS.get(active_prof["runner"], "")
print(f"{out_default}\t{active_prof['runner']}\t{hint}")
PY
)"

IFS=$'\t' read -r ACTIVE_PROFILE TARGET_RUNNER RUNNER_HINT <<< "$RESOLVED_META"

find_runner_bin() {
  local runner_name="$1"
  local override_var=""
  case "$runner_name" in
    claude) override_var="${OI_CLAUDE_BIN:-}" ;;
    codex) override_var="${OI_CODEX_BIN:-}" ;;
    gemini) override_var="${OI_GEMINI_BIN:-}" ;;
    agy) override_var="${OI_AGY_BIN:-}" ;;
  esac
  if [[ -n "$override_var" && -x "$override_var" ]]; then
    echo "$override_var"
    return 0
  fi
  if command -v "$runner_name" >/dev/null 2>&1; then
    command -v "$runner_name"
    return 0
  fi
  local candidate
  for candidate in \
    "$HOME/.local/bin/$runner_name" \
    "$HOME/.npm-global/bin/$runner_name" \
    "/usr/local/bin/$runner_name" \
    "/opt/homebrew/bin/$runner_name"; do
    if [[ -x "$candidate" ]]; then
      echo "$candidate"
      return 0
    fi
  done
  return 1
}

echo "[2/6] 检查底层 Runner CLI ($TARGET_RUNNER)..."
RUNNER_BIN=""
if RUNNER_BIN="$(find_runner_bin "$TARGET_RUNNER")"; then
  echo "  已检测到 $TARGET_RUNNER: $RUNNER_BIN"
elif [[ "$SKIP_RUNNER_INSTALL" -eq 1 ]]; then
  echo "  已指定跳过 Runner 安装，暂未安装 $TARGET_RUNNER。"
else
  echo "  未检测到 $TARGET_RUNNER，尝试安装: $RUNNER_HINT"
  if bash -c "$RUNNER_HINT"; then
    :
  elif [[ "$TARGET_RUNNER" == "claude" ]] && command -v npm >/dev/null 2>&1; then
    echo "  官方脚本安装失败，回退使用 npm 全局安装 @anthropic-ai/claude-code..."
    npm install -g @anthropic-ai/claude-code
  else
    echo "错误: 自动安装 $TARGET_RUNNER 失败，请手动执行: $RUNNER_HINT" >&2
    exit 1
  fi

  if RUNNER_BIN="$(find_runner_bin "$TARGET_RUNNER")"; then
    echo "  安装成功: $RUNNER_BIN"
  else
    echo "错误: 安装完成但未在 PATH 中检测到 $TARGET_RUNNER。" >&2
    exit 1
  fi
fi

if [[ -n "$RUNNER_BIN" ]]; then
  RUNNER_VER="$("$RUNNER_BIN" --version 2>/dev/null | head -n 1 || echo "unknown")"
  echo "  $TARGET_RUNNER 版本: $RUNNER_VER"
fi

echo "[3/6] 准备 Runner 运行环境..."
if [[ "$TARGET_RUNNER" == "claude" ]]; then
  python3 - "$HOME/.claude.json" <<'PY'
import json
import os
import sys
import tempfile
import time
from pathlib import Path

cfg_path = Path(sys.argv[1])
data = {}
if cfg_path.exists():
    raw = cfg_path.read_text(encoding="utf-8").strip()
    if raw:
        try:
            loaded = json.loads(raw)
            if isinstance(loaded, dict):
                data = loaded
            else:
                backup = cfg_path.with_name(f".claude.json.bak.{int(time.time())}")
                cfg_path.replace(backup)
        except json.JSONDecodeError:
            backup = cfg_path.with_name(f".claude.json.bak.{int(time.time())}")
            cfg_path.replace(backup)

data["hasCompletedOnboarding"] = True
cfg_path.parent.mkdir(parents=True, exist_ok=True)
fd, tmp_name = tempfile.mkstemp(prefix=".claude.json.", dir=str(cfg_path.parent))
tmp_path = Path(tmp_name)
try:
    with os.fdopen(fd, "w", encoding="utf-8") as handle:
        json.dump(data, handle, ensure_ascii=False, indent=2)
        handle.write("\n")
    os.chmod(tmp_path, 0o600)
    os.replace(tmp_path, cfg_path)
finally:
    if tmp_path.exists():
        tmp_path.unlink(missing_ok=True)
PY
  echo "  已配置 $HOME/.claude.json 跳过官方引导。"
else
  echo "  当前 Runner 为 $TARGET_RUNNER，无需修改 ~/.claude.json。"
fi

echo "[4/6] 安装 oi 可执行命令与 PATH..."
mkdir -p "$HOME/.local/bin" "$HOME/bin"
cp "$SRC_OI" "$HOME/.local/bin/oi"
chmod 755 "$HOME/.local/bin/oi"
ln -sf "$HOME/.local/bin/oi" "$HOME/bin/oi"

PATH_MARKER="# added by oi (Outsourcing Intelligence)"
PATH_LINE='export PATH="$HOME/.local/bin:$HOME/bin:$PATH"'
for rc_file in "$HOME/.bashrc" "$HOME/.zshrc" "$HOME/.profile"; do
  touch "$rc_file"
  if ! grep -Fq "$PATH_MARKER" "$rc_file"; then
    {
      echo ""
      echo "$PATH_MARKER"
      echo "$PATH_LINE"
    } >> "$rc_file"
  fi
done

echo "[5/6] 按宿主风格 ($HOST_TYPE) 安装极薄 Skill 与按需运维手册..."
case "$HOST_TYPE" in
  grok-bot|personal)
    CHOSEN_SKILL_SRC="$SRC_SKILL_GROK"
    CHOSEN_ADMIN_SRC="$SRC_ADMIN_GROK"
    PRIMARY_SKILL_DIR="$HOME/.grok/skills/oi"
    ;;
  antigravity|workbench)
    CHOSEN_SKILL_SRC="$SRC_SKILL_AGY"
    CHOSEN_ADMIN_SRC="$SRC_ADMIN_AGY"
    PRIMARY_SKILL_DIR="$HOME/.gemini/config/skills/oi"
    if [[ "$HOST_TYPE" == "antigravity" ]]; then
      INSTALL_AGY_AGENT=1
    fi
    ;;
  claude-code)
    CHOSEN_SKILL_SRC="$SRC_SKILL_GENERIC"
    CHOSEN_ADMIN_SRC="$SRC_ADMIN_GENERIC"
    PRIMARY_SKILL_DIR="$HOME/.claude/skills/oi"
    ;;
  generic)
    CHOSEN_SKILL_SRC="$SRC_SKILL_GENERIC"
    CHOSEN_ADMIN_SRC="$SRC_ADMIN_GENERIC"
    PRIMARY_SKILL_DIR="$HOME/.agents/skills/oi"
    ;;
esac

mkdir -p "$PRIMARY_SKILL_DIR"
cp "$CHOSEN_SKILL_SRC" "$PRIMARY_SKILL_DIR/SKILL.md"
cp "$CHOSEN_ADMIN_SRC" "$PRIMARY_SKILL_DIR/ADMIN.md"
chmod 644 "$PRIMARY_SKILL_DIR/SKILL.md" "$PRIMARY_SKILL_DIR/ADMIN.md"

GROK_WORKFLOW_PATH=""
GROK_WORKFLOW_HINT=0
if [[ ("$HOST_TYPE" == "grok-bot" || "$HOST_TYPE" == "personal") && -d "$HOME/agent-data/workflows" ]]; then
  WF_OI="$HOME/agent-data/workflows/oi"
  if [[ -L "$WF_OI" ]]; then
    RESOLVED_WF="$(python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$WF_OI")"
    RESOLVED_PRIMARY="$(python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$PRIMARY_SKILL_DIR")"
    if [[ "$RESOLVED_WF" == "$RESOLVED_PRIMARY" ]]; then
      GROK_WORKFLOW_PATH="$WF_OI (symlink -> $PRIMARY_SKILL_DIR)"
      GROK_WORKFLOW_HINT=1
    else
      python3 -c 'import sys; from pathlib import Path; Path(sys.argv[1]).unlink()' "$WF_OI"
      mkdir -p "$WF_OI"
      cp "$CHOSEN_SKILL_SRC" "$WF_OI/SKILL.md"
      cp "$CHOSEN_ADMIN_SRC" "$WF_OI/ADMIN.md"
      chmod 644 "$WF_OI/SKILL.md" "$WF_OI/ADMIN.md"
      GROK_WORKFLOW_PATH="$WF_OI"
      GROK_WORKFLOW_HINT=1
    fi
  else
    mkdir -p "$WF_OI"
    cp "$CHOSEN_SKILL_SRC" "$WF_OI/SKILL.md"
    cp "$CHOSEN_ADMIN_SRC" "$WF_OI/ADMIN.md"
    chmod 644 "$WF_OI/SKILL.md" "$WF_OI/ADMIN.md"
    GROK_WORKFLOW_PATH="$WF_OI"
    GROK_WORKFLOW_HINT=1
  fi
fi

AGENTS_LINK_PATH=""
if [[ "$HOST_TYPE" != "generic" && -d "$HOME/.agents/skills" ]]; then
  ln -sfn "$PRIMARY_SKILL_DIR" "$HOME/.agents/skills/oi"
  AGENTS_LINK_PATH="$HOME/.agents/skills/oi"
fi

CLAUDE_LINK_PATH=""
if [[ "$HOST_TYPE" == "generic" && -d "$HOME/.claude/skills" ]]; then
  ln -sfn "$PRIMARY_SKILL_DIR" "$HOME/.claude/skills/oi"
  CLAUDE_LINK_PATH="$HOME/.claude/skills/oi"
fi

EXTRA_SKILL_TARGET=""
if [[ -n "$CUSTOM_SKILL_DIR" ]]; then
  if [[ "$(basename "$CUSTOM_SKILL_DIR")" == "oi" ]]; then
    EXTRA_SKILL_TARGET="$CUSTOM_SKILL_DIR"
  else
    EXTRA_SKILL_TARGET="$CUSTOM_SKILL_DIR/oi"
  fi
  mkdir -p "$EXTRA_SKILL_TARGET"
  cp "$CHOSEN_SKILL_SRC" "$EXTRA_SKILL_TARGET/SKILL.md"
  cp "$CHOSEN_ADMIN_SRC" "$EXTRA_SKILL_TARGET/ADMIN.md"
  chmod 644 "$EXTRA_SKILL_TARGET/SKILL.md" "$EXTRA_SKILL_TARGET/ADMIN.md"
fi

AGY_AGENT_INSTALLED=""
if [[ "$INSTALL_AGY_AGENT" -eq 1 ]]; then
  AGY_AGENT_DIR="$HOME/.gemini/config/agents/oi"
  mkdir -p "$AGY_AGENT_DIR"
  cp "$SRC_AGY_AGENT" "$AGY_AGENT_DIR/agent.md"
  chmod 644 "$AGY_AGENT_DIR/agent.md"
  AGY_AGENT_INSTALLED="$AGY_AGENT_DIR/agent.md"
fi

echo ""
echo "=== 安装路径摘要 ==="
echo "  oi 实体:          $HOME/.local/bin/oi"
echo "  ~/bin 软链:       $HOME/bin/oi"
echo "  多厂商配置文件:   $CFG_FILE"
echo "  默认 Profile:     $ACTIVE_PROFILE (runner=$TARGET_RUNNER)"
echo "  主 Skill ($HOST_TYPE): $PRIMARY_SKILL_DIR/SKILL.md"
echo "  按需运维手册:     $PRIMARY_SKILL_DIR/ADMIN.md"
if [[ -n "$GROK_WORKFLOW_PATH" ]]; then
  echo "  Grok Workflows 目录: $GROK_WORKFLOW_PATH"
fi
if [[ "$GROK_WORKFLOW_HINT" -eq 1 ]]; then
  echo "  [提示] 部署后请在 Grok Bot 客户端技能列表确认是否出现 oi；若未出现，请通过客户端技能保存流程入库。"
fi
if [[ -n "$AGENTS_LINK_PATH" ]]; then
  echo "  Agents 兼容软链:  $AGENTS_LINK_PATH"
fi
if [[ -n "$CLAUDE_LINK_PATH" ]]; then
  echo "  Claude 兼容软链:  $CLAUDE_LINK_PATH"
fi
if [[ -n "$EXTRA_SKILL_TARGET" ]]; then
  echo "  自定义 Skill 目录: $EXTRA_SKILL_TARGET/SKILL.md"
fi
if [[ -n "$AGY_AGENT_INSTALLED" ]]; then
  echo "  Antigravity 子代理: $AGY_AGENT_INSTALLED"
fi

echo ""
echo "[6/6] 自检与验收..."
"$HOME/.local/bin/oi" --show-config

CFG_READY=0
if python3 - "$CFG_FILE" <<'PY'
import json
import sys
from pathlib import Path

cfg_path = Path(sys.argv[1])
placeholders = ("YOUR_STEP_API_KEY", "YOUR_API_KEY", "REPLACE_WITH", "CHANGEME", "PLACEHOLDER")
try:
    data = json.loads(cfg_path.read_text(encoding="utf-8"))
except (OSError, json.JSONDecodeError):
    sys.exit(1)

default_name = data.get("default_profile", "")
prof = data.get("profiles", {}).get(default_name, {})
tok = str(prof.get("api_key") or "").strip()
is_real = bool(tok) and not tok.startswith("<") and not any(p in tok.upper() for p in placeholders)
sys.exit(0 if is_real else 1)
PY
then
  CFG_READY=1
fi

if [[ "$SKIP_SELF_TEST" -eq 1 ]]; then
  echo "  已按 --skip-self-test 跳过自检。"
elif [[ "$CFG_READY" -eq 0 ]]; then
  echo "  当前默认 Profile 尚未配置真实 API Key，跳过联机自检。"
  echo "  后续填入真实 Key 或通过 --configure-profile 配好后运行：oi --self-test"
elif [[ -z "$RUNNER_BIN" ]]; then
  echo "  当前环境未检测到 $TARGET_RUNNER 可执行文件，跳过联机自检。"
  echo "  装好 $TARGET_RUNNER 后运行：oi --self-test"
else
  "$HOME/.local/bin/oi" --self-test
fi
