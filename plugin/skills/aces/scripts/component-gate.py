#!/usr/bin/env python3
"""One round of evaluation: does what was built still match its plan?

    python3 -I component-gate.py PLAN.json [--json]

Runs the plan check, the import rules read from the plan, and the seam check over every file the
plan names and every file it extends. Then compares with the last round, because the useful
question after a fix is what changed:

    build    findings remain; fix them and run this again
    replan   the same finding survived a change to the files: the plan is likelier wrong than the code
    ask      three changed rounds in a row had findings: take it to the person
    review   nothing left that a program can find; what remains is listed for tests and a reader

`review` is not a pass. A program sees shapes and imports, never whether the design is right.
This runs no command from the plan: the tests it lists are for you to run.

Exit 0: review. Exit 1: findings. Exit 2: it could not run or could not judge every file.
The rounds are kept under ${XDG_STATE_HOME:-~/.local/state}/slick-plugin/loops/, outside the project.
"""

from __future__ import annotations

import ast
import hashlib
import importlib.util
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
LANGUAGE = {".py": "python", ".rs": "rust", ".ts": "typescript", ".tsx": "typescript"}
SKIP = {"node_modules", ".venv", "venv", "target", ".git", "__pycache__", "dist", "build",
        "gen", "generated"}  # nobody edits generated code, so a finding in it has no one to act on it
ROUNDS = 3


def sibling(name: str):
    spec = importlib.util.spec_from_file_location(name.replace("-", "_"), HERE / (name + ".py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


plans, seams = sibling("plan-check"), sibling("seam-check")
layers = seams.layers
MODULE = {"python": (layers.py_module_path, "."), "rust": (layers.rust_module_path, "::"),
          "typescript": (layers.ts_module_path, "/")}
# Part of Python's library, and still a technology: a part that talks to one says so in `imports`.
OUTSIDE = {"sqlite3", "dbm", "socket", "ssl", "socketserver", "http", "urllib", "xmlrpc", "ftplib", "smtplib", "imaplib", "poplib",
           "subprocess", "webbrowser", "curses", "tkinter"}
if sys.version_info < (3, 10):
    print("ERROR: not run: this check needs Python 3.10 or newer")
    sys.exit(2)
STANDARD = {"python": sorted(sys.stdlib_module_names - OUTSIDE), "rust": ["std", "core", "alloc", "clippy", "rustfmt"], "typescript": []}


# What a project already has or publishes, the tool that reads it, and how to run it. These see what
# the checks here cannot: the project's own recorded rules, and a change that breaks a caller.
# Some build the project, which runs its code, so they are listed for you to run and never run here.
TOOLS = [
    (".semgrep", "semgrep", "semgrep scan --config .semgrep --error --metrics off", "the project's own rules"),
    ("sgconfig.yml", "ast-grep", "ast-grep scan", "the project's own rules"),
    (".importlinter", "lint-imports", "lint-imports", "the project's own import contracts"),
    ("tach.toml", "tach", "tach check", "the project's own module boundaries"),
    (".dependency-cruiser.*", "depcruise", "depcruise .", "the project's own import rules"),
    ("buf.yaml", "buf", "buf breaking --against '.git#branch=main'", "a proto change that breaks a reader"),
    ("Cargo.toml", "cargo-semver-checks", "cargo semver-checks --baseline-rev <last release>", "a Rust API change that breaks a caller"),
    ("pyproject.toml", "griffe", "griffe check <package> --against <last release>", "a Python API change that breaks a caller"),
]


def tools_for(root: Path) -> list[dict]:
    """The tools this project has a use for, looking up to the repository's root."""
    folders = [root, *root.parents]
    top = next((i for i, d in enumerate(folders) if (d / ".git").exists()), 0)
    return [{"run": run, "sees": sees, "installed": shutil.which(binary) is not None, "in": str(where)}
            for sign, binary, run, sees in TOOLS
            for where in [next((d for d in folders[:top + 1] if any(d.glob(sign))), None)] if where]


def files_of(root: Path, globs: list[str]) -> list[Path]:
    """Source files matching the globs, relative to the root, without tests or vendored code. A
    link that leads out of the root is not followed: the plan is the project's text, not the user's."""
    hits = {p.relative_to(root) for g in globs for p in root.glob(g) if p.is_file() and p.resolve().is_relative_to(root)}
    return sorted(p for p in hits if p.suffix in LANGUAGE and not SKIP & set(p.parts) and not seams.is_test(p))


def modules(files: list[Path], language: str) -> set[str]:
    path_of, sep = MODULE[language]
    return {sep.join(path_of(f)) for f in files if path_of(f)}


def layer_map(plan: dict, built: dict[str, list[Path]], language: str, extends: list[Path]) -> dict:
    """The import rules the plan already states: a part reaches itself, what it uses, its imports and
    the seam the plan extends."""
    own = {name: [f for f in files if LANGUAGE[f.suffix] == language] for name, files in built.items()}
    seam = [f for f in extends if LANGUAGE[f.suffix] == language]
    rows = []
    for part in plan["parts"]:
        if own[part["name"]]:
            known = {part["name"], *part.get("uses", [])}
            mine = [f for name in known for f in own[name]] + seam
            strangers = [f for name, files in own.items() if name not in known for f in files]
            reach, sep = modules(mine, language), MODULE[language][1]
            # A package's root file names everything beneath it, so what lies there and is not for this part is denied.
            deny = {m for m in modules(strangers, language) if not any(r == m or r.startswith(m + sep) for r in reach)}
            allow = set(part.get("imports", [])) | set(STANDARD[language]) | reach
            rows.append({"name": part["name"], "files": [str(f) for f in own[part["name"]]], "allow": sorted(allow), "deny": sorted(deny)})
    return {"language": language, "scan": [f for r in rows for f in r["files"]], "layers": rows}


def reaches(plan: dict, built: dict[str, list[Path]], language: str, root: Path, extends: list[Path]) -> tuple[list[dict], list[str]]:
    with tempfile.NamedTemporaryFile("w", suffix=".json") as f:
        json.dump(layer_map(plan, built, language, extends), f)
        f.flush()
        run = subprocess.run([sys.executable, "-I", str(HERE / "layer-check.py"), f.name, "--root", str(root), "--json"],
                             capture_output=True, text=True, timeout=120)
    try:
        report = json.loads(run.stdout)
    except ValueError:
        return [], [f"layer-check gave no report for {language}"]
    return [{"file": r["file"], "line": r["line"], "kind": "reach", "name": r["path"],
             "message": f"part {r['layer']} imports {r['path']}, which the plan does not allow it. "
                        "Move the code, or change the plan and say why."} for r in report["findings"]], report["errors"]


def past(text: str, i: int, pair: str) -> int:
    """The index after the bracket pair opening at `i`; the `>` of an arrow closes nothing."""
    depth = 0
    for j in range(i, len(text)):
        depth += (text[j] == pair[0]) - (text[j] == pair[1] and not (pair == "<>" and text[j - 1] in "-="))
        if depth == 0:
            return j + 1
    return len(text)


def bare(text: str) -> str:
    """The text without its type arguments: `Store<Run>` is a Store, and not a Run."""
    at = text.find("<")
    return text if at < 0 else text[:at] + " " + bare(text[past(text, at, "<>"):])


def until(text: str, i: int, stops: str) -> int:
    """The first of `stops` from `i` that no bracket, angle brackets included, encloses."""
    while i < len(text) and text[i] not in stops:
        pair = next((p for p in ("()", "[]", "<>", "{}") if p[0] == text[i]), None)
        i = past(text, i, pair) if pair else i + 1
    return i


# Comments, or a string to keep, since in TypeScript a string may be a type.
TS_COMMENT = re.compile(r"""("(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*')|`(?:\\.|[^`\\])*`|//[^\n]*|/\*.*?\*/""", re.S)
TS_MASK = str.maketrans("(){}[]<>;,|&:", "⟮⟯⦃⦄⟦⟧‹›;,¦&:")  # a bracket inside a string opens nothing
TS_MEMBER = re.compile(r"\s*(?:(?:abstract|public|protected|readonly|async|static)\s+)*(\w+)\??\s*")


def members(body: str, language: str) -> dict[str, str]:
    """The operations in the body of a Rust trait or a TypeScript interface, each with its signature."""
    out, i = {}, 0
    if language == "rust":
        for m in re.finditer(r"((?:async\s+|unsafe\s+)*)\bfn\s+(\w+)", body):
            if m.start() >= i:  # not inside the default body just passed
                end = until(body, m.end(), "{;")
                out[m[2]] = " ".join((m[1] + body[m.start(2):end]).split())
                i = past(body, end, "{}") if body[end:end + 1] == "{" else end
        return out
    # A line that stops at a colon, or starts with | or &, is one statement with its neighbour.
    body = re.sub(r"\n\s*(?=[|&])", " ", re.sub(r"(?:(?<=[:|&])|(?<==>))\s*\n\s*", " ", body))
    while i < len(body):
        end = until(body, i, ";\n,")
        piece, i = body[i:end], end + 1
        m = TS_MEMBER.match(piece)
        if not m or m[1] == "constructor" or piece.lstrip().startswith("private"):
            continue
        at = m.end()
        if field := piece[at:at + 1] == ":":
            at += 1 + len(piece[at + 1:]) - len(piece[at + 1:].lstrip())
        if piece[at:at + 1] == "<":
            at = past(piece, at, "<>")
        called = piece[at:].lstrip().startswith("(")
        if called and (not field or piece[past(piece, piece.index("(", at), "()"):].lstrip().startswith("=>")):
            brace = re.search(r"(?<![:|&>,(<\[\s])\s*\{|(?<=[^=]>)\s*\{", piece[at:])  # a body, not an object type
            out[m[1]] = " ".join(piece[m.start(1):at + brace.start() if brace else None].split())
    return out


def declared(name: str, files: list[Path], root: Path) -> dict[str, str] | None:
    """A port's operations as the code states them, with those it inherits from types in the same
    files, or None when nothing there has its name. Python by AST; Rust and TypeScript by pattern."""
    plain = lambda s: re.sub(r"[^a-z0-9]", "", s.lower())  # noqa: E731
    types: dict[str, tuple[list[str], dict[str, str]]] = {}  # name -> what it extends, its own operations
    for f in files:
        text, language = (root / f).read_text(encoding="utf-8"), LANGUAGE[f.suffix]
        if language == "python":
            for c in (n for n in ast.walk(ast.parse(text)) if isinstance(n, ast.ClassDef)):
                own: dict[str, str] = {}
                for n in c.body:  # an overloaded method is stated more than once, and all of it counts
                    if isinstance(n, (ast.FunctionDef, ast.AsyncFunctionDef)) and (n.name == "__call__" or not n.name.startswith("_")):
                        how = [ast.unparse(d) for d in n.decorator_list if ast.unparse(d) in ("property", "staticmethod", "classmethod")]
                        how += ["async"] if isinstance(n, ast.AsyncFunctionDef) else []
                        own[n.name] = own.get(n.name, "") + f"{' '.join([*how, n.name])}({ast.unparse(n.args)}) -> {ast.unparse(n.returns) if n.returns else ''};"
                types[c.name] = ([re.split(r"\[", ast.unparse(b))[0].split(".")[-1] for b in c.bases], own)
            continue
        text = layers.rust_strip(text) if language == "rust" else TS_COMMENT.sub(lambda m: m[1].translate(TS_MASK) if m[1] else " ", text)
        for m in re.finditer(r"\b(trait)\s+(\w+)" if language == "rust" else r"\b(interface|abstract\s+class|type)\s+(\w+)", text):
            at = past(text, m.end(), "<>") if text[m.end():m.end() + 1] == "<" else m.end()
            brace = until(text, at, "{;")
            head = text[at:brace]
            if text[brace:brace + 1] == "{" and (m[1] != "type" or re.fullmatch(r"\s*=\s*&?\s*([\w<>\[\], .|]+&\s*)*", head)):
                shut = past(text, brace, "{}")
                if m[1] == "type" and (more := re.match(r"(\s*&\s*[\w.]+(<[^;{}]*>)?)+", text[shut:])):
                    head += " " + more[0]
                types[m[2]] = (re.findall(r"\w+", bare(re.split(r"\bwhere\b", head)[0])), members(text[brace + 1:shut - 1], language))

    def operations(n: str, seen: tuple = ()) -> dict[str, str]:
        out: dict[str, str] = {}
        for base in types[n][0]:
            if base in types and base not in (*seen, n):
                out |= operations(base, (*seen, n))
        return out | types[n][1]

    return next((operations(n) for n in types if plain(n) == plain(name)), None)


def stated_in(plan: dict, port: dict, built: dict[str, list[Path]], root: Path) -> list[Path]:
    return built[port["in"]] if port["in"] in built else files_of(root, [port["in"]])


def port_drift(plan: dict, built: dict[str, list[Path]], root: Path) -> tuple[list[dict], list[str]]:
    """Each port in the code against the plan, where every operation has someone who needs it."""
    findings, questions = [], []
    for port in plan["ports"]:
        files = stated_in(plan, port, built, root)
        if not files:
            if port["in"] not in built:
                questions.append(f"port {port['name']}: {port['in']} is not Python, Rust or TypeScript, so its operations were not compared")
            continue
        code = declared(port["name"], files, root)
        if code is None:
            questions.append(f"port {port['name']}: nothing of that name in {port['in']}, so its operations were not compared")
            continue
        planned = {n for text in port["operations"] for n in re.findall(r"(\w+)\s*\(", text) or re.findall(r"\w+", text)[:1]}
        say = {n: f"port {port['name']} has `{n}` in the code and not in the plan. Who fails without it? Name them, or take it out" for n in code.keys() - planned}
        say |= {n: f"port {port['name']} plans `{n}`, which the code does not have" for n in planned - code.keys()}
        findings += [{"file": str(files[0]), "line": 0, "kind": "port", "name": f"{port['name']}.{n}", "message": m} for n, m in sorted(say.items())]
    return findings, questions


def evaluate(path: Path) -> dict:
    root = path.resolve().parent
    out: dict = {"check": "component-gate", "rung": "builtin", "findings": [], "questions": [], "tests": [], "asks": [], "tools": tools_for(root), "errors": []}
    try:
        plan = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as e:
        out["errors"].append(f"cannot read the plan: {e}")
        return out
    findings, out["questions"] = plans.check(plan, root)
    out["findings"] = [{"file": path.name, "line": 0, "kind": "plan", "name": m, "message": m} for m in findings]
    if findings:
        out["digest"] = hashlib.sha256(path.read_bytes()).hexdigest()
        return out  # code judged against a plan that contradicts itself would only confuse

    out["tests"] = [{"fit": f["id"], "misfit": f["misfit"], "run": f["test"]} for f in plan["fits"] if f.get("test")]
    out["asks"] = [{"fit": f["id"], "misfit": f["misfit"], "ask": f["ask"]} for f in plan["fits"] if f.get("ask")]
    out["asks"] += [{"fit": p["name"], "misfit": f"someone writing for `{p['name']}` from outside has to work around it",
                     "ask": f"Write a small implementation of `{p['name']}` as {p['others'][0]} would, from its text alone. What did it need that the port does not carry?"}
                    for p in plan["ports"] if p.get("others")]
    out["asks"] += [{"fit": p["name"], "misfit": "two implementations of one port behave differently",
                     "ask": f"Does one test, run against every implementation of `{p['name']}` with generated calls in generated orders, fail when this is broken: {'; '.join(p['always'])}?"}
                    for p in plan["ports"] if p["side"] == "driven"]
    built = {p["name"]: files_of(root, p["files"]) for p in plan["parts"]}
    note = lambda kind, name, message, file=path.name: out["findings"].append(  # noqa: E731
        {"file": file, "line": 0, "kind": kind, "name": name, "message": message})
    owner: dict[Path, str] = {}
    for name, files in built.items():
        if not files:
            note("unbuilt", name, f"part {name} has no source file yet")
        for f in files:
            if f in owner:
                note("shared-file", str(f), f"{owner[f]} and {name} both claim this file, so neither hides anything in it", str(f))
            owner.setdefault(f, name)
    extends = files_of(root, plan.get("extends", []))
    planned = {f.parts[0] if len(f.parts) > 1 else "" for f in owner}  # the folders the plan speaks about
    # An addition to a seam sits among files that were there before it, which the plan need not claim.
    for f in [] if extends else files_of(root, [f"{top}/**/*" if top else "*" for top in sorted(planned)]):
        if f not in owner and f not in extends:
            note("unplanned", str(f), "no part of the plan claims this file; place it in one, or add the part it shows was missing", str(f))
    beyond = {f.parts[0] for f in files_of(root, ["**/*"]) if len(f.parts) > 1} - planned if owner and not extends else set()
    if beyond:
        out["questions"].append(f"the plan says nothing of the source under {', '.join(sorted(beyond))}, so none of it was read. Is it part of this component?")
    if owner and not any(f["kind"] == "shared-file" for f in out["findings"]):
        for language in sorted({LANGUAGE[f.suffix] for f in owner}):
            found, errors = reaches(plan, built, language, root, extends)
            out["findings"] += found
            out["errors"] += errors
    try:
        found, questions = port_drift(plan, built, root)
        out["findings"] += found
        out["questions"] += questions
    except (OSError, UnicodeDecodeError, SyntaxError):
        pass  # the loop below names the file
    roles = {p["name"]: p["role"] for p in plan["parts"]}
    for f in [*owner, *extends]:
        try:
            role = roles.get(owner.get(f, ""))
            out["findings"] += seams.judge(f, (root / f).read_text(encoding="utf-8"), None if role is None else role == "domain")
        except (OSError, UnicodeDecodeError, SyntaxError) as e:
            out["errors"].append(f"{f}: {e}")
    told = {(f["file"], f["line"]) for f in out["findings"] if f["kind"] == "reach"}  # one import, one finding
    out["findings"] = [f for f in out["findings"] if f["kind"] != "technology-in-port" or (f["file"], f["line"]) not in told]
    out["findings"] = list({key(f): f for f in reversed(out["findings"])}.values())[::-1]  # one per file and name
    out["digest"] = hashlib.sha256(b"".join(
        str(f).encode() + (root / f).read_bytes() for f in [Path(path.name), *sorted(owner), *extends] if (root / f).is_file())).hexdigest()
    return out


def state_file(path: Path) -> Path:
    xdg = os.environ.get("XDG_STATE_HOME", "")
    base = Path(xdg) if os.path.isabs(xdg) else Path.home() / ".local" / "state"
    return base / "slick-plugin" / "loops" / (hashlib.sha256(str(path.resolve()).encode()).hexdigest()[:16] + ".json")


def key(f: dict) -> str:
    return f"{f['kind']}|{f['file']}|{f['name']}"  # no line: a finding that moved is the same finding


def advise(report: dict, last: dict) -> dict:
    """The next step, from this round and the one before it. Returns the state to keep."""
    now = {key(f) for f in report["findings"]}
    faults = {k for k in now if not k.startswith("unbuilt|")}  # a part not written yet is not a fault
    if not faults:
        report["next"] = "build" if now else "could not judge every file" if report["errors"] else "review"
        return {}
    changed = report.get("digest") != last.get("digest")
    rounds = last.get("round", 0) + (1 if changed else 0)
    still = sorted(faults & set(last.get("faults" if changed else "still", [])))
    report.update(round=rounds, still=still, next="ask" if rounds >= ROUNDS else "replan" if still else "build")
    return {"round": rounds, "digest": report.get("digest"), "faults": sorted(faults), "still": still}


def main(argv: list[str]) -> int:
    paths = [a for a in argv if a != "--json"]
    if len(paths) != 1 or paths[0].startswith("-"):
        print(__doc__)
        return 0 if paths in (["-h"], ["--help"]) else 2
    path = Path(paths[0])
    report = evaluate(path)
    store = state_file(path)
    try:
        last = json.loads(store.read_text())
    except (OSError, ValueError):
        last = {}
    keep = advise(report, last)
    try:
        store.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
        store.write_text(json.dumps(keep))
    except OSError:
        report["next"] = "could not save this round"
        report["errors"].append("the round could not be saved, so the next one cannot be compared with it")
    if "--json" in argv:
        print(json.dumps(report, indent=2))
    else:
        for f in report["findings"]:
            print(f"- {f['file']}{':%d' % f['line'] if f['line'] else ''}: {f['message']}")
        for q in report["questions"]:
            print(f"? {q}")
        for e in report["errors"]:
            print(f"ERROR: {e}")
        for t in report["tests"]:
            print(f"run  {t['run']}   ({t['misfit']})")
        for t in report["tools"]:
            print(f"run  {t['run']}   (sees {t['sees']}{'' if t['installed'] else '; not installed, so not checked'})")
        for a in report["asks"]:
            print(f"ask  {a['ask']}   ({a['misfit']})")
        print(f"component-gate: {len(report['findings'])} finding(s); next: {report['next']}")
    return 2 if report["errors"] else 1 if report["findings"] else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
