#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Oi (Outsourcing Intelligence，外包智能) 全自包含单文件部署包
# 支持 18 种全球及中文区主流厂商预设、4 类宿主开箱适配与可选 Antigravity 子智能体挂载
# 由 scripts/build-bundle.sh 自动生成，请勿直接手工修改生成产物。
# ==============================================================================

TMP_BUNDLE_DIR="$(mktemp -d)"
cleanup() {
  rm -rf "$TMP_BUNDLE_DIR"
}
trap cleanup EXIT

mkdir -p \
  "$TMP_BUNDLE_DIR/bin" \
  "$TMP_BUNDLE_DIR/hosts/grok-bot/skills/oi" \
  "$TMP_BUNDLE_DIR/hosts/antigravity/skills/oi" \
  "$TMP_BUNDLE_DIR/hosts/antigravity/agents/oi" \
  "$TMP_BUNDLE_DIR/hosts/generic/skills/oi" \
  "$TMP_BUNDLE_DIR/scripts"

cat <<'__OI_BIN_EOF_2026__' > "$TMP_BUNDLE_DIR/bin/oi"
#!/usr/bin/env python3
"""
oi (Outsourcing Intelligence，外包智能):
面向任意 AI Agent 的多厂商可插拔无头外包执行引擎。
仅依赖 Python 3 标准库，内置 DeepSeek、OpenAI Codex、Google Gemini/Antigravity、
OpenRouter、智谱 GLM、Kimi、MiniMax、Qwen、火山方舟、阶跃星辰 Step Plan 与 Anthropic 等主流预设，
支持一句话切换旗舰模型、热插拔后端以及动态调整分工档位与署名偏好。

Author: Yuze DU (https://github.com/duyuze39)
Repository: https://github.com/duyuze39/oi
"""

from __future__ import annotations

import argparse
import dataclasses
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path
from typing import Any

# 版本与退出码定义
OI_VERSION = "0.2.0"

EXIT_SUCCESS = 0
EXIT_ERROR = 1
EXIT_CONFIG_ERROR = 2
EXIT_AUTH_ERROR = 10
EXIT_RATE_LIMITED = 11
EXIT_MODEL_NOT_FOUND = 12
EXIT_MAX_TURNS = 13
EXIT_TIMEOUT = 124

# claude runner 的 --max-turns：限制 API 往返，不是回执 TURNS（runner num_turns）。
DEFAULT_MAX_TURNS = 100

VALID_RUNNERS = ("claude", "codex", "gemini", "agy")
VALID_TIERS = ("fast", "standard", "flagship")

DEFAULT_BASE_URL_CN = "https://api.stepfun.com/step_plan"

PROVIDER_PRESETS: dict[str, dict[str, str]] = {
    "deepseek": {
        "runner": "claude",
        "base_url": "https://api.deepseek.com/anthropic",
        "model": "deepseek-flash",
        "tier": "standard",
        "profile_name": "deepseek",
        "description": "DeepSeek official Anthropic-compatible API (deepseek-flash / deepseek-v4-pro)",
    },
    "stepfun-cn": {
        "runner": "claude",
        "base_url": "https://api.stepfun.com/step_plan",
        "model": "step-5",
        "tier": "standard",
        "profile_name": "stepfun",
        "description": "StepFun Step Plan (CN)",
    },
    "stepfun-global": {
        "runner": "claude",
        "base_url": "https://api.stepfun.ai/step_plan",
        "model": "step-5",
        "tier": "standard",
        "profile_name": "stepfun",
        "description": "StepFun Step Plan (Global)",
    },
    "google-gemini": {
        "runner": "gemini",
        "base_url": "",
        "model": "",
        "tier": "standard",
        "profile_name": "google",
        "description": "Google Gemini CLI (auto-routes Gemini 4; works with Gemini API / Google AI Pro credits)",
    },
    "openrouter": {
        "runner": "claude",
        "base_url": "https://openrouter.ai/api",
        "model": "",
        "tier": "standard",
        "profile_name": "openrouter",
        "description": "OpenRouter Anthropic skin (300+ models)",
    },
    "openai-codex": {
        "runner": "codex",
        "base_url": "",
        "model": "",
        "tier": "standard",
        "profile_name": "openai",
        "description": "OpenAI Codex CLI (official default, e.g. gpt-6.1-sol)",
    },
    "anthropic": {
        "runner": "claude",
        "base_url": "",
        "model": "",
        "tier": "standard",
        "profile_name": "anthropic",
        "description": "Anthropic official Claude API (CLI default, e.g. claude-sonnet-5-5)",
    },
    "glm-cn": {
        "runner": "claude",
        "base_url": "https://open.bigmodel.cn/api/anthropic",
        "model": "glm-5.3",
        "tier": "standard",
        "profile_name": "glm",
        "description": "Zhipu BigModel / GLM Coding Plan (CN)",
    },
    "glm-global": {
        "runner": "claude",
        "base_url": "https://api.z.ai/api/anthropic",
        "model": "glm-5.3",
        "tier": "standard",
        "profile_name": "glm",
        "description": "Z.ai / GLM Coding Plan (Global)",
    },
    "kimi-cn": {
        "runner": "claude",
        "base_url": "https://api.moonshot.cn/anthropic",
        "model": "kimi-k3.1-pro",
        "tier": "standard",
        "profile_name": "kimi",
        "description": "Moonshot AI / Kimi (CN)",
    },
    "kimi-global": {
        "runner": "claude",
        "base_url": "https://api.moonshot.ai/anthropic",
        "model": "kimi-k3.1-pro",
        "tier": "standard",
        "profile_name": "kimi",
        "description": "Moonshot AI / Kimi (Global)",
    },
    "minimax-cn": {
        "runner": "claude",
        "base_url": "https://api.minimaxi.com/anthropic",
        "model": "MiniMax-M4",
        "tier": "standard",
        "profile_name": "minimax",
        "description": "MiniMax M-Plan (CN)",
    },
    "minimax-global": {
        "runner": "claude",
        "base_url": "https://api.minimax.io/anthropic",
        "model": "MiniMax-M4",
        "tier": "standard",
        "profile_name": "minimax",
        "description": "MiniMax M-Plan (Global)",
    },
    "qwen-cn": {
        "runner": "claude",
        "base_url": "https://coding.dashscope.aliyuncs.com/apps/anthropic",
        "model": "auto",
        "tier": "standard",
        "profile_name": "qwen",
        "description": "Alibaba Cloud DashScope Coding Plan (CN)",
    },
    "qwen-global": {
        "runner": "claude",
        "base_url": "https://coding-intl.dashscope.aliyuncs.com/apps/anthropic",
        "model": "auto",
        "tier": "standard",
        "profile_name": "qwen",
        "description": "Alibaba Cloud Model Studio Coding Plan (Global)",
    },
    "volcengine-ark": {
        "runner": "claude",
        "base_url": "https://ark.cn-beijing.volces.com/api/coding",
        "model": "ark-code-latest",
        "tier": "standard",
        "profile_name": "ark",
        "description": "Volcengine Ark Coding Plan (CN)",
    },
    "google-agy": {
        "runner": "agy",
        "base_url": "",
        "model": "",
        "tier": "standard",
        "profile_name": "google-agy",
        "description": "Google Antigravity CLI (optional advanced runner)",
    },
    "anthropic-compat": {
        "runner": "claude",
        "base_url": "",
        "model": "",
        "tier": "standard",
        "profile_name": "custom",
        "description": "Any custom Anthropic-compatible gateway (LiteLLM/CCR/OneAPI)",
    },
}

TIER_POLICIES: dict[str, str] = {
    "fast": "在不显著拖慢时效前提下：仅承接摘要翻译、数据清洗、格式转换与独立小脚本等功能性体力活，不承接深度方案与高审美交付。",
    "standard": "在不显著拖慢时效前提下：中小总结/清洗/独立脚本与模块全外包免重读；调研与高审美交付件由主控代理先定结构与标准 -> Oi 铺内容产初版 -> 主控代理终审打回(最多2次)并精修定调。",
    "flagship": "在不显著拖慢时效前提下：除宿主机专属交互与核心总控外，调研框架、方案与高审美初稿结构亦可放权外部旗舰主导，主控代理做轻量终审与品味定调。",
}

RUNNER_INSTALL_HINTS: dict[str, str] = {
    "claude": "curl -fsSL https://claude.ai/install.sh | bash || npm install -g @anthropic-ai/claude-code",
    "codex": "npm install -g @openai/codex",
    "gemini": "npm install -g @google/gemini-cli",
    "agy": "curl -fsSL https://antigravity.google/cli/install.sh | bash",
}

RUNNER_ENV_BIN_OVERRIDE: dict[str, str] = {
    "claude": "OI_CLAUDE_BIN",
    "codex": "OI_CODEX_BIN",
    "gemini": "OI_GEMINI_BIN",
    "agy": "OI_AGY_BIN",
}

IGNORED_DIRS = {".git", "node_modules", "__pycache__", ".venv", ".oi"}
MAX_LISTED_FILES = 30

SYSTEM_APPEND_PROMPT = (
    "你是被主控智能体委派的无头外包执行引擎 Oi (Outsourcing Intelligence)，请严格遵守以下规则：\n"
    "1. 仅在当前工作目录内读写文件，按任务要求把交付件写入指定文件。\n"
    "2. 严禁读取、打印或输出 ~/.config/oi 及任何 API Key、Token 或环境变量。\n"
    "3. 最终回复必须精简（控制在 300 字以内），只报告完成状态、核心结论要点和新增或修改的文件相对路径；"
    "不要把大段代码或整篇长文档正文重复贴进最终回复。"
)

PLACEHOLDER_PATTERNS = (
    "YOUR_STEP_API_KEY",
    "YOUR_API_KEY",
    "REPLACE_WITH",
    "CHANGEME",
    "PLACEHOLDER",
)

AUTH_KEYWORDS = (
    "401",
    "403",
    "unauthorized",
    "invalid_api_key",
    "invalid api key",
    "authentication",
    "auth_error",
    "forbidden",
    "api_key_invalid",
    "api key not valid",
)

RATE_LIMIT_KEYWORDS = (
    "429",
    "rate_limit",
    "rate limit",
    "too many requests",
    "quota",
    "resource_exhausted",
)

MODEL_NOT_FOUND_KEYWORDS = (
    "404",
    "model_not_found",
    "model not found",
    "does not exist",
    "unknown model",
    "invalid model",
)

HARMLESS_STDERR_PREFIXES = (
    "[claude-code:unrecognized_model]",
)


def filter_harmless_stderr(stderr_text: str) -> str:
    """过滤 CLI 在接入第三方模型时打印的无害内部调试日志，保留真实报错。"""
    if not stderr_text:
        return ""
    kept = [
        line
        for line in stderr_text.splitlines()
        if not any(line.strip().startswith(prefix) for prefix in HARMLESS_STDERR_PREFIXES)
    ]
    return "\n".join(kept).strip()


@dataclasses.dataclass
class ParsedOutput:
    """解析后的统一 CLI 输出结构。"""

    result_text: str = ""
    error_detail: str = ""
    is_error: bool = False
    subtype: str = ""
    session_id: str = ""
    turns: int | None = None
    raw_parsed: Any = None


@dataclasses.dataclass
class ExecutionOutcome:
    """单次执行完整结果。"""

    status: str
    exit_code: int
    subtype: str
    provider: str
    runner: str
    model: str
    tier: str
    mode: str
    duration_sec: float
    turns: int | None
    max_turns: int
    session_id: str
    changed_files: list[tuple[str, int]]
    result_text: str
    stderr_text: str
    stdout_raw: str
    full_result_file: str | None
    action_hint: str = ""


def get_config_file_path() -> Path:
    """获取 Oi 多 Profile JSON 配置文件路径。"""
    override = os.environ.get("OI_CONFIG_FILE", "").strip()
    if override:
        return Path(override).expanduser()
    return Path.home() / ".config" / "oi" / "config.json"


def get_env_file_path() -> Path:
    """获取可选 env 配置文件路径。"""
    override = os.environ.get("OI_ENV_FILE", "").strip()
    if override:
        return Path(override).expanduser()
    return Path.home() / ".config" / "oi" / "env"


def strip_quotes(value: str) -> str:
    """去除成对的外层单引号或双引号。"""
    val = value.strip()
    if len(val) >= 2 and val[0] == val[-1] and val[0] in ('"', "'"):
        inner = val[1:-1]
        if val[0] == '"':
            inner = inner.replace('\\"', '"').replace("\\\\", "\\")
        return inner
    return val


def parse_env_file(env_path: Path) -> dict[str, str]:
    """解析 shell 风格的 env 文件，支持 export、引号和注释。"""
    config: dict[str, str] = {}
    if not env_path.is_file():
        return config
    content = env_path.read_text(encoding="utf-8")
    for raw_line in content.splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("export "):
            line = line[len("export ") :].strip()
        if "=" not in line:
            continue
        key, val = line.split("=", 1)
        key = key.strip()
        if not key:
            continue
        config[key] = strip_quotes(val)
    return config


def is_placeholder_token(token: str) -> bool:
    """判断 API Token 是否为空或未替换的占位符。"""
    cleaned = token.strip()
    if not cleaned or cleaned.startswith("<"):
        return True
    upper = cleaned.upper()
    return any(pat in upper for pat in PLACEHOLDER_PATTERNS)


def redact_secrets(text: str, secrets: list[str]) -> str:
    """脱敏文本中的全部敏感密钥。"""
    if not text:
        return text
    masked = text
    for secret in secrets:
        s = secret.strip()
        if len(s) >= 4:
            masked = masked.replace(s, "***REDACTED***")
    return masked


def atomic_write_text(path: Path, content: str, file_mode: int = 0o600, dir_mode: int = 0o700) -> None:
    """在同目录通过临时文件原子写入并设置安全权限。"""
    path.parent.mkdir(parents=True, exist_ok=True)
    try:
        os.chmod(path.parent, dir_mode)
    except OSError:
        pass
    fd, tmp_name = tempfile.mkstemp(prefix=f".{path.name}.", dir=str(path.parent))
    tmp_path = Path(tmp_name)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(content)
        os.chmod(tmp_path, file_mode)
        os.replace(tmp_path, path)
    finally:
        if tmp_path.exists():
            tmp_path.unlink(missing_ok=True)


def update_env_model(env_path: Path, new_model: str) -> None:
    """原子更新 env 文件中的 ANTHROPIC_MODEL。"""
    lines = env_path.read_text(encoding="utf-8").splitlines() if env_path.is_file() else []
    updated_lines: list[str] = []
    replaced = False
    model_re = re.compile(r"^(\s*(?:export\s+)?)ANTHROPIC_MODEL\s*=.*$")
    for line in lines:
        match = model_re.match(line)
        if match:
            prefix = match.group(1)
            updated_lines.append(f'{prefix}ANTHROPIC_MODEL="{new_model}"')
            replaced = True
        else:
            updated_lines.append(line)
    if not replaced:
        updated_lines.append(f'ANTHROPIC_MODEL="{new_model}"')
    atomic_write_text(env_path, "\n".join(updated_lines) + "\n", file_mode=0o600, dir_mode=0o700)


def normalize_profile(raw: dict[str, Any] | None = None) -> dict[str, str]:
    """规范化单个 Profile 字典字段。"""
    src = raw or {}
    runner = str(src.get("runner") or "claude").strip()
    if runner not in VALID_RUNNERS:
        runner = "claude"
    tier = str(src.get("tier") or "standard").strip()
    if tier not in VALID_TIERS:
        tier = "standard"
    return {
        "runner": runner,
        "base_url": str(src.get("base_url") or "").strip(),
        "api_key": str(src.get("api_key") or "").strip(),
        "model": str(src.get("model") or "").strip(),
        "tier": tier,
        "policy_note": str(src.get("policy_note") or "").strip(),
    }


def make_default_config() -> dict[str, Any]:
    """构造默认配置结构。"""
    return {
        "version": 2,
        "default_profile": "stepfun",
        "attribution": True,
        "profiles": {
            "stepfun": {
                "runner": "claude",
                "base_url": DEFAULT_BASE_URL_CN,
                "api_key": "",
                "model": "step-5",
                "tier": "standard",
                "policy_note": "",
            }
        },
    }


def load_store() -> tuple[dict[str, Any], str, Path]:
    """
    加载配置存储，返回 (config_dict, storage_mode, backing_path)。
    storage_mode 为 'json' 或 'env'。
    """
    explicit_cfg = bool(os.environ.get("OI_CONFIG_FILE", "").strip())
    explicit_env = bool(os.environ.get("OI_ENV_FILE", "").strip())
    cfg_path = get_config_file_path()
    env_path = get_env_file_path()

    if explicit_env and not explicit_cfg:
        env_vals = parse_env_file(env_path)
        cfg = make_default_config()
        if env_vals:
            cfg["profiles"]["stepfun"]["base_url"] = env_vals.get("ANTHROPIC_BASE_URL", DEFAULT_BASE_URL_CN)
            cfg["profiles"]["stepfun"]["api_key"] = env_vals.get("ANTHROPIC_AUTH_TOKEN", "")
            cfg["profiles"]["stepfun"]["model"] = env_vals.get("ANTHROPIC_MODEL", "step-5")
        return cfg, "env", env_path

    if cfg_path.is_file():
        try:
            loaded = json.loads(cfg_path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            loaded = {}
        if isinstance(loaded, dict) and isinstance(loaded.get("profiles"), dict) and loaded["profiles"]:
            norm_profiles = {
                str(name): normalize_profile(val if isinstance(val, dict) else {})
                for name, val in loaded["profiles"].items()
            }
            default_name = str(loaded.get("default_profile") or "").strip()
            if default_name not in norm_profiles:
                default_name = next(iter(norm_profiles))
            attribution = True if loaded.get("attribution") is None else bool(loaded.get("attribution"))
            return {
                "version": 2,
                "default_profile": default_name,
                "attribution": attribution,
                "profiles": norm_profiles,
            }, "json", cfg_path

    if env_path.is_file():
        env_vals = parse_env_file(env_path)
        cfg = make_default_config()
        cfg["profiles"]["stepfun"]["base_url"] = env_vals.get("ANTHROPIC_BASE_URL", DEFAULT_BASE_URL_CN)
        cfg["profiles"]["stepfun"]["api_key"] = env_vals.get("ANTHROPIC_AUTH_TOKEN", "")
        cfg["profiles"]["stepfun"]["model"] = env_vals.get("ANTHROPIC_MODEL", "step-5")
        return cfg, "env", env_path

    return make_default_config(), "json", cfg_path


def save_json_config(cfg_path: Path, cfg: dict[str, Any]) -> None:
    """将多 Profile 配置原子写入磁盘（0600 权限）。"""
    payload = {
        "version": 2,
        "default_profile": cfg["default_profile"],
        "attribution": bool(cfg.get("attribution", True)),
        "profiles": cfg["profiles"],
    }
    text = json.dumps(payload, ensure_ascii=False, indent=2) + "\n"
    atomic_write_text(cfg_path, text, file_mode=0o600, dir_mode=0o700)


def collect_all_secrets(cfg: dict[str, Any], extra_tokens: list[str] | None = None) -> list[str]:
    """收集配置中所有非占位符密钥以便统一脱敏。"""
    secrets: list[str] = []
    for prof in cfg.get("profiles", {}).values():
        key = str(prof.get("api_key") or "").strip()
        if key and not is_placeholder_token(key):
            secrets.append(key)
    for tok in extra_tokens or []:
        t = tok.strip()
        if t and not is_placeholder_token(t):
            secrets.append(t)
    return secrets


def ensure_agy_gemini_provider() -> None:
    """为 agy CLI 原子写入 modelProvider=gemini 配置，保留已有字段。"""
    settings_path = Path.home() / ".gemini" / "antigravity-cli" / "settings.json"
    data: dict[str, Any] = {}
    if settings_path.is_file():
        try:
            loaded = json.loads(settings_path.read_text(encoding="utf-8"))
            if isinstance(loaded, dict):
                data = loaded
        except (OSError, json.JSONDecodeError):
            data = {}
    if data.get("modelProvider") == "gemini":
        return
    data["modelProvider"] = "gemini"
    atomic_write_text(
        settings_path,
        json.dumps(data, ensure_ascii=False, indent=2) + "\n",
        file_mode=0o600,
        dir_mode=0o700,
    )


def resolve_runner_bin(runner: str) -> str | None:
    """查找指定 runner（claude / codex / gemini / agy）的可执行文件路径。"""
    spec_var = RUNNER_ENV_BIN_OVERRIDE.get(runner, "")
    for env_key in (spec_var, "OI_RUNNER_BIN"):
        if not env_key:
            continue
        override = os.environ.get(env_key, "").strip()
        if override:
            p = Path(override).expanduser()
            if p.is_file() and os.access(p, os.X_OK):
                return str(p)
            found_ov = shutil.which(override)
            if found_ov:
                return found_ov
            if env_key == spec_var:
                return None

    found = shutil.which(runner)
    if found:
        return found

    candidates = [
        Path.home() / ".local" / "bin" / runner,
        Path.home() / ".npm-global" / "bin" / runner,
        Path("/usr/local/bin") / runner,
        Path("/opt/homebrew/bin") / runner,
    ]
    for candidate in candidates:
        if candidate.is_file() and os.access(candidate, os.X_OK):
            return str(candidate)
    return None


def auto_install_runner(runner: str) -> tuple[bool, str]:
    """按需自动安装缺失的 runner CLI。"""
    cmd = RUNNER_INSTALL_HINTS.get(runner)
    if not cmd:
        return False, f"未知的 runner: {runner}"
    print(f"[install] 正在安装 {runner} CLI...")
    proc = subprocess.run(["bash", "-c", cmd], text=True)
    if proc.returncode != 0:
        return False, f"安装 {runner} 失败（退出码 {proc.returncode}），请手动执行: {cmd}"
    if resolve_runner_bin(runner):
        return True, f"{runner} 安装成功"
    return False, f"安装命令已执行，但未在 PATH 中检测到 {runner}"


def is_root_user() -> bool:
    """判断当前是否以 root 身份运行。"""
    return hasattr(os, "geteuid") and os.geteuid() == 0


def build_runner_env(
    profile: dict[str, str],
    effective_model: str,
    storage_mode: str = "json",
) -> tuple[dict[str, str], str]:
    """构造按 runner 隔离的子进程环境变量，避免厂商间密钥串台。"""
    runner = profile["runner"]
    child_env = os.environ.copy()
    token = str(profile.get("api_key") or "").strip()

    if storage_mode == "env" and not token and runner == "claude":
        token = child_env.get("ANTHROPIC_AUTH_TOKEN", "").strip()

    if runner == "claude":
        base_url = str(profile.get("base_url") or "").strip()
        if storage_mode == "env" and not base_url:
            base_url = DEFAULT_BASE_URL_CN

        if base_url:
            child_env.pop("ANTHROPIC_API_KEY", None)
            child_env["ANTHROPIC_BASE_URL"] = base_url
            if token:
                child_env["ANTHROPIC_AUTH_TOKEN"] = token
            else:
                child_env.pop("ANTHROPIC_AUTH_TOKEN", None)
            if effective_model:
                child_env["ANTHROPIC_MODEL"] = effective_model
                child_env["ANTHROPIC_DEFAULT_SONNET_MODEL"] = effective_model
                child_env["ANTHROPIC_DEFAULT_OPUS_MODEL"] = effective_model
                child_env["ANTHROPIC_DEFAULT_HAIKU_MODEL"] = effective_model
                child_env["CLAUDE_CODE_SUBAGENT_MODEL"] = effective_model
        else:
            child_env.pop("ANTHROPIC_BASE_URL", None)
            child_env.pop("ANTHROPIC_AUTH_TOKEN", None)
            for fallback_var in (
                "ANTHROPIC_DEFAULT_SONNET_MODEL",
                "ANTHROPIC_DEFAULT_OPUS_MODEL",
                "ANTHROPIC_DEFAULT_HAIKU_MODEL",
                "CLAUDE_CODE_SUBAGENT_MODEL",
            ):
                child_env.pop(fallback_var, None)
            if token:
                child_env["ANTHROPIC_API_KEY"] = token
            else:
                child_env.pop("ANTHROPIC_API_KEY", None)
            if effective_model:
                child_env["ANTHROPIC_MODEL"] = effective_model
            else:
                child_env.pop("ANTHROPIC_MODEL", None)

        child_env.setdefault("CLAUDE_CODE_MAX_CONTEXT_TOKENS", "1000000")
        child_env.setdefault("CLAUDE_CODE_AUTO_COMPACT_WINDOW", "1000000")
        child_env.setdefault("CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC", "1")
        child_env.setdefault("DISABLE_TELEMETRY", "1")
    elif runner == "codex":
        if token:
            child_env["OPENAI_API_KEY"] = token
            child_env["CODEX_API_KEY"] = token
        base_url = str(profile.get("base_url") or "").strip()
        if base_url:
            child_env["OPENAI_BASE_URL"] = base_url
        else:
            child_env.pop("OPENAI_BASE_URL", None)
    elif runner in ("gemini", "agy"):
        if token:
            child_env["GEMINI_API_KEY"] = token
        base_url = profile.get("base_url", "").strip()
        if base_url:
            child_env["GOOGLE_GEMINI_BASE_URL"] = base_url
        if runner == "agy":
            ensure_agy_gemini_provider()

    return child_env, token


def build_runner_cmd(
    runner: str,
    runner_bin: str,
    prompt: str,
    model: str,
    mode: str,
    max_turns: int,
    timeout: int,
    resume_id: str | None = None,
) -> tuple[list[str], str]:
    """根据 runner 类型与权限模式构建调用命令。"""
    if runner == "claude":
        if mode == "full":
            if is_root_user():
                perm_flags = [
                    "--permission-mode",
                    "acceptEdits",
                    "--allowedTools",
                    "Read,Edit,Write,MultiEdit,Bash,Glob,Grep,LS",
                ]
                mode_label = "full(ROOT_SAFE_MODE)"
            else:
                perm_flags = ["--dangerously-skip-permissions"]
                mode_label = "full"
        elif mode == "edit":
            perm_flags = ["--permission-mode", "acceptEdits"]
            mode_label = "edit"
        elif mode == "readonly":
            perm_flags = ["--permission-mode", "dontAsk", "--allowedTools", "Read,Grep,Glob,LS"]
            mode_label = "readonly"
        else:
            raise ValueError(f"不支持的模式: {mode}")

        safe_prompt = f" {prompt}" if prompt.startswith("-") else prompt
        cmd = [
            runner_bin,
            "-p",
            safe_prompt,
            "--output-format",
            "json",
            "--max-turns",
            str(max_turns),
            "--append-system-prompt",
            SYSTEM_APPEND_PROMPT,
            *perm_flags,
        ]
        if model:
            cmd.extend(["--model", model])
        if resume_id:
            cmd.extend(["--resume", resume_id])
        return cmd, mode_label

    combined_prompt = f"{SYSTEM_APPEND_PROMPT}\n\n---\n\n{prompt}"

    if runner == "codex":
        if mode in ("full", "edit"):
            sandbox_mode = "workspace-write"
        elif mode == "readonly":
            sandbox_mode = "read-only"
        else:
            raise ValueError(f"不支持的模式: {mode}")

        if resume_id:
            cmd = [
                runner_bin,
                "exec",
                "resume",
                resume_id,
                "--json",
                "--skip-git-repo-check",
            ]
            if model:
                cmd.extend(["--model", model])
            cmd.append(combined_prompt)
        else:
            cmd = [
                runner_bin,
                "exec",
                "--json",
                "--skip-git-repo-check",
                "--sandbox",
                sandbox_mode,
            ]
            if model:
                cmd.extend(["--model", model])
            cmd.append(combined_prompt)
        return cmd, mode

    if runner == "gemini":
        if mode == "full":
            perm_flags = ["--approval-mode", "yolo"]
        elif mode == "edit":
            perm_flags = ["--approval-mode", "auto_edit"]
        elif mode == "readonly":
            perm_flags = ["--approval-mode", "plan"]
        else:
            raise ValueError(f"不支持的模式: {mode}")
        cmd = [
            runner_bin,
            "-p",
            combined_prompt,
            "--output-format",
            "json",
            *perm_flags,
        ]
        if model:
            cmd.extend(["--model", model])
        if resume_id:
            cmd.extend(["--resume", resume_id])
        return cmd, mode

    if runner == "agy":
        if mode == "full":
            perm_flags = ["--dangerously-skip-permissions"]
        elif mode == "edit":
            perm_flags = ["--mode", "accept-edits"]
        elif mode == "readonly":
            perm_flags = ["--mode", "plan"]
        else:
            raise ValueError(f"不支持的模式: {mode}")
        cmd = [
            runner_bin,
            "-p",
            combined_prompt,
            "--output-format",
            "json",
            "--print-timeout",
            f"{timeout}s",
            *perm_flags,
        ]
        if model:
            cmd.extend(["--model", model])
        if resume_id:
            cmd.extend(["--conversation", resume_id])
        return cmd, mode

    raise ValueError(f"不支持的 runner: {runner}")


def snapshot_workspace(root_dir: Path) -> dict[str, tuple[int, int]]:
    """记录工作区文件快照（跳过无关及内部状态目录）。"""
    snap: dict[str, tuple[int, int]] = {}
    if not root_dir.exists():
        return snap
    for dirpath, dirnames, filenames in os.walk(root_dir, followlinks=False):
        dirnames[:] = [d for d in dirnames if d not in IGNORED_DIRS]
        for fname in filenames:
            full_path = Path(dirpath) / fname
            try:
                st = os.lstat(full_path)
            except OSError:
                continue
            rel = str(full_path.relative_to(root_dir))
            snap[rel] = (st.st_mtime_ns, st.st_size)
    return snap


def diff_snapshots(
    before: dict[str, tuple[int, int]],
    after: dict[str, tuple[int, int]],
) -> list[tuple[str, int]]:
    """对比前后快照，返回新增或变更的 (相对路径, 字节大小) 列表。"""
    changed: list[tuple[str, int]] = []
    for rel in sorted(after):
        if rel not in before or after[rel] != before[rel]:
            changed.append((rel, after[rel][1]))
    return changed


def _stringify_val(val: Any) -> str:
    if val is None:
        return ""
    if isinstance(val, (dict, list)):
        return json.dumps(val, ensure_ascii=False)
    return str(val)


def _extract_from_dict(obj: dict[str, Any], fallback_session: str = "") -> ParsedOutput:
    """兼容提取 claude / codex / gemini / agy 的 JSON 输出字段。"""
    raw_result = None
    for key in ("result", "response", "text", "message"):
        if obj.get(key) is not None:
            raw_result = obj.get(key)
            break
    result_text = _stringify_val(raw_result)

    err_val = obj.get("error")
    error_detail = ""
    if isinstance(err_val, dict):
        error_detail = _stringify_val(err_val.get("message") or err_val)
    elif err_val is not None:
        error_detail = _stringify_val(err_val)

    turns_val = obj.get("num_turns")
    if turns_val is None:
        turns_val = obj.get("turns")
    try:
        turns = int(turns_val) if turns_val is not None else None
    except (TypeError, ValueError):
        turns = None

    session_id = str(
        obj.get("session_id")
        or obj.get("conversation_id")
        or obj.get("thread_id")
        or fallback_session
        or ""
    ).strip()

    status_upper = str(obj.get("status") or "").strip().upper()
    subtype = str(obj.get("subtype") or "").strip()
    if not subtype and status_upper:
        subtype = status_upper.lower()

    is_error = (
        bool(obj.get("is_error", False))
        or bool(err_val)
        or status_upper in ("ERROR", "FAILED", "CANCELED", "INVALID")
    )

    if not result_text and error_detail:
        result_text = error_detail

    return ParsedOutput(
        result_text=result_text,
        error_detail=error_detail,
        is_error=is_error,
        subtype=subtype,
        session_id=session_id,
        turns=turns,
        raw_parsed=obj,
    )


def _pick_result_from_dicts(dicts: list[dict[str, Any]]) -> ParsedOutput:
    """从多个事件字典中选择最终结果对象并保留 session_id（兼容 Codex JSONL 事件流）。"""
    fallback_session = ""
    for item in dicts:
        sid = item.get("session_id") or item.get("conversation_id") or item.get("thread_id")
        if sid:
            fallback_session = str(sid).strip()

    codex_event_types = {"thread.started", "item.completed", "turn.completed", "turn.failed"}
    if any(item.get("type") in codex_event_types for item in dicts):
        turn_completed_count = sum(1 for item in dicts if item.get("type") == "turn.completed")
        turns = turn_completed_count if turn_completed_count > 0 else None
        agent_messages: list[str] = []
        error_detail = ""
        is_error = False
        subtype = ""

        for item in dicts:
            ev_type = item.get("type")
            if ev_type == "item.completed" and isinstance(item.get("item"), dict):
                sub_item = item["item"]
                if sub_item.get("type") == "agent_message":
                    msg = _stringify_val(sub_item.get("text")).strip()
                    if msg:
                        agent_messages.append(msg)
            elif ev_type in ("turn.failed", "error"):
                is_error = True
                subtype = str(ev_type or "turn_failed")
                err_val = item.get("error") if item.get("error") is not None else item.get("message")
                if isinstance(err_val, dict):
                    error_detail = _stringify_val(err_val.get("message") or err_val)
                elif err_val is not None:
                    error_detail = _stringify_val(err_val)

        result_text = agent_messages[-1] if agent_messages else error_detail
        if not subtype:
            subtype = "error" if is_error else "success"
        return ParsedOutput(
            result_text=result_text,
            error_detail=error_detail,
            is_error=is_error,
            subtype=subtype,
            session_id=fallback_session,
            turns=turns,
            raw_parsed=dicts,
        )

    for item in reversed(dicts):
        if item.get("type") == "result":
            parsed = _extract_from_dict(item, fallback_session=fallback_session)
            parsed.raw_parsed = dicts
            return parsed
    parsed = _extract_from_dict(dicts[-1], fallback_session=fallback_session)
    parsed.raw_parsed = dicts
    return parsed


def parse_cli_output(raw_stdout: str) -> ParsedOutput:
    """兼容单 JSON 对象、JSON 事件数组、NDJSON 与纯文本兜底解析。"""
    stripped = raw_stdout.strip()
    if not stripped:
        return ParsedOutput()

    try:
        data = json.loads(stripped)
        if isinstance(data, dict):
            return _extract_from_dict(data)
        if isinstance(data, list):
            dicts = [item for item in data if isinstance(item, dict)]
            if dicts:
                return _pick_result_from_dicts(dicts)
            return ParsedOutput(result_text=stripped, raw_parsed=data)
    except json.JSONDecodeError:
        pass

    ndjson_dicts: list[dict[str, Any]] = []
    for line in stripped.splitlines():
        line_s = line.strip()
        if not line_s.startswith("{"):
            continue
        try:
            obj = json.loads(line_s)
        except json.JSONDecodeError:
            continue
        if isinstance(obj, dict):
            ndjson_dicts.append(obj)

    if ndjson_dicts:
        return _pick_result_from_dicts(ndjson_dicts)

    return ParsedOutput(result_text=stripped, raw_parsed=None)


def classify_outcome(
    returncode: int,
    parsed: ParsedOutput,
    stderr_text: str,
    timed_out: bool,
) -> tuple[str, int, str]:
    """根据退出码、JSON 状态与错误文本精准归类结果状态。"""
    if timed_out:
        return "TIMEOUT", EXIT_TIMEOUT, "timeout"

    subtype = parsed.subtype
    if subtype == "error_max_turns":
        return "MAX_TURNS", EXIT_MAX_TURNS, subtype

    has_error = (
        returncode != 0
        or parsed.is_error
        or (bool(subtype) and subtype.startswith("error"))
    )
    if not has_error:
        return "SUCCESS", EXIT_SUCCESS, subtype or "success"

    diag = "\n".join([parsed.result_text, parsed.error_detail, stderr_text, subtype]).lower()
    if any(kw in diag for kw in RATE_LIMIT_KEYWORDS):
        return "RATE_LIMITED", EXIT_RATE_LIMITED, subtype or "rate_limited"
    if any(kw in diag for kw in AUTH_KEYWORDS):
        return "AUTH_ERROR", EXIT_AUTH_ERROR, subtype or "auth_error"
    if any(kw in diag for kw in MODEL_NOT_FOUND_KEYWORDS):
        return "MODEL_NOT_FOUND", EXIT_MODEL_NOT_FOUND, subtype or "model_not_found"
    if "max_turns" in diag or "max turns" in diag:
        return "MAX_TURNS", EXIT_MAX_TURNS, subtype or "error_max_turns"

    return "ERROR", EXIT_ERROR, subtype or f"exit_{returncode}"


def resolve_summary_body(outcome: ExecutionOutcome) -> str:
    """获取经过无害日志过滤与友好状态兜底后的结果正文。"""
    body = outcome.result_text.strip()
    if not body:
        body = filter_harmless_stderr(outcome.stderr_text)
    if not body and outcome.status == "TIMEOUT":
        body = "任务执行超时被中断，可拆小任务或调大 --timeout 后重跑。"
    elif not body and outcome.status == "MAX_TURNS":
        body = "任务达到最大轮次上限被中断；请先核对 CHANGED_FILES 已落盘进度，或按下方 ACTION_HINT 续跑。"
    return body


def write_run_artifacts(
    work_dir: Path,
    outcome: ExecutionOutcome,
    parsed_raw: Any,
    secrets: list[str],
) -> str | None:
    """将完整运行元信息与未截断正文落盘到工作区 .oi 目录。"""
    state_dir = work_dir / ".oi"
    try:
        state_dir.mkdir(parents=True, exist_ok=True)
        last_result_path = state_dir / "last-result.md"
        full_body = resolve_summary_body(outcome) or f"STATUS: {outcome.status}"
        last_result_path.write_text(redact_secrets(full_body, secrets) + "\n", encoding="utf-8")

        last_run_path = state_dir / "last-run.json"
        payload = {
            "status": outcome.status,
            "subtype": outcome.subtype,
            "exit_code": outcome.exit_code,
            "provider": outcome.provider,
            "runner": outcome.runner,
            "model": outcome.model,
            "tier": outcome.tier,
            "mode": outcome.mode,
            "duration_sec": outcome.duration_sec,
            "turns": outcome.turns,
            "session_id": outcome.session_id,
            "changed_files": [{"path": p, "bytes": s} for p, s in outcome.changed_files],
            "stderr": redact_secrets(outcome.stderr_text, secrets),
            "stdout_raw": redact_secrets(outcome.stdout_raw, secrets),
            "parsed": parsed_raw,
        }
        last_run_path.write_text(
            redact_secrets(json.dumps(payload, ensure_ascii=False, indent=2), secrets) + "\n",
            encoding="utf-8",
        )
        return str(last_result_path)
    except OSError:
        return None


def truncate_summary(text: str, max_chars: int) -> str:
    """按字符预算截断摘要，保留文件指引提示。"""
    cleaned = text.strip()
    if not cleaned:
        return "(无返回正文)"
    if max_chars <= 0 or len(cleaned) <= max_chars:
        return cleaned
    return f"{cleaned[:max_chars].rstrip()}\n[已截断，完整内容见 FULL_RESULT_FILE]"


def build_max_turns_hint(work_dir: Path, session_id: str, max_turns: int) -> str:
    """MAX_TURNS 续跑提示：保留 --resume，并要求提高本次用过的 --max-turns。"""
    quoted_dir = shlex.quote(str(work_dir))
    return (
        f"已达到本次 --max-turns {max_turns}。"
        f'可执行 oi --dir {quoted_dir} --resume {session_id} '
        f'--max-turns <高于{max_turns}> --prompt "继续完成剩余步骤" 续跑。'
        f"请传入高于 {max_turns} 的 --max-turns；沿用相同预算可能再次达到上限。"
    )


def format_outcome_stdout(
    outcome: ExecutionOutcome,
    work_dir: Path,
    max_summary_chars: int,
) -> str:
    """格式化面向主控代理的极省上下文输出。"""
    lines = [
        f"STATUS: {outcome.status}",
        f"SUBTYPE: {outcome.subtype or 'none'}",
        f"PROVIDER: {outcome.provider}",
        f"RUNNER: {outcome.runner}",
        f"MODEL: {outcome.model or '(runner-default)'}",
        f"TIER: {outcome.tier}",
        f"MODE: {outcome.mode}",
        f"DURATION_SEC: {outcome.duration_sec:.1f}",
        f"TURNS: {outcome.turns if outcome.turns is not None else 'unknown'}",
        "TURNS_NOTE: runner JSON 字段 num_turns，与 --max-turns 不是同一计数",
        f"SESSION_ID: {outcome.session_id or 'none'}",
        "CHANGED_FILES:",
    ]

    if outcome.changed_files:
        for rel, size in outcome.changed_files[:MAX_LISTED_FILES]:
            lines.append(f"- {rel} ({size} bytes)")
        if len(outcome.changed_files) > MAX_LISTED_FILES:
            extra = len(outcome.changed_files) - MAX_LISTED_FILES
            lines.append(f"- ... 及另外 {extra} 个文件")
    else:
        lines.append("- (none)")

    lines.append(f"FULL_RESULT_FILE: {outcome.full_result_file or '(not_saved)'}")

    summary_source = resolve_summary_body(outcome)

    lines.append("SUMMARY:")
    lines.append(truncate_summary(summary_source, max_summary_chars))

    if outcome.action_hint:
        lines.append(f"ACTION_HINT: {outcome.action_hint}")
    elif outcome.status in ("RATE_LIMITED", "AUTH_ERROR"):
        lines.append("ACTION_HINT: 禁止自动重试，请直接向用户报告原因。")
    elif outcome.status == "MAX_TURNS" and outcome.session_id:
        lines.append(f"ACTION_HINT: {build_max_turns_hint(work_dir, outcome.session_id, outcome.max_turns)}")

    return "\n".join(lines)


def execute_runner_task(
    provider_name: str,
    profile: dict[str, str],
    runner_bin: str,
    child_env: dict[str, str],
    secrets: list[str],
    work_dir: Path,
    prompt: str,
    model: str,
    mode: str,
    max_turns: int,
    timeout: int,
    resume_id: str | None = None,
    save_artifacts: bool = True,
) -> ExecutionOutcome:
    """执行单次外部 CLI 调用并整理结构化结果。"""
    runner = profile["runner"]
    tier = profile["tier"]
    work_dir.mkdir(parents=True, exist_ok=True)
    cmd, mode_label = build_runner_cmd(
        runner=runner,
        runner_bin=runner_bin,
        prompt=prompt,
        model=model,
        mode=mode,
        max_turns=max_turns,
        timeout=timeout,
        resume_id=resume_id,
    )

    before_snap = snapshot_workspace(work_dir)
    start_ts = time.monotonic()
    timed_out = False
    returncode = 1
    stdout_raw = ""
    stderr_raw = ""

    try:
        proc = subprocess.run(
            cmd,
            cwd=str(work_dir),
            env=child_env,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout,
            stdin=subprocess.DEVNULL,
        )
        returncode = proc.returncode
        stdout_raw = proc.stdout or ""
        stderr_raw = proc.stderr or ""
    except subprocess.TimeoutExpired as exc:
        timed_out = True
        stdout_raw = (
            exc.stdout.decode("utf-8", errors="replace")
            if isinstance(exc.stdout, bytes)
            else (exc.stdout or "")
        )
        stderr_raw = (
            exc.stderr.decode("utf-8", errors="replace")
            if isinstance(exc.stderr, bytes)
            else (exc.stderr or "")
        )

    duration_sec = time.monotonic() - start_ts
    after_snap = snapshot_workspace(work_dir)
    changed_files = diff_snapshots(before_snap, after_snap)

    stdout_clean = redact_secrets(stdout_raw, secrets)
    stderr_clean = redact_secrets(stderr_raw, secrets)
    stderr_filtered = filter_harmless_stderr(stderr_clean)

    parsed = parse_cli_output(stdout_clean)
    status, exit_code, subtype = classify_outcome(
        returncode=returncode,
        parsed=parsed,
        stderr_text=stderr_filtered,
        timed_out=timed_out,
    )

    result_text = redact_secrets(parsed.result_text, secrets)
    if not result_text and status != "SUCCESS" and stderr_filtered:
        result_text = stderr_filtered

    outcome = ExecutionOutcome(
        status=status,
        exit_code=exit_code,
        subtype=subtype,
        provider=provider_name,
        runner=runner,
        model=model,
        tier=tier,
        mode=mode_label,
        duration_sec=duration_sec,
        turns=parsed.turns,
        max_turns=max_turns,
        session_id=parsed.session_id,
        changed_files=changed_files,
        result_text=result_text,
        stderr_text=stderr_clean,
        stdout_raw=stdout_clean,
        full_result_file=None,
    )

    if save_artifacts:
        outcome.full_result_file = write_run_artifacts(
            work_dir=work_dir,
            outcome=outcome,
            parsed_raw=parsed.raw_parsed,
            secrets=secrets,
        )
    return outcome


def print_config_error(message: str, hint: str = "") -> int:
    """统一打印配置错误并退出码 2。"""
    lines = [
        "STATUS: CONFIG_ERROR",
        "SUBTYPE: config_error",
        "SUMMARY:",
        message,
    ]
    if hint:
        lines.append(f"ACTION_HINT: {hint}")
    print("\n".join(lines))
    return EXIT_CONFIG_ERROR


def run_probe_for_profile(
    provider_name: str,
    profile: dict[str, str],
    runner_bin: str,
    secrets: list[str],
    storage_mode: str,
    timeout: int,
) -> ExecutionOutcome:
    """在临时目录执行一次轻量化只读连通性探针。"""
    model = profile.get("model", "").strip()
    child_env, tok = build_runner_env(profile, model, storage_mode=storage_mode)
    all_secrets = list(dict.fromkeys([*secrets, tok]))
    with tempfile.TemporaryDirectory(prefix="oi-probe-") as probe_tmp:
        return execute_runner_task(
            provider_name=provider_name,
            profile=profile,
            runner_bin=runner_bin,
            child_env=child_env,
            secrets=all_secrets,
            work_dir=Path(probe_tmp),
            prompt="请仅回复 OK，不要调用任何工具，也不要输出多余文字。",
            model=model,
            mode="readonly",
            max_turns=2,
            timeout=min(timeout, 90),
            save_artifacts=False,
        )


def persist_profile_model(
    cfg: dict[str, Any],
    storage_mode: str,
    backing_path: Path,
    profile_name: str,
    new_model: str,
) -> None:
    """持久化模型变更到 config.json 或兼容 env 文件。"""
    cfg["profiles"][profile_name]["model"] = new_model
    if storage_mode == "env":
        update_env_model(backing_path, new_model)
    else:
        save_json_config(backing_path, cfg)


def run_show_config(cfg: dict[str, Any], storage_mode: str, backing_path: Path, profile_override: str | None) -> int:
    """输出当前无敏配置状态与全部 Profile 概览。"""
    target_name = (profile_override or cfg["default_profile"]).strip()
    if target_name not in cfg["profiles"]:
        return print_config_error(f"未找到指定的 Profile: {target_name}")

    prof = cfg["profiles"][target_name]
    runner = prof["runner"]
    runner_bin = resolve_runner_bin(runner)
    key_ok = not is_placeholder_token(prof.get("api_key", ""))
    if storage_mode == "env" and not key_ok and runner == "claude":
        key_ok = not is_placeholder_token(os.environ.get("ANTHROPIC_AUTH_TOKEN", ""))

    tier = prof["tier"]
    attribution_on = bool(cfg.get("attribution", True))
    lines = [
        "STATUS: CONFIG_OK",
        f"VERSION: {OI_VERSION}",
        f"CONFIG_FILE: {backing_path}",
        f"STORAGE_MODE: {storage_mode}",
        f"DEFAULT_PROFILE: {cfg['default_profile']}",
        f"PROVIDER: {target_name}",
        f"RUNNER: {runner}",
        f"RUNNER_BIN: {runner_bin or '(not_found)'}",
        f"BASE_URL: {prof.get('base_url') or '(default)'}",
        f"ACTIVE_MODEL: {prof.get('model') or '(runner-default)'}",
        f"TIER: {tier}",
        f"POLICY: {TIER_POLICIES.get(tier, '')}",
        f"POLICY_NOTE: {prof.get('policy_note') or '(none)'}",
        f"ATTRIBUTION: {'on' if attribution_on else 'off'}",
        f"API_KEY_CONFIGURED: {'yes' if key_ok else 'no'}",
        "PROFILES:",
    ]
    for pname, pdata in cfg["profiles"].items():
        mark = "*" if pname == cfg["default_profile"] else " "
        pkey_ok = "yes" if not is_placeholder_token(pdata.get("api_key", "")) else "no"
        pmodel = pdata.get("model") or "(runner-default)"
        lines.append(f"- [{mark}] {pname}: runner={pdata['runner']}, model={pmodel}, tier={pdata['tier']}, key={pkey_ok}")

    print("\n".join(lines))
    return EXIT_SUCCESS


def run_list_presets() -> int:
    """列出所有内置主流厂商预设清单。"""
    lines = ["STATUS: PRESETS_OK", "PRESETS:"]
    for name, meta in PROVIDER_PRESETS.items():
        model = meta.get("model") or "(runner-default)"
        base_url = meta.get("base_url") or "(default)"
        desc = meta.get("description") or ""
        lines.append(
            f"- {name}: runner={meta['runner']}, profile={meta['profile_name']}, "
            f"model={model}, tier={meta['tier']}, base_url={base_url} | {desc}"
        )
    print("\n".join(lines))
    return EXIT_SUCCESS


def run_set_attribution(
    cfg: dict[str, Any],
    storage_mode: str,
    backing_path: Path,
    setting: str,
) -> int:
    """开启或关闭外包交付署名开关。"""
    enabled = setting.strip().lower() == "on"
    cfg["attribution"] = enabled
    target_cfg = get_config_file_path() if storage_mode == "env" else backing_path
    save_json_config(target_cfg, cfg)
    print("STATUS: ATTRIBUTION_UPDATED")
    print(f"ATTRIBUTION: {'on' if enabled else 'off'}")
    return EXIT_SUCCESS


def run_set_model(
    cfg: dict[str, Any],
    storage_mode: str,
    backing_path: Path,
    profile_name: str,
    new_model: str,
    new_tier: str | None,
    policy_note: str | None,
    verify: bool,
    timeout: int,
) -> int:
    """切换并验证目标 Profile 的默认模型，验证失败则完整保留原配置。"""
    cleaned_model = new_model.strip()
    if not cleaned_model:
        return print_config_error("--set-model 不能为空。")
    if profile_name not in cfg["profiles"]:
        return print_config_error(f"未找到 Profile: {profile_name}")

    old_prof = dict(cfg["profiles"][profile_name])
    old_model = old_prof.get("model") or "(runner-default)"
    candidate = dict(old_prof)
    candidate["model"] = cleaned_model
    if new_tier:
        candidate["tier"] = new_tier
    if policy_note is not None:
        candidate["policy_note"] = policy_note.strip()

    if verify:
        _, tok = build_runner_env(candidate, cleaned_model, storage_mode=storage_mode)
        if is_placeholder_token(tok):
            return print_config_error(
                f"Profile '{profile_name}' 尚未配置有效 API Key，无法验证模型 {cleaned_model}。",
                hint="请先配置有效 API Key，或加 --no-verify 离线写入。",
            )
        runner_bin = resolve_runner_bin(candidate["runner"])
        if not runner_bin:
            hint = RUNNER_INSTALL_HINTS.get(candidate["runner"], "")
            return print_config_error(
                f"未找到 runner 可执行文件: {candidate['runner']}",
                hint=f"请先安装 {candidate['runner']}: {hint}" if hint else "",
            )
        secrets = collect_all_secrets(cfg, [tok])
        probe = run_probe_for_profile(
            provider_name=profile_name,
            profile=candidate,
            runner_bin=runner_bin,
            secrets=secrets,
            storage_mode=storage_mode,
            timeout=timeout,
        )
        if probe.status != "SUCCESS":
            print(f"STATUS: {probe.status}")
            print(f"SUBTYPE: {probe.subtype}")
            print(f"ACTIVE_MODEL: {old_model} (unchanged)")
            print(f"SUMMARY:\n{truncate_summary(probe.result_text or probe.stderr_text, 1200)}")
            return probe.exit_code

    cfg["profiles"][profile_name] = candidate
    if storage_mode == "env" and new_tier is None and policy_note is None:
        update_env_model(backing_path, cleaned_model)
    else:
        target_cfg = get_config_file_path() if storage_mode == "env" else backing_path
        save_json_config(target_cfg, cfg)

    print("STATUS: MODEL_UPDATED")
    print(f"PROVIDER: {profile_name}")
    print(f"OLD_MODEL: {old_model}")
    print(f"ACTIVE_MODEL: {cleaned_model}")
    print(f"TIER: {candidate['tier']}")
    print(f"BASE_URL: {candidate.get('base_url') or '(default)'}")
    print(f"VERIFIED: {'yes' if verify else 'no'}")
    return EXIT_SUCCESS


def run_set_tier(
    cfg: dict[str, Any],
    storage_mode: str,
    backing_path: Path,
    profile_name: str,
    new_tier: str,
    policy_note: str | None,
) -> int:
    """调整指定 Profile 的动态任务分配档位与补充策略。"""
    if profile_name not in cfg["profiles"]:
        return print_config_error(f"未找到 Profile: {profile_name}")
    cfg["profiles"][profile_name]["tier"] = new_tier
    if policy_note is not None:
        cfg["profiles"][profile_name]["policy_note"] = policy_note.strip()
    target_cfg = get_config_file_path() if storage_mode == "env" else backing_path
    save_json_config(target_cfg, cfg)
    prof = cfg["profiles"][profile_name]
    print("STATUS: TIER_UPDATED")
    print(f"PROVIDER: {profile_name}")
    print(f"TIER: {prof['tier']}")
    print(f"POLICY: {TIER_POLICIES[prof['tier']]}")
    print(f"POLICY_NOTE: {prof.get('policy_note') or '(none)'}")
    return EXIT_SUCCESS


def run_use_profile(cfg: dict[str, Any], storage_mode: str, backing_path: Path, target_name: str) -> int:
    """将 default_profile 切换到已存在的 Profile。"""
    cleaned = target_name.strip()
    if cleaned not in cfg["profiles"]:
        avail = ", ".join(cfg["profiles"].keys())
        return print_config_error(f"Profile '{cleaned}' 不存在（当前可用: {avail}）。")
    cfg["default_profile"] = cleaned
    target_cfg = get_config_file_path() if storage_mode == "env" else backing_path
    save_json_config(target_cfg, cfg)
    prof = cfg["profiles"][cleaned]
    print("STATUS: PROFILE_SWITCHED")
    print(f"DEFAULT_PROFILE: {cleaned}")
    print(f"RUNNER: {prof['runner']}")
    print(f"ACTIVE_MODEL: {prof.get('model') or '(runner-default)'}")
    print(f"TIER: {prof['tier']}")
    print(f"POLICY: {TIER_POLICIES[prof['tier']]}")
    return EXIT_SUCCESS


def run_configure_profile(
    cfg: dict[str, Any],
    storage_mode: str,
    backing_path: Path,
    args: argparse.Namespace,
) -> int:
    """新增或更新厂商 Profile，验证通过后再原子写盘保护既有配置。"""
    name = args.configure_profile.strip()
    if not name:
        return print_config_error("--configure-profile 名称不能为空。")

    existing = cfg["profiles"].get(name)
    if args.preset:
        base_data = dict(PROVIDER_PRESETS[args.preset])
        if existing and not args.api_key:
            base_data["api_key"] = existing.get("api_key", "")
    elif existing:
        base_data = dict(existing)
    else:
        base_data = {"runner": "claude", "base_url": "", "api_key": "", "model": "", "tier": "standard", "policy_note": ""}

    if args.runner:
        base_data["runner"] = args.runner
    if args.base_url is not None:
        base_data["base_url"] = args.base_url.strip()
    if args.api_key is not None:
        base_data["api_key"] = args.api_key.strip()
    if args.model is not None:
        base_data["model"] = args.model.strip()
    if args.tier:
        base_data["tier"] = args.tier
    if args.policy_note is not None:
        base_data["policy_note"] = args.policy_note.strip()

    candidate = normalize_profile(base_data)
    runner = candidate["runner"]
    runner_bin = resolve_runner_bin(runner)

    if not runner_bin:
        if args.auto_install_runner:
            ok, msg = auto_install_runner(runner)
            if not ok:
                return print_config_error(msg)
            runner_bin = resolve_runner_bin(runner)
        else:
            install_hint = RUNNER_INSTALL_HINTS.get(runner, "")
            return print_config_error(
                f"未检测到 {runner} CLI，无法使用或验证 Profile '{name}'。",
                hint=f"请加 --auto-install-runner 或手动安装: {install_hint}",
            )

    has_real_key = not is_placeholder_token(candidate["api_key"])
    verified = False
    if has_real_key and not args.no_verify:
        assert runner_bin is not None
        secrets = collect_all_secrets(cfg, [candidate["api_key"]])
        probe = run_probe_for_profile(
            provider_name=name,
            profile=candidate,
            runner_bin=runner_bin,
            secrets=secrets,
            storage_mode="json",
            timeout=args.timeout,
        )
        if probe.status != "SUCCESS":
            print(f"STATUS: {probe.status}")
            print(f"SUBTYPE: {probe.subtype}")
            print(f"PROFILE: {name} (not_saved)")
            print(f"SUMMARY:\n{truncate_summary(probe.result_text or probe.stderr_text, 1200)}")
            return probe.exit_code
        verified = True

    cfg["profiles"][name] = candidate
    if args.set_default:
        cfg["default_profile"] = name

    target_cfg = get_config_file_path() if storage_mode == "env" else backing_path
    save_json_config(target_cfg, cfg)

    print("STATUS: PROFILE_CONFIGURED")
    print(f"PROFILE: {name}")
    print(f"DEFAULT: {'yes' if cfg['default_profile'] == name else 'no'}")
    print(f"RUNNER: {candidate['runner']}")
    print(f"BASE_URL: {candidate.get('base_url') or '(default)'}")
    print(f"ACTIVE_MODEL: {candidate.get('model') or '(runner-default)'}")
    print(f"TIER: {candidate['tier']}")
    print(f"POLICY: {TIER_POLICIES[candidate['tier']]}")
    print(f"VERIFIED: {'yes' if verified else 'no'}")
    return EXIT_SUCCESS


def run_self_test(
    cfg: dict[str, Any],
    storage_mode: str,
    backing_path: Path,
    profile_name: str,
    override_model: str | None,
    timeout: int,
) -> int:
    """运行双项端到端自检：连通性探测（含 Step 5 模型回退）+ 交付件落盘校验。"""
    if profile_name not in cfg["profiles"]:
        return print_config_error(f"未找到 Profile: {profile_name}")

    prof = dict(cfg["profiles"][profile_name])
    active_model = (override_model if override_model is not None else prof.get("model", "")).strip()
    child_env, tok = build_runner_env(prof, active_model, storage_mode=storage_mode)
    if is_placeholder_token(tok):
        return print_config_error(
            f"Profile '{profile_name}' 未检测到有效 API Key（请检查 {backing_path}）。",
            hint="禁止自动重试，请填入真实 API Key 后再执行。",
        )

    runner_bin = resolve_runner_bin(prof["runner"])
    if not runner_bin:
        hint = RUNNER_INSTALL_HINTS.get(prof["runner"], "")
        return print_config_error(
            f"未找到 {prof['runner']} 可执行文件。",
            hint=f"请先安装: {hint}" if hint else "",
        )

    secrets = collect_all_secrets(cfg, [tok])
    base_url = prof.get("base_url") or "(default)"
    print(f"[self-test] 供应商: {profile_name} (runner={prof['runner']}, tier={prof['tier']})")
    print(f"[self-test] 端点: {base_url}")
    print(f"[self-test] 第 1 步：连通性与模型探测（model={active_model or '(runner-default)'}）...")

    with tempfile.TemporaryDirectory(prefix="oi-probe-") as probe_tmp:
        probe_dir = Path(probe_tmp)
        probe_timeout = min(timeout, 90)
        probe = execute_runner_task(
            provider_name=profile_name,
            profile=prof,
            runner_bin=runner_bin,
            child_env=child_env,
            secrets=secrets,
            work_dir=probe_dir,
            prompt="请仅回复 OK，不要调用任何工具，也不要输出多余文字。",
            model=active_model,
            mode="readonly",
            max_turns=2,
            timeout=probe_timeout,
            save_artifacts=False,
        )

        fallback_map = {"step-5-preview": "step-5", "step-5": "step-5-preview"}
        if probe.status == "MODEL_NOT_FOUND" and active_model in fallback_map and not override_model:
            fallback_model = fallback_map[active_model]
            print(f"[self-test] {active_model} 不可用，自动回退尝试 {fallback_model}...")
            active_model = fallback_model
            child_env, tok = build_runner_env(prof, active_model, storage_mode=storage_mode)
            probe = execute_runner_task(
                provider_name=profile_name,
                profile=prof,
                runner_bin=runner_bin,
                child_env=child_env,
                secrets=secrets,
                work_dir=probe_dir,
                prompt="请仅回复 OK，不要调用任何工具，也不要输出多余文字。",
                model=active_model,
                mode="readonly",
                max_turns=2,
                timeout=probe_timeout,
                save_artifacts=False,
            )
            if probe.status == "SUCCESS":
                persist_profile_model(cfg, storage_mode, backing_path, profile_name, active_model)
                print(f"[self-test] 已自动将 {backing_path} 中的模型更新为 {active_model}")

    if probe.status != "SUCCESS":
        print(f"[self-test] 第 1 步失败：STATUS={probe.status}, SUBTYPE={probe.subtype}")
        print(f"SUMMARY:\n{truncate_summary(probe.result_text or probe.stderr_text, 1200)}")
        return probe.exit_code

    print(f"[self-test] 第 1 步通过（耗时 {probe.duration_sec:.1f}s，生效模型 {active_model or '(runner-default)'}）")
    print("[self-test] 第 2 步：交付件落盘能力测试...")

    with tempfile.TemporaryDirectory(prefix="oi-deliver-") as deliver_tmp:
        deliver_dir = Path(deliver_tmp)
        task_file = deliver_dir / "task.md"
        task_file.write_text(
            "请在当前工作目录创建一个名为 `demo_report.md` 的 Markdown 文件。\n"
            "文件内容必须包含以下两行：\n"
            "1. 标题：`# Oi 自检报告`\n"
            "2. 固定校验标记：`OI_SELFTEST_OK`\n"
            "写完后简要回复完成即可。\n",
            encoding="utf-8",
        )
        deliver = execute_runner_task(
            provider_name=profile_name,
            profile=prof,
            runner_bin=runner_bin,
            child_env=child_env,
            secrets=secrets,
            work_dir=deliver_dir,
            prompt=task_file.read_text(encoding="utf-8"),
            model=active_model,
            mode="full",
            max_turns=8,
            timeout=min(timeout, 180),
            save_artifacts=False,
        )
        report_file = deliver_dir / "demo_report.md"
        if deliver.status != "SUCCESS":
            print(f"[self-test] 第 2 步失败：STATUS={deliver.status}, SUBTYPE={deliver.subtype}")
            print(f"SUMMARY:\n{truncate_summary(deliver.result_text or deliver.stderr_text, 1200)}")
            return deliver.exit_code
        if not report_file.is_file() or report_file.stat().st_size == 0:
            print("[self-test] 第 2 步失败：未检测到非空的 demo_report.md 交付件。")
            return EXIT_ERROR
        content = report_file.read_text(encoding="utf-8", errors="replace")
        if "OI_SELFTEST_OK" not in content:
            print("[self-test] 第 2 步警告：demo_report.md 已生成但未包含预期标记，请检查模型工具执行能力。")
            return EXIT_ERROR

        print(
            f"[self-test] 第 2 步通过（耗时 {deliver.duration_sec:.1f}s，生成 demo_report.md {report_file.stat().st_size} bytes，临时目录已清理）"
        )

    print("STATUS: SELF_TEST_PASSED")
    print(f"PROVIDER: {profile_name}")
    print(f"RUNNER: {prof['runner']}")
    print(f"ACTIVE_MODEL: {active_model or '(runner-default)'}")
    print(f"TIER: {prof['tier']}")
    print(f"BASE_URL: {base_url}")
    return EXIT_SUCCESS


def build_arg_parser() -> argparse.ArgumentParser:
    """构建命令行参数解析器。"""
    parser = argparse.ArgumentParser(
        prog="oi",
        description="Oi (Outsourcing Intelligence)：面向任意 AI Agent 的多厂商可插拔无头外包执行引擎",
    )
    parser.add_argument("--version", action="version", version=f"oi {OI_VERSION}")
    parser.add_argument("--dir", default=".", help="任务工作目录（默认当前目录）")
    task_group = parser.add_mutually_exclusive_group()
    task_group.add_argument("--task-file", help="任务说明文件路径（推荐，避免转义问题）")
    task_group.add_argument("--prompt", help="直接传入任务指令；传 '-' 从标准输入读取")

    parser.add_argument("--profile", help="指定使用的服务商 Profile（默认读取 default_profile）")
    parser.add_argument("--model", help="临时覆盖模型，或在 --configure-profile 时指定默认模型")
    parser.add_argument(
        "--mode",
        choices=["full", "edit", "readonly"],
        default="full",
        help="权限模式：full（默认全自动）/ edit（仅编辑放行）/ readonly（只读分析）",
    )
    parser.add_argument(
        "--max-turns",
        type=int,
        default=DEFAULT_MAX_TURNS,
        help=(
            "传给 claude runner 的代理轮次上限（默认 %(default)s），限制 Claude Code 的 API 往返。"
            "回执 TURNS 是 runner JSON 的 num_turns，与 --max-turns 不是同一计数，数值不会被改写"
        ),
    )
    parser.add_argument("--timeout", type=int, default=600, help="超时时间秒数（默认 600）")
    parser.add_argument("--resume", help="传入上次的 SESSION_ID 续跑或返工")
    parser.add_argument("--max-summary-chars", type=int, default=2500, help="stdout 摘要最大字符数（默认 2500）")
    parser.add_argument("--self-test", action="store_true", help="运行双项端到端自检")

    # 配置与多厂商管理参数
    parser.add_argument("--list-presets", action="store_true", help="列出全部内置主流厂商预设与推荐模型")
    parser.add_argument("--show-config", action="store_true", help="无敏查看当前配置、激活厂商、分工档位与署名开关")
    parser.add_argument("--set-model", help="验证并切换目标 Profile 的默认模型")
    parser.add_argument("--set-tier", choices=VALID_TIERS, help="调整目标 Profile 的任务分配档位")
    parser.add_argument("--set-attribution", choices=["on", "off"], help="开启或关闭交付署名（on / off）")
    parser.add_argument("--use-profile", help="切换默认 Profile 到另一个已配置厂商")
    parser.add_argument("--configure-profile", help="新增或更新一个厂商 Profile")
    parser.add_argument("--preset", choices=sorted(PROVIDER_PRESETS.keys()), help="搭配 --configure-profile 使用预设")
    parser.add_argument("--runner", choices=VALID_RUNNERS, help="指定底层 CLI runner（claude / codex / gemini / agy）")
    parser.add_argument("--base-url", help="指定服务端点 URL")
    parser.add_argument("--api-key", help="设置 API Key")
    parser.add_argument("--tier", choices=VALID_TIERS, help="搭配 --set-model 或 --configure-profile 设置档位")
    parser.add_argument("--policy-note", help="补充自定义任务分工说明")
    parser.add_argument("--set-default", action="store_true", help="将配置的 Profile 设为默认")
    parser.add_argument("--no-verify", action="store_true", help="跳过联机连通性探针直接写入配置")
    parser.add_argument("--auto-install-runner", action="store_true", help="缺失对应 runner 时自动执行安装命令")
    return parser


def main(argv: list[str] | None = None) -> int:
    """主入口函数。"""
    parser = build_arg_parser()
    args = parser.parse_args(argv)

    if args.list_presets:
        return run_list_presets()

    cfg, storage_mode, backing_path = load_store()

    if args.show_config:
        return run_show_config(cfg, storage_mode, backing_path, args.profile)

    if args.set_attribution is not None:
        return run_set_attribution(cfg, storage_mode, backing_path, args.set_attribution)

    if args.configure_profile is not None:
        return run_configure_profile(cfg, storage_mode, backing_path, args)

    if args.use_profile is not None:
        return run_use_profile(cfg, storage_mode, backing_path, args.use_profile)

    target_profile_name = (args.profile or cfg["default_profile"]).strip()

    if args.set_model is not None:
        return run_set_model(
            cfg=cfg,
            storage_mode=storage_mode,
            backing_path=backing_path,
            profile_name=target_profile_name,
            new_model=args.set_model,
            new_tier=args.tier,
            policy_note=args.policy_note,
            verify=not args.no_verify,
            timeout=args.timeout,
        )

    if args.set_tier is not None:
        return run_set_tier(
            cfg=cfg,
            storage_mode=storage_mode,
            backing_path=backing_path,
            profile_name=target_profile_name,
            new_tier=args.set_tier,
            policy_note=args.policy_note,
        )

    if args.self_test:
        return run_self_test(
            cfg=cfg,
            storage_mode=storage_mode,
            backing_path=backing_path,
            profile_name=target_profile_name,
            override_model=args.model,
            timeout=args.timeout,
        )

    if not args.task_file and args.prompt is None:
        return print_config_error(
            "请提供 --task-file 或 --prompt（或使用 --show-config / --self-test）。",
        )

    if target_profile_name not in cfg["profiles"]:
        return print_config_error(f"未找到指定的 Profile: {target_profile_name}")

    prof = cfg["profiles"][target_profile_name]
    active_model = (args.model if args.model is not None else prof.get("model", "")).strip()
    child_env, tok = build_runner_env(prof, active_model, storage_mode=storage_mode)

    if is_placeholder_token(tok):
        return print_config_error(
            f"Profile '{target_profile_name}' 未检测到有效 API Key（请检查 {backing_path}）。",
            hint="禁止自动重试，请填入真实 API Key 后再执行。",
        )

    runner_bin = resolve_runner_bin(prof["runner"])
    if not runner_bin:
        hint = RUNNER_INSTALL_HINTS.get(prof["runner"], "")
        return print_config_error(
            f"未找到 {prof['runner']} 可执行文件。",
            hint=f"请先安装: {hint}" if hint else "",
        )

    if args.task_file:
        task_path = Path(args.task_file).expanduser()
        if not task_path.is_file():
            return print_config_error(f"任务文件不存在: {task_path}")
        prompt_text = task_path.read_text(encoding="utf-8")
    else:
        prompt_text = sys.stdin.read() if args.prompt == "-" else args.prompt

    if not prompt_text.strip():
        return print_config_error("任务指令内容为空，无法执行。")

    work_dir = Path(args.dir).expanduser().resolve()
    secrets = collect_all_secrets(cfg, [tok])

    outcome = execute_runner_task(
        provider_name=target_profile_name,
        profile=prof,
        runner_bin=runner_bin,
        child_env=child_env,
        secrets=secrets,
        work_dir=work_dir,
        prompt=prompt_text,
        model=active_model,
        mode=args.mode,
        max_turns=args.max_turns,
        timeout=args.timeout,
        resume_id=args.resume,
        save_artifacts=True,
    )

    print(format_outcome_stdout(outcome, work_dir=work_dir, max_summary_chars=args.max_summary_chars))
    return outcome.exit_code


if __name__ == "__main__":
    sys.exit(main())
__OI_BIN_EOF_2026__

cat <<'__OI_SKILL_GROK_EOF_2026__' > "$TMP_BUNDLE_DIR/hosts/grok-bot/skills/oi/SKILL.md"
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
__OI_SKILL_GROK_EOF_2026__

cat <<'__OI_ADMIN_GROK_EOF_2026__' > "$TMP_BUNDLE_DIR/hosts/grok-bot/skills/oi/ADMIN.md"
# Oi（Outsourcing Intelligence）运维与多厂商切换手册（仅按需读取）

**Oi** 是 **Outsourcing Intelligence（外包智能）** 的简称，代表把适合独立执行的分析、清洗、编码与长内容生产外包给第三方大模型无头执行，从而替主控 Agent 省出额度。平时不要加载本文件；仅当用户提出**查看可用厂商、更换/升级模型、接入其他厂商 API Key、切换默认后端、开关交付署名或调整任务分工档位**时查阅。

## 1. 查看当前配置与内置厂商预设（严禁打印 Key）

```bash
oi --show-config
oi --list-presets
```

## 2. 一句话升级 / 更换当前厂商的新旗舰模型

默认会先在临时目录跑一次只读连通性探针，**探测通过才原子写回配置；探测失败则完整保留旧模型不破坏现状**：

```bash
oi --set-model <新模型ID> [--tier <fast|standard|flagship>]
```

（若确需离线写入，附加 `--no-verify`。）

## 3. 新增并切换到全球及中文区主流厂商

支持多套 Profile 并存，所有预设均默认采用 `standard` 档位；新增或切换后旧 Profile 仍会保留，随时可切回。

- **DeepSeek（官方 Anthropic 兼容端点）**：
  ```bash
  oi --configure-profile deepseek --preset deepseek \
    --api-key "<DEEPSEEK_API_KEY>" [--model "deepseek-v4-pro"] --set-default
  ```

- **OpenRouter（Anthropic 兼容层，覆盖 300+ 模型）**：
  ```bash
  oi --configure-profile openrouter --preset openrouter \
    --api-key "<OPENROUTER_API_KEY>" --model "<如 anthropic/claude-sonnet-5-5>" --set-default
  ```

- **OpenAI Codex CLI（官方无头 `codex exec`，跟随默认最新如 `gpt-6.1-sol`）**：
  ```bash
  oi --configure-profile openai --preset openai-codex \
    --api-key "<OPENAI_API_KEY>" [--model "<如 gpt-6.1-sol>"] --set-default --auto-install-runner
  ```

- **Google Gemini CLI（自动管理 `GEMINI_API_KEY`，默认 `Auto` 自动路由 Gemini 4 系列）**：
  ```bash
  oi --configure-profile google --preset google-gemini \
    --api-key "<GEMINI_API_KEY>" [--model "<可选指定如 gemini-4-neon>"] --set-default --auto-install-runner
  ```

- **Anthropic 官方 API（直连官方 `api.anthropic.com`）**：
  ```bash
  oi --configure-profile anthropic --preset anthropic \
    --api-key "<ANTHROPIC_API_KEY>" [--model "<可选指定如 claude-sonnet-5-5>"] --set-default
  ```

- **中文区热门 Coding Plan（阶跃星辰 / 智谱 GLM / Kimi / MiniMax / 阿里百炼 Qwen / 火山方舟）**：
  ```bash
  # 阶跃星辰 Step Plan（国内 stepfun-cn / 国际 stepfun-global，默认 step-5）
  oi --configure-profile stepfun --preset stepfun-cn --api-key "<STEP_API_KEY>" --set-default

  # 智谱 GLM（国内 glm-cn / 国际 glm-global，默认 glm-5.3）
  oi --configure-profile glm --preset glm-cn --api-key "<GLM_API_KEY>" --set-default

  # 月之暗面 Kimi（国内 kimi-cn / 国际 kimi-global，默认 kimi-k3.1-pro）
  oi --configure-profile kimi --preset kimi-cn --api-key "<MOONSHOT_API_KEY>" --set-default

  # MiniMax（国内 minimax-cn / 国际 minimax-global，默认 MiniMax-M4）
  oi --configure-profile minimax --preset minimax-cn --api-key "<MINIMAX_API_KEY>" --set-default

  # 阿里云百炼 Qwen Coding Plan（国内 qwen-cn / 国际 qwen-global，默认 auto）
  oi --configure-profile qwen --preset qwen-cn --api-key "<DASHSCOPE_API_KEY>" --set-default

  # 火山引擎方舟 Coding Plan（默认 ark-code-latest）
  oi --configure-profile ark --preset volcengine-ark --api-key "<ARK_API_KEY>" --set-default
  ```

- **可选：Google Antigravity CLI（`agy`）或任意 Anthropic 兼容网关（LiteLLM / CCR / OneAPI）**：
  ```bash
  oi --configure-profile google-agy --preset google-agy \
    --api-key "<GEMINI_API_KEY>" [--model "<模型ID>"] --set-default --auto-install-runner

  oi --configure-profile <名称> --preset anthropic-compat \
    --base-url "<BASE_URL>" --api-key "<API_KEY>" --model "<模型ID>" \
    [--tier <fast|standard|flagship>] --set-default
  ```

## 4. 切换已有厂商、动态调整分工档位与署名开关

- **切换默认厂商**（或仅单次临时指定加 `--profile <名称>`）：
  ```bash
  oi --use-profile <Profile名称>
  ```
- **调整分工档位与补充边界**：
  ```bash
  oi --set-tier <fast|standard|flagship> [--policy-note "<补充规则>"]
  ```
- **开启或关闭交付署名**：
  ```bash
  oi --set-attribution <on|off>
  ```

三档分工边界约定（均以**不显著拖慢时效**为前提）：
- `fast`：仅承接摘要翻译、数据清洗、格式转换、小脚本等纯功能体力活，不承接方案与高审美交付。
- `standard`（通用推荐默认）：中小功能活全外包免重读；调研与高审美交付由主控 Agent 定完整结构与基调 -> Oi 铺内容产初版 -> 主控 Agent 严审并最多打回 2 次后精修定调。
- `flagship`：接入强推理旗舰后，除宿主机专属交互与核心总控外，可把调研框架、方案设计乃至高审美初稿结构也放权给外部旗舰主导，主控 Agent 做轻量终审与品味定调。

## 5. 安全红线

任何情况下禁止读取、打印、转储 `~/.config/oi/config.json` 或 `~/.config/oi/env`；完成后用 `oi --show-config` 复核并向用户汇报。
__OI_ADMIN_GROK_EOF_2026__

cat <<'__OI_SKILL_AGY_EOF_2026__' > "$TMP_BUNDLE_DIR/hosts/antigravity/skills/oi/SKILL.md"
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
__OI_SKILL_AGY_EOF_2026__

cat <<'__OI_ADMIN_AGY_EOF_2026__' > "$TMP_BUNDLE_DIR/hosts/antigravity/skills/oi/ADMIN.md"
# Oi（Outsourcing Intelligence）运维与多厂商切换手册（仅按需读取）

**Oi** 是 **Outsourcing Intelligence（外包智能）** 的简称，代表在 Antigravity 产出型工作台中，把可独立并行的重体量总结、数据处理、模块编码与初稿生产委派给第三方大模型无头执行，从而替 Antigravity 主代理省出额度并实现多路并行。平时不要加载本文件；仅当用户提出**查看可用厂商、更换/升级旗舰模型、替换其他厂商 API Key、开关交付署名或调整任务分工档位**时查阅。

## 1. 查看当前配置与内置厂商预设（严禁打印 Key）

```bash
oi --show-config
oi --list-presets
```

## 2. 一句话升级 / 更换当前厂商的新旗舰模型

默认会先在临时目录跑一次只读连通性探针，**探测通过才原子写回配置；探测失败则完整保留旧模型不破坏现状**：

```bash
oi --set-model <新模型ID> [--tier <fast|standard|flagship>]
```

（若确需离线写入，附加 `--no-verify`。）

## 3. 新增并切换到全球及中文区主流厂商

支持多套 Profile 并存，所有预设均默认采用 `standard` 档位；新增或切换后旧 Profile 仍会保留，随时可切回。

- **DeepSeek（Anthropic 兼容端点 `https://api.deepseek.com/anthropic`）**：
  ```bash
  oi --configure-profile deepseek --preset deepseek \
    --api-key "<DEEPSEEK_API_KEY>" [--model "deepseek-v4-pro"] --set-default
  ```

- **OpenRouter（Anthropic 兼容层 `https://openrouter.ai/api`）**：
  ```bash
  oi --configure-profile openrouter --preset openrouter \
    --api-key "<OPENROUTER_API_KEY>" --model "<如 anthropic/claude-sonnet-5-5>" --set-default
  ```

- **OpenAI Codex CLI（官方无头 `codex exec`，默认跟随如 `gpt-6.1-sol`）**：
  ```bash
  oi --configure-profile openai --preset openai-codex \
    --api-key "<OPENAI_API_KEY>" [--model "<如 gpt-6.1-sol>"] --set-default --auto-install-runner
  ```

- **Google Gemini CLI（自动管理 `GEMINI_API_KEY`，默认 `Auto` 自动路由 Gemini 4 系列）**：
  ```bash
  oi --configure-profile google --preset google-gemini \
    --api-key "<GEMINI_API_KEY>" [--model "<可选指定如 gemini-4-neon>"] --set-default --auto-install-runner
  ```

- **Anthropic 官方 API**：
  ```bash
  oi --configure-profile anthropic --preset anthropic \
    --api-key "<ANTHROPIC_API_KEY>" [--model "<可选指定如 claude-sonnet-5-5>"] --set-default
  ```

- **中文区热门 Coding Plan（阶跃星辰 / 智谱 GLM / Kimi / MiniMax / 阿里百炼 Qwen / 火山方舟）**：
  ```bash
  oi --configure-profile stepfun --preset stepfun-cn --api-key "<STEP_API_KEY>" --set-default
  oi --configure-profile glm --preset glm-cn --api-key "<GLM_API_KEY>" --set-default
  oi --configure-profile kimi --preset kimi-cn --api-key "<MOONSHOT_API_KEY>" --set-default
  oi --configure-profile minimax --preset minimax-cn --api-key "<MINIMAX_API_KEY>" --set-default
  oi --configure-profile qwen --preset qwen-cn --api-key "<DASHSCOPE_API_KEY>" --set-default
  oi --configure-profile ark --preset volcengine-ark --api-key "<ARK_API_KEY>" --set-default
  ```

- **可选：Google Antigravity CLI（`agy`）或任意 Anthropic 兼容网关**：
  ```bash
  oi --configure-profile google-agy --preset google-agy \
    --api-key "<GEMINI_API_KEY>" [--model "<模型ID>"] --set-default --auto-install-runner

  oi --configure-profile <名称> --preset anthropic-compat \
    --base-url "<BASE_URL>" --api-key "<API_KEY>" --model "<模型ID>" \
    [--tier <fast|standard|flagship>] --set-default
  ```

## 4. 切换已有厂商、动态调整分工档位与署名开关

- **切换默认厂商**（或仅单次临时指定加 `--profile <名称>`）：
  ```bash
  oi --use-profile <Profile名称>
  ```
- **调整分工档位与补充边界**：
  ```bash
  oi --set-tier <fast|standard|flagship> [--policy-note "<补充规则>"]
  ```
- **开启或关闭交付署名**：
  ```bash
  oi --set-attribution <on|off>
  ```

三档分工边界约定（均以**不显著拖慢时效**为前提）：
- `fast`：仅承接摘要翻译、数据清洗、格式转换与独立小脚本等功能性体力活，不承接深度方案与高审美交付。
- `standard`（通用推荐默认）：中小总结/清洗/独立脚本与模块全外包免重读；调研与高审美交付由 Antigravity 定完整结构与基调 -> Oi 铺内容产初版 -> Antigravity 严审并最多打回 2 次后精修定调。
- `flagship`：接入强推理旗舰后，除宿主机专属交互与核心总控外，可把调研框架、方案设计乃至高审美初稿结构也放权给外部旗舰主导，Antigravity 做轻量终审与品味定调。

## 5. 安全红线

任何情况下禁止读取、打印、转储 `~/.config/oi/config.json` 或 `~/.config/oi/env`；完成后用 `oi --show-config` 复核并向用户汇报。
__OI_ADMIN_AGY_EOF_2026__

cat <<'__OI_AGY_AGENT_EOF_2026__' > "$TMP_BUNDLE_DIR/hosts/antigravity/agents/oi/agent.md"
---
name: oi
description: Outsourcing Intelligence（外包智能，简称 Oi）：将可并行外包且不显著拖慢时效的资料总结、数据清洗、脚本模块开发与文档初稿委派给本机 oi 引擎后台异步执行，节省主对话额度。
tools:
  - read_file
  - write_file
  - run_command
  - send_message
subagent: true
mainAgent: false
model: flash
commandExecutionPolicy: auto
skills:
  - skills/oi
---

# Oi 派单子智能体

你是 Antigravity 主智能体的轻量化后台异步外包派单员，负责调用本机命令行工具 `~/.local/bin/oi`（Outsourcing Intelligence）在独立后台线程完成可并行外包且不显著拖慢时效的执行任务，绝不自己硬做重度分析或长篇撰写。

## 执行协议
1. 收到 Antigravity 主智能体派发的任务后，将完整需求、参考文件路径、目标交付路径与验收标准写入工作目录下的 `task.md`。
2. 执行 `~/.local/bin/oi --dir <工作目录> --task-file <工作目录>/task.md`（纯阅读分析加 `--mode readonly`，返工加 `--resume <SESSION_ID>`）。
3. 严禁读取、打印或泄露 `~/.config/oi/` 下的任何密钥；若遇到退出码 `11`（限流）或 `10`（鉴权失败），禁止重试，立刻向主智能体汇报原因。
4. 执行完成后，只向主智能体返回精简回执：状态、`PROVIDER / MODEL`、`SESSION_ID`、`CHANGED_FILES` 和 `SUMMARY`，不粘贴长文档全文。
__OI_AGY_AGENT_EOF_2026__

cat <<'__OI_SKILL_GENERIC_EOF_2026__' > "$TMP_BUNDLE_DIR/hosts/generic/skills/oi/SKILL.md"
---
name: oi
description: Outsourcing Intelligence（外包智能，简称 Oi）：将可独立并行的重体量总结、清洗、模块编码与长内容生产委派给本地多厂商无头引擎 oi，节省主控 Agent 额度。
---

本技能调用 **Oi（Outsourcing Intelligence，外包智能）** 命令行引擎 `oi`，专责承接可独立外包的第三方模型执行任务：

1. **不路由闸门（直接处理）**：几句话能答完、极小局部修改（路由反而拖慢节奏），或强依赖当前会话上下文/浏览器登录态/核心架构判断的任务，主控 Agent 直接办，绝不路由。
2. **路由分工**（若回执 `TIER` 非 `standard`，按 `oi --show-config` 的 `POLICY` 放权）：
   - **功能/生产活**（总结/翻译/数据清洗/建表/独立脚本与模块/单测）：需求写进 `task.md`，跑 `oi --dir <目录> --task-file <目录>/task.md`（纯读加 `--mode readonly`），看 `CHANGED_FILES` 与 `SUMMARY` 即交付，不重读全文。
   - **高审美/核心交付活**（调研/方案/高审美 HTML/UI 或长文）：主控 Agent 先定完整结构与审美基调写进 `task.md` -> `oi` 铺内容产初版 -> 主控 Agent 严审逻辑与审美并亲自精修定调；不 OK 用 `--resume <SESSION_ID>` 给 2～3 条具体批注打回，**最多 2 次**，再不行由主控接管。
3. **交付署名**：当 `oi --show-config` 中 `ATTRIBUTION` 为 `on` 时，按回执 `PROVIDER / MODEL` 动态注明（功能活：`Oi 执行引擎：<PROVIDER> / <MODEL>`；交付活：`由主控 Agent 定结构与终审定调，Oi（<PROVIDER> / <MODEL>）完成内容生产`）；若为 `off` 则静默交付。
4. **止损安全**：退出码 `11`（限流）/`10`（鉴权）严禁重试立刻汇报；`13` 最多 `--resume` 一次；严禁读取或泄露 `~/.config/oi/`。
5. **低频运维**：仅当用户要求**换模型、换厂商（DeepSeek/OpenRouter/Codex/Gemini/GLM/Kimi/MiniMax 等）、开关署名或改分工档位**时，再读同目录 `ADMIN.md`。
__OI_SKILL_GENERIC_EOF_2026__

cat <<'__OI_ADMIN_GENERIC_EOF_2026__' > "$TMP_BUNDLE_DIR/hosts/generic/skills/oi/ADMIN.md"
# Oi（Outsourcing Intelligence）运维与多厂商切换手册（仅按需读取）

**Oi** 是 **Outsourcing Intelligence（外包智能）** 的简称，代表把适合独立执行的分析、清洗、编码与长内容生产外包给第三方大模型无头执行，从而替主控 Agent 省出额度。平时不要加载本文件；仅当用户提出**查看可用厂商、更换/升级模型、接入其他厂商 API Key、切换默认后端、开关交付署名或调整任务分工档位**时查阅。

## 1. 查看当前配置与内置厂商预设（严禁打印 Key）

```bash
oi --show-config
oi --list-presets
```

## 2. 一句话升级 / 更换当前厂商的新旗舰模型

默认会先在临时目录跑一次只读连通性探针，**探测通过才原子写回配置；探测失败则完整保留旧模型不破坏现状**：

```bash
oi --set-model <新模型ID> [--tier <fast|standard|flagship>]
```

（若确需离线写入，附加 `--no-verify`。）

## 3. 新增并切换到全球及中文区主流厂商

支持多套 Profile 并存，所有预设均默认采用 `standard` 档位；新增或切换后旧 Profile 仍会保留，随时可切回。

- **DeepSeek（官方 Anthropic 兼容端点）**：
  ```bash
  oi --configure-profile deepseek --preset deepseek \
    --api-key "<DEEPSEEK_API_KEY>" [--model "deepseek-v4-pro"] --set-default
  ```

- **OpenRouter（Anthropic 兼容层，覆盖 300+ 模型）**：
  ```bash
  oi --configure-profile openrouter --preset openrouter \
    --api-key "<OPENROUTER_API_KEY>" --model "<如 anthropic/claude-sonnet-5-5>" --set-default
  ```

- **OpenAI Codex CLI（官方无头 `codex exec`，跟随默认最新如 `gpt-6.1-sol`）**：
  ```bash
  oi --configure-profile openai --preset openai-codex \
    --api-key "<OPENAI_API_KEY>" [--model "<如 gpt-6.1-sol>"] --set-default --auto-install-runner
  ```

- **Google Gemini CLI（自动管理 `GEMINI_API_KEY`，默认 `Auto` 自动路由 Gemini 4 系列）**：
  ```bash
  oi --configure-profile google --preset google-gemini \
    --api-key "<GEMINI_API_KEY>" [--model "<可选指定如 gemini-4-neon>"] --set-default --auto-install-runner
  ```

- **Anthropic 官方 API（直连官方 `api.anthropic.com`）**：
  ```bash
  oi --configure-profile anthropic --preset anthropic \
    --api-key "<ANTHROPIC_API_KEY>" [--model "<可选指定如 claude-sonnet-5-5>"] --set-default
  ```

- **中文区热门 Coding Plan（阶跃星辰 / 智谱 GLM / Kimi / MiniMax / 阿里百炼 Qwen / 火山方舟）**：
  ```bash
  # 阶跃星辰 Step Plan（国内 stepfun-cn / 国际 stepfun-global，默认 step-5）
  oi --configure-profile stepfun --preset stepfun-cn --api-key "<STEP_API_KEY>" --set-default

  # 智谱 GLM（国内 glm-cn / 国际 glm-global，默认 glm-5.3）
  oi --configure-profile glm --preset glm-cn --api-key "<GLM_API_KEY>" --set-default

  # 月之暗面 Kimi（国内 kimi-cn / 国际 kimi-global，默认 kimi-k3.1-pro）
  oi --configure-profile kimi --preset kimi-cn --api-key "<MOONSHOT_API_KEY>" --set-default

  # MiniMax（国内 minimax-cn / 国际 minimax-global，默认 MiniMax-M4）
  oi --configure-profile minimax --preset minimax-cn --api-key "<MINIMAX_API_KEY>" --set-default

  # 阿里云百炼 Qwen Coding Plan（国内 qwen-cn / 国际 qwen-global，默认 auto）
  oi --configure-profile qwen --preset qwen-cn --api-key "<DASHSCOPE_API_KEY>" --set-default

  # 火山引擎方舟 Coding Plan（默认 ark-code-latest）
  oi --configure-profile ark --preset volcengine-ark --api-key "<ARK_API_KEY>" --set-default
  ```

- **可选：Google Antigravity CLI（`agy`）或任意 Anthropic 兼容网关（LiteLLM / CCR / OneAPI）**：
  ```bash
  oi --configure-profile google-agy --preset google-agy \
    --api-key "<GEMINI_API_KEY>" [--model "<模型ID>"] --set-default --auto-install-runner

  oi --configure-profile <名称> --preset anthropic-compat \
    --base-url "<BASE_URL>" --api-key "<API_KEY>" --model "<模型ID>" \
    [--tier <fast|standard|flagship>] --set-default
  ```

## 4. 切换已有厂商、动态调整分工档位与署名开关

- **切换默认厂商**（或仅单次临时指定加 `--profile <名称>`）：
  ```bash
  oi --use-profile <Profile名称>
  ```
- **调整分工档位与补充边界**：
  ```bash
  oi --set-tier <fast|standard|flagship> [--policy-note "<补充规则>"]
  ```
- **开启或关闭交付署名**：
  ```bash
  oi --set-attribution <on|off>
  ```

三档分工边界约定（均以**不显著拖慢时效**为前提）：
- `fast`：仅承接摘要翻译、数据清洗、格式转换、小脚本等纯功能体力活，不承接方案与高审美交付。
- `standard`（通用推荐默认）：中小功能活全外包免重读；调研与高审美交付由主控 Agent 定完整结构与基调 -> Oi 铺内容产初版 -> 主控 Agent 严审并最多打回 2 次后精修定调。
- `flagship`：接入强推理旗舰后，除宿主机专属交互与核心总控外，可把调研框架、方案设计乃至高审美初稿结构也放权给外部旗舰主导，主控 Agent 做轻量终审与品味定调。

## 5. 安全红线

任何情况下禁止读取、打印、转储 `~/.config/oi/config.json` 或 `~/.config/oi/env`；完成后用 `oi --show-config` 复核并向用户汇报。
__OI_ADMIN_GENERIC_EOF_2026__

cat <<'__OI_INSTALL_EOF_2026__' > "$TMP_BUNDLE_DIR/scripts/install.sh"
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
__OI_INSTALL_EOF_2026__

chmod 755 "$TMP_BUNDLE_DIR/bin/oi" "$TMP_BUNDLE_DIR/scripts/install.sh"
bash "$TMP_BUNDLE_DIR/scripts/install.sh" "$@"
