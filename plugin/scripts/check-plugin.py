#!/usr/bin/env python3
"""Check that the plugin's parts agree with each other, so the router cannot drift.

    python3 -I scripts/check-plugin.py [PLUGIN_DIR] [--json]

ARCHITECTURE.md §2's stage table is the source; the session framing (hooks/framing.md) and the
README's skill table must follow it. Also checked: every skill has a description; every file a
SKILL.md names under references/, scripts/, examples/ or templates/ exists (by full or
skill-relative path), and every file in its
references/ is named by its SKILL.md (an unnamed reference is never routed to); every skill an
agent preloads exists; every script under a skill's scripts/ with a tests/ directory beside it
passes its tests.

Exit 0: consistent. Exit 1: a disagreement. Exit 2: the check could not run.
"""

from __future__ import annotations

import json
import re
import subprocess
import sys
from pathlib import Path


def frontmatter(text: str) -> str:
    m = re.match(r"---\n(.*?)\n---\n", text, re.S)
    return m.group(1) if m else ""


PRIVATE = re.compile(r"\bRQ\d|\bframe:[a-z]|\bSD-\d\d|\bD-0\d\d|`[A-Z]{1,3}:c\d+|\bww [WKM]\d|dao-corpus|scratch/"
                     r"|research/drafts|design canon|\bquarantined\b|\b(?:evolution|extension|contracts|structure|erosion) [A-Z]{2}\d")


def main(argv: list[str]) -> int:
    as_json = "--json" in argv
    args = [a for a in argv if a != "--json"]
    root = Path(args[0]).resolve() if args else Path(__file__).resolve().parent.parent
    problems: list[str] = []
    try:
        arch = (root / "ARCHITECTURE.md").read_text()
        framing = (root / "hooks/framing.md").read_text()
        readme = (root / "README.md").read_text()
    except OSError as e:
        print(f"ERROR: {e}", file=sys.stderr)
        return 2

    skills = sorted(p.parent.name for p in root.glob("skills/*/SKILL.md"))
    staged = re.findall(r"^\| [^|]+ \| `([a-z-]+)` \|", arch, re.M)
    parked = {s for s in staged if re.search(rf"`{s}` \|[^\n]*\(parked\)|{s}[^\n]*parked", arch)}
    live_stages = [s for s in staged if s not in parked]

    for s in skills:
        if s not in staged:
            problems.append(f"skill {s} has no row in ARCHITECTURE.md §2")
        if f"{s}:" not in framing and f"`{s}`" not in framing:
            problems.append(f"skill {s} is not named in hooks/framing.md")
        if f"`{s}`" not in readme:
            problems.append(f"skill {s} is not in README.md")
    for s in live_stages:
        if s not in skills:
            problems.append(f"ARCHITECTURE.md §2 names {s}, which has no skills/{s}/SKILL.md (mark it parked or add it)")

    for s in skills:
        sk = root / "skills" / s
        text = (sk / "SKILL.md").read_text()
        fm = frontmatter(text)
        if not re.search(r"^description:", fm, re.M):
            problems.append(f"skill {s}: no description in its frontmatter")
        named = set(re.findall(r"skills/" + re.escape(s) + r"/((?:references|scripts|examples|templates)/[\w./-]*\w)", text))
        named |= set(re.findall(r"`((?:references|scripts|examples|templates)/[\w./-]*\w)`", text))
        named |= {f"references/{n}" for n in re.findall(r"`([\w-]+\.md)`", text) if n != "SKILL.md"}
        for rel in sorted(named):
            if not (sk / rel).exists():
                problems.append(f"skill {s}: names {rel}, which does not exist")
        for ref in sorted((sk / "references").glob("*.md")) if (sk / "references").exists() else []:
            if ref.name not in text:
                problems.append(f"skill {s}: references/{ref.name} is never named in SKILL.md")
        for tests in sorted((sk / "scripts" / "tests").glob("test_*.py")) if (sk / "scripts/tests").exists() else []:
            run = subprocess.run([sys.executable, "-I", str(tests)], cwd=sk / "scripts",
                                 capture_output=True, text=True, timeout=300)
            if run.returncode != 0:
                problems.append(f"skill {s}: {tests.name} fails:\n{(run.stdout + run.stderr)[-1500:]}")

    # The pages carry their own knowledge: whoever installs the plugin cannot open our corpora or records.
    for page in sorted([*root.glob("skills/**/*.md"), *root.glob("agents/*.md"), *root.glob("hooks/*.md")]):
        if ".claude" in page.parts:
            continue
        for n, line in enumerate(page.read_text().splitlines(), 1):
            if m := PRIVATE.search(line):
                problems.append(f"{page.relative_to(root)}:{n}: points at something only we can open: {m.group(0)!r}")

    for agent in sorted(root.glob("agents/*.md")):
        fm = frontmatter(agent.read_text())
        m = re.search(r"^skills:\n((?:[ \t]*- .+\n?)+)", fm + "\n", re.M)
        for line in (m.group(1).splitlines() if m else []):
            name = line.strip()[2:].strip()
            if name not in skills:
                problems.append(f"agent {agent.name} preloads skill {name}, which does not exist")

    report = {"skills": skills, "stages": staged, "parked": sorted(parked), "problems": problems}
    if as_json:
        print(json.dumps(report, indent=2))
    else:
        for p in problems:
            print(f"- {p}")
        print(f"check-plugin: {len(skills)} skills, {len(staged)} stages ({len(parked)} parked); "
              f"{len(problems)} problem(s)")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
