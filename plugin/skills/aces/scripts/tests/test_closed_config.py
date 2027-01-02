"""Vectors for closed-config.py: each test fails when the requirement it names is false.

    python3 -I tests/test_closed_config.py      (from scripts/)
"""

import importlib.util
import io
import json
import unittest
from contextlib import redirect_stdout
from pathlib import Path

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("closed_config", HERE.parent / "closed-config.py")
cc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cc)


def run(*argv):
    out = io.StringIO()
    with redirect_stdout(out):
        code = cc.main([str(HERE / "fixtures/config"), *argv, "--json"])
    report = json.loads(out.getvalue())
    return code, {t["type"]: t["verdict"] for t in report["types"]}, report


class Verdicts(unittest.TestCase):
    def setUp(self):
        self.code, self.v, self.report = run()

    def test_python(self):
        expect = {"ClosedConfig": "closed", "InheritsClosedConfig": "closed", "OpenAllowConfig": "open",
                  "DefaultConfig": "open", "LegacyOptions": "closed", "DataSettings": "closed",
                  "StructConfig": "closed", "OpenStructConfig": "open", "PlainConfig": "unjudged"}
        got = {t["type"]: t["verdict"] for t in self.report["types"] if t["language"] == "python"}
        self.assertEqual(got, expect)

    def test_rust(self):
        got = {t["type"]: t["verdict"] for t in self.report["types"] if t["language"] == "rust"}
        self.assertEqual(got, {"ClosedConfig": "closed", "OpenConfig": "open", "FlatConfig": "open"})

    def test_typescript_is_reported_degraded(self):
        got = {t["type"]: t["verdict"] for t in self.report["types"] if t["language"] == "typescript"}
        self.assertEqual(got, {"ClosedConfig": "closed", "OpenConfig": "open", "LooseConfig": "open"})
        self.assertEqual(self.report["degraded"], ["typescript"])
        self.assertTrue(self.report["lost"])

    def test_names_outside_the_pattern_are_not_config_types(self):
        self.assertNotIn("NotAConfigName", [t["type"] for t in self.report["types"]])

    def test_open_or_unjudged_fails(self):
        self.assertEqual(self.code, 1)

    def test_nothing_read_cannot_pass(self):
        out = io.StringIO()
        with redirect_stdout(out):
            code = cc.main([str(HERE / "fixtures/config"), "--glob", "nowhere/*.py", "--json"])
        self.assertEqual(code, 2)


if __name__ == "__main__":
    unittest.main()
