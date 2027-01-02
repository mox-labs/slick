"""Vectors for the semgrep and ast-grep rule templates in templates/: each rule flags its
planted defect in fixtures/rules/*-flag and nothing in fixtures/rules/*-pass.

    python3 -I tests/test_rule_templates.py      (from scripts/)

A rule whose tool is not on PATH is skipped and named as not run, never counted as a pass.
semgrep's default ignore list drops paths under tests/, so the fixtures are scanned from a
temporary copy.
"""

import json
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
TEMPLATES = HERE.parent.parent / "templates"
FIXTURES = HERE / "fixtures/rules"

# rule file -> the (fixture path, line) it must report, and nothing else
EXPECT = {
    "semgrep/closed-config-pydantic.yml": {("py-flag/config.py", 4)},
    "semgrep/registry-last-wins-python.yml": {("py-flag/registry.py", 6)},
    "semgrep/framework-type-in-port.yml": {("py-flag/ports/model_port.py", 1)},
    "semgrep/otel-sdk-outside-root.yml": {("py-flag/adapters/otel_setup.py", 2),
                                         ("py-flag/adapters/otel_setup.py", 6)},
    "ast-grep/closed-config-serde.yml": {("rs-flag/config.rs", 5)},
    "ast-grep/registry-last-wins-rust.yml": {("rs-flag/registry.rs", 9)},
}


def semgrep(rule, root):
    out = subprocess.run(["semgrep", "scan", "--config", str(rule), "--metrics", "off", "--json",
                          "py-flag", "py-pass"], cwd=root, capture_output=True, text=True, timeout=300)
    report = json.loads(out.stdout)
    return {(r["path"], r["start"]["line"]) for r in report["results"]}, report["errors"]


def ast_grep(rule, root):
    out = subprocess.run(["ast-grep", "scan", "--rule", str(rule), "--json=compact", "rs-flag", "rs-pass"],
                         cwd=root, capture_output=True, text=True, timeout=120)
    return {(m["file"], m["range"]["start"]["line"] + 1) for m in json.loads(out.stdout)}, []


class Templates(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.root = Path(cls.tmp.name)
        for d in FIXTURES.iterdir():
            shutil.copytree(d, cls.root / d.name)

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def test_every_template_has_vectors(self):
        shipped = {str(p.relative_to(TEMPLATES)) for p in TEMPLATES.glob("*/*.yml")}
        self.assertEqual(shipped, set(EXPECT))

    def check(self, rel):
        tool = "semgrep" if rel.startswith("semgrep/") else "ast-grep"
        if shutil.which(tool) is None:
            self.skipTest(f"not run: {tool} is not on PATH")
        found, errors = (semgrep if tool == "semgrep" else ast_grep)(TEMPLATES / rel, self.root)
        self.assertEqual(errors, [], f"{rel}: the tool reported errors")
        self.assertEqual(found, EXPECT[rel], f"{rel}: flagged {sorted(found)}")

    def test_closed_config_pydantic(self):
        self.check("semgrep/closed-config-pydantic.yml")

    def test_registry_last_wins_python(self):
        self.check("semgrep/registry-last-wins-python.yml")

    def test_framework_type_in_port(self):
        self.check("semgrep/framework-type-in-port.yml")

    def test_otel_sdk_outside_root(self):
        self.check("semgrep/otel-sdk-outside-root.yml")

    def test_closed_config_serde(self):
        self.check("ast-grep/closed-config-serde.yml")

    def test_registry_last_wins_rust(self):
        self.check("ast-grep/registry-last-wins-rust.yml")


if __name__ == "__main__":
    unittest.main(verbosity=2)
