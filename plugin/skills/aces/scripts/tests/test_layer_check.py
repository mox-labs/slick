"""Vectors for layer-check.py: each test fails when the requirement it names is false.

    python3 -I tests/test_layer_check.py      (from scripts/)
"""

import importlib.util
import io
import json
import unittest
from contextlib import redirect_stdout
from pathlib import Path

HERE = Path(__file__).resolve().parent
SCRIPT = HERE.parent / "layer-check.py"
SLICK = HERE.parents[4]  # .../packages/slick (tests, scripts, aces, skills, plugin)

spec = importlib.util.spec_from_file_location("layer_check", SCRIPT)
lc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(lc)


def run(*argv):
    out = io.StringIO()
    with redirect_stdout(out):
        code = lc.main([*argv, "--json"])
    return code, json.loads(out.getvalue())


class TypeScriptReaches(unittest.TestCase):
    """Every import form is read, and resolved against the importing file."""

    def reaches(self, text, rel="src/a/b.ts"):
        return [path for _, path in lc.ts_reaches(text, Path(rel))]

    def test_each_form_is_a_reach(self):
        text = "\n".join([
            'import a from "pkg-a";',
            "import type { B } from 'pkg-b';",
            'import "pkg-c";',
            'export { d } from "pkg-d";',
            'export * from "pkg-e";',
            'const f = await import("pkg-f");',
            'const g = require("pkg-g");',
        ])
        self.assertEqual(self.reaches(text), [[f"pkg-{c}"] for c in "abcdefg"])

    def test_relative_specifiers_resolve_against_the_file(self):
        self.assertEqual(self.reaches('import x from "./c";'), [["~", "a", "c"]])
        self.assertEqual(self.reaches('import x from "../d/e.js";'), [["~", "d", "e"]])
        self.assertEqual(self.reaches('import x from "./f";', "src/a/index.ts"), [["~", "a", "f"]])
        self.assertEqual(self.reaches('import x from "../g/index";'), [["~", "g"]])

    def test_scoped_packages_keep_their_scope_as_one_root(self):
        self.assertEqual(self.reaches('import x from "@ai-sdk/provider/v2";'),
                         [["@ai-sdk/provider", "v2"]])

    def test_comments_and_ordinary_strings_are_not_reaches(self):
        text = "\n".join([
            "// import a from 'pkg-a';",
            "/* import b from 'pkg-b'; */",
            "const s = \"import c from 'pkg-c'\";",
            "const t = `import d from 'pkg-d'`;",
        ])
        self.assertEqual(self.reaches(text), [])

    def test_line_numbers_survive_stripping(self):
        text = "/* one\ntwo */\nimport a from 'x';"
        self.assertEqual(lc.ts_reaches(text, Path("src/a.ts"))[0][0], 3)


class TypeScriptFixture(unittest.TestCase):
    """A planted violation is found, and nothing else is."""

    def test_framework_type_in_a_port_is_the_one_finding(self):
        code, report = run(str(HERE / "fixtures/ts/layers.json"))
        self.assertEqual(code, 1)
        self.assertEqual(report["errors"], [])
        self.assertEqual(report["rung"], "builtin")
        self.assertEqual([(f["file"], f["line"], f["path"]) for f in report["findings"]],
                         [("src/domain/ports/index.ts", 3, "@ai-sdk/provider")])


class SlickCrate(unittest.TestCase):
    """slick's own map: the one known reach (the D5 re-export), no other."""

    @unittest.skipUnless((SLICK / "src/validate.rs").exists(), "slick crate not beside the plugin")
    def test_only_the_recorded_reexport(self):
        code, report = run(str(HERE.parents[1] / "examples/slick-layers.json"), "--root", str(SLICK))
        self.assertEqual(report["errors"], [])
        self.assertEqual([(f["file"], f["path"]) for f in report["findings"]],
                         [("src/validate.rs", "crate::store::LocalDirStore")])
        self.assertEqual(code, 1)


class Coverage(unittest.TestCase):
    """A check that judged nothing is an error, never a pass."""

    def test_dead_glob_is_an_error(self, tmp=HERE / "fixtures/ts"):
        bad = {"language": "typescript", "scan": ["src/**/*.ts"],
               "layers": [{"name": "all", "files": ["src/**/*.ts", "nowhere/*.ts"], "allow": ["*"]}]}
        path = HERE / "fixtures/_dead-glob.json"
        path.write_text(json.dumps(bad))
        try:
            code, report = run(str(path), "--root", str(tmp))
        finally:
            path.unlink()
        self.assertEqual(code, 2)
        self.assertTrue(any("matches no file" in e for e in report["errors"]))


if __name__ == "__main__":
    unittest.main()
