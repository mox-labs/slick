#!/usr/bin/env python3
"""What did a change really touch? Compares two copies of a component, part by part.

    python3 -I change-check.py PLAN.json --before DIR [--change ID] [--json]

PLAN.json sits in the changed copy; DIR is the same folder as it was before. A plan claims where each
expected change will land. This reads where it did: which parts were edited, and whether a port moved.
With --change, it holds the result against what the plan said of that change. Tests are not counted.
It runs nothing from either copy.

A question names a port it could not compare, which is not a clean result for that port.

Exit 0: no finding. Exit 1: findings. Exit 2: could not judge.
"""

from __future__ import annotations

import argparse
import importlib.util
import json
import sys
from pathlib import Path

spec = importlib.util.spec_from_file_location("component_gate", Path(__file__).with_name("component-gate.py"))
gate = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gate)


def measure(plan: dict, before: Path, after: Path) -> dict:
    """Parts edited, parts added to, files outside every part, and how each port moved."""
    parts = {p["name"]: p["files"] for p in plan["parts"]}
    sides = [{n: gate.files_of(root, globs) for n, globs in parts.items()} for root in (before, after)]
    read = lambda root, f: (root / f).read_bytes() if (root / f).is_file() else None  # noqa: E731
    edited, added = {}, {}
    for name in parts:
        both = sorted({*sides[0][name], *sides[1][name]})
        edited[name] = [str(f) for f in both if read(before, f) is not None and read(before, f) != read(after, f)]
        added[name] = [str(f) for f in both if read(before, f) is None]
    held = {f for files in sides[1].values() for f in files}
    everything = lambda root: set(gate.files_of(root, ["**/*"]))  # noqa: E731
    loose = [str(f) for f in sorted(everything(after) - held) if read(before, f) != read(after, f)]
    ports = {}
    for port in plan["ports"]:
        old, new = (gate.declared(port["name"], gate.stated_in(plan, port, built, root), root)
                    for built, root in zip(sides, (before, after)))
        if old is None:
            ports[port["name"]] = None
        elif old != new:
            new = new or {}  # a port that is gone took its operations with it
            ports[port["name"]] = {"added": sorted(new.keys() - old.keys()), "removed": sorted(old.keys() - new.keys()),
                                   "altered": sorted(n for n in old.keys() & new.keys() if old[n] != new[n])}
    return {"edited": {n: f for n, f in edited.items() if f}, "added": {n: f for n, f in added.items() if f},
            "outside": loose, "ports": ports,
            "new_parts": [n for n in parts if not sides[0][n]]}


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("plan", type=Path)
    ap.add_argument("--before", type=Path, required=True)
    ap.add_argument("--change")
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args(argv)
    after, before = args.plan.resolve().parent, args.before.resolve()
    try:
        plan = json.loads(args.plan.read_text(encoding="utf-8"))
        problems, _ = gate.plans.check(plan, after)
        change = next((c for c in plan["changes"] if c["id"] == args.change), None) if not problems and args.change else None
        if problems or not before.is_dir() or (args.change and not change):
            raise ValueError("; ".join(problems) or (f"{before} is not a folder" if not before.is_dir() else f"the plan has no change {args.change!r}"))
        out = measure(plan, before, after)
    except (OSError, ValueError, SyntaxError) as e:
        print(json.dumps({"check": "change", "rung": "builtin", "errors": [str(e)]}) if args.json else f"ERROR: {e}")
        return 2
    findings = [f"port {n} moved: " + ", ".join(f"{k} {', '.join(v)}" for k, v in m.items() if v) + ". Everyone behind it is owed an edit"
                for n, m in out["ports"].items() if m]
    if change:
        arrived = {p["name"] for p in plan["parts"] if p["name"] in out["new_parts"] and change.get("at") and
                   change["at"] in ([p["behind"]] if isinstance(p.get("behind"), str) else p.get("behind", []))}  # what the port is for
        reached = {n: out["edited"].get(n, []) + out["added"].get(n, []) for n in {*out["edited"], *out["added"]} - arrived}
        findings += [f"part {n} was changed, and the plan did not expect {change['id']!r} to reach it: {', '.join(files)}"
                     for n, files in sorted(reached.items()) if files and n not in change.get("touches", [])]
        if out["outside"]:
            findings.append(f"changed with no part to claim it, so the plan cannot say whether it was expected: {', '.join(out['outside'])}")
    questions = [f"port {n}: not found by name in the copy before, so not compared" for n, m in out["ports"].items() if m is None]
    if args.json:
        print(json.dumps({"check": "change", "rung": "builtin", **out, "findings": findings, "questions": questions, "errors": []}, indent=2))
    else:
        print(f"edited   {', '.join(out['edited']) or 'no existing part'}")
        print(f"added    {', '.join(f for files in out['added'].values() for f in files) or 'nothing inside a part'}")
        print(f"outside  {', '.join(out['outside']) or 'nothing'}")
        for f in findings:
            print(f"- {f}")
        for q in questions:
            print(f"? {q}")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
