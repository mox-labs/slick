#!/usr/bin/env python3
"""Tell Claude what a file will pass on, at the moment it reads or changes that file.

    python3 -I seam-hook.py        # PostToolUse on Skill, Read, Edit and Write; hook JSON on stdin

Measured: an agent that had loaded the design skill and then read a faulty registry or port in
order to add to it did not judge it (2 of 14 runs caught the fault). It was reading to fit in.
So the finding is put beside the file. It speaks only when component work is under way, which is
when `aces` or `crafting-rust` has loaded in this session or a component.plan.json sits above the file, and
it says each finding once a session.

It reads the one file and the plan above it, runs nothing from the project, and never blocks. What
it says is fixed text plus a line number and a name reduced to plain characters. Any failure is
silent: a hook must not break a session.
"""

from __future__ import annotations

import hashlib
import importlib.util
import json
import os
import re
import sys
from pathlib import Path

CHECKS = Path(__file__).resolve().parent.parent / "skills" / "aces" / "scripts"
PLAN = "component.plan.json"
MAX_BYTES, MAX_SAID = 400_000, 5


def load(name: str):
    spec = importlib.util.spec_from_file_location(name.replace("-", "_"), CHECKS / (name + ".py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def memory(session: str) -> Path:
    xdg = os.environ.get("XDG_STATE_HOME", "")
    base = Path(xdg) if os.path.isabs(xdg) else Path.home() / ".local" / "state"
    return base / "slick-plugin" / "seams" / (hashlib.sha256(session.encode()).hexdigest()[:16] + ".json")


def recall(store: Path) -> dict:
    try:
        return json.loads(store.read_text())
    except (OSError, ValueError):
        return {"working": False, "said": []}


def keep(store: Path, known: dict) -> None:
    store.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    store.write_text(json.dumps(known))


def plan_above(file: Path, project: Path) -> Path | None:
    for folder in file.parents:
        if (folder / PLAN).is_file():
            return folder / PLAN
        if folder == project:
            return None
    return None


def plain(text: object) -> str:
    return re.sub(r"[^\w.,:/@() -]", "?", str(text))[:200]


def main() -> str:
    event = json.loads(sys.stdin.read())
    given = event.get("tool_input") or {}
    store = memory(str(event.get("session_id", "")))
    known = recall(store)
    if event.get("tool_name") == "Skill":
        if str(given.get("skill", "")) in ("slick:aces", "slick:crafting-rust"):
            keep(store, {**known, "working": True})
        return ""

    project = Path(os.environ.get("CLAUDE_PROJECT_DIR") or event.get("cwd") or ".").resolve()
    file = Path(str(given.get("file_path", ""))).resolve()
    if file.suffix not in (".py", ".rs", ".ts", ".tsx") or not file.is_relative_to(project):
        return ""
    plan = plan_above(file, project)
    if not (plan or known["working"]) or file.stat().st_size > MAX_BYTES:
        return ""

    seams = load("seam-check")
    found = seams.judge(file.relative_to(project), file.read_text(encoding="utf-8"))
    if plan and sys.version_info < (3, 10):
        found.append({"kind": "not-run", "name": "plan", "line": 0,
                      "message": "the comparison with the plan did not run: it needs Python 3.10 or newer"})
    elif plan and event.get("tool_name") != "Read":
        here = str(file.relative_to(plan.parent))
        found += [f for f in load("component-gate").evaluate(plan)["findings"]
                  if f["file"] == here and f["kind"] in ("reach", "unplanned", "shared-file")]
    said = set(known["said"])
    fresh = [f for f in found if f"{file}|{f['kind']}|{f['name']}" not in said][:MAX_SAID]
    if not fresh:
        return ""
    keep(store, {**known, "said": sorted(said | {f"{file}|{f['kind']}|{f['name']}" for f in fresh})})
    lines = [f"- {'line %d: ' % f['line'] if f['line'] else ''}{seams.SAY[f['kind']].format(plain(f['name'])) if f['kind'] in seams.SAY else plain(f['message'])}"
             for f in fresh]
    return (f"slick, on {plain(file.relative_to(project))}:\n" + "\n".join(lines) +
            "\nWhatever is added here inherits a fault listed above. If it was already here, tell the person before building on it and "
            "let them choose: fix it first, or build around it knowing the cost. If it is new, fix it now. "
            "If it is deliberate, say what makes it so.")


if __name__ == "__main__":
    try:
        text = main()
        if text:
            print(json.dumps({"hookSpecificOutput": {"hookEventName": "PostToolUse", "additionalContext": text}}))
    except Exception:  # noqa: BLE001 - see the docstring
        pass
