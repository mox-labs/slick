"""The plan, the seam check and the gate: what each must catch, and what each must leave alone."""

import copy
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parent.parent


def load(name):
    spec = importlib.util.spec_from_file_location(name.replace("-", "_"), SCRIPTS / (name + ".py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


plans, seams, gate, changed = load("plan-check"), load("seam-check"), load("component-gate"), load("change-check")

PLAN = {
    "component": "greeter", "for": "people who add a language",
    "fits": [{"id": "early", "misfit": "a missing language is found at run time", "test": "pytest"},
             {"id": "swap", "misfit": "a new language edits the caller", "ask": "Does adding one touch only its own file?"}],
    "changes": [{"id": "lang", "change": "greetings come from somewhere else", "touches": ["store"]}],
    "things": {"greeting": "is chosen for a person and said"},
    "ports": [{"name": "phrases", "purpose": "to learn how a language greets", "side": "driven", "in": "core",
               "operations": {"greeting_for(language)": "everyone who greets"}, "fails": "an unknown language is named", "always": ["the same language greets the same way"],
               "leaves_out": "plural forms; a caller needing them formats its own"}],
    "parts": [{"name": "core", "role": "domain", "hides": "how a greeting is chosen", "fits": ["early"], "files": ["app/core.py"], "uses": [], "imports": []},
              {"name": "store", "role": "adapter", "behind": "phrases", "hides": "where greetings are kept", "fits": ["swap"], "files": ["app/store.py"], "uses": ["core"], "imports": ["httpx"]},
              {"name": "root", "role": "root", "hides": "which store is used", "files": ["app/main.py"], "uses": ["core", "store"], "imports": ["*"]}],
    "extends": [],
    "alternatives": [{"division": "one file", "keeps_cheap": [], "why_not": "a new language would edit the caller"}],
}
PORT = "class Phrases(Protocol):\n    def greeting_for(self, language: str) -> str: ...\n"
CLEAN = {"app/core.py": "from typing import Protocol\n" + PORT, "app/store.py": "import httpx\nfrom app.core import x\n",
         "app/main.py": "import click\nfrom app.core import x\nfrom app.store import y\n"}


class Project(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name).resolve()
        self.plan = copy.deepcopy(PLAN)
        self.write(CLEAN)

    def write(self, files):
        for name, text in files.items():
            (self.root / name).parent.mkdir(parents=True, exist_ok=True)
            (self.root / name).write_text(text)

    def run_gate(self):
        path = self.root / "component.plan.json"
        path.write_text(json.dumps(self.plan))
        run = subprocess.run([sys.executable, "-I", str(SCRIPTS / "component-gate.py"), str(path), "--json"],
                             capture_output=True, text=True, env={**os.environ, "XDG_STATE_HOME": str(self.root / "state")})
        return run.returncode, json.loads(run.stdout)

    def kinds(self, report):
        return [f["kind"] for f in report["findings"]]


class Plan(Project):
    def findings(self):
        return plans.check(self.plan, self.root)[0]

    def test_a_sound_plan_has_no_findings(self):
        self.assertEqual(self.findings(), [])

    def questions(self):
        return " ".join(plans.check(self.plan, self.root)[1])

    def test_a_change_behind_a_port_is_checked_there_and_at_the_ports_tests(self):
        row, = plans.again(self.plan)
        self.assertEqual((row["parts"], row["port_tests"], row["if_a_port_moves"]), (["store"], ["phrases"], []))

    def test_a_change_to_the_part_that_states_a_port_reaches_the_adapters_only_if_it_moves(self):
        self.plan["changes"][0]["touches"] = ["core"]
        row, = plans.again(self.plan)
        self.assertEqual((row["parts"], row["if_a_port_moves"]), (["core"], ["root", "store"]))

    def test_a_shared_part_with_no_port_reaches_everyone_who_uses_it(self):
        self.plan["ports"][0]["in"] = "words"
        self.plan["parts"].append({"name": "words", "role": "domain", "hides": "the port", "files": ["app/words.py"]})
        self.plan["changes"][0]["touches"] = ["core"]
        row, = plans.again(self.plan)
        self.assertEqual(row["parts"], ["core", "root", "store"])

    def test_a_change_that_arrives_at_a_port_and_touches_nothing_is_the_best_case(self):
        change = self.plan["changes"][0]
        change.update(touches=[], at="phrases")
        self.assertIn("someone outside writes it", " ".join(self.findings()))
        self.plan["ports"][0].update(others=["a partner"], joins="by name; a duplicate is refused")
        self.assertEqual(self.findings(), [])
        del change["at"]
        self.assertEqual(len(self.findings()), 1)

    def test_each_way_a_plan_contradicts_itself_is_found(self):
        def both(p): p["fits"][0]["ask"] = "?"
        def neither(p): del p["fits"][0]["test"]
        def unheld(p): p["parts"][0]["fits"] = []
        def loop(p): p["parts"][0]["uses"] = ["core"]
        def unknown(p): p["changes"][0]["touches"] = ["nowhere"]
        def misspelt(p): p["alternative"] = p.pop("alternatives")
        def outside(p): p["parts"][0]["files"] = ["../*.py"]
        def absent(p): p["extends"] = ["app/gone.py"]
        self.each_is_found(both, neither, unheld, loop, unknown, misspelt, outside, absent)

    def test_each_way_the_roles_and_ports_are_wrong_is_found(self):
        def no_things(p): p["things"] = {}
        def ports_unsaid(p): del p["ports"]
        def domain_knows_an_adapter(p): p["parts"][0]["uses"], p["parts"][1]["uses"] = ["store"], []
        def adapter_knows_an_adapter(p): p["parts"].append({**p["parts"][1], "name": "b", "fits": [], "files": ["app/b.py"], "uses": ["store"]})
        def behind_nothing(p): p["parts"][1]["behind"] = "gone"
        def two_roots(p): p["parts"].append({**p["parts"][2], "name": "other", "files": ["app/o.py"]})
        def no_domain(p): p["parts"][0]["role"] = "root"
        def nobody_needs_it(p): p["ports"][0]["operations"]["close()"] = ""
        def nobody_behind(p): p["parts"][1]["behind"] = p["ports"][0]["name"] = "other"; p["ports"].append({**p["ports"][0], "name": "phrases"})
        def open_without_rules(p): p["ports"][0]["others"] = ["a partner"]
        def rules_without_authors(p): p["ports"][0]["joins"] = "by name"
        def stated_by_the_root(p): p["ports"][0]["in"] = "root"
        def no_side(p): p["ports"][0]["side"] = "left"
        self.each_is_found(no_things, ports_unsaid, domain_knows_an_adapter, adapter_knows_an_adapter, behind_nothing, two_roots,
                           no_domain, nobody_needs_it, nobody_behind, open_without_rules, rules_without_authors, stated_by_the_root, no_side)

    def each_is_found(self, *faults):
        for fault in faults:
            with self.subTest(fault.__name__):
                self.plan = copy.deepcopy(PLAN)
                fault(self.plan)
                self.assertTrue(self.findings())

    def test_a_library_that_talks_to_nothing_needs_no_port_and_no_root(self):
        self.plan.update(ports=[], parts=[{**self.plan["parts"][0], "fits": ["early", "swap"]}])
        self.plan["changes"][0]["touches"] = ["core"]
        self.assertEqual(self.findings(), [])

    def test_a_library_may_leave_the_choice_of_adapters_to_its_caller(self):
        def no_root(p): p["parts"].pop()
        no_root(self.plan)
        self.assertEqual(self.findings(), [])
        self.assertIn("no root", self.questions())

    def test_one_division_is_asked_about_and_never_refused(self):
        self.plan["alternatives"] = []
        self.assertEqual(self.findings(), [])
        self.assertIn("only one division", self.questions())

    def test_one_technology_may_keep_two_promises(self):
        self.plan["ports"].append({**self.plan["ports"][0], "name": "offsets"})
        self.plan["parts"][1]["behind"] = ["phrases", "offsets"]
        self.assertEqual(self.findings(), [])
        self.plan["parts"][1]["behind"] = ["phrases", "gone"]
        self.assertEqual(len(self.findings()), 2)

    def test_an_adapter_people_drive_it_by_leaves_nothing_to_choose(self):
        self.plan["ports"][0]["side"] = "driving"
        self.plan["parts"].pop()
        self.assertEqual(self.findings(), [])

    def test_a_command_line_is_an_adapter_and_two_adapters_may_keep_one_promise(self):
        self.plan["ports"].append({"name": "greeting", "purpose": "to be greeted", "side": "driving", "in": "core",
                                   "operations": {"greet(person)": "everyone"}, "fails": "says which language is missing", "always": ["someone is greeted once"], "leaves_out": "nothing yet"})
        self.plan["parts"] += [{"name": "cli", "role": "adapter", "behind": "greeting", "hides": "how it is typed", "files": ["app/cli.py"], "uses": ["core"]},
                               {**self.plan["parts"][1], "name": "memory", "files": ["app/memory.py"]}]
        self.assertEqual(self.findings(), [])

    def test_an_addition_to_someone_elses_seam_needs_only_its_adapter(self):
        self.plan["extends"] = ["app/core.py"]
        self.plan["ports"][0]["in"] = "app/core.py"
        self.plan["parts"] = [{**self.plan["parts"][1], "fits": ["early", "swap"], "uses": []}]
        self.assertEqual(self.findings(), [])

    def test_what_only_a_reader_can_judge_is_asked_and_not_found(self):
        self.assertEqual(self.questions(), "")
        self.plan["ports"][0]["name"] = self.plan["parts"][1]["behind"] = "httpx_client"
        self.assertIn("named for a technology", self.questions())
        self.plan["changes"][0]["touches"] = ["core"]
        self.assertIn("no expected change lands behind it", self.questions())
        self.plan["parts"][0]["imports"] = ["pydantic"]
        self.assertIn("the domain imports pydantic", self.questions())
        self.assertEqual(self.findings(), [])


class Gate(Project):
    def test_code_that_matches_goes_to_review_and_is_not_called_a_pass(self):
        code, report = self.run_gate()
        self.assertEqual((code, report["findings"], report["next"]), (0, [], "review"))
        self.assertEqual([t["run"] for t in report["tests"]], ["pytest"])
        self.assertEqual(len(report["asks"]), 2)

    def test_an_extension_point_asks_for_a_trial_from_outside(self):
        self.plan["ports"][0].update(others=["the vault team"], joins="by name; a duplicate is refused")
        self.assertIn("as the vault team would", " ".join(a["ask"] for a in self.run_gate()[1]["asks"]))

    def test_a_part_reaching_what_the_plan_does_not_allow(self):
        self.write({"app/core.py": "from app.store import y\nimport requests\n"})
        code, report = self.run_gate()
        self.assertEqual((code, self.kinds(report)), (1, ["reach", "reach"]))

    def test_a_file_no_part_claims(self):
        self.write({"app/helpers.py": "x = 1\n"})
        self.assertEqual(self.kinds(self.run_gate()[1]), ["unplanned"])

    def test_generated_code_and_tests_are_left_alone(self):
        self.write({"app/gen/api.py": "import requests\n", "app/tests/test_core.py": "import requests\n"})
        self.assertEqual(self.run_gate()[1]["findings"], [])

    def test_a_part_not_written_yet_is_work_and_never_a_stuck_fault(self):
        self.plan["parts"][1]["files"] = ["app/later.py"]
        (self.root / "app/store.py").write_text("")
        for note in ("a", "b", "c", "d"):
            self.write({"app/core.py": f"# {note}\n"})
            self.plan["parts"][0]["files"] = ["app/core.py", "app/store.py"]
            self.assertEqual(self.run_gate()[1]["next"], "build")

    def test_a_finding_that_survives_a_change_sends_the_work_back_to_the_plan(self):
        self.write({"app/core.py": "import requests\n"})
        self.assertEqual(self.run_gate()[1]["next"], "build")
        self.assertEqual(self.run_gate()[1]["next"], "build", "running it again without a change is not a round")
        self.write({"app/core.py": "import requests\n# tried\n"})
        self.assertEqual(self.run_gate()[1]["next"], "replan")
        self.write({"app/core.py": "import requests\n# tried again\n"})
        self.assertEqual(self.run_gate()[1]["next"], "ask")
        self.write(CLEAN)
        self.assertEqual(self.run_gate()[1]["next"], "review")

    def test_a_file_that_cannot_be_judged_is_not_a_pass(self):
        self.write({"app/core.py": "def (:\n"})
        self.assertEqual(self.run_gate()[0], 2)

    def test_a_link_out_of_the_project_is_not_followed(self):
        with tempfile.TemporaryDirectory() as other:
            (Path(other) / "x.py").write_text("import requests\n")
            (self.root / "app/x.py").symlink_to(Path(other) / "x.py")
            self.assertEqual(self.run_gate()[1]["findings"], [])

    def test_nothing_named_in_the_plan_is_run(self):
        self.plan["fits"][0]["test"] = f"touch {self.root}/ran"
        self.run_gate()
        self.assertFalse((self.root / "ran").exists())


    def test_holding_the_packages_root_file_opens_nothing_beneath_it(self):
        self.plan["parts"][0]["files"].append("app/__init__.py")
        self.write({"app/__init__.py": "", "app/core.py": CLEAN["app/core.py"] + "from app.store import y\n"})
        self.assertEqual([f["name"] for f in self.run_gate()[1]["findings"]], ["app.store"])

    def test_a_port_in_a_packages_root_file_serves_the_adapters_beneath_it(self):
        self.plan["ports"][0]["in"] = "core"
        self.plan["parts"][0]["files"] = ["app/__init__.py"]
        self.plan["parts"].insert(2, {**self.plan["parts"][1], "name": "other", "files": ["app/other.py"], "fits": []})
        self.plan["parts"][3]["uses"] = [*self.plan["parts"][3]["uses"], "other"]
        (self.root / "app/core.py").unlink()
        self.write({"app/__init__.py": CLEAN["app/core.py"], "app/store.py": "import httpx\nfrom app import Phrases\n",
                    "app/other.py": "from app import Phrases\nfrom app.store import y\n", "app/main.py": "from app.store import y\nfrom app.other import z\n"})
        self.assertEqual([f["file"] for f in self.run_gate()[1]["findings"]], ["app/other.py"])

    def test_source_in_a_folder_the_plan_never_names_is_asked_about(self):
        self.write({"extra/bypass.py": "import sqlite3\n"})
        self.assertIn("extra", " ".join(self.run_gate()[1]["questions"]))

    def test_a_package_that_is_all_one_part_is_used_by_its_name(self):
        (self.root / "app/core.py").unlink()
        self.plan["parts"][0]["files"] = ["core/**/*.py"]
        self.write({"core/__init__.py": "from core.ports import Phrases\n", "core/ports.py": CLEAN["app/core.py"],
                    "app/store.py": "import httpx\nfrom core import Phrases\n", "app/main.py": "from core import x\nfrom app.store import y\n"})
        self.assertEqual(self.run_gate()[1]["findings"], [])

    def test_a_database_in_the_standard_library_is_still_a_technology(self):
        self.write({"app/core.py": "import sqlite3, json\n" + CLEAN["app/core.py"]})
        code, report = self.run_gate()
        self.assertEqual([(f["kind"], f["name"]) for f in report["findings"]], [("reach", "sqlite3")])

    def test_an_addition_to_an_existing_seam_may_use_it_and_need_not_claim_its_neighbours(self):
        self.plan.update(extends=["app/core.py"], parts=[self.plan["parts"][1]])
        self.plan["ports"][0]["in"] = "app/core.py"
        self.plan["parts"][0].update(uses=[], fits=["early", "swap"])
        code, report = self.run_gate()
        self.assertEqual((code, report["findings"]), (0, []))


class Ports(Project):
    def test_an_operation_the_plan_gives_no_user_is_found_and_so_is_one_never_built(self):
        self.write({"app/core.py": CLEAN["app/core.py"] + "    def plural(self): ...\n"})
        self.assertEqual([f["name"] for f in self.run_gate()[1]["findings"]], ["phrases.plural"])
        self.write({"app/core.py": CLEAN["app/core.py"].replace("greeting_for", "_hidden")})
        self.assertEqual([f["name"] for f in self.run_gate()[1]["findings"]], ["phrases.greeting_for"])

    def test_a_port_that_cannot_be_found_is_a_question_and_not_a_pass(self):
        self.write({"app/core.py": "import json\n"})
        self.assertIn("were not compared", " ".join(self.run_gate()[1]["questions"]))

    def test_the_operations_of_each_language_are_read(self):
        for name, text in {
            "p.py": "class Base(Protocol):\n    def add(self, x: int) -> None: ...\nclass RunStore(Base):\n    async def last(self): ...\n    def _own(self): ...\n",
            "p.rs": "/// A { brace\npub trait RunStore: Send {\n    fn add(&self, x: Vec<(u8, u8)>) -> Result<(), E>;\n    fn last(&self) -> u8 {\n        let f = |a| { g(a) };\n        f(1)\n    }\n}\nfn other() {}\n",
            "p.ts": "export interface RunStore extends X {\n  name: string;\n  add(\n    x: number,\n    done: (n: number) => void,\n  ): Promise<void>;\n  last?: () => number\n}\nfunction other() {}\n",
        }.items():
            with self.subTest(name):
                self.write({name: text})
                self.assertEqual(sorted(gate.declared("run-store", [Path(name)], self.root)), ["add", "last"])


    def test_ordinary_shapes_of_a_port_are_read_whole(self):
        for name, text, operations in (
            ("a.ts", "export interface RunStore<T extends { id: string }> extends Base {\n  save(x: T): void;\n  find<\n    K,\n  >(k: K): T;\n"
                     "  query: <U>(f: string) => Promise<U[]>;\n  mode: (\"fast\" | \"safe\") | null;\n  one(a: { b: number }): { c: string };\n}\ninterface Base { close(): void }\n",
             {"save", "find", "query", "one", "close"}),
            ("f.ts", "interface Run { format(): string }\ninterface Repo<T> { save(x: T): void }\nexport interface RunStore extends Repo<Run> {\n"
                     "  query:\n    (f: string) => Promise<Run[]>;\n  find(id: string):\n    | Run\n    | null;\n  stats(): [{ a: number }, { b: number }];\n}\n",
             {"save", "query", "find", "stats"}),
            ("g.ts", "interface Base { close(): void }\nexport type RunStore = Base & { add(x: 'a' | 'b'): void };\n", {"close", "add"}),
            ("i.ts", "interface Base { close(): void }\nexport type RunStore = { op(): '<' | '<='; open(): '('; cb: (x: string) =>\n  void; add(x: string): void } & Base;\n", {"op", "open", "cb", "add", "close"}),
            ("j.ts", "export abstract class RunStore {\n  url(id: string): string { return `https://x/${id}`; }\n  abstract save(r: Run): Promise<void>;\n}\n", {"url", "save"}),
            ("h.py", "class RunStore(Protocol):\n    def __call__(self): ...\n    def _own(self): ...\n", {"__call__"}),
            ("b.ts", "abstract class RunStore {\n  constructor(private x: number) {}\n  async list(): Promise<number[]> { return []; }\n  private own() {}\n}\n", {"list"}),
            ("c.ts", "export type RunStore = {\n  add: (x: number) => void;\n};\n", {"add"}),
            ("d.rs", 'trait RunStore: Base {\n  fn url(&self) -> &str { "https://x" }\n  fn digest(&self, b: [u8; 32], x: u8) -> bool;\n}\ntrait Base { fn close(&self); }\n', {"url", "digest", "close"}),
            ("e.py", "class Base(Protocol[T]):\n    def add(self): ...\nclass RunStore(Base[int], other.Thing): ...\n", {"add"}),
        ):
            self.write({name: text})
            self.assertEqual(set(gate.declared("run store", [Path(name)], self.root)), operations, name)
        self.assertEqual(gate.declared("run store", [Path("d.rs")], self.root)["digest"], "digest(&self, b: [u8; 32], x: u8) -> bool")
        self.assertEqual(gate.declared("run store", [Path("b.ts")], self.root)["list"], "list(): Promise<number[]>")
        self.assertEqual(gate.declared("run store", [Path("a.ts")], self.root)["one"], "one(a: { b: number }): { c: string }")


class Change(Project):
    def after(self, files, expected=None):
        with tempfile.TemporaryDirectory() as new:
            old, self.root = self.root, Path(new).resolve()
            self.write({**CLEAN, **files, "component.plan.json": json.dumps(self.plan)})
            argv = ["--before", str(old), *(["--change", expected] if expected else []), "--json"]
            run = subprocess.run([sys.executable, "-I", str(SCRIPTS / "change-check.py"), str(self.root / "component.plan.json"), *argv],
                                 capture_output=True, text=True)
            self.root = old
            return run.returncode, json.loads(run.stdout)

    def test_a_change_that_lands_where_the_plan_said(self):
        code, out = self.after({"app/store.py": CLEAN["app/store.py"] + "z = 1\n", "app/tests/test_x.py": "z = 1\n"}, "lang")
        self.assertEqual((code, list(out["edited"]), out["outside"]), (0, ["store"], []))

    def test_a_change_that_reaches_further_than_the_plan_said(self):
        code, out = self.after({"app/main.py": CLEAN["app/main.py"] + "z = 1\n", "app/extra.py": "z = 1\n"}, "lang")
        self.assertEqual((code, list(out["edited"]), out["outside"]), (1, ["root"], ["app/extra.py"]))

    def test_a_port_that_moved_is_found_even_when_its_names_did_not(self):
        code, out = self.after({"app/core.py": CLEAN["app/core.py"].replace("language: str", "language: str, count: int")})
        self.assertEqual((code, out["ports"]["phrases"]["altered"]), (1, ["greeting_for"]))

    def test_a_port_that_is_gone_or_a_file_nobody_expected_is_found(self):
        code, out = self.after({"app/core.py": "x = 1\n"})
        self.assertEqual((code, out["ports"]["phrases"]["removed"]), (1, ["greeting_for"]))
        code, out = self.after({"app/extra.py": "x = 1\n"}, "lang")
        self.assertEqual((code, len(out["findings"])), (1, 1))

    def test_a_change_the_plan_never_named_cannot_be_judged(self):
        self.assertEqual(self.after({}, "nothing")[0], 2)


class Seam(unittest.TestCase):
    def kinds(self, path, text):
        return [f["kind"] for f in seams.judge(Path(path), text)]

    def test_a_registry_that_replaces_in_silence(self):
        flag = {
            "r.py": "class R:\n    def register(self, k, v):\n        self._x[k] = v\n",
            "r.rs": "fn register(mut self, k: &str, f: impl Fn(&V) -> T) -> Self {\n    self.x.insert(k.to_owned(), f);\n    self\n}\n",
            "r.ts": "class R {\n\tregister(k: string, f: (c: C) => T): this {\n\t\tthis.x.set(k, f);\n\t\treturn this;\n\t}\n}\n",
        }
        leave = {
            "r.py": "class R:\n    def register(self, k, v):\n        if k in self._x:\n            raise ValueError(k)\n        self._x[k] = v\n",
            "r.rs": "fn register(mut self, k: &str, f: F) -> Self {\n    if self.x.contains_key(k) { panic!() }\n    self.x.insert(k.to_owned(), f);\n    self\n}\n",
            "r.ts": "class R {\n\tregister(k: string, f: F): this {\n\t\tif (this.x.has(k)) throw new Error(k);\n\t\tthis.x.set(k, f);\n\t\treturn this;\n\t}\n}\n",
        }
        for name, text in flag.items():
            with self.subTest("flag " + name):
                self.assertEqual(self.kinds(name, text), ["registry-replaces"])
        for name, text in leave.items():
            with self.subTest("leave " + name):
                self.assertEqual(self.kinds(name, text), [])

    def test_other_ways_to_write_the_same_registry(self):
        self.assertEqual(self.kinds("r.rs", "impl R {\n    fn register(&self, k: K, v: V) {\n        let _ = self.m.borrow_mut().insert(k, v);\n    }\n}\n"), ["registry-replaces"])
        self.assertEqual(self.kinds("r.rs", "impl R {\n    fn register(&mut self, k: K, v: V) -> R {\n        if self.m.get(&k).is_some() { return Err(k); }\n        self.m.insert(k, v);\n    }\n}\n"), [])

        self.assertEqual(self.kinds("r.rs", "impl R {\n    fn register(&mut self, k: K, v: V) { self.x.insert(k, v); }\n}\n"), ["registry-replaces"])
        self.assertEqual(self.kinds("r.ts", "class R {\n  register(k: string, v: H): { ok: boolean } {\n    this.x.set(k, v);\n    return { ok: true };\n  }\n}\n"), ["registry-replaces"])
        self.assertEqual(self.kinds("r.py", "class R:\n    def register(self, k, v):\n        if k in self._x.keys():\n            raise ValueError(k)\n        self._x[k] = v\n"), [])

    def test_a_config_that_drops_what_it_does_not_know(self):
        head = "from pydantic import BaseModel, ConfigDict\nclass AConfig(BaseModel):\n"
        self.assertEqual(self.kinds("c.py", head + "    x: int\n"), ["open-config"])
        for kept in ("forbid", "allow"):  # `allow` keeps the field, so something later can still refuse it
            self.assertEqual(self.kinds("c.py", head + f'    model_config = ConfigDict(extra="{kept}")\n    x: int\n'), [])

    def test_an_import_of_another_packages_private_module(self):
        self.assertEqual(self.kinds("a/x.py", "from mcp._internal import y\n"), ["private-import"])
        for fine in ("from a._inner import y\n", "from . import _y\n", "from __future__ import annotations\n", "import _thread\n"):
            self.assertEqual(self.kinds("a/x.py", fine), [], fine)

    def test_a_decision_made_by_reading_an_errors_text(self):
        body = "try:\n    f()\nexcept E as e:\n    if {}:\n        g()\n"
        self.assertEqual(self.kinds("x.py", body.format('"gone" in str(e).lower()')), ["error-text"])
        self.assertEqual(self.kinds("x.py", body.format("e.code in GONE")), [])

    def test_a_port_that_imports_a_technology(self):
        self.assertEqual(self.kinds("ports/model.py", "import pydantic_ai\n"), ["technology-in-port"])
        self.assertEqual(self.kinds("adapters/model.py", "import pydantic_ai\n"), [])


if __name__ == "__main__":
    unittest.main()
