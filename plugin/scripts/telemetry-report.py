#!/usr/bin/env python3
"""Summarise the slick plugin's local telemetry log.

    python3 -I telemetry-report.py [--log PATH] [--all-projects] [--session ID|latest] [--json]

Logs live under ${XDG_STATE_HOME:-~/.local/state}/slick-plugin/telemetry/, one file per project
(sha256 of the project directory). Default: this project (${CLAUDE_PROJECT_DIR:-cwd}); with
--all-projects, every project. Default scope: every
session. Reads only the log; prints skills loaded, checks run against not run (with reasons),
verdict counts, and the most frequent finding codes. Malformed lines are counted and skipped.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import sys
from collections import Counter
from pathlib import Path


def load(path: Path) -> tuple[list[dict], int]:
    records, bad = [], 0
    try:
        lines = path.read_text(encoding="utf-8").splitlines()
    except (OSError, UnicodeDecodeError):
        return [], 0
    for line in lines:
        if not line.strip():
            continue
        try:
            r = json.loads(line)
        except ValueError:
            bad += 1
            continue
        if isinstance(r, dict):
            records.append(r)
        else:
            bad += 1
    return records, bad


def summarise(records: list[dict]) -> dict:
    skills: Counter = Counter()
    run: Counter = Counter()
    not_run: Counter = Counter()
    reasons: Counter = Counter()
    verdicts: Counter = Counter()
    codes: Counter = Counter()
    cli: Counter = Counter()
    for r in records:
        ev, name = r.get("event"), str(r.get("name"))
        if ev == "skill_loaded":
            skills[name] += 1
        elif ev == "mcp_tool":
            if r.get("status") in ("not-run", "could-not-run"):
                not_run[name] += 1
                reasons[str(r.get("reason", "unspecified"))] += 1
            else:
                run[name] += 1
            if r.get("verdict"):
                verdicts[str(r["verdict"])] += 1
            for c in r.get("codes") or []:
                codes[str(c)] += 1
        elif ev == "slick_cli":
            cli[f"{name} exit={r.get('exit_code')}"] += 1
    return {
        "records": len(records),
        "sessions": len({r.get("session_id") for r in records}),
        "skills_loaded": dict(skills),
        "checks_run": dict(run),
        "checks_not_run": dict(not_run),
        "not_run_reasons": dict(reasons),
        "verdicts": dict(verdicts),
        "top_finding_codes": codes.most_common(10),
        "slick_cli": dict(cli),
    }


def show(title: str, d: dict | list) -> list[str]:
    items = d if isinstance(d, list) else sorted(d.items(), key=lambda kv: -kv[1])
    if not items:
        return [f"{title}: none"]
    return [f"{title}:"] + [f"  {k}  {v}" for k, v in items]


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--log", type=Path)
    ap.add_argument("--all-projects", action="store_true")
    ap.add_argument("--session", help="a session id, or 'latest'")
    ap.add_argument("--json", action="store_true")
    a = ap.parse_args(argv)
    xdg = os.environ.get("XDG_STATE_HOME")
    root = (Path(xdg) if xdg and os.path.isabs(xdg) else Path.home() / ".local/state") / "slick-plugin/telemetry"
    if a.log:
        logs = [a.log]
    elif a.all_projects:
        logs = sorted(root.glob("*.jsonl"))
    else:
        proj = os.path.realpath(os.environ.get("CLAUDE_PROJECT_DIR") or Path.cwd())
        logs = [root / (hashlib.sha256(proj.encode("utf-8", "replace")).hexdigest()[:16] + ".jsonl")]
    records, bad = [], 0
    for log in logs:
        r_, b_ = load(log)
        records += r_
        bad += b_
    if a.session == "latest" and records:
        a.session = str(records[-1].get("session_id"))
    if a.session:
        records = [r for r in records if str(r.get("session_id")) == a.session]
    s = summarise(records)
    s["malformed_lines_skipped"] = bad
    if a.json:
        print(json.dumps(s, indent=2))
        return 0
    if not records:
        print(f"no telemetry records in {', '.join(str(l) for l in logs) or root}" + (f" for session {a.session}" if a.session else ""))
        return 0
    print(f"slick telemetry: {s['records']} records, {s['sessions']} session(s), {bad} malformed line(s) skipped")
    for title, key in (("skills loaded", "skills_loaded"), ("checks run", "checks_run"),
                       ("checks NOT run", "checks_not_run"), ("not-run reasons", "not_run_reasons"),
                       ("verdicts", "verdicts"), ("top finding codes", "top_finding_codes"),
                       ("slick CLI runs", "slick_cli")):
        print("\n".join(show(title, s[key])))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
