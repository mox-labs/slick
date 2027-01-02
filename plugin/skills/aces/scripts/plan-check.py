#!/usr/bin/env python3
"""Check a component's plan before anything is built from it.

    python3 -I plan-check.py --new            # what a plan holds and why, then a blank one
    python3 -I plan-check.py PLAN.json [--json]

Exit 0: complete. Exit 1: findings. Exit 2: the plan could not be read.

For each expected change it also lists what would have to be checked again, which is a way to compare two plans.

A finding is something the plan leaves out or contradicts. A question is something the program
noticed and cannot judge: read it, answer it, move on.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path, PurePath

GUIDE = """\
A plan is where a design is still cheap to change. Fill it in this order, since each answer rests on
the one before. The blank below shows the fields of each row; any other field is refused, so that a
misspelt one is heard. The person has to be able to read all of it and disagree with it, and the same file
then checks the code.

component     its name.
for           who will build on it. Every cost below falls on them.
fits          what would make it wrong, one misfit each ("a misspelt option is ignored in silence").
              Each says how it is settled, by one of two: `test`, a command that fails when the misfit is there, or
              `ask`, a question for a reader who did not build it. The list is never finished.
changes       what is likely to change. The person usually knows these best: ask. `touches` names the
              parts each would change; `at` names the port where it arrives as something new. The best
              a change can do is touch no part (`[]`) and arrive at a port, which takes someone in that
              port's `others` to write it; when it is you, name the part it touches. `at` is empty for a change that
              arrives at no port.
things        the domain: each thing the component deals in, and what can be asked of it or done to it,
              in words that would stay true if every technology around it were replaced. Something with
              no operations is a field or a name, not a thing. Say what makes two of them the same one,
              which is seldom the file or message they came in: that can overlap the one before it.
ports         one for each conversation with something outside, named for its purpose. `[]` when there
              is none. The code is compared by name: `name` with the interface, each operation with its
              method, so "add(run)" is looked for as `add`.
  purpose       what the conversation is for, with no technology in it
  side          `driving` when the outside starts it (a person, a test, a scheduler), `driven` when the
                component does (a store, a clock, a model)
  in            the domain part, or the file in `extends`, that states it
  operations    each operation, with who fails without it. If nobody does, leave the operation out.
                Think of the most demanding user you expect: one it is too narrow for goes around it.
  fails         what can go wrong there, and what the other side is told, in the component's own words:
                a technology's own error let through has to be caught by name on the other side
  always        what holds whichever implementation stands there ("a run once added is returned by every
                later read"). These become the tests every adapter passes. A port for which none can
                be said in a sentence is not clear yet.
  leaves_out    what it deliberately does not carry, and where someone who needs that goes instead
  others        (may be empty) who, besides you, will write implementations. Names here make it an extension point;
                `[]` keeps it closed, which is easier to change later
  joins         for an extension point, and empty otherwise: what selects an implementation, what checks its settings, and
                what happens when two claim the same name
parts         the files, by what each hides.
  role          `domain` (the things, their rules, the ports), `adapter` (one technology behind a port;
                a command line is one, behind the driving port) or `root` (the one place that reads
                configuration, chooses the adapters and hands each what it needs)
  hides         the decision nobody outside it has to know. "How X is stored", not "the storage code"
  behind        for an adapter, and only for one: the port it serves, or a list of them when one
                technology keeps several promises. A driven port needs an adapter here or someone in `others`, which
                may be the caller who hands one in
  uses          parts it uses. Domain and adapters use only domain parts; the root may use any. Never in a
                loop (may be empty)
  imports       outside packages it may import, as the code spells them ("httpx", "serde", "node:fs"),
                `*` for any. A standard module that reaches outside is named too ("sqlite3", "urllib")
  fits, files   the misfits it answers for, and its source files, as paths or globs under this folder.
                Every misfit is answered for by some part
extends       files, each by its path, of an existing seam this work adds to (may be empty). The plan then
              covers the addition alone, each field in a line or two: its adapter, the port it serves, the things that
              cross it, what could go wrong, what may change. They are checked too, because an
              addition copies whatever is wrong with what it joins.
alternatives  the other divisions that were sketched: the changes each would keep cheap, and why it was not
              chosen. The first division to come to mind is only the first one. Empty when the work is small,
              easily undone or an addition to an existing seam; an invented one helps nobody.
"""

BLANK = {
    "component": "", "for": "",
    "fits": [{"id": "", "misfit": "", "test": ""}, {"id": "", "misfit": "", "ask": ""}],
    "changes": [{"id": "", "change": "", "touches": [], "at": ""}],
    "things": {"": ""},
    "ports": [{"name": "", "purpose": "", "side": "driven", "in": "", "operations": {"": ""}, "fails": "", "always": [""],
               "leaves_out": "", "others": [], "joins": ""}],
    "parts": [{"name": "", "role": "domain", "hides": "", "fits": [""], "files": [""], "uses": [], "imports": []},
              {"name": "", "role": "adapter", "behind": "", "hides": "", "fits": [], "files": [""], "uses": [""], "imports": [""]},
              {"name": "", "role": "root", "hides": "", "fits": [], "files": [""], "uses": [""], "imports": ["*"]}],
    "extends": [],
    "alternatives": [{"division": "", "keeps_cheap": [""], "why_not": ""}],
}

# field -> (type, required). A required list or string is not empty; `ports` may be, but is always said.
TOP = {"component": (str, True), "for": (str, True), "fits": (list, True), "changes": (list, True),
       "things": (dict, True), "ports": (list, False), "parts": (list, True), "extends": (list, False),
       "alternatives": (list, False)}
ROWS = {
    "fits": {"id": (str, True), "misfit": (str, True), "test": (str, False), "ask": (str, False)},
    "changes": {"id": (str, True), "change": (str, True), "touches": (list, False), "at": (str, False)},
    "ports": {"name": (str, True), "purpose": (str, True), "side": (str, True), "in": (str, True),
              "operations": (dict, True), "fails": (str, True), "always": (list, True), "leaves_out": (str, True),
              "others": (list, False), "joins": (str, False)},
    "parts": {"name": (str, True), "role": (str, True), "behind": ((str, list), False), "hides": (str, True),
              "fits": (list, False), "files": (list, True), "uses": (list, False), "imports": (list, False)},
    "alternatives": {"division": (str, True), "keeps_cheap": (list, False), "why_not": (str, True)},
}
KINDS = {list: "a list", dict: "an object", str: "a string"}
ROLES = ("domain", "adapter", "root")


def shape(obj: object, fields: dict, at: str, out: list[str]) -> bool:
    """Closed and typed: an unknown field is refused, so a misspelt one is never ignored."""
    if not isinstance(obj, dict):
        out.append(f"{at}: must be an object")
        return False
    before = len(out)
    out += [f"{at}: unknown field {k!r}; the fields are {', '.join(fields)}" for k in obj if k not in fields]
    for name, (kind, required) in fields.items():
        value = obj.get(name)
        if name in obj and not isinstance(value, kind):
            out.append(f"{at}.{name}: must be {KINDS[kind] if isinstance(kind, type) else ' or '.join(KINDS[k] for k in kind)}")
        elif required and not (value.strip() if isinstance(value, str) else value):
            out.append(f"{at}.{name}: is missing or empty")
        elif isinstance(value, list) and name not in ROWS and not all(isinstance(v, str) and v for v in value):
            out.append(f"{at}.{name}: must hold non-empty strings")
        elif isinstance(value, dict) and not all(k.strip() and isinstance(v, str) and v.strip() for k, v in value.items()):
            out.append(f"{at}.{name}: every entry needs a name and an answer, both in words")
    return len(out) == before


def cycle(uses: dict[str, list[str]]) -> list[str]:
    """One loop in the uses relation, or []."""
    done: set[str] = set()

    def walk(name: str, path: list[str]) -> list[str]:
        if name in path:
            return path[path.index(name):] + [name]
        if name in done:
            return []
        for other in uses.get(name, []):
            found = walk(other, path + [name])
            if found:
                return found
        done.add(name)
        return []

    return next((c for c in (walk(n, []) for n in uses) if c), [])


def words(text: str) -> set[str]:
    return set(re.findall(r"[a-z0-9]+", text.lower()))


def check_ports(plan: dict, parts: dict[str, dict], findings: list[str], questions: list[str]) -> None:
    """What the roles already decide: who may use whom, and what each port has to say for itself."""
    ports = {p["name"]: p for p in plan["ports"]}
    extends = plan.get("extends", [])
    behind: dict[str, list[str]] = {}
    for name, part in parts.items():
        role = part["role"]
        if role not in ROLES:
            findings.append(f"part {name}: role is one of {', '.join(ROLES)}, not {role!r}")
        if (role == "adapter") != bool(part.get("behind")):
            findings.append(f"part {name}: `behind` names the port an adapter serves, and only an adapter has one")
        elif role == "adapter":
            for served in [part["behind"]] if isinstance(part["behind"], str) else part["behind"]:
                behind.setdefault(served, []).append(name)
                if served not in ports:
                    findings.append(f"part {name}: there is no port {served!r}")
        for other in part.get("uses", []):
            if role != "root" and other in parts and parts[other]["role"] != "domain":
                findings.append(f"part {name} ({role}) uses {other} ({parts[other]['role']}): only the root may know "
                                "one, or replacing it reaches here. State what is needed as a port")
    roots = [n for n, p in parts.items() if p["role"] == "root"]
    if len(roots) > 1:
        findings.append(f"{', '.join(roots)} are all roots: one place chooses the adapters. "
                        "A command line or a web handler is an adapter, behind the port people drive the component by")
    if not extends:  # work that joins an existing seam finds the domain and the root already there
        if not any(p["role"] == "domain" for p in parts.values()):
            findings.append("no part holds the domain: say what stays true whatever technology is used")
        if any(ports[b]["side"] == "driven" for b in behind if b in ports) and not roots:
            questions.append("there are adapters and no root. Does whoever uses this library choose between them? If not, say which part does")

    for name, port in ports.items():
        at = f"port {name}"
        if port["side"] not in ("driving", "driven"):
            findings.append(f"{at}: side is driving or driven, by who starts the conversation")
        if parts.get(port["in"], {}).get("role") != "domain" and port["in"] not in extends:
            findings.append(f"{at}: `in` names the domain part, or the file in `extends`, that states it")
        if bool(port.get("others")) != bool(port.get("joins")):
            findings.append(f"{at}: an extension point needs both `others`, who will write for it, and `joins`, how "
                            "theirs is selected and what happens to a duplicate. Without a named author, keep it closed")
        if not port.get("others") and any(c.get("at") == name and not c.get("touches") for c in plan["changes"]):
            findings.append(f"{at}: a change arrives here and touches no part, so someone outside writes it. Name them in "
                            "`others`; if it is you, name the parts it touches")
        if port["side"] == "driven" and not behind.get(name) and not port.get("others"):
            findings.append(f"{at}: nothing stands behind it, here or from anyone named")
        landing = [c for c in plan["changes"] if c.get("at") == name or set(c.get("touches", [])) & set(behind.get(name, []))]
        if port["side"] == "driven" and not landing:
            questions.append(f"{at}: no expected change lands behind it. Which decision does it hide?")
        spoken = words(" ".join([name, port["purpose"], *port["operations"]]))
        for adapter in behind.get(name, []):
            for tech in sorted({w for i in parts[adapter].get("imports", []) for w in words(i)} & spoken):
                questions.append(f"{at} speaks of {tech!r}, which {adapter} imports: is it named for a technology, not a purpose?")
    outside = sorted({i for p in parts.values() if p["role"] == "domain" for i in p.get("imports", [])})
    if outside:
        questions.append(f"the domain imports {', '.join(outside)}: would replacing any of them be a change to the domain?")


def check(plan: object, root: Path) -> tuple[list[str], list[str]]:
    findings: list[str] = []
    questions: list[str] = []
    ok = shape(plan, TOP, "plan", findings)
    if isinstance(plan, dict):
        if "ports" not in plan:
            ok = False
            findings.append("plan.ports: say which conversations it has with anything outside, or [] when it has none")
        for field, fields in ROWS.items():
            rows = plan.get(field)
            for i, row in enumerate(rows if isinstance(rows, list) else []):
                ok = shape(row, fields, f"{field}[{i}]", findings) and ok
    if not ok:
        findings.append("plan-check.py --new prints every field, what it is for and a blank plan")
        return findings, questions  # the rest reads fields this pass could not vouch for

    fits = [f["id"] for f in plan["fits"]]
    changes = [c["id"] for c in plan["changes"]]
    ports = [p["name"] for p in plan["ports"]]
    parts = {p["name"]: p for p in plan["parts"]}

    def unknown(names: list[str], known, what: str, at: str) -> None:
        findings.extend(f"{at}: there is no {what} {n!r}" for n in names if n not in known)

    for what, names in (("fit", fits), ("change", changes), ("port", ports), ("part", [p["name"] for p in plan["parts"]])):
        findings += [f"{what} {n!r} is defined twice" for n in sorted({n for n in names if names.count(n) > 1})]
    for f in plan["fits"]:
        if bool(f.get("test")) == bool(f.get("ask")):
            findings.append(f"fit {f['id']}: needs one way to settle it, `test` or `ask`; without one nobody can say it failed")
    for c in plan["changes"]:
        touches = c.get("touches", [])
        unknown(touches, parts, "part", f"change {c['id']}")
        unknown([c["at"]] if c.get("at") else [], ports, "port", f"change {c['id']}")
        if not touches and not c.get("at"):
            findings.append(f"change {c['id']}: say which parts it touches, or the port it arrives `at`")
        if len(set(touches)) > 1:
            questions.append(f"change {c['id']} touches {', '.join(touches)}: which one part could hide it?")
    if not plan.get("alternatives") and not plan.get("extends"):
        questions.append("only one division was looked at. Is it small, or easily undone? If not, sketch one that differs in kind")
    held = {f for p in parts.values() for f in p.get("fits", [])}
    for p in parts.values():
        unknown(p.get("fits", []), fits, "fit", f"part {p['name']}")
        unknown(p.get("uses", []), parts, "part", f"part {p['name']}")
    findings += [f"fit {f}: no part answers for it" for f in fits if f not in held]
    loop = cycle({n: p.get("uses", []) for n, p in parts.items()})
    if loop:
        findings.append(f"parts use each other in a loop: {' -> '.join(loop)}; none of them can be tested or replaced alone")
    for path in [f for p in parts.values() for f in p["files"]] + plan.get("extends", []):
        if PurePath(path).is_absolute() or ".." in PurePath(path).parts:
            findings.append(f"{path}: must stay under the plan's own folder; put the plan where it covers every file")
    findings += [f"extends: {e} does not exist" for e in plan.get("extends", []) if not (root / e).is_file()]
    check_ports(plan, parts, findings, questions)
    return findings, questions


def again(plan: dict) -> list[dict]:
    """What each expected change makes somebody check again. It stops at a port that did not move: that is
    what a port is for, and it is only true where the port's `always` are tests that run."""
    parts = {p["name"]: p for p in plan["parts"]}
    states = {p["name"]: p["in"] for p in plan["ports"]}
    rows = []
    for change in plan["changes"]:
        todo = [n for n in change.get("touches", []) if n in parts]
        sure, moved = set(todo), set()
        while todo:
            name = todo.pop()
            if parts[name]["role"] != "domain":
                continue  # an adapter's users meet its port; nothing uses the root
            stated = name in states.values()
            for user in (n for n, p in parts.items() if name in p.get("uses", []) and n not in sure):
                if stated and parts[user]["role"] != "domain":
                    moved.add(user)
                else:
                    sure.add(user)
                    todo.append(user)
        behind = {n: [b] if isinstance(b := parts[n].get("behind", []), str) else b for n in sure}
        tests = {b for served in behind.values() for b in served if b in states} | ({change["at"]} if change.get("at") else set())
        rows.append({"change": change["id"], "parts": sorted(sure), "of": len(parts),
                     "port_tests": sorted(tests), "if_a_port_moves": sorted(moved - sure)})
    return rows


def main(argv: list[str]) -> int:
    if argv == ["--new"]:
        print(GUIDE)
        print(json.dumps(BLANK, indent=2))
        return 0
    paths = [a for a in argv if a != "--json"]
    if len(paths) != 1 or paths[0].startswith("-"):
        print(__doc__)
        return 0 if paths in (["-h"], ["--help"]) else 2
    path = Path(paths[0])
    try:
        plan = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as e:
        print(json.dumps({"check": "plan", "rung": "builtin", "errors": [str(e)]}) if "--json" in argv else f"ERROR: {e}")
        return 2
    findings, questions = check(plan, path.resolve().parent)
    rows = [] if findings else again(plan)
    if "--json" in argv:
        print(json.dumps({"check": "plan", "rung": "builtin", "findings": findings, "questions": questions, "again": rows, "errors": []}, indent=2))
    else:
        for f in findings:
            print(f"- {f}")
        for q in questions:
            print(f"? {q}")
        for r in rows:
            line = f"~ {r['change']}: check again {len(r['parts'])} of {r['of']} parts ({', '.join(r['parts']) or 'none'})"
            line += f"; run the tests of {', '.join(r['port_tests'])}" if r["port_tests"] else ""
            print(line + (f"; if a port moves, also {', '.join(r['if_a_port_moves'])}" if r["if_a_port_moves"] else ""))
        print(f"plan-check: {len(findings)} finding(s), {len(questions)} question(s)")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
