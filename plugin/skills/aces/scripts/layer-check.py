#!/usr/bin/env python3
"""Check that dependencies point inward: a layer map against a source tree.

A layer map is a JSON file naming each layer's files and what those files may
reach. The check reads every import and inline path in each layer and reports
the ones outside the layer's allowance. It is derived from matra's boundary
rules (a real hexagonal crate whose rules are checked by semgrep in CI); it
generalizes their shape, not their regexes, and it carries their lesson that a
clean scan is evidence only when every file was read and judged.

Usage:

    python3 -I layer-check.py MAP.json [--root DIR] [--json]

Map format. This example is annotated: the `#` comments make it invalid JSON
as written. Valid, real maps are in ../examples/ (the skill's examples/)
(slick-layers.json for slick's crate, matra-layers.json for matra).

    {
      "language": "rust",                 # or "python" or "typescript"
      "scan": ["src/**/*.rs"],            # every file the check must read
      "layers": [
        {"name": "domain",
         "files": ["src/domain.rs"],      # globs, relative to root
         "allow": ["std", "core", "alloc", "serde", "thiserror"],
         "deny": ["crate::domain::sql"],  # optional: paths refused although an allow entry covers them
         "forbid": ["tracing"]}           # optional: identifiers that may not appear
      ],
      "single_importer": [                # optional
        {"name": "udpipe_rs", "only": "src/nlp/udpipe.rs"}
      ]
    }

An allow entry is a path root the layer may reach: an external crate or module
("serde", "pydantic", "zod", "@scope/pkg"), a project-internal path
("crate::domain" for Rust, "ix.domain" for Python, "~/domain" for TypeScript),
or "*". "*" allows any root that is not one of the
scanned tree's own: `crate` for Rust; for Python, the top-level packages found
in the scan set (so "*" never admits the project's own modules; list those by
name). A path is allowed when it equals an entry or lies under it.

Resolution. `crate::`, `super::` and `self::` (Rust) and relative imports
(Python) are resolved against the file's module path before the check, so a
port's `self::adapter` reads as `crate::port::adapter`; `super::` inside an
inline `mod x { }` block means the enclosing module; a `use child::X` whose
`child` is a module declared in the same file reads as `self::child::X`. A
Rust file's module path is read from its path after the last `src` component
(src/nlp/udpipe.rs -> crate::nlp::udpipe; crusts/wasm/src/lib.rs -> crate;
src/bin/x.rs -> crate). A Python file's is read from its path after a leading
`src` (src/pkg/ports/__init__.py -> pkg.ports). A TypeScript file's is its
path after a leading `src`, without the extension and without a final `index`,
under the root `~` (src/domain/ports/index.ts -> ~/domain/ports); a relative
specifier ('./x', '../x') resolves against it, a bare one is a package
('@scope/pkg/sub' -> @scope/pkg/sub, root `@scope/pkg`). TypeScript reaches are
`import ... from`, `import '...'`, `export ... from`, `import(...)` and
`require(...)`, type-only imports included: a type crosses a boundary too.

Test modules. Reach checks skip Rust `#[cfg(test)]` modules, which may use
dev-dependencies and reach across layers; matra's reach rules do the same.
`forbid` names and `single_importer` rules read test modules too, as matra's
rules 4 and 8 do: a test outside an adapter has no reason to name the
adapter's crate. Python has no equivalent; every import counts, including one
made inside a function or under TYPE_CHECKING.

Coverage. Every scanned file must belong to a layer; a scanned file no layer
claims is judged by nothing and is an error, not a pass. A layer whose globs
match nothing is an error too: a rule scoped to a moved file scans nothing and
would pass silently.

Exit codes: 0 clean; 1 findings; 2 the check could not run or did not judge
every file it was asked to (a dead glob, a file it could not parse, a scanned
file no layer claims).

What this check cannot see, so review still reads for it: a dependency reached
through a macro-generated path, a public re-export that hands an adapter's type
out under another name, a use that is not an import at all, and logic sitting
in a file whose imports are all allowed. An import check sees declared
imports, not actual uses. For TypeScript it also cannot see tsconfig path
aliases ('@/x' reads as a package named '@/x'), a specifier built at run time,
or a bundler's resolution rules; its parser is a tokenizer over comments and
strings, not a full TypeScript grammar.
"""

from __future__ import annotations

import argparse
import ast
import json
import re
import sys
from pathlib import Path

RUST_PRIMITIVES = {
    "bool", "char", "str", "u8", "u16", "u32", "u64", "u128", "usize",
    "i8", "i16", "i32", "i64", "i128", "isize", "f32", "f64",
}


# --- Rust ------------------------------------------------------------------

_RUST_STRIP = re.compile(
    r"""
    (?P<block>/\*.*?\*/)
  | (?P<line>//[^\n]*)
  | (?P<raw>b?r(?P<hashes>\#*)".*?"(?P=hashes))
  | (?P<str>b?"(?:[^"\\]|\\.)*")
  | (?P<chr>b?'(?:[^'\\\n]|\\.|\\u\{[0-9a-fA-F]+\})')
    """,
    re.DOTALL | re.VERBOSE,
)


def _blank_span(s: str) -> str:
    # Keep newlines so line numbers survive.
    return "".join("\n" if c == "\n" else " " for c in s)


def rust_strip(text: str) -> str:
    """Blank comments, strings and char literals, preserving line structure."""
    return _RUST_STRIP.sub(lambda m: _blank_span(m.group(0)), text)


def rust_module_path(rel: Path) -> list[str]:
    """The module path of a file, as a list ("crate" first).

    Read from the path after the last `src` component, so a binding crate
    under crusts/<name>/src/ gets its own crate root.
    """
    parts = list(rel.with_suffix("").parts)
    if "src" in parts:
        last = len(parts) - 1 - parts[::-1].index("src")
        parts = parts[last + 1:]
    if parts and parts[0] == "bin":
        # A binary crate root: src/bin/x.rs or src/bin/x/main.rs.
        return ["crate"]
    if parts and parts[-1] in ("mod", "lib", "main"):
        parts = parts[:-1]
    return ["crate"] + parts


def rust_resolve(path: list[str], module: list[str]) -> list[str]:
    """Resolve crate::, self:: and super:: against a module path."""
    if not path:
        return path
    head = path[0]
    if head == "crate":
        return path
    if head == "self":
        return module + path[1:]
    if head == "super":
        base = list(module)
        rest = path
        while rest and rest[0] == "super":
            base = base[:-1] if len(base) > 1 else base
            rest = rest[1:]
        return base + rest
    return path


_TEST_MOD = re.compile(
    r"#\[cfg\(test\)\](?:\s*#\[[^\]]*\])*\s*(?:pub(?:\s*\([^)]*\))?\s+)?mod\s+\w+\s*\{"
)
_TEST_ITEM = re.compile(r"#\[cfg\(test\)\](?:\s*#\[[^\]]*\])*\s*[^{;]*?;")


def _block_end(code: str, open_brace: int) -> int | None:
    """Index just past the brace that closes the block opened at open_brace."""
    depth = 0
    for i in range(open_brace, len(code)):
        c = code[i]
        if c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
            if depth == 0:
                return i + 1
    return None


def rust_blank_tests(code: str) -> str:
    """Blank `#[cfg(test)] mod x { ... }` blocks and single cfg(test) items.

    Runs on stripped code, so the braces it counts are code braces.
    """
    out = code
    pos = 0
    while True:
        m = _TEST_MOD.search(out, pos)
        if not m:
            break
        end = _block_end(out, m.end() - 1)
        if end is None:
            break
        out = out[: m.start()] + _blank_span(out[m.start():end]) + out[end:]
        pos = end
    return _TEST_ITEM.sub(lambda m: _blank_span(m.group(0)), out)


_USE_STMT = re.compile(
    r"(?:pub(?:\s*\([^)]*\))?\s+)?(?:use|extern\s+crate)\s+(?P<body>[^;]*);",
    re.DOTALL,
)


def rust_use_leaves(body: str) -> tuple[list[list[str]], set[str]]:
    """Expand a use tree into leaf paths; return them and the names it binds."""
    body = body.strip()
    if body.startswith("::"):
        body = body[2:]
    leaves: list[list[str]] = []
    bound: set[str] = set()

    def walk(prefix: list[str], text: str) -> None:
        text = text.strip()
        if not text:
            return
        depth = 0
        start = 0
        items = []
        for i, c in enumerate(text):
            if c == "{":
                depth += 1
            elif c == "}":
                depth -= 1
            elif c == "," and depth == 0:
                items.append(text[start:i])
                start = i + 1
        items.append(text[start:])
        for item in items:
            item = item.strip()
            if not item:
                continue
            brace = item.find("{")
            if brace >= 0:
                head = [p.strip() for p in item[:brace].split("::") if p.strip()]
                inner = item[brace + 1 : item.rfind("}")]
                walk(prefix + head, inner)
                continue
            alias = None
            if re.search(r"\bas\b", item):
                item, alias = (s.strip() for s in re.split(r"\bas\b", item, maxsplit=1))
            segs = [p.strip() for p in item.split("::") if p.strip()]
            if segs and segs[-1] == "self":
                segs = segs[:-1]
            if segs == ["*"]:
                leaves.append(prefix)
                continue
            path = prefix + segs
            leaves.append(path)
            name = alias or (path[-1] if path else "")
            if name and name != "_":
                bound.add(name)

    walk([], body)
    return leaves, bound


# A path root written inline (`serde_json::Value`, `crate::nlp::X`, `::std::fmt`):
# the first segment of a path, never a later one (`fmt` in `std::fmt::Display`).
_INLINE = re.compile(
    r"(?:(?<![\w$.':])|(?<![\w$.'])::\s*)([a-z_][a-z0-9_]*)\s*::(?!\s*<)"
)
_MOD_DECL = re.compile(r"\bmod\s+([a-z_][a-z0-9_]*)\s*[;{]")
_MOD_BLOCK = re.compile(r"\bmod\s+([a-z_][a-z0-9_]*)\s*\{")


def _mod_blocks(code: str) -> list[tuple[int, int, str]]:
    """(start, end, name) of every inline `mod name { ... }` block."""
    blocks = []
    for m in _MOD_BLOCK.finditer(code):
        end = _block_end(code, m.end() - 1)
        if end is not None:
            blocks.append((m.start(), end, m.group(1)))
    return blocks


def rust_reaches(text: str, rel: Path) -> list[tuple[int, list[str]]]:
    """Every (line, resolved path) the file reaches outside test modules."""
    code = rust_blank_tests(rust_strip(text))
    file_module = rust_module_path(rel)
    local_mods = set(_MOD_DECL.findall(code))
    blocks = _mod_blocks(code)

    def module_at(pos: int) -> list[str]:
        # The file's module plus every inline `mod` block enclosing `pos`.
        return file_module + [n for s, e, n in blocks if s <= pos < e]

    reaches: list[tuple[int, list[str]]] = []
    bound: set[str] = set()
    use_spans: list[tuple[int, int]] = []
    for m in _USE_STMT.finditer(code):
        use_spans.append((m.start(), m.end()))
        line = code.count("\n", 0, m.start()) + 1
        module = module_at(m.start())
        leaves, names = rust_use_leaves(m.group("body"))
        for leaf in leaves:
            if leaf and leaf[-1] == "*":
                leaf = leaf[:-1]
            if not leaf:
                continue
            root = leaf[0]
            if root in ("crate", "self", "super"):
                pass
            elif root in local_mods:
                leaf = ["self"] + leaf  # a module declared in this file
            elif root in bound:
                continue  # rooted at a name an earlier use bound: judged there
            elif root[0].isupper():
                continue  # rooted at a local item (an enum's variants), not a crate
            reaches.append((line, rust_resolve(leaf, module)))
        bound |= names
    for m in _INLINE.finditer(code):
        if any(s <= m.start() < e for s, e in use_spans):
            continue
        root = m.group(1)
        if root in RUST_PRIMITIVES:
            continue
        line = code.count("\n", 0, m.start()) + 1
        module = module_at(m.start())
        if root in ("crate", "self", "super"):
            tail = re.match(r"[\w:\s]*", code[m.start():]).group(0)
            segs = [s.strip() for s in tail.split("::") if s.strip()]
            reaches.append((line, rust_resolve(segs[:3], module)))
        elif root in local_mods:
            reaches.append((line, rust_resolve(["self", root], module)))
        elif root in bound:
            continue
        else:
            reaches.append((line, [root]))
    return reaches


def rust_identifiers(text: str) -> list[tuple[int, str]]:
    """Every identifier in code, test modules included (comments and strings out)."""
    code = rust_strip(text)
    return [
        (code.count("\n", 0, m.start()) + 1, m.group(0))
        for m in re.finditer(r"\b[A-Za-z_][A-Za-z0-9_]*\b", code)
    ]


# --- Python ----------------------------------------------------------------

def py_module_path(rel: Path) -> list[str]:
    parts = list(rel.with_suffix("").parts)
    if parts and parts[0] == "src":
        parts = parts[1:]
    if parts and parts[-1] == "__init__":
        parts = parts[:-1]
    return parts


def py_reaches(text: str, rel: Path) -> list[tuple[int, list[str]]]:
    tree = ast.parse(text)
    module = py_module_path(rel)
    package = module[:-1] if rel.name != "__init__.py" else module
    reaches: list[tuple[int, list[str]]] = []
    for node in ast.walk(tree):
        if isinstance(node, ast.Import):
            for alias in node.names:
                reaches.append((node.lineno, alias.name.split(".")))
        elif isinstance(node, ast.ImportFrom):
            base = package[: len(package) - (node.level - 1)] if node.level else []
            mod = node.module.split(".") if node.module else []
            reaches.append((node.lineno, base + mod))
    return reaches


def py_identifiers(text: str) -> list[tuple[int, str]]:
    tree = ast.parse(text)
    out = []
    for node in ast.walk(tree):
        if isinstance(node, ast.Name):
            out.append((node.lineno, node.id))
        elif isinstance(node, ast.Import):
            out.extend((node.lineno, a.name.split(".")[0]) for a in node.names)
        elif isinstance(node, ast.ImportFrom) and node.module:
            out.append((node.lineno, node.module.split(".")[0]))
    return out


# --- TypeScript --------------------------------------------------------------

TS_SUFFIXES = (".ts", ".tsx", ".mts", ".cts", ".js", ".jsx", ".mjs", ".cjs")


def ts_module_path(rel: Path) -> list[str]:
    parts = list(rel.parts)
    if parts and parts[0] == "src":
        parts = parts[1:]
    if parts:
        name = parts[-1]
        for suffix in sorted(TS_SUFFIXES, key=len, reverse=True):
            if name.endswith(".d.ts"):
                name = name[: -len(".d.ts")]
                break
            if name.endswith(suffix):
                name = name[: -len(suffix)]
                break
        parts[-1] = name
        if name == "index":
            parts = parts[:-1]
    return ["~"] + parts


def ts_strip(text: str) -> str:
    """Blank comments and the inside of non-specifier strings, keeping offsets and lines.

    Quote characters stay, so an import specifier ('x' after `from`) survives as
    written; template literals are blanked whole, since a specifier built at run
    time cannot be resolved anyway.
    """
    out = list(text)
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c == "/" and i + 1 < n and text[i + 1] == "/":
            j = text.find("\n", i)
            j = n if j < 0 else j
            for k in range(i, j):
                out[k] = " "
            i = j
        elif c == "/" and i + 1 < n and text[i + 1] == "*":
            j = text.find("*/", i + 2)
            j = n if j < 0 else j + 2
            for k in range(i, j):
                if out[k] != "\n":
                    out[k] = " "
            i = j
        elif c == "`":
            j = i + 1
            while j < n and text[j] != "`":
                j += 2 if text[j] == "\\" else 1
            for k in range(i, min(j + 1, n)):
                if out[k] != "\n":
                    out[k] = " "
            i = j + 1
        elif c in "'\"":
            j = i + 1
            while j < n and text[j] != c and text[j] != "\n":
                j += 2 if text[j] == "\\" else 1
            if not _TS_SPEC_BEFORE.search("".join(out[max(0, i - 40):i])):
                for k in range(i + 1, min(j, n)):
                    out[k] = " "
            i = j + 1
        else:
            i += 1
    return "".join(out)


# A string is kept only where a module specifier can stand.
_TS_SPEC_BEFORE = re.compile(r"(?:\bfrom|\bimport|\bimport\s*\(|\brequire\s*\()\s*$")


_TS_REACH = re.compile(
    r"""(?:\bimport\s+(?:type\s+)?(?:[\w*{}\s,$]+?\s+from\s+)?|\bexport\s+(?:type\s+)?[\w*{}\s,$]*?\s*from\s+|\bimport\s*\(\s*|\brequire\s*\(\s*)(['"])([^'"\n]+)\1"""
)


def ts_resolve(spec: str, module: list[str], is_index: bool) -> list[str]:
    if spec.startswith("./") or spec.startswith("../") or spec in (".", ".."):
        base = module if is_index else module[:-1]
        parts = list(base)
        for seg in spec.split("/"):
            if seg in ("", "."):
                continue
            if seg == "..":
                if len(parts) > 1:
                    parts.pop()
                continue
            parts.append(seg)
        last = parts[-1]
        for suffix in sorted(TS_SUFFIXES, key=len, reverse=True):
            if last.endswith(suffix):
                parts[-1] = last[: -len(suffix)]
                break
        if len(parts) > 1 and parts[-1] == "index":
            parts = parts[:-1]
        return parts
    segs = spec.split("/")
    if spec.startswith("@") and len(segs) > 1:
        return ["/".join(segs[:2])] + segs[2:]
    return segs


def ts_reaches(text: str, rel: Path) -> list[tuple[int, list[str]]]:
    code = ts_strip(text)
    module = ts_module_path(rel)
    is_index = Path(rel.name).stem.split(".")[0] == "index"
    out = []
    for m in _TS_REACH.finditer(code):
        line = code.count("\n", 0, m.start()) + 1
        out.append((line, ts_resolve(m.group(2), module, is_index)))
    return out


_TS_IDENT = re.compile(r"[A-Za-z_$][\w$]*")


def ts_identifiers(text: str) -> list[tuple[int, str]]:
    code = ts_strip(text)
    out = []
    for lineno, line in enumerate(code.split("\n"), 1):
        out.extend((lineno, m.group(0)) for m in _TS_IDENT.finditer(line))
    for line, path in ts_reaches(text, Path("x.ts")):
        if path and path[0] != "~":
            out.append((line, path[0]))
    return out


# --- The check -------------------------------------------------------------

def allowed(path: list[str], allow: list[str], sep: str, internal_roots: set[str]) -> bool:
    joined = sep.join(path)
    for entry in allow:
        if entry == "*":
            if path and path[0] not in internal_roots:
                return True
            continue
        if joined == entry or joined.startswith(entry + sep):
            return True
    return False


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    ap.add_argument("map", help="the layer map (JSON)")
    ap.add_argument("--root", metavar="DIR", help="source root (default: the map's directory)")
    ap.add_argument("--json", action="store_true", help="machine-readable report")
    args = ap.parse_args(argv)

    map_path = Path(args.map)
    try:
        spec = json.loads(map_path.read_text())
    except (OSError, ValueError) as e:
        print(f"ERROR: cannot read layer map {map_path}: {e}", file=sys.stderr)
        return 2
    root = Path(args.root) if args.root else map_path.resolve().parent
    language = spec.get("language")
    parsers = {
        "rust": ("::", rust_reaches, rust_identifiers),
        "python": (".", py_reaches, py_identifiers),
        "typescript": ("/", ts_reaches, ts_identifiers),
    }
    if language not in parsers:
        print("ERROR: map.language must be \"rust\", \"python\" or \"typescript\"", file=sys.stderr)
        return 2
    sep, reaches_of, idents_of = parsers[language]

    errors: list[str] = []
    scan: set[Path] = set()
    for pattern in spec.get("scan", []):
        hits = [p for p in root.glob(pattern) if p.is_file()]
        if not hits:
            errors.append(f"scan glob {pattern!r} matches no file under {root}")
        scan |= set(hits)
    if not scan:
        errors.append("the scan set is empty; nothing would be read")

    texts: dict[Path, str] = {}
    for p in sorted(scan):
        try:
            texts[p] = p.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError) as e:
            errors.append(f"cannot read {p}: {e}")

    if language == "rust":
        internal_roots = {"crate"}
    elif language == "typescript":
        internal_roots = {"~"}
    else:
        internal_roots = {
            py_module_path(p.relative_to(root))[0]
            for p in scan if py_module_path(p.relative_to(root))
        }

    findings: list[dict] = []
    layer_files: dict[str, int] = {}
    assigned: set[Path] = set()
    for layer in spec.get("layers", []):
        name = layer["name"]
        files: set[Path] = set()
        for pattern in layer.get("files", []):
            hits = [p for p in root.glob(pattern) if p.is_file()]
            if not hits:
                errors.append(f"layer {name!r}: glob {pattern!r} matches no file; it scans nothing and would pass")
            files |= set(hits)
        for p in files - scan:
            errors.append(f"layer {name!r}: {p.relative_to(root)} is not in the scan set")
        layer_files[name] = len(files)
        assigned |= files & scan
        for p in sorted(files & scan):
            rel = p.relative_to(root)
            text = texts.get(p)
            if text is None:
                continue
            try:
                reaches = reaches_of(text, rel)
                idents = idents_of(text) if layer.get("forbid") else []
            except SyntaxError as e:
                errors.append(f"cannot parse {rel}: {e}")
                continue
            seen: set[tuple] = set()
            for line, path in reaches:
                if allowed(path, layer.get("deny", []), sep, set()) or not allowed(path, layer.get("allow", []), sep, internal_roots):
                    # One report per unallowed root per line.
                    key = (line, tuple(path[:2] if path and path[0] in internal_roots else path[:1]))
                    if key in seen:
                        continue
                    seen.add(key)
                    findings.append({
                        "file": str(rel), "line": line, "layer": name,
                        "kind": "reach", "path": sep.join(path),
                        "message": f"{rel}:{line}: layer {name} may not reach {sep.join(path)} "
                                   f"(allowed: {', '.join(layer.get('allow', [])) or 'nothing'})",
                    })
            for line, ident in idents:
                if ident in layer.get("forbid", []):
                    findings.append({
                        "file": str(rel), "line": line, "layer": name,
                        "kind": "forbid", "path": ident,
                        "message": f"{rel}:{line}: layer {name} names forbidden {ident}",
                    })

    unassigned = sorted(scan - assigned)
    for p in unassigned:
        errors.append(f"{p.relative_to(root)} is in the scan set but no layer claims it; nothing judged it")

    for rule in spec.get("single_importer", []):
        only = root / rule["only"]
        if only not in scan:
            errors.append(f"single_importer {rule['name']!r}: {rule['only']} is not in the scan set")
        for p in sorted(scan):
            if p == only or p not in texts:
                continue
            try:
                idents = idents_of(texts[p])
            except SyntaxError as e:
                errors.append(f"cannot parse {p.relative_to(root)}: {e}")
                continue
            for line, ident in idents:
                if ident == rule["name"]:
                    rel = p.relative_to(root)
                    findings.append({
                        "file": str(rel), "line": line, "layer": None,
                        "kind": "single_importer", "path": ident,
                        "message": f"{rel}:{line}: only {rule['only']} may name {ident}",
                    })

    summary = {
        "rung": "builtin", "language": language,
        "files_read": len(texts), "files_in_scan": len(scan),
        "files_unassigned": len(unassigned),
        "layers": layer_files, "findings": findings, "errors": errors,
    }
    if args.json:
        print(json.dumps(summary, indent=2))
    else:
        for f in findings:
            print(f["message"])
        for e in errors:
            print(f"ERROR: {e}")
        layers = ", ".join(f"{k}={v}" for k, v in layer_files.items())
        print(f"layer-check: {len(texts)} of {len(scan)} files read, {len(unassigned)} unassigned; "
              f"layers: {layers}; {len(findings)} finding(s); {len(errors)} error(s)")
    if errors:
        return 2
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
