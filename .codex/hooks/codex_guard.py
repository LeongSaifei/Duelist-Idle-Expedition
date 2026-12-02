#!/usr/bin/env python3
"""Project-level OpenAI Codex lifecycle guardrail (.codex/hooks.json).

Handles:
  - session-start: injects concise mandatory rules into Codex context and checks git hooksPath.
  - pre-tool:      blocks Bash commands that bypass git hooks (--no-verify) or loosen ratchets (--allow-increase).
  - stop:          runs fast (<2s) engineering, UID, diff, and monotonic ratchet gates before Codex finishes a turn.

Exit codes follow Codex hooks contract:
  0 = allow / pass
  2 = block tool call or halt Stop with stderr feedback fed back to Codex
"""
from __future__ import annotations

import json
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]

BLOCKED_SHELL_PATTERNS = (
    (re.compile(r"\bgit\s+(?:commit|push|merge)\b[^\n]*--no-verify\b"),
     "Blocked: --no-verify is forbidden. Fix the failing .githooks check instead of bypassing hooks."),
    (re.compile(r"\bgit\s+commit\b[^\n]*\s-[a-zA-Z]*n[a-zA-Z]*\b"),
     "Blocked: git commit -n (--no-verify) is forbidden. Run the pre-commit gate cleanly."),
    (re.compile(r"check_engineering_standards\.py[^\n]*--allow-increase\b"),
     "Blocked: --allow-increase is reserved for human maintainers. Fix the regression instead of raising ratchets."),
    (re.compile(r"(?:>|tee)\s+[^\n]*standards_ratchet\.json\b"),
     "Blocked: do not overwrite tools/standards_ratchet.json directly. Use `python3 tools/check_engineering_standards.py --update-ratchet` only when metrics decrease."),
)

CODE_PREFIXES = ("scripts/", "data/", "assets/", "docs/", "tools/", "scenes/", "tests/", "project.godot")


def _read_payload() -> dict:
    if sys.stdin is None or sys.stdin.isatty():
        return {}
    raw = sys.stdin.read().strip()
    if not raw:
        return {}
    try:
        data = json.loads(raw)
        return data if isinstance(data, dict) else {}
    except json.JSONDecodeError:
        return {}


def check_shell_command(command: str) -> str | None:
    """Return a block reason if `command` attempts to bypass repository gates."""
    for pattern, reason in BLOCKED_SHELL_PATTERNS:
        if pattern.search(command):
            return reason
    return None


def _extract_command(payload: dict) -> str:
    tool_call = payload.get("toolCall")
    if isinstance(tool_call, dict):
        tc_args = tool_call.get("args")
        if isinstance(tc_args, dict):
            for key in ("CommandLine", "command", "cmd", "script"):
                val = tc_args.get(key)
                if isinstance(val, str) and val.strip():
                    return val
    tool_input = payload.get("tool_input") or payload.get("input") or {}
    if isinstance(tool_input, dict):
        for key in ("CommandLine", "command", "cmd", "script"):
            val = tool_input.get(key)
            if isinstance(val, str) and val.strip():
                return val
    if isinstance(payload.get("command"), str):
        return payload["command"]
    return ""


def build_session_start_message() -> str:
    hooks_path = ""
    proc = subprocess.run(["git", "config", "--get", "core.hooksPath"], cwd=ROOT, capture_output=True, text=True)
    if proc.returncode == 0:
        hooks_path = proc.stdout.strip()
    hook_note = (
        f"Git hooks active (core.hooksPath={hooks_path})."
        if hooks_path == ".githooks"
        else "WARNING: run `python3 tools/install_hooks.py` to activate shared .githooks across worktrees."
    )
    return (
        "[Expedition Guild Guardrails] Follow AGENTS.md (and subdirectory AGENTS.md) strictly.\n"
        f"- {hook_note}\n"
        "- Fast context lookup: read `llms.txt` (~83-line map) or run `python3 tools/doc_context.py <path-or-symbol>` before scanning docs/.\n"
        "- Project skills in `.agents/skills/`: `add-gameplay-action`, `add-content-entity`, `add-ui-page`, `sprite-forge`, `verify-and-deliver`.\n"
        "- Never add Autoloads, never bypass hooks (--no-verify), never raise tools/standards_ratchet.json, and always pair new scripts/**/*.gd with .gd.uid via Godot --import.\n"
        "- Sync generated docs (`python3 tools/sync_docs_generated.py`) when APIs/data/docs change; before reporting completion, run `python3 tools/run_qa.py` and attach the Receipt 2.0 summary for HEAD."
    )


def _handle_session_start(protocol: str = "codex") -> int:
    msg = build_session_start_message()
    if protocol == "antigravity":
        print(json.dumps({"injectSteps": [{"systemMessage": {"systemMessage": msg}}]}, ensure_ascii=False))
    else:
        print(msg)
    return 0


def _handle_pre_tool(payload: dict, protocol: str = "codex") -> int:
    cmd = _extract_command(payload)
    if not cmd:
        if protocol == "antigravity":
            print(json.dumps({"decision": "allow"}))
        return 0
    reason = check_shell_command(cmd)
    if reason:
        if protocol == "antigravity":
            print(json.dumps({"decision": "deny", "reason": reason}, ensure_ascii=False))
            return 0
        print(reason, file=sys.stderr)
        return 2
    if protocol == "antigravity":
        print(json.dumps({"decision": "allow"}))
    return 0


def _changed_files() -> list[str]:
    proc = subprocess.run(["git", "status", "--porcelain"], cwd=ROOT, capture_output=True, text=True)
    if proc.returncode != 0:
        return []
    files: list[str] = []
    for line in proc.stdout.splitlines():
        if len(line) >= 4:
            path = line[3:].strip()
            if " -> " in path:
                path = path.split(" -> ", 1)[1]
            files.append(path)
    return files


def _handle_stop(payload: dict, protocol: str = "codex") -> int:
    # Avoid infinite loops or blocking while waiting on async background tasks / cancellations.
    if protocol == "antigravity":
        term = str(payload.get("terminationReason", "NO_TOOL_CALL"))
        fully_idle = bool(payload.get("fullyIdle", True))
        exec_num = int(payload.get("executionNum", 1) or 1)
        if term != "NO_TOOL_CALL" or not fully_idle or exec_num > 2:
            print(json.dumps({"decision": "allow"}))
            return 0
    elif payload.get("stop_hook_active"):
        return 0
    changed = _changed_files()
    if not any(f.startswith(CODE_PREFIXES) for f in changed):
        if protocol == "antigravity":
            print(json.dumps({"decision": "allow"}))
        return 0

    failures: list[str] = []
    checks = [
        ("git diff --check", ["git", "diff", "--check"]),
        ("engineering_standards", [sys.executable, "tools/check_engineering_standards.py"]),
        ("ratchet_monotonic", [sys.executable, "tools/check_ratchet_monotonic.py"]),
        ("data_json_format", [sys.executable, "tools/format_data_json.py", "--check"]),
        ("content_pipeline", [sys.executable, "tools/check_content_pipeline.py"]),
        ("characters", [sys.executable, "tools/check_characters.py"]),
        ("tooltip_policy", [sys.executable, "tools/check_tooltip_policy.py"]),
        ("glossary", [sys.executable, "tools/check_glossary.py", "--docs"]),
        ("docs_health", [sys.executable, "tools/check_docs_health.py", "--check-generated"]),
    ]
    if any(f.startswith("assets/") for f in changed):
        checks.append(("asset_layout", [sys.executable, "tools/check_asset_layout.py"]))
    for label, cmd in checks:
        proc = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
        if proc.returncode != 0:
            detail = (proc.stdout + "\n" + proc.stderr).strip()
            failures.append(f"[{label}]\n{detail}")

    if failures:
        msg = (
            "Stop Gate blocked completion — fix the following engineering/ratchet/docs violations before finishing:\n\n"
            + "\n\n".join(failures)
        )
        if protocol == "antigravity":
            print(json.dumps({"decision": "continue", "reason": msg}, ensure_ascii=False))
            return 0
        print(msg, file=sys.stderr)
        return 2
    if protocol == "antigravity":
        print(json.dumps({"decision": "allow"}))
        return 0
    impact = subprocess.run([sys.executable, "tools/check_docs_health.py", "--changed"], cwd=ROOT, capture_output=True, text=True)
    if impact.returncode == 0 and impact.stdout.strip():
        print(impact.stdout.strip())
    return 0


def main(argv: list[str] | None = None) -> int:
    raw_args = list(argv if argv is not None else sys.argv[1:])
    protocol = "codex"
    if len(raw_args) >= 2 and raw_args[0] == "--protocol":
        protocol = raw_args[1]
        raw_args = raw_args[2:]
    mode = raw_args[0] if raw_args else "session-start"
    payload = _read_payload()
    if mode == "session-start":
        return _handle_session_start(protocol=protocol)
    if mode == "pre-tool":
        return _handle_pre_tool(payload, protocol=protocol)
    if mode == "stop":
        return _handle_stop(payload, protocol=protocol)
    print(f"Unknown codex_guard mode: {mode}", file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
