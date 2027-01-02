#!/usr/bin/env python3
"""Check that configuration types are closed: an unknown field is refused, never dropped.

A closed config type turns a misspelt or unsupported option into an error at load, before
anything runs; an open one drops it silently, so the option an author meant to set never
takes effect, and a capability an extension lacks ("accepts a model runtime") is accepted
and ignored. This check reads source and judges each config type it finds.

Usage:

    python3 -I closed-config.py ROOT [--glob PATTERN]... [--name REGEX] [--json]

    --glob   files to read, relative to ROOT (repeatable; default: **/*.py, **/*.rs, and
             **/*.ts, **/*.tsx outside node_modules)
    --name   which type names are config types (default: (Config|Options|Settings)$)

What counts as closed, per language and library:

- Python, pydantic: `model_config = ConfigDict(extra="forbid")` (or a dict literal with
  "extra": "forbid", or an inner `class Config: extra = "forbid"`), declared on the class
  or inherited from a closed class in the files read. `extra="allow"` or `"ignore"`, or
  no setting (pydantic's default is ignore), is open.
- Python, dataclasses: closed by construction (an unknown keyword is a TypeError).
- Python, msgspec: `class X(msgspec.Struct, forbid_unknown_fields=True)`.
- Rust, serde: a struct deriving `Deserialize` is closed with `#[serde(deny_unknown_fields)]`
  among its attributes. `#[serde(flatten)]` on a field makes `deny_unknown_fields`
  unusable, so a flattened config is reported open with that reason.
- TypeScript, zod: `const XConfig = z.object({...}).strict()` is closed; `.passthrough()`,
  or no `.strict()` (zod strips unknown keys by default), is open. This rung is a pattern
  over the statement, so it is reported `degraded`: a schema assembled elsewhere, or built
  with another library, is not seen.

A config type of a kind the check does not know (a TypedDict, attrs, a plain class) is
reported `unjudged`, never closed.

Exit codes: 0 every config type found is closed; 1 one or more open or unjudged; 2 the
check could not run (no file read, or a file it could not parse).
"""

from __future__ import annotations

import argparse
import ast
import json
import re
import sys
from pathlib import Path

DEFAULT_GLOBS = ["**/*.py", "**/*.rs", "**/*.ts", "**/*.tsx"]
SKIP_DIRS = {"node_modules", ".venv", "venv", "target", ".git", "__pycache__", "dist", "build"}


# --- Python ------------------------------------------------------------------

def _base_names(cls: ast.ClassDef) -> list[str]:
    out = []
    for b in cls.bases:
        if isinstance(b, ast.Name):
            out.append(b.id)
        elif isinstance(b, ast.Attribute):
            out.append(b.attr)
    return out


def _extra_of(node: ast.AST) -> str | None:
    """The `extra` setting in a ConfigDict(...) call or a dict literal, if any."""
    if isinstance(node, ast.Call):
        for kw in node.keywords:
            if kw.arg == "extra" and isinstance(kw.value, ast.Constant):
                return str(kw.value.value)
    if isinstance(node, ast.Dict):
        for k, v in zip(node.keys, node.values):
            if isinstance(k, ast.Constant) and k.value == "extra" and isinstance(v, ast.Constant):
                return str(v.value)
    return None


def _pydantic_extra(cls: ast.ClassDef) -> str | None:
    for stmt in cls.body:
        if isinstance(stmt, (ast.Assign, ast.AnnAssign)):
            targets = stmt.targets if isinstance(stmt, ast.Assign) else [stmt.target]
            if any(isinstance(t, ast.Name) and t.id == "model_config" for t in targets):
                if stmt.value is not None:
                    return _extra_of(stmt.value)
        if isinstance(stmt, ast.ClassDef) and stmt.name == "Config":
            for s in stmt.body:
                if isinstance(s, ast.Assign) and any(isinstance(t, ast.Name) and t.id == "extra" for t in s.targets):
                    if isinstance(s.value, ast.Constant):
                        return str(s.value.value)
                    if isinstance(s.value, ast.Attribute):  # Extra.forbid
                        return s.value.attr
    return None


def _is_dataclass(cls: ast.ClassDef) -> bool:
    for d in cls.decorator_list:
        target = d.func if isinstance(d, ast.Call) else d
        name = target.id if isinstance(target, ast.Name) else getattr(target, "attr", "")
        if name == "dataclass":
            return True
    return False


def python_types(text: str, rel: str, pattern: re.Pattern) -> list[dict]:
    tree = ast.parse(text)
    # pydantic v1's inner `class Config:` holds a model's settings; it is not a config type.
    settings_holders = {id(s) for n in ast.walk(tree) if isinstance(n, ast.ClassDef)
                        for s in n.body if isinstance(s, ast.ClassDef) and s.name == "Config"}
    classes = {n.name: n for n in ast.walk(tree)
               if isinstance(n, ast.ClassDef) and id(n) not in settings_holders}
    verdicts: dict[str, tuple[str, str]] = {}

    def judge(name: str, seen: frozenset = frozenset()) -> tuple[str, str]:
        if name in verdicts:
            return verdicts[name]
        cls = classes[name]
        bases = _base_names(cls)
        if _is_dataclass(cls):
            return "closed", "dataclass: an unknown keyword is a TypeError"
        if "Struct" in bases:
            for kw in cls.keywords:
                if kw.arg == "forbid_unknown_fields" and isinstance(kw.value, ast.Constant) and kw.value.value is True:
                    return "closed", "msgspec Struct with forbid_unknown_fields=True"
            return "open", "msgspec Struct without forbid_unknown_fields=True (unknown fields are ignored)"
        extra = _pydantic_extra(cls)
        if extra is not None:
            if extra == "forbid":
                return "closed", 'pydantic extra="forbid"'
            return "open", f'pydantic extra="{extra}"'
        for b in bases:
            if b in classes and b not in seen:
                v, why = judge(b, seen | {name})
                if v != "unjudged":
                    return v, f"inherits from {b}: {why}"
        if any(b in ("BaseModel", "BaseSettings", "RootModel") for b in bases):
            return "open", "pydantic model with no extra setting (pydantic ignores unknown fields by default)"
        return "unjudged", f"bases {bases or ['object']}: not a config library this check knows"

    out = []
    for name, cls in classes.items():
        if not pattern.search(name):
            continue
        verdict, why = judge(name)
        verdicts[name] = (verdict, why)
        out.append({"file": rel, "line": cls.lineno, "type": name, "language": "python",
                    "verdict": verdict, "why": why})
    return out


# --- Rust ---------------------------------------------------------------------

_RUST_STRUCT = re.compile(r"((?:\s*#\[[^\]]*(?:\[[^\]]*\][^\]]*)*\]\s*)*)\s*(?:pub(?:\([^)]*\))?\s+)?struct\s+([A-Za-z_]\w*)[^{;]*\{", re.S)


def _rust_body(text: str, open_brace: int) -> str:
    depth = 0
    for i in range(open_brace, len(text)):
        if text[i] == "{":
            depth += 1
        elif text[i] == "}":
            depth -= 1
            if depth == 0:
                return text[open_brace + 1:i]
    return text[open_brace + 1:]


def rust_types(text: str, rel: str, pattern: re.Pattern) -> list[dict]:
    code = re.sub(r"//[^\n]*", lambda m: " " * len(m.group(0)), text)
    out = []
    for m in _RUST_STRUCT.finditer(code):
        attrs, name = m.group(1), m.group(2)
        if not pattern.search(name) or "Deserialize" not in attrs:
            continue
        line = code.count("\n", 0, m.start(2)) + 1
        body = _rust_body(code, m.end() - 1)
        if "deny_unknown_fields" in attrs:
            verdict, why = "closed", "serde deny_unknown_fields"
        elif re.search(r"#\[serde\([^)]*\bflatten\b", body):
            verdict, why = "open", "a #[serde(flatten)] field: deny_unknown_fields cannot be used with it"
        else:
            verdict, why = "open", "derives Deserialize without deny_unknown_fields (serde ignores unknown fields by default)"
        out.append({"file": rel, "line": line, "type": name, "language": "rust",
                    "verdict": verdict, "why": why})
    return out


# --- TypeScript (degraded rung) -------------------------------------------------

_ZOD = re.compile(r"\b(?:export\s+)?const\s+([A-Za-z_$][\w$]*)\s*=\s*z\s*\.\s*object\s*\(")


def _statement_end(code: str, start: int) -> int:
    depth = 0
    for i in range(start, len(code)):
        c = code[i]
        if c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
        elif c == ";" and depth == 0:
            return i
        elif c == "\n" and depth == 0 and i + 1 < len(code) and not code[i + 1].isspace() and code[i + 1] != ".":
            return i
    return len(code)


def ts_types(text: str, rel: str, pattern: re.Pattern) -> list[dict]:
    out = []
    for m in _ZOD.finditer(text):
        name = m.group(1)
        if not pattern.search(name):
            continue
        stmt = text[m.start():_statement_end(text, m.end() - 1)]
        line = text.count("\n", 0, m.start()) + 1
        if re.search(r"\.\s*strict\s*\(", stmt):
            verdict, why = "closed", "zod .strict()"
        elif re.search(r"\.\s*passthrough\s*\(", stmt):
            verdict, why = "open", "zod .passthrough()"
        else:
            verdict, why = "open", "zod object without .strict() (zod strips unknown keys by default)"
        out.append({"file": rel, "line": line, "type": name, "language": "typescript",
                    "verdict": verdict, "why": why})
    return out


# --- The check -------------------------------------------------------------------

def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("root")
    ap.add_argument("--glob", action="append", dest="globs")
    ap.add_argument("--name", default=r"(Config|Options|Settings)$")
    ap.add_argument("--json", action="store_true")
    a = ap.parse_args(argv)
    root = Path(a.root)
    pattern = re.compile(a.name)
    files = set()
    for g in a.globs or DEFAULT_GLOBS:
        files |= {p for p in root.glob(g) if p.is_file() and not (SKIP_DIRS & set(p.relative_to(root).parts))}
    errors, types = [], []
    for p in sorted(files):
        rel = str(p.relative_to(root))
        try:
            text = p.read_text(encoding="utf-8")
            if p.suffix == ".py":
                types += python_types(text, rel, pattern)
            elif p.suffix == ".rs":
                types += rust_types(text, rel, pattern)
            elif p.suffix in (".ts", ".tsx"):
                types += ts_types(text, rel, pattern)
        except (OSError, UnicodeDecodeError, SyntaxError) as e:
            errors.append(f"cannot read or parse {rel}: {e}")
    if not files:
        errors.append(f"no file matched under {root}")
    languages = sorted({t["language"] for t in types} | {"typescript" for f in files if Path(f).suffix in (".ts", ".tsx")})
    report = {
        "check": "closed-config",
        "rung": "builtin",
        "degraded": ["typescript"] if "typescript" in languages else [],
        "lost": ("typescript: zod object literals only; schemas assembled elsewhere or other libraries are not seen"
                 if "typescript" in languages else ""),
        "files_read": len(files) - len(errors), "types": types, "errors": errors,
        "counts": {v: sum(t["verdict"] == v for t in types) for v in ("closed", "open", "unjudged")},
    }
    if a.json:
        print(json.dumps(report, indent=2))
    else:
        for t in types:
            if t["verdict"] != "closed":
                print(f"{t['file']}:{t['line']}: {t['type']} is {t['verdict']}: {t['why']}")
        for e in errors:
            print(f"ERROR: {e}")
        c = report["counts"]
        print(f"closed-config: {report['files_read']} files read; {c['closed']} closed, {c['open']} open, "
              f"{c['unjudged']} unjudged" + (f"; degraded: {report['lost']}" if report["lost"] else ""))
    if errors:
        return 2
    return 1 if report["counts"]["open"] or report["counts"]["unjudged"] else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
