#!/usr/bin/env python3
"""Look for the faults in a file that spread to whatever is added to it next.

    python3 -I seam-check.py FILE... [--root DIR] [--json]

Five shapes, each found in real components that passed their own tests: a configuration type
that ignores unknown fields, a registry that lets a later entry replace an earlier one, a port or
domain file that imports a particular technology, and, in Python, an import of another package's
private module and a decision made by reading an error's text. Python is read by AST; Rust and
TypeScript by pattern, so a shape spelled unusually there can be missed. A hit is a question for
the person, since the shape may be deliberate; a clean result says only that these shapes are
absent. Test files are skipped.

Exit 0: none found. Exit 1: findings. Exit 2: a file could not be read or parsed.
"""

from __future__ import annotations

import argparse
import ast
import importlib.util
import json
import re
import sys
from pathlib import Path


def sibling(name: str):
    """Load a script beside this one; their names have hyphens, so `import` cannot."""
    spec = importlib.util.spec_from_file_location(name.replace("-", "_"), Path(__file__).with_name(name + ".py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


closed = sibling("closed-config")
layers = sibling("layer-check")

SUFFIXES = {".py", ".rs", ".ts", ".tsx"}
CONFIG = re.compile(r"(Config|Options|Settings)$")
TECHNOLOGY = re.compile(
    r"^(pydantic_ai|langchain\w*|llama_index|openai|anthropic|claude_agent_sdk|sqlalchemy|psycopg\w*|"
    r"redis|boto3|fastapi|flask|django|httpx|requests|@anthropic-ai/.*|@langchain/.*|@aws-sdk/.*|express|pg|"
    r"ioredis|sqlx|reqwest|axum|tonic)$")

SAY = {
    "open-config": "{0} ignores fields it does not know, so a misspelt option looks set and does nothing. "
                   "Refuse unknown fields.",
    "registry-replaces": "{0}() lets a later entry replace an earlier one with no error, so an addition can "
                         "change what existing users get. Refuse a duplicate, or make overriding a separate, named act.",
    "technology-in-port": "this port or domain file imports {0}, so every implementation and caller now depends "
                          "on it. Keep the port in its own terms and translate in the adapter.",
    "private-import": "{0} is private to another package, so a routine upgrade of it can break this with no warning. "
                      "Use its public API, or say here why there is none.",
    "error-text": "this decides by reading the words of {0}, so rewording a message changes behaviour. Match its "
                  "type or code; if the library offers only text, keep the match in the one adapter that calls it.",
}


def is_test(path: Path) -> bool:
    return bool({"tests", "test", "__tests__"} & set(path.parts)) or bool(
        re.search(r"(^test_|_test$|\.test$|\.spec$|^conftest$)", path.stem))


def is_inner(path: Path) -> bool:
    return bool({"port", "ports", "domain"} & {*path.parts[:-1], path.stem})


def span(code: str, start: int, pair: str) -> int:
    """The end of the bracket pair opening at `start`."""
    depth = 0
    for i in range(start, len(code)):
        depth += (code[i] == pair[0]) - (code[i] == pair[1])
        if depth == 0:
            return i + 1
    return len(code)


def python_registries(text: str) -> list[tuple[int, str]]:
    out = []
    for fn in ast.walk(ast.parse(text)):
        if not isinstance(fn, (ast.FunctionDef, ast.AsyncFunctionDef)) or not re.match(r"_?register(_|$)", fn.name):
            continue
        guarded = set()  # mappings whose present entries the function looks at
        for n in ast.walk(fn):
            if isinstance(n, ast.Compare) and any(isinstance(o, (ast.In, ast.NotIn)) for o in n.ops):
                guarded |= {ast.unparse(c).removesuffix(".keys()") for c in n.comparators}
            if isinstance(n, ast.Call) and isinstance(n.func, ast.Attribute) and n.func.attr in ("get", "setdefault"):
                guarded.add(ast.unparse(n.func.value))
        for n in ast.walk(fn):
            for t in n.targets if isinstance(n, ast.Assign) else []:
                if isinstance(t, ast.Subscript) and ast.unparse(t.value) not in guarded:
                    out.append((n.lineno, fn.name))
    return out


def python_private_imports(text: str) -> list[tuple[int, str]]:
    names = [(n.lineno, n.module) for n in ast.walk(ast.parse(text)) if isinstance(n, ast.ImportFrom) and n.module and not n.level]
    names += [(n.lineno, a.name) for n in ast.walk(ast.parse(text)) if isinstance(n, ast.Import) for a in n.names]
    return [(line, name) for line, name in names
            if any(re.match(r"_[^_]", part) for part in name.split(".")[1:])]


def python_error_text(text: str) -> list[tuple[int, str]]:
    """`"..." in str(exc)`, where exc is what an except clause caught."""
    out = []
    for handler in ast.walk(ast.parse(text)):
        if isinstance(handler, ast.ExceptHandler) and handler.name:
            for n in ast.walk(handler):
                if isinstance(n, ast.Compare) and any(isinstance(o, (ast.In, ast.NotIn)) for o in n.ops):
                    if any(re.match(rf"str\({handler.name}\)", ast.unparse(c)) for c in n.comparators):
                        out.append((n.lineno, handler.name))
    return out


def braced_registries(code: str, name: str, write: str, looks: str) -> list[tuple[int, str]]:
    """Functions called register* whose body writes an entry and never looks for an existing one."""
    out = []
    for m in re.finditer(name + r"\s*(?:<[^>]*>)?\s*(?=\()", code):
        after = span(code, m.end(), "()")
        returned = re.match(r"\s*:\s*(?=\{)", code[after:])  # TypeScript: an object type comes before the body
        if returned:
            after = span(code, after + returned.end(), "{}")
        brace = re.match(r"[^{;]*(?=\{)", code[after:])
        if not brace:
            continue  # a call, or a declaration with no body
        start = after + brace.end()
        block = code[start:span(code, start, "{}")]
        hit = re.search(write, block, re.M)
        if hit and not re.search(looks, block):
            out.append((code.count("\n", 0, start + hit.start(1)) + 1, m.group(1)))
    return out


def judge(path: Path, text: str, inner: bool | None = None) -> list[dict]:
    """The findings in one file. `path` is as the reader knows it, relative to the project. `inner` says
    whether it holds the domain or a port, when a plan has settled it; otherwise its path does."""
    if path.suffix not in SUFFIXES or is_test(path):
        return []
    found: list[tuple[int, str, str]] = []
    if path.suffix == ".py":
        types = closed.python_types(text, str(path), CONFIG)
        registries = python_registries(text)
        reaches = layers.py_reaches(text, path)
        own = {*path.parts, path.stem}
        found += [(line, "private-import", name) for line, name in python_private_imports(text) if name.split(".")[0] not in own]
        found += [(line, "error-text", name) for line, name in python_error_text(text)]
    elif path.suffix == ".rs":
        code = layers.rust_blank_tests(layers.rust_strip(text))
        types = closed.rust_types(text, str(path), CONFIG)
        registries = braced_registries(code, r"\bfn\s+(register\w*)", r"(?:^|[{;])\s*(?:let\s+_\s*=\s*)?(self\s*(?:\.\s*\w+\s*(?:\(\s*\)\s*)?)+\.\s*insert\s*\()",
                                       r"contains_key|\.\s*(?:entry|get)\s*\(")
        reaches = layers.rust_reaches(text, path)
    else:
        code = layers.ts_strip(text)
        types = closed.ts_types(text, str(path), CONFIG)
        registries = braced_registries(code, r"\b(register\w*)",
                                       r"^\s*([\w.#]+\s*(?:\.\s*set\s*\(|\[[^\]]+\]\s*=[^=]))", r"\.\s*(?:has|get)\s*\(|\bin\b")
        reaches = layers.ts_reaches(text, path)
    # A type that keeps unknown fields (pydantic "allow", zod passthrough) can hand them on to be
    # checked elsewhere; one that drops them cannot.
    found += [(t["line"], "open-config", t["type"]) for t in types
              if t["verdict"] == "open" and '"allow"' not in t["why"] and "passthrough" not in t["why"]]
    found += [(line, "registry-replaces", name) for line, name in registries]
    if is_inner(path) if inner is None else inner:
        found += [(line, "technology-in-port", reach[0]) for line, reach in reaches if reach and TECHNOLOGY.match(reach[0])]
    return [{"file": str(path), "line": line, "kind": kind, "name": name, "message": SAY[kind].format(name)}
            for line, kind, name in sorted(set(found))]


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("files", nargs="+")
    ap.add_argument("--root", default=".", help="what the files are relative to")
    ap.add_argument("--json", action="store_true")
    a = ap.parse_args(argv)
    findings, errors, read = [], [], 0
    for name in a.files:
        if Path(name).suffix not in SUFFIXES or is_test(Path(name)):
            continue
        read += 1
        try:
            findings += judge(Path(name), (Path(a.root) / name).read_text(encoding="utf-8"))
        except (OSError, UnicodeDecodeError, SyntaxError) as e:
            errors.append(f"{name}: {e}")
    if not read:
        errors.append("none of these is a source file this reads (Python, Rust, TypeScript; tests are left out)")
    if a.json:
        print(json.dumps({"check": "seam", "rung": "builtin", "files_read": max(0, read - len(errors)),
                          "findings": findings, "errors": errors}, indent=2))
    else:
        for f in findings:
            print(f"{f['file']}:{f['line']}: {f['message']}")
        for e in errors:
            print(f"ERROR: {e}")
        print(f"seam-check: {max(0, read - len(errors))} of {len(a.files)} file(s) read; {len(findings)} finding(s)")
    return 2 if errors else 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
