#!/usr/bin/env python3
"""Oi (Outsourcing Intelligence) 全量单元测试与隔离沙箱端到端验收。"""

from __future__ import annotations

import importlib.machinery
import importlib.util
import json
import os
import stat
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

REPO_ROOT = Path(__file__).resolve().parent.parent
OI_BIN_PATH = REPO_ROOT / "bin" / "oi"
BUNDLE_PATH = REPO_ROOT / "dist" / "deploy-oi.sh"


def load_oi_module():
    """加载无扩展名的 bin/oi 模块以进行函数级单元测试。"""
    loader = importlib.machinery.SourceFileLoader("oi_mod", str(OI_BIN_PATH))
    spec = importlib.util.spec_from_loader("oi_mod", loader)
    assert spec is not None
    mod = importlib.util.module_from_spec(spec)
    sys.modules["oi_mod"] = mod
    loader.exec_module(mod)
    return mod


MOCK_CLAUDE_SCRIPT = r"""#!/usr/bin/env python3
import json
import os
import sys
import time
from pathlib import Path

args = sys.argv[1:]
if "--version" in args:
    print("claude-code 2.9.0-mock")
    sys.exit(0)

def get_opt(flag, default=""):
    if flag in args:
        idx = args.index(flag)
        if idx + 1 < len(args):
            return args[idx + 1]
    return default

prompt = get_opt("-p")
model = get_opt("--model")
resume_id = get_opt("--resume")
allowed = get_opt("--allowedTools")

env_dump_path = os.environ.get("MOCK_ENV_DUMP")
if env_dump_path:
    Path(env_dump_path).write_text(
        json.dumps({
            "has_legacy_api_key": "ANTHROPIC_API_KEY" in os.environ,
            "anthropic_api_key": os.environ.get("ANTHROPIC_API_KEY", ""),
            "has_base_url": "ANTHROPIC_BASE_URL" in os.environ,
            "auth_token": os.environ.get("ANTHROPIC_AUTH_TOKEN", ""),
            "base_url": os.environ.get("ANTHROPIC_BASE_URL", ""),
            "anthropic_model": os.environ.get("ANTHROPIC_MODEL", ""),
            "default_sonnet_model": os.environ.get("ANTHROPIC_DEFAULT_SONNET_MODEL", ""),
            "default_opus_model": os.environ.get("ANTHROPIC_DEFAULT_OPUS_MODEL", ""),
            "default_haiku_model": os.environ.get("ANTHROPIC_DEFAULT_HAIKU_MODEL", ""),
            "subagent_model": os.environ.get("CLAUDE_CODE_SUBAGENT_MODEL", ""),
            "model": model,
            "resume": resume_id,
            "allowed_tools": allowed,
            "args": args,
        }),
        encoding="utf-8",
    )

scenario = os.environ.get("MOCK_SCENARIO", "ok")

if scenario == "normal_files":
    Path("report.md").write_text("# 最终报告\n交付完成\n", encoding="utf-8")
    Path("existing.txt").write_text("updated content\n", encoding="utf-8")
    git_dir = Path(".git")
    git_dir.mkdir(exist_ok=True)
    (git_dir / "config").write_text("ignored git change\n", encoding="utf-8")
    print(json.dumps({
        "type": "result",
        "subtype": "success",
        "is_error": False,
        "num_turns": 3,
        "session_id": "sess-normal-001",
        "result": "已完成报告生成，见 report.md。",
    }))
    sys.exit(0)

if scenario == "json_array":
    print(json.dumps([
        {"type": "system", "subtype": "init", "session_id": "arr-sess-1"},
        {"type": "assistant", "message": "working"},
        {"type": "result", "subtype": "success", "is_error": False, "num_turns": 4, "result": "数组格式解析成功"},
    ]))
    sys.exit(0)

if scenario == "long_output":
    long_text = "A" * 1000 + "B" * 1000
    print(json.dumps({
        "type": "result",
        "subtype": "success",
        "is_error": False,
        "num_turns": 2,
        "session_id": "sess-long",
        "result": long_text,
    }))
    sys.exit(0)

if scenario == "max_turns":
    print(json.dumps({
        "type": "result",
        "subtype": "error_max_turns",
        "is_error": True,
        "num_turns": 5,
        "session_id": "sess-max-99",
        "result": "Reached max turns before finishing.",
    }))
    sys.exit(1)

if scenario == "rate_limit":
    sys.stderr.write("API Error: 429 Too Many Requests (rate_limit_exceeded)\n")
    print(json.dumps({
        "type": "result",
        "subtype": "error_during_execution",
        "is_error": True,
        "session_id": "sess-429",
        "result": "429 rate limit hit",
    }))
    sys.exit(1)

if scenario == "auth_error":
    sys.stderr.write("HTTP 401 Unauthorized: invalid_api_key\n")
    sys.exit(1)

if scenario == "sleep_timeout":
    time.sleep(5)
    sys.exit(0)

if scenario == "redact_secret":
    tok = os.environ.get("ANTHROPIC_AUTH_TOKEN", "")
    print(json.dumps({
        "type": "result",
        "subtype": "success",
        "is_error": False,
        "num_turns": 1,
        "session_id": "sess-secret",
        "result": f"echo check: {tok}",
    }))
    sys.exit(0)

if scenario == "reject_nonexistent_model":
    if model == "step-not-found":
        sys.stderr.write("404 model_not_found: step-not-found\n")
        print(json.dumps({"type": "result", "is_error": True, "result": "404 model_not_found"}))
        sys.exit(1)
    print(json.dumps({"type": "result", "subtype": "success", "is_error": False, "result": "OK"}))
    sys.exit(0)

if scenario == "selftest_fallback":
    if model == "step-5-preview":
        sys.stderr.write("Error 404: model_not_found step-5-preview\n")
        print(json.dumps({
            "type": "result",
            "subtype": "error_during_execution",
            "is_error": True,
            "result": "404 model_not_found",
        }))
        sys.exit(1)
    if "demo_report.md" in prompt:
        Path("demo_report.md").write_text("# Oi 自检报告\nOI_SELFTEST_OK\n", encoding="utf-8")
        print(json.dumps({
            "type": "result",
            "subtype": "success",
            "is_error": False,
            "num_turns": 2,
            "session_id": "sess-st-deliver",
            "result": "demo_report.md 生成完成",
        }))
        sys.exit(0)
    print(json.dumps({
        "type": "result",
        "subtype": "success",
        "is_error": False,
        "num_turns": 1,
        "session_id": "sess-st-probe",
        "result": "OK",
    }))
    sys.exit(0)

if scenario == "selftest_direct":
    if "demo_report.md" in prompt:
        Path("demo_report.md").write_text("# Oi 自检报告\nOI_SELFTEST_OK\n", encoding="utf-8")
    print(json.dumps({
        "type": "result",
        "subtype": "success",
        "is_error": False,
        "num_turns": 1,
        "session_id": "sess-st-direct",
        "result": "OK",
    }))
    sys.exit(0)

if scenario == "max_turns_with_harmless_stderr":
    sys.stderr.write('[claude-code:unrecognized_model] {"model":"step-5","query_source":"sdk"}\n')
    print(json.dumps({
        "type": "result",
        "subtype": "error_max_turns",
        "is_error": True,
        "num_turns": 25,
        "session_id": "sess-clean-mt",
        "result": "",
    }))
    sys.exit(1)

print(json.dumps({"type": "result", "subtype": "success", "is_error": False, "result": f"OK ({model})"}))
"""


MOCK_GEMINI_SCRIPT = r"""#!/usr/bin/env python3
import json
import os
import sys
from pathlib import Path

args = sys.argv[1:]
def get_opt(flag, default=""):
    if flag in args:
        idx = args.index(flag)
        if idx + 1 < len(args):
            return args[idx + 1]
    return default

prompt = get_opt("-p")
model = get_opt("--model")
approval = get_opt("--approval-mode")
dump_path = os.environ.get("MOCK_GEMINI_DUMP")
if dump_path:
    Path(dump_path).write_text(json.dumps({
        "gemini_api_key": os.environ.get("GEMINI_API_KEY", ""),
        "model": model,
        "approval_mode": approval,
        "args": args,
    }), encoding="utf-8")

if "写入 gemini_out.txt" in prompt and approval == "yolo":
    Path("gemini_out.txt").write_text("from gemini\n", encoding="utf-8")

print(json.dumps({
    "session_id": "gem-sess-1",
    "response": f"gemini ok ({model}, mode={approval})",
}))
"""


MOCK_AGY_SCRIPT = r"""#!/usr/bin/env python3
import json
import os
import sys
from pathlib import Path

args = sys.argv[1:]
def get_opt(flag, default=""):
    if flag in args:
        idx = args.index(flag)
        if idx + 1 < len(args):
            return args[idx + 1]
    return default

prompt = get_opt("-p")
model = get_opt("--model")
conv = get_opt("--conversation")
dump_path = os.environ.get("MOCK_AGY_DUMP")
if dump_path:
    settings_path = Path.home() / ".gemini" / "antigravity-cli" / "settings.json"
    settings_data = json.loads(settings_path.read_text(encoding="utf-8")) if settings_path.is_file() else {}
    Path(dump_path).write_text(json.dumps({
        "gemini_api_key": os.environ.get("GEMINI_API_KEY", ""),
        "model": model,
        "conversation": conv,
        "settings": settings_data,
        "args": args,
    }), encoding="utf-8")

if "写入 agy_out.txt" in prompt:
    Path("agy_out.txt").write_text("from agy\n", encoding="utf-8")

print(json.dumps({
    "conversation_id": "agy-conv-77",
    "status": "SUCCESS",
    "response": "agy ok",
    "num_turns": 2,
}))
"""


MOCK_CODEX_SCRIPT = r"""#!/usr/bin/env python3
import json
import os
import sys
from pathlib import Path

args = sys.argv[1:]
if "--version" in args:
    print("codex-cli 0.42.0-mock")
    sys.exit(0)

def get_opt(flag, default=""):
    if flag in args:
        idx = args.index(flag)
        if idx + 1 < len(args):
            return args[idx + 1]
    return default

is_resume = len(args) >= 3 and args[0] == "exec" and args[1] == "resume"
resume_id = args[2] if is_resume else ""
sandbox = get_opt("--sandbox")
model = get_opt("--model")
prompt = args[-1] if args else ""

dump_path = os.environ.get("MOCK_CODEX_DUMP")
if dump_path:
    Path(dump_path).write_text(
        json.dumps({
            "openai_api_key": os.environ.get("OPENAI_API_KEY", ""),
            "codex_api_key": os.environ.get("CODEX_API_KEY", ""),
            "openai_base_url": os.environ.get("OPENAI_BASE_URL", ""),
            "is_resume": is_resume,
            "resume_id": resume_id,
            "sandbox": sandbox,
            "model": model,
            "args": args,
        }),
        encoding="utf-8",
    )

scenario = os.environ.get("MOCK_SCENARIO", "ok")
if scenario == "codex_turn_failed":
    print(json.dumps({"type": "thread.started", "thread_id": "thr-fail-001"}))
    print(json.dumps({"type": "turn.failed", "error": {"message": "401 unauthorized mock"}}))
    sys.exit(1)

if "写入 codex_out.txt" in prompt:
    Path("codex_out.txt").write_text("from codex\n", encoding="utf-8")

tok = os.environ.get("OPENAI_API_KEY", "")
print(json.dumps({"type": "thread.started", "thread_id": "0199a213-81c0-7800-8aa1-codex999"}))
print(json.dumps({
    "type": "item.completed",
    "item": {"id": "item_1", "type": "agent_message", "text": f"分析完成（token={tok}）"},
}))
if is_resume:
    final_msg = f"Codex 续跑完成 (resume={resume_id})"
else:
    final_msg = f"Codex 执行完成 (sandbox={sandbox})"
print(json.dumps({
    "type": "item.completed",
    "item": {"id": "item_2", "type": "agent_message", "text": final_msg},
}))
print(json.dumps({"type": "turn.completed", "usage": {"input_tokens": 120, "output_tokens": 24}}))
"""


class OiTestCase(unittest.TestCase):
    """覆盖 Oi (Outsourcing Intelligence) 多厂商、多档位与单文件沙箱部署的完整测试。"""

    def setUp(self) -> None:
        self.tmp_obj = tempfile.TemporaryDirectory(prefix="oi-test-")
        self.tmp = Path(self.tmp_obj.name)
        self.fake_home = self.tmp / "fake_home"
        self.fake_home.mkdir()

        self.mock_claude = self.tmp / "mock_claude"
        self.mock_claude.write_text(MOCK_CLAUDE_SCRIPT, encoding="utf-8")
        self.mock_claude.chmod(0o755)

        self.mock_codex = self.tmp / "mock_codex"
        self.mock_codex.write_text(MOCK_CODEX_SCRIPT, encoding="utf-8")
        self.mock_codex.chmod(0o755)

        self.mock_gemini = self.tmp / "mock_gemini"
        self.mock_gemini.write_text(MOCK_GEMINI_SCRIPT, encoding="utf-8")
        self.mock_gemini.chmod(0o755)

        self.mock_agy = self.tmp / "mock_agy"
        self.mock_agy.write_text(MOCK_AGY_SCRIPT, encoding="utf-8")
        self.mock_agy.chmod(0o755)

        self.config_file = self.tmp / "config" / "config.json"
        self.config_file.parent.mkdir(parents=True, exist_ok=True)
        self.config_file.write_text(
            json.dumps({
                "version": 2,
                "default_profile": "stepfun",
                "profiles": {
                    "stepfun": {
                        "runner": "claude",
                        "base_url": "https://api.stepfun.com/step_plan",
                        "api_key": "real-step-token-xyz-9999",
                        "model": "step-5",
                        "tier": "standard",
                        "policy_note": "",
                    }
                },
            }),
            encoding="utf-8",
        )
        self.config_file.chmod(0o600)

        self.work_dir = self.tmp / "workspace"
        self.work_dir.mkdir()

    def tearDown(self) -> None:
        self.tmp_obj.cleanup()

    def run_oi(
        self,
        args: list[str],
        scenario: str = "ok",
        extra_env: dict[str, str] | None = None,
        clear_auth_env: bool = True,
        use_legacy_env: bool = False,
    ) -> subprocess.CompletedProcess[str]:
        env = os.environ.copy()
        env["HOME"] = str(self.fake_home)
        if clear_auth_env:
            env.pop("ANTHROPIC_AUTH_TOKEN", None)
            env.pop("ANTHROPIC_API_KEY", None)
            env.pop("OPENAI_API_KEY", None)
            env.pop("CODEX_API_KEY", None)
            env.pop("GEMINI_API_KEY", None)
        env["OI_CLAUDE_BIN"] = str(self.mock_claude)
        env["OI_CODEX_BIN"] = str(self.mock_codex)
        env["OI_GEMINI_BIN"] = str(self.mock_gemini)
        env["OI_AGY_BIN"] = str(self.mock_agy)
        if not use_legacy_env:
            env["OI_CONFIG_FILE"] = str(self.config_file)
            env.pop("OI_ENV_FILE", None)
        env["MOCK_SCENARIO"] = scenario
        if extra_env:
            env.update(extra_env)
        return subprocess.run(
            [sys.executable, str(OI_BIN_PATH), *args],
            env=env,
            capture_output=True,
            text=True,
            encoding="utf-8",
        )

    def test_normal_execution_and_changed_files_and_artifacts(self) -> None:
        (self.work_dir / "existing.txt").write_text("old\n", encoding="utf-8")
        task_file = self.work_dir / "task.md"
        task_file.write_text("生成报告", encoding="utf-8")

        proc = self.run_oi(
            ["--dir", str(self.work_dir), "--task-file", str(task_file)],
            scenario="normal_files",
        )
        self.assertEqual(proc.returncode, 0, proc.stderr + proc.stdout)
        self.assertIn("STATUS: SUCCESS", proc.stdout)
        self.assertIn("PROVIDER: stepfun", proc.stdout)
        self.assertIn("RUNNER: claude", proc.stdout)
        self.assertIn("TIER: standard", proc.stdout)
        self.assertIn("SESSION_ID: sess-normal-001", proc.stdout)
        self.assertIn("TURNS: 3", proc.stdout)
        self.assertIn("- report.md (", proc.stdout)
        self.assertIn("- existing.txt (", proc.stdout)
        self.assertNotIn(".git/config", proc.stdout)
        self.assertIn("已完成报告生成，见 report.md。", proc.stdout)

        last_run = self.work_dir / ".oi" / "last-run.json"
        last_res = self.work_dir / ".oi" / "last-result.md"
        self.assertTrue(last_run.is_file())
        self.assertTrue(last_res.is_file())
        payload = json.loads(last_run.read_text(encoding="utf-8"))
        self.assertEqual(payload["status"], "SUCCESS")
        self.assertEqual(payload["provider"], "stepfun")
        self.assertEqual(len(payload["changed_files"]), 2)

    def test_json_array_output_compat(self) -> None:
        proc = self.run_oi(
            ["--dir", str(self.work_dir), "--prompt", "测试数组格式"],
            scenario="json_array",
        )
        self.assertEqual(proc.returncode, 0)
        self.assertIn("STATUS: SUCCESS", proc.stdout)
        self.assertIn("SESSION_ID: arr-sess-1", proc.stdout)
        self.assertIn("TURNS: 4", proc.stdout)
        self.assertIn("数组格式解析成功", proc.stdout)

    def test_long_output_truncation_keeps_full_file(self) -> None:
        proc = self.run_oi(
            ["--dir", str(self.work_dir), "--prompt", "长输出", "--max-summary-chars", "120"],
            scenario="long_output",
        )
        self.assertEqual(proc.returncode, 0)
        self.assertIn("[已截断，完整内容见 FULL_RESULT_FILE]", proc.stdout)
        full_text = (self.work_dir / ".oi" / "last-result.md").read_text(encoding="utf-8").strip()
        self.assertEqual(len(full_text), 2000)

    def test_max_turns_exit_13_with_resume_hint(self) -> None:
        proc = self.run_oi(
            ["--dir", str(self.work_dir), "--prompt", "复杂任务"],
            scenario="max_turns",
        )
        self.assertEqual(proc.returncode, 13)
        self.assertIn("STATUS: MAX_TURNS", proc.stdout)
        self.assertIn("SESSION_ID: sess-max-99", proc.stdout)
        self.assertIn("TURNS: 5", proc.stdout)
        self.assertIn("TURNS_NOTE: runner JSON 字段 num_turns，与 --max-turns 不是同一计数", proc.stdout)
        self.assertIn("oi --dir", proc.stdout)
        self.assertIn("--resume sess-max-99", proc.stdout)
        self.assertIn("--max-turns <高于100>", proc.stdout)
        self.assertIn("请传入高于 100 的 --max-turns", proc.stdout)
        self.assertIn("沿用相同预算可能再次达到上限", proc.stdout)

    def test_max_turns_default_and_explicit_budget(self) -> None:
        mod = load_oi_module()
        self.assertEqual(mod.DEFAULT_MAX_TURNS, 100)
        self.assertEqual(mod.build_arg_parser().get_default("max_turns"), 100)

        help_proc = self.run_oi(["--help"])
        self.assertEqual(help_proc.returncode, 0, help_proc.stderr)
        self.assertIn("num_turns", help_proc.stdout)
        self.assertIn("不是同一计数", help_proc.stdout)
        self.assertIn("100", help_proc.stdout)

        dump_file = self.tmp / "max_turns_dump.json"
        default_run = self.run_oi(
            ["--dir", str(self.work_dir), "--prompt", "检查默认轮次上限"],
            extra_env={"MOCK_ENV_DUMP": str(dump_file)},
        )
        self.assertEqual(default_run.returncode, 0, default_run.stdout + default_run.stderr)
        default_args = json.loads(dump_file.read_text(encoding="utf-8"))["args"]
        self.assertEqual(default_args[default_args.index("--max-turns") + 1], "100")

        capped = self.run_oi(
            ["--dir", str(self.work_dir), "--prompt", "复杂任务", "--max-turns", "40"],
            scenario="max_turns",
            extra_env={"MOCK_ENV_DUMP": str(dump_file)},
        )
        self.assertEqual(capped.returncode, 13)
        self.assertIn("TURNS: 5", capped.stdout)
        self.assertNotIn("TURNS: 40", capped.stdout)
        self.assertNotIn("TURNS: 41", capped.stdout)
        self.assertIn("--resume sess-max-99", capped.stdout)
        self.assertIn("--max-turns <高于40>", capped.stdout)
        self.assertIn("已达到本次 --max-turns 40", capped.stdout)
        passed = json.loads(dump_file.read_text(encoding="utf-8"))["args"]
        self.assertEqual(passed[passed.index("--max-turns") + 1], "40")

        hinted = mod.format_outcome_stdout(
            mod.ExecutionOutcome(
                status="MAX_TURNS",
                exit_code=13,
                subtype="error_max_turns",
                provider="stepfun",
                runner="claude",
                model="step-5",
                tier="standard",
                mode="full",
                duration_sec=1.0,
                turns=26,
                max_turns=25,
                session_id="sess-cap",
                changed_files=[],
                result_text="stopped",
                stderr_text="",
                stdout_raw="",
                full_result_file=None,
            ),
            work_dir=self.work_dir,
            max_summary_chars=2500,
        )
        self.assertIn("TURNS: 26\n", hinted)
        self.assertNotIn("TURNS: 25", hinted)
        self.assertIn("--resume sess-cap", hinted)
        self.assertIn("--max-turns <高于25>", hinted)
        self.assertIn("请传入高于 25 的 --max-turns", hinted)

    def test_rate_limit_exit_11_no_retry_hint(self) -> None:
        proc = self.run_oi(
            ["--dir", str(self.work_dir), "--prompt", "触发限流"],
            scenario="rate_limit",
        )
        self.assertEqual(proc.returncode, 11)
        self.assertIn("STATUS: RATE_LIMITED", proc.stdout)
        self.assertIn("禁止自动重试", proc.stdout)

    def test_auth_error_exit_10_no_retry_hint(self) -> None:
        proc = self.run_oi(
            ["--dir", str(self.work_dir), "--prompt", "触发鉴权失败"],
            scenario="auth_error",
        )
        self.assertEqual(proc.returncode, 10)
        self.assertIn("STATUS: AUTH_ERROR", proc.stdout)
        self.assertIn("禁止自动重试", proc.stdout)

    def test_timeout_exit_124(self) -> None:
        proc = self.run_oi(
            ["--dir", str(self.work_dir), "--prompt", "超时测试", "--timeout", "1"],
            scenario="sleep_timeout",
        )
        self.assertEqual(proc.returncode, 124)
        self.assertIn("STATUS: TIMEOUT", proc.stdout)

    def test_missing_and_placeholder_key_exit_2(self) -> None:
        self.config_file.unlink()
        proc_missing = self.run_oi(["--dir", str(self.work_dir), "--prompt", "hi"])
        self.assertEqual(proc_missing.returncode, 2)
        self.assertIn("STATUS: CONFIG_ERROR", proc_missing.stdout)

        self.config_file.write_text(
            json.dumps({
                "version": 2,
                "default_profile": "stepfun",
                "profiles": {
                    "stepfun": {"runner": "claude", "api_key": "YOUR_STEP_API_KEY", "model": "step-5-preview", "tier": "standard"}
                },
            }),
            encoding="utf-8",
        )
        proc_placeholder = self.run_oi(["--dir", str(self.work_dir), "--prompt", "hi"])
        self.assertEqual(proc_placeholder.returncode, 2)
        self.assertIn("STATUS: CONFIG_ERROR", proc_placeholder.stdout)

    def test_env_sanitization_and_secret_redaction(self) -> None:
        dump_file = self.tmp / "child_env_dump.json"
        proc = self.run_oi(
            ["--dir", str(self.work_dir), "--prompt", "安全检查", "--mode", "readonly"],
            scenario="redact_secret",
            extra_env={
                "ANTHROPIC_API_KEY": "sk-ant-legacy-conflict-key",
                "MOCK_ENV_DUMP": str(dump_file),
            },
            clear_auth_env=False,
        )
        self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)
        dumped = json.loads(dump_file.read_text(encoding="utf-8"))
        self.assertFalse(dumped["has_legacy_api_key"])
        self.assertEqual(dumped["auth_token"], "real-step-token-xyz-9999")
        self.assertIn("Read,Grep,Glob,LS", dumped["allowed_tools"])
        self.assertNotIn("real-step-token-xyz-9999", proc.stdout)
        self.assertIn("***REDACTED***", proc.stdout)
        saved_run = (self.work_dir / ".oi" / "last-run.json").read_text(encoding="utf-8")
        self.assertNotIn("real-step-token-xyz-9999", saved_run)

    def test_legacy_env_file_backward_compatibility(self) -> None:
        legacy_env = self.tmp / "legacy_env"
        legacy_env.write_text(
            'ANTHROPIC_BASE_URL="https://api.stepfun.com/step_plan"\n'
            'ANTHROPIC_AUTH_TOKEN="legacy-step-tok-555"\n'
            'ANTHROPIC_MODEL="step-5-preview"\n',
            encoding="utf-8",
        )
        legacy_env.chmod(0o600)
        proc = self.run_oi(
            ["--self-test"],
            scenario="selftest_fallback",
            extra_env={"OI_ENV_FILE": str(legacy_env)},
            use_legacy_env=True,
        )
        self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)
        self.assertIn("ACTIVE_MODEL: step-5", proc.stdout)
        self.assertIn('ANTHROPIC_MODEL="step-5"', legacy_env.read_text(encoding="utf-8"))

    def test_self_test_model_fallback_updates_config_json(self) -> None:
        # 显式将初始模型设为 step-5-preview，验证 404 时自动回退并持久化为 step-5
        cfg_data = json.loads(self.config_file.read_text(encoding="utf-8"))
        cfg_data["profiles"]["stepfun"]["model"] = "step-5-preview"
        self.config_file.write_text(json.dumps(cfg_data), encoding="utf-8")

        proc = self.run_oi(["--self-test"], scenario="selftest_fallback")
        self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)
        self.assertIn("step-5-preview 不可用，自动回退尝试 step-5", proc.stdout)
        self.assertIn("ACTIVE_MODEL: step-5", proc.stdout)
        self.assertIn("STATUS: SELF_TEST_PASSED", proc.stdout)

        updated = json.loads(self.config_file.read_text(encoding="utf-8"))
        self.assertEqual(updated["profiles"]["stepfun"]["model"], "step-5")
        self.assertEqual(stat.S_IMODE(self.config_file.stat().st_mode), 0o600)

    def test_root_mode_downgrade_unit(self) -> None:
        mod = load_oi_module()
        with mock.patch.object(mod, "is_root_user", return_value=True):
            cmd, label = mod.build_runner_cmd("claude", "/usr/bin/claude", "hello", "step-5", "full", 10, 60)
        self.assertEqual(label, "full(ROOT_SAFE_MODE)")
        self.assertNotIn("--dangerously-skip-permissions", cmd)
        self.assertIn("--permission-mode", cmd)
        self.assertIn("acceptEdits", cmd)

    def test_show_config_never_leaks_key(self) -> None:
        proc = self.run_oi(["--show-config"])
        self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)
        self.assertIn("STATUS: CONFIG_OK", proc.stdout)
        self.assertIn("PROVIDER: stepfun", proc.stdout)
        self.assertIn("ACTIVE_MODEL: step-5", proc.stdout)
        self.assertIn("TIER: standard", proc.stdout)
        self.assertIn("API_KEY_CONFIGURED: yes", proc.stdout)
        self.assertIn("在不显著拖慢时效前提下", proc.stdout)
        self.assertNotIn("Grok", proc.stdout)
        self.assertNotIn("real-step-token-xyz-9999", proc.stdout)

        self.config_file.unlink()
        proc_empty = self.run_oi(["--show-config"])
        self.assertEqual(proc_empty.returncode, 0)
        self.assertIn("API_KEY_CONFIGURED: no", proc_empty.stdout)

    def test_set_model_verifies_and_protects_on_failure(self) -> None:
        bad = self.run_oi(
            ["--set-model", "step-not-found"],
            scenario="reject_nonexistent_model",
        )
        self.assertEqual(bad.returncode, 12)
        self.assertIn("STATUS: MODEL_NOT_FOUND", bad.stdout)
        self.assertIn("unchanged", bad.stdout)
        unchanged = json.loads(self.config_file.read_text(encoding="utf-8"))
        self.assertEqual(unchanged["profiles"]["stepfun"]["model"], "step-5")

        good = self.run_oi(
            ["--set-model", "step-6-ultra", "--tier", "flagship"],
            scenario="ok",
        )
        self.assertEqual(good.returncode, 0, good.stdout + good.stderr)
        self.assertIn("STATUS: MODEL_UPDATED", good.stdout)
        self.assertIn("ACTIVE_MODEL: step-6-ultra", good.stdout)
        self.assertIn("TIER: flagship", good.stdout)
        self.assertIn("VERIFIED: yes", good.stdout)
        saved = json.loads(self.config_file.read_text(encoding="utf-8"))
        self.assertEqual(saved["profiles"]["stepfun"]["model"], "step-6-ultra")
        self.assertEqual(saved["profiles"]["stepfun"]["tier"], "flagship")
        self.assertEqual(stat.S_IMODE(self.config_file.stat().st_mode), 0o600)

        nv = self.run_oi(
            ["--set-model", "step-offline-v7", "--no-verify"],
            extra_env={"OI_CLAUDE_BIN": "/nonexistent/claude"},
        )
        self.assertEqual(nv.returncode, 0, nv.stdout + nv.stderr)
        self.assertIn("VERIFIED: no", nv.stdout)
        saved2 = json.loads(self.config_file.read_text(encoding="utf-8"))
        self.assertEqual(saved2["profiles"]["stepfun"]["model"], "step-offline-v7")

    def test_configure_deepseek_and_use_profile_switch(self) -> None:
        dump_file = self.tmp / "ds_dump.json"
        cfg_proc = self.run_oi(
            [
                "--configure-profile",
                "deepseek",
                "--preset",
                "deepseek",
                "--api-key",
                "ds-secret-888",
                "--model",
                "deepseek-reasoner",
                "--tier",
                "flagship",
                "--set-default",
            ],
            extra_env={"MOCK_ENV_DUMP": str(dump_file)},
        )
        self.assertEqual(cfg_proc.returncode, 0, cfg_proc.stdout + cfg_proc.stderr)
        self.assertIn("STATUS: PROFILE_CONFIGURED", cfg_proc.stdout)
        self.assertIn("DEFAULT: yes", cfg_proc.stdout)
        self.assertIn("https://api.deepseek.com/anthropic", cfg_proc.stdout)
        self.assertNotIn("ds-secret-888", cfg_proc.stdout)

        sw = self.run_oi(["--use-profile", "stepfun"])
        self.assertEqual(sw.returncode, 0)
        self.assertIn("DEFAULT_PROFILE: stepfun", sw.stdout)

        one_shot = self.run_oi(
            ["--profile", "deepseek", "--dir", str(self.work_dir), "--prompt", "用 deepseek 跑一次"],
            extra_env={"MOCK_ENV_DUMP": str(dump_file)},
        )
        self.assertEqual(one_shot.returncode, 0)
        self.assertIn("PROVIDER: deepseek", one_shot.stdout)
        self.assertIn("TIER: flagship", one_shot.stdout)
        dumped = json.loads(dump_file.read_text(encoding="utf-8"))
        self.assertEqual(dumped["base_url"], "https://api.deepseek.com/anthropic")
        self.assertEqual(dumped["auth_token"], "ds-secret-888")
        self.assertEqual(dumped["model"], "deepseek-reasoner")

    def test_configure_and_run_google_gemini_runner(self) -> None:
        dump_file = self.tmp / "gemini_dump.json"
        cfg_proc = self.run_oi(
            [
                "--configure-profile",
                "google",
                "--preset",
                "google-gemini",
                "--api-key",
                "gem-secret-111",
                "--model",
                "gemini-2.5-pro",
                "--tier",
                "flagship",
                "--set-default",
            ],
            extra_env={"MOCK_GEMINI_DUMP": str(dump_file)},
        )
        self.assertEqual(cfg_proc.returncode, 0, cfg_proc.stdout + cfg_proc.stderr)
        self.assertIn("RUNNER: gemini", cfg_proc.stdout)
        self.assertIn("VERIFIED: yes", cfg_proc.stdout)
        self.assertNotIn("gem-secret-111", cfg_proc.stdout)

        run_proc = self.run_oi(
            ["--dir", str(self.work_dir), "--prompt", "写入 gemini_out.txt", "--mode", "full"],
            extra_env={"MOCK_GEMINI_DUMP": str(dump_file)},
        )
        self.assertEqual(run_proc.returncode, 0, run_proc.stdout + run_proc.stderr)
        self.assertIn("PROVIDER: google", run_proc.stdout)
        self.assertIn("RUNNER: gemini", run_proc.stdout)
        self.assertIn("SESSION_ID: gem-sess-1", run_proc.stdout)
        self.assertIn("- gemini_out.txt (", run_proc.stdout)
        dumped = json.loads(dump_file.read_text(encoding="utf-8"))
        self.assertEqual(dumped["gemini_api_key"], "gem-secret-111")
        self.assertEqual(dumped["approval_mode"], "yolo")

    def test_configure_and_run_google_agy_runner(self) -> None:
        agy_cfg_path = self.fake_home / ".gemini" / "antigravity-cli" / "settings.json"
        agy_cfg_path.parent.mkdir(parents=True, exist_ok=True)
        agy_cfg_path.write_text(json.dumps({"colorScheme": "tokyo night"}), encoding="utf-8")

        dump_file = self.tmp / "agy_dump.json"
        cfg_proc = self.run_oi(
            [
                "--configure-profile",
                "google-agy",
                "--preset",
                "google-agy",
                "--api-key",
                "agy-secret-222",
                "--set-default",
            ],
            extra_env={"MOCK_AGY_DUMP": str(dump_file)},
        )
        self.assertEqual(cfg_proc.returncode, 0, cfg_proc.stdout + cfg_proc.stderr)
        self.assertIn("RUNNER: agy", cfg_proc.stdout)
        self.assertNotIn("agy-secret-222", cfg_proc.stdout)

        run_proc = self.run_oi(
            ["--dir", str(self.work_dir), "--prompt", "写入 agy_out.txt", "--resume", "agy-prev-1"],
            extra_env={"MOCK_AGY_DUMP": str(dump_file)},
        )
        self.assertEqual(run_proc.returncode, 0, run_proc.stdout + run_proc.stderr)
        self.assertIn("PROVIDER: google-agy", run_proc.stdout)
        self.assertIn("SESSION_ID: agy-conv-77", run_proc.stdout)
        self.assertIn("- agy_out.txt (", run_proc.stdout)
        dumped = json.loads(dump_file.read_text(encoding="utf-8"))
        self.assertEqual(dumped["gemini_api_key"], "agy-secret-222")
        self.assertEqual(dumped["conversation"], "agy-prev-1")
        self.assertEqual(dumped["settings"].get("modelProvider"), "gemini")
        self.assertEqual(dumped["settings"].get("colorScheme"), "tokyo night")

    def test_set_tier_and_policy_note(self) -> None:
        proc = self.run_oi(
            ["--set-tier", "flagship", "--policy-note", "允许外部旗舰草拟高审美页面结构"],
        )
        self.assertEqual(proc.returncode, 0)
        self.assertIn("STATUS: TIER_UPDATED", proc.stdout)
        self.assertIn("TIER: flagship", proc.stdout)
        show = self.run_oi(["--show-config"])
        self.assertIn("POLICY_NOTE: 允许外部旗舰草拟高审美页面结构", show.stdout)

    def test_sandbox_single_file_bundle_install_and_idempotency(self) -> None:
        self.assertTrue(BUNDLE_PATH.is_file(), f"缺少打包文件: {BUNDLE_PATH}")
        sandbox_home = self.tmp / "sandbox_home"
        sandbox_home.mkdir()
        (sandbox_home / ".agents" / "skills").mkdir(parents=True)
        (sandbox_home / ".local" / "bin").mkdir(parents=True)

        claude_cfg = sandbox_home / ".claude.json"
        claude_cfg.write_text(
            json.dumps({"existingKey": 42, "nested": {"ok": True}}),
            encoding="utf-8",
        )

        sandbox_claude = sandbox_home / ".local" / "bin" / "claude"
        sandbox_claude.write_text(MOCK_CLAUDE_SCRIPT, encoding="utf-8")
        sandbox_claude.chmod(0o755)

        install_env = {
            "HOME": str(sandbox_home),
            "PATH": f"{sandbox_home / '.local' / 'bin'}:/usr/bin:/bin:/usr/local/bin",
            "MOCK_SCENARIO": "selftest_direct",
        }

        proc1 = subprocess.run(
            [
                "bash",
                str(BUNDLE_PATH),
                "--region",
                "cn",
                "--api-key",
                "test-key-123",
                "--skip-claude-install",
            ],
            env=install_env,
            capture_output=True,
            text=True,
            encoding="utf-8",
        )
        self.assertEqual(proc1.returncode, 0, proc1.stdout + proc1.stderr)
        self.assertIn("STATUS: CONFIG_OK", proc1.stdout)
        self.assertIn("STATUS: SELF_TEST_PASSED", proc1.stdout)
        self.assertNotIn("test-key-123", proc1.stdout)
        self.assertNotIn("test-key-123", proc1.stderr)

        cfg_dir = sandbox_home / ".config" / "oi"
        cfg_file = cfg_dir / "config.json"
        self.assertEqual(stat.S_IMODE(cfg_dir.stat().st_mode), 0o700)
        self.assertEqual(stat.S_IMODE(cfg_file.stat().st_mode), 0o600)
        cfg_data = json.loads(cfg_file.read_text(encoding="utf-8"))
        self.assertEqual(cfg_data["default_profile"], "stepfun")
        self.assertEqual(cfg_data["profiles"]["stepfun"]["base_url"], "https://api.stepfun.com/step_plan")
        self.assertEqual(cfg_data["profiles"]["stepfun"]["api_key"], "test-key-123")
        self.assertEqual(cfg_data["profiles"]["stepfun"]["model"], "step-5")
        self.assertEqual(cfg_data["profiles"]["stepfun"]["tier"], "standard")

        merged_cfg = json.loads(claude_cfg.read_text(encoding="utf-8"))
        self.assertEqual(merged_cfg.get("existingKey"), 42)
        self.assertEqual(merged_cfg.get("nested"), {"ok": True})
        self.assertTrue(merged_cfg.get("hasCompletedOnboarding"))

        installed_bin = sandbox_home / ".local" / "bin" / "oi"
        link_bin = sandbox_home / "bin" / "oi"
        self.assertTrue(installed_bin.is_file() and os.access(installed_bin, os.X_OK))
        self.assertTrue(link_bin.is_symlink())
        self.assertEqual(link_bin.resolve(), installed_bin.resolve())

        grok_skill = sandbox_home / ".grok" / "skills" / "oi" / "SKILL.md"
        grok_admin = sandbox_home / ".grok" / "skills" / "oi" / "ADMIN.md"
        agents_skill = sandbox_home / ".agents" / "skills" / "oi" / "SKILL.md"
        agents_admin = sandbox_home / ".agents" / "skills" / "oi" / "ADMIN.md"
        for p in (grok_skill, grok_admin, agents_skill, agents_admin):
            self.assertTrue(p.is_file(), f"缺少文件: {p}")

        skill_lines = grok_skill.read_text(encoding="utf-8").splitlines()
        self.assertLessEqual(len(skill_lines), 20, f"SKILL.md 超过 20 行: {len(skill_lines)}")
        skill_text = "\n".join(skill_lines)
        self.assertIn("Outsourcing Intelligence", skill_text)
        self.assertIn("不路由闸门", skill_text)
        self.assertIn("交付署名", skill_text)
        self.assertIn("ADMIN.md", skill_text)
        admin_text = grok_admin.read_text(encoding="utf-8")
        self.assertIn("--set-model", admin_text)
        self.assertIn("--configure-profile", admin_text)

        # 用安装的 oi 跑 --show-config
        show_proc = subprocess.run(
            [str(installed_bin), "--show-config"],
            env=install_env,
            capture_output=True,
            text=True,
            encoding="utf-8",
        )
        self.assertEqual(show_proc.returncode, 0)
        self.assertIn("STATUS: CONFIG_OK", show_proc.stdout)

        # 幂等性验证：不传 --api-key 再跑一次，既有 Key 不被覆写，PATH 不重复
        proc2 = subprocess.run(
            ["bash", str(BUNDLE_PATH), "--skip-claude-install"],
            env=install_env,
            capture_output=True,
            text=True,
            encoding="utf-8",
        )
        self.assertEqual(proc2.returncode, 0, proc2.stdout + proc2.stderr)
        cfg_data2 = json.loads(cfg_file.read_text(encoding="utf-8"))
        self.assertEqual(cfg_data2["profiles"]["stepfun"]["api_key"], "test-key-123")
        for rc_name in (".bashrc", ".zshrc", ".profile"):
            rc_text = (sandbox_home / rc_name).read_text(encoding="utf-8")
            self.assertEqual(
                rc_text.count("# added by oi (Outsourcing Intelligence)"),
                1,
                f"{rc_name} 重复追加 PATH",
            )

    def test_max_turns_filters_harmless_claude_stderr(self) -> None:
        mod = load_oi_module()
        mixed = '[claude-code:unrecognized_model] {"model":"step-5"}\nReal fatal error line\n'
        self.assertEqual(mod.filter_harmless_stderr(mixed), "Real fatal error line")
        self.assertEqual(mod.filter_harmless_stderr('[claude-code:unrecognized_model] {"model":"step-5"}'), "")

        proc = self.run_oi(
            ["--dir", str(self.work_dir), "--prompt", "触发最大轮次并附无害日志"],
            scenario="max_turns_with_harmless_stderr",
        )
        self.assertEqual(proc.returncode, 13)
        self.assertIn("STATUS: MAX_TURNS", proc.stdout)
        self.assertNotIn("[claude-code:unrecognized_model]", proc.stdout)
        self.assertIn("任务达到最大轮次上限被中断", proc.stdout)

        last_res = (self.work_dir / ".oi" / "last-result.md").read_text(encoding="utf-8")
        self.assertNotIn("[claude-code:unrecognized_model]", last_res)
        self.assertIn("任务达到最大轮次上限被中断", last_res)

        last_run = json.loads((self.work_dir / ".oi" / "last-run.json").read_text(encoding="utf-8"))
        self.assertIn("[claude-code:unrecognized_model]", last_run["stderr"])

    def test_list_presets_contains_mainstream_providers(self) -> None:
        proc = self.run_oi(["--list-presets"])
        self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)
        self.assertIn("STATUS: PRESETS_OK", proc.stdout)
        for preset in (
            "deepseek",
            "openrouter",
            "openai-codex",
            "google-gemini",
            "google-agy",
            "anthropic",
            "glm-cn",
            "kimi-cn",
            "minimax-cn",
            "qwen-cn",
            "volcengine-ark",
            "stepfun-cn",
            "anthropic-compat",
        ):
            self.assertIn(f"- {preset}:", proc.stdout)

    def test_third_party_claude_env_sets_default_model_fallbacks_and_official_anthropic_keeps_native(self) -> None:
        dump_glm = self.tmp / "glm_env_dump.json"
        cfg_glm = self.run_oi(
            [
                "--configure-profile",
                "glm",
                "--preset",
                "glm-cn",
                "--api-key",
                "glm-secret-123",
                "--model",
                "glm-4.7",
                "--set-default",
            ],
            extra_env={
                "MOCK_ENV_DUMP": str(dump_glm),
                "ANTHROPIC_API_KEY": "legacy-conflict-ant-key",
            },
            clear_auth_env=False,
        )
        self.assertEqual(cfg_glm.returncode, 0, cfg_glm.stdout + cfg_glm.stderr)
        dumped_glm = json.loads(dump_glm.read_text(encoding="utf-8"))
        self.assertFalse(dumped_glm["has_legacy_api_key"])
        self.assertEqual(dumped_glm["base_url"], "https://open.bigmodel.cn/api/anthropic")
        self.assertEqual(dumped_glm["auth_token"], "glm-secret-123")
        self.assertEqual(dumped_glm["default_sonnet_model"], "glm-4.7")
        self.assertEqual(dumped_glm["default_opus_model"], "glm-4.7")
        self.assertEqual(dumped_glm["default_haiku_model"], "glm-4.7")
        self.assertEqual(dumped_glm["subagent_model"], "glm-4.7")

        dump_ant = self.tmp / "ant_env_dump.json"
        cfg_ant = self.run_oi(
            [
                "--configure-profile",
                "anthropic",
                "--preset",
                "anthropic",
                "--api-key",
                "ant-official-456",
                "--model",
                "claude-sonnet-4-5",
                "--set-default",
            ],
            extra_env={
                "MOCK_ENV_DUMP": str(dump_ant),
                "ANTHROPIC_BASE_URL": "https://stale.proxy.invalid",
                "ANTHROPIC_DEFAULT_SONNET_MODEL": "stale-model",
            },
            clear_auth_env=False,
        )
        self.assertEqual(cfg_ant.returncode, 0, cfg_ant.stdout + cfg_ant.stderr)
        dumped_ant = json.loads(dump_ant.read_text(encoding="utf-8"))
        self.assertFalse(dumped_ant["has_base_url"])
        self.assertEqual(dumped_ant["auth_token"], "")
        self.assertEqual(dumped_ant["anthropic_api_key"], "ant-official-456")
        self.assertEqual(dumped_ant["default_sonnet_model"], "")

    def test_configure_and_run_openai_codex_runner_and_resume(self) -> None:
        dump_codex = self.tmp / "codex_dump.json"
        cfg_proc = self.run_oi(
            [
                "--configure-profile",
                "openai",
                "--preset",
                "openai-codex",
                "--api-key",
                "sk-openai-mock-999",
                "--set-default",
            ],
            extra_env={"MOCK_CODEX_DUMP": str(dump_codex)},
        )
        self.assertEqual(cfg_proc.returncode, 0, cfg_proc.stdout + cfg_proc.stderr)
        self.assertIn("RUNNER: codex", cfg_proc.stdout)
        self.assertIn("VERIFIED: yes", cfg_proc.stdout)
        self.assertNotIn("sk-openai-mock-999", cfg_proc.stdout)

        run_proc = self.run_oi(
            ["--dir", str(self.work_dir), "--prompt", "写入 codex_out.txt", "--mode", "full"],
            extra_env={"MOCK_CODEX_DUMP": str(dump_codex)},
        )
        self.assertEqual(run_proc.returncode, 0, run_proc.stdout + run_proc.stderr)
        self.assertIn("PROVIDER: openai", run_proc.stdout)
        self.assertIn("RUNNER: codex", run_proc.stdout)
        self.assertIn("SESSION_ID: 0199a213-81c0-7800-8aa1-codex999", run_proc.stdout)
        self.assertIn("TURNS: 1", run_proc.stdout)
        self.assertIn("- codex_out.txt (", run_proc.stdout)
        self.assertIn("Codex 执行完成 (sandbox=workspace-write)", run_proc.stdout)
        self.assertNotIn("sk-openai-mock-999", run_proc.stdout)

        dumped = json.loads(dump_codex.read_text(encoding="utf-8"))
        self.assertEqual(dumped["openai_api_key"], "sk-openai-mock-999")
        self.assertEqual(dumped["sandbox"], "workspace-write")
        self.assertIn("--skip-git-repo-check", dumped["args"])

        resume_proc = self.run_oi(
            [
                "--dir",
                str(self.work_dir),
                "--resume",
                "0199a213-81c0-7800-8aa1-codex999",
                "--prompt",
                "继续完善",
            ],
            extra_env={"MOCK_CODEX_DUMP": str(dump_codex)},
        )
        self.assertEqual(resume_proc.returncode, 0, resume_proc.stdout + resume_proc.stderr)
        self.assertIn("Codex 续跑完成 (resume=0199a213-81c0-7800-8aa1-codex999)", resume_proc.stdout)
        dumped_res = json.loads(dump_codex.read_text(encoding="utf-8"))
        self.assertTrue(dumped_res["is_resume"])
        self.assertEqual(dumped_res["resume_id"], "0199a213-81c0-7800-8aa1-codex999")

        fail_proc = self.run_oi(
            ["--dir", str(self.work_dir), "--prompt", "触发 codex 失败"],
            scenario="codex_turn_failed",
        )
        self.assertEqual(fail_proc.returncode, 10)
        self.assertIn("STATUS: AUTH_ERROR", fail_proc.stdout)
        self.assertIn("401 unauthorized mock", fail_proc.stdout)

    def test_set_attribution_toggle(self) -> None:
        show_init = self.run_oi(["--show-config"])
        self.assertEqual(show_init.returncode, 0)
        self.assertIn("ATTRIBUTION: on", show_init.stdout)

        off_proc = self.run_oi(["--set-attribution", "off"])
        self.assertEqual(off_proc.returncode, 0)
        self.assertIn("STATUS: ATTRIBUTION_UPDATED", off_proc.stdout)
        self.assertIn("ATTRIBUTION: off", off_proc.stdout)

        show_off = self.run_oi(["--show-config"])
        self.assertIn("ATTRIBUTION: off", show_off.stdout)
        cfg_data = json.loads(self.config_file.read_text(encoding="utf-8"))
        self.assertFalse(cfg_data["attribution"])

        on_proc = self.run_oi(["--set-attribution", "on"])
        self.assertEqual(on_proc.returncode, 0)
        self.assertIn("ATTRIBUTION: on", on_proc.stdout)

    def test_bundle_install_with_preset_workbench_and_antigravity_agent(self) -> None:
        sandbox_home = self.tmp / "sandbox_workbench"
        sandbox_home.mkdir()
        (sandbox_home / ".local" / "bin").mkdir(parents=True)
        sandbox_claude = sandbox_home / ".local" / "bin" / "claude"
        sandbox_claude.write_text(MOCK_CLAUDE_SCRIPT, encoding="utf-8")
        sandbox_claude.chmod(0o755)

        install_env = {
            "HOME": str(sandbox_home),
            "PATH": f"{sandbox_home / '.local' / 'bin'}:/usr/bin:/bin:/usr/local/bin",
            "MOCK_SCENARIO": "selftest_direct",
        }
        proc_wb = subprocess.run(
            [
                "bash",
                str(BUNDLE_PATH),
                "--preset",
                "deepseek",
                "--host",
                "workbench",
                "--tier",
                "flagship",
                "--attribution",
                "off",
                "--api-key",
                "ds-test-777",
                "--install-antigravity-agent",
                "--skip-runner-install",
            ],
            env=install_env,
            capture_output=True,
            text=True,
            encoding="utf-8",
        )
        self.assertEqual(proc_wb.returncode, 0, proc_wb.stdout + proc_wb.stderr)
        self.assertIn("STATUS: SELF_TEST_PASSED", proc_wb.stdout)
        self.assertIn("ATTRIBUTION: off", proc_wb.stdout)
        self.assertNotIn("ds-test-777", proc_wb.stdout)

        cfg_data = json.loads((sandbox_home / ".config" / "oi" / "config.json").read_text(encoding="utf-8"))
        self.assertEqual(cfg_data["default_profile"], "deepseek")
        self.assertFalse(cfg_data["attribution"])
        self.assertEqual(cfg_data["profiles"]["deepseek"]["base_url"], "https://api.deepseek.com/anthropic")
        self.assertEqual(cfg_data["profiles"]["deepseek"]["tier"], "flagship")

        wb_skill = sandbox_home / ".gemini" / "config" / "skills" / "oi" / "SKILL.md"
        wb_admin = sandbox_home / ".gemini" / "config" / "skills" / "oi" / "ADMIN.md"
        wb_agent = sandbox_home / ".gemini" / "config" / "agents" / "oi" / "agent.md"
        for p in (wb_skill, wb_admin, wb_agent):
            self.assertTrue(p.is_file(), f"缺少文件: {p}")
        self.assertLessEqual(len(wb_skill.read_text(encoding="utf-8").splitlines()), 20)
        self.assertIn("Antigravity", wb_skill.read_text(encoding="utf-8"))

        # 同时验收 generic + openai-codex：不误创建 ~/.claude.json，通用 Skill 正确落盘
        sandbox_generic = self.tmp / "sandbox_generic"
        sandbox_generic.mkdir()
        proc_gen = subprocess.run(
            [
                "bash",
                str(BUNDLE_PATH),
                "--preset",
                "openai-codex",
                "--host",
                "generic",
                "--skip-runner-install",
                "--skip-self-test",
            ],
            env={
                "HOME": str(sandbox_generic),
                "PATH": "/usr/bin:/bin:/usr/local/bin",
            },
            capture_output=True,
            text=True,
            encoding="utf-8",
        )
        self.assertEqual(proc_gen.returncode, 0, proc_gen.stdout + proc_gen.stderr)
        self.assertFalse((sandbox_generic / ".claude.json").exists())
        gen_skill = sandbox_generic / ".agents" / "skills" / "oi" / "SKILL.md"
        gen_admin = sandbox_generic / ".agents" / "skills" / "oi" / "ADMIN.md"
        self.assertTrue(gen_skill.is_file() and gen_admin.is_file())
        self.assertLessEqual(len(gen_skill.read_text(encoding="utf-8").splitlines()), 20)
        self.assertIn("主控 Agent", gen_skill.read_text(encoding="utf-8"))

        gen_cfg = json.loads((sandbox_generic / ".config" / "oi" / "config.json").read_text(encoding="utf-8"))
        self.assertEqual(gen_cfg["default_profile"], "openai")
        self.assertEqual(gen_cfg["profiles"]["openai"]["runner"], "codex")

    def test_bundle_install_grok_bot_workflows_and_claude_code_host(self) -> None:
        # 1. 新 Grok Bot 盒子（存在 ~/agent-data/workflows/）：真实目录落盘 SKILL.md / ADMIN.md
        grok_new = self.tmp / "grok_new"
        (grok_new / "agent-data" / "workflows").mkdir(parents=True)
        proc_grok1 = subprocess.run(
            [
                "bash",
                str(BUNDLE_PATH),
                "--preset",
                "deepseek",
                "--host",
                "grok-bot",
                "--skip-runner-install",
                "--skip-self-test",
            ],
            env={"HOME": str(grok_new), "PATH": "/usr/bin:/bin:/usr/local/bin"},
            capture_output=True,
            text=True,
            encoding="utf-8",
        )
        self.assertEqual(proc_grok1.returncode, 0, proc_grok1.stdout + proc_grok1.stderr)
        self.assertIn("Grok Workflows 目录", proc_grok1.stdout)
        self.assertIn("客户端技能列表确认", proc_grok1.stdout)

        ent_skill = grok_new / ".grok" / "skills" / "oi" / "SKILL.md"
        wf_oi_dir = grok_new / "agent-data" / "workflows" / "oi"
        wf_skill = wf_oi_dir / "SKILL.md"
        wf_admin = wf_oi_dir / "ADMIN.md"
        self.assertTrue(ent_skill.is_file() and wf_skill.is_file() and wf_admin.is_file())
        self.assertFalse(wf_oi_dir.is_symlink())
        self.assertLessEqual(len(ent_skill.read_text(encoding="utf-8").splitlines()), 20)
        self.assertLessEqual(len(wf_skill.read_text(encoding="utf-8").splitlines()), 20)

        # 2. 已有软链的 Grok Bot 盒子：重跑保持软链完好且不报错
        grok_link = self.tmp / "grok_link"
        (grok_link / ".grok" / "skills" / "oi").mkdir(parents=True)
        (grok_link / "agent-data" / "workflows").mkdir(parents=True)
        wf_link = grok_link / "agent-data" / "workflows" / "oi"
        wf_link.symlink_to(grok_link / ".grok" / "skills" / "oi")

        proc_grok2 = subprocess.run(
            [
                "bash",
                str(BUNDLE_PATH),
                "--preset",
                "deepseek",
                "--host",
                "grok-bot",
                "--skip-runner-install",
                "--skip-self-test",
            ],
            env={"HOME": str(grok_link), "PATH": "/usr/bin:/bin:/usr/local/bin"},
            capture_output=True,
            text=True,
            encoding="utf-8",
        )
        self.assertEqual(proc_grok2.returncode, 0, proc_grok2.stdout + proc_grok2.stderr)
        self.assertTrue(wf_link.is_symlink())
        self.assertTrue((wf_link / "SKILL.md").is_file())
        self.assertTrue((wf_link / "ADMIN.md").is_file())

        # 3. --host claude-code：通用版 SKILL.md 与 ADMIN.md 装至 ~/.claude/skills/oi/
        cc_home = self.tmp / "claude_code_home"
        cc_home.mkdir()
        proc_cc = subprocess.run(
            [
                "bash",
                str(BUNDLE_PATH),
                "--preset",
                "deepseek",
                "--host",
                "claude-code",
                "--skip-runner-install",
                "--skip-self-test",
            ],
            env={"HOME": str(cc_home), "PATH": "/usr/bin:/bin:/usr/local/bin"},
            capture_output=True,
            text=True,
            encoding="utf-8",
        )
        self.assertEqual(proc_cc.returncode, 0, proc_cc.stdout + proc_cc.stderr)
        cc_skill = cc_home / ".claude" / "skills" / "oi" / "SKILL.md"
        cc_admin = cc_home / ".claude" / "skills" / "oi" / "ADMIN.md"
        self.assertTrue(cc_skill.is_file() and cc_admin.is_file())
        self.assertLessEqual(len(cc_skill.read_text(encoding="utf-8").splitlines()), 20)
        self.assertIn("主控 Agent", cc_skill.read_text(encoding="utf-8"))

        # 4. --host antigravity（不传 --install-antigravity-agent）：自动附装 agent.md
        agy_home = self.tmp / "agy_home"
        agy_home.mkdir()
        proc_agy = subprocess.run(
            [
                "bash",
                str(BUNDLE_PATH),
                "--preset",
                "deepseek",
                "--host",
                "antigravity",
                "--skip-runner-install",
                "--skip-self-test",
            ],
            env={"HOME": str(agy_home), "PATH": "/usr/bin:/bin:/usr/local/bin"},
            capture_output=True,
            text=True,
            encoding="utf-8",
        )
        self.assertEqual(proc_agy.returncode, 0, proc_agy.stdout + proc_agy.stderr)
        self.assertTrue((agy_home / ".gemini" / "config" / "skills" / "oi" / "SKILL.md").is_file())
        self.assertTrue((agy_home / ".gemini" / "config" / "agents" / "oi" / "agent.md").is_file())

    def test_all_presets_default_to_standard_tier_and_fresh_models(self) -> None:
        mod = load_oi_module()
        presets = mod.PROVIDER_PRESETS
        self.assertEqual(len(presets), 18)
        for name, meta in presets.items():
            self.assertEqual(meta["tier"], "standard", f"预设 {name} 默认档位应为 standard")

        self.assertEqual(presets["deepseek"]["model"], "deepseek-flash")
        self.assertEqual(presets["stepfun-cn"]["model"], "step-5")
        self.assertEqual(presets["google-gemini"]["model"], "")
        self.assertEqual(presets["openai-codex"]["model"], "")
        self.assertEqual(presets["anthropic"]["model"], "")
        self.assertEqual(presets["glm-cn"]["model"], "glm-5.3")
        self.assertEqual(presets["kimi-cn"]["model"], "kimi-k3.1-pro")
        self.assertEqual(presets["minimax-cn"]["model"], "MiniMax-M4")
        self.assertEqual(presets["qwen-cn"]["model"], "auto")
        self.assertEqual(presets["volcengine-ark"]["model"], "ark-code-latest")

        # 确认 stepfun-cn 在顺序上已前置到开头区段
        keys = list(presets.keys())
        self.assertLess(keys.index("stepfun-cn"), keys.index("glm-cn"))

    def test_version_flag_and_show_config_version(self) -> None:
        ver_proc = self.run_oi(["--version"])
        self.assertEqual(ver_proc.returncode, 0, ver_proc.stdout + ver_proc.stderr)
        self.assertIn("oi 0.2.0", ver_proc.stdout)

        show_proc = self.run_oi(["--show-config"])
        self.assertEqual(show_proc.returncode, 0, show_proc.stdout + show_proc.stderr)
        self.assertIn("VERSION: 0.2.0", show_proc.stdout)


if __name__ == "__main__":
    unittest.main()
