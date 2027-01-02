"""Runs two flows, the issue digest and the review panel, from Python, and checks each run against the
table of RFC-0002, where both flows were first printed.

    .venv/bin/python -m unittest discover tests

The documents are in the repo's `tests/manifests/`, which `tests/rfc.rs` describes.

EVERY COMPONENT HERE IS A STAND-IN, not the gnx component: recon's is SQLite over six made-up
issues, the model step and the agent step call no model, and guild's three commands are a few
lines each. Every value is a `TypedStruct`, as a value with no proto is.
"""

import asyncio
import json
import logging
import sqlite3
import unittest
from pathlib import Path

from google.protobuf import any_pb2
from google.protobuf.json_format import ParseError

from slickit import Channel, CheckFailed, Due, Frame, Refused, Run, SemanticExtensionRegistry, TypedExtensionRegistry, check, config_of, drive, drive_channel, flat, typed_struct


def document(name):
    return (Path(__file__).parent / "../../../tests/manifests" / f"{name}.json").read_text()


MANIFESTS = [document(name) for name in ("recon.v1.Recon", "matrix.v1.model-step", "guild.v1.Guild", "matrix.v1.AgentStep")]
DIGEST, REVIEW, WEEKLY = document("gnx.v1.IssueDigest"), document("guild.v1.ArchitectureReview"), document("example.v1.Weekly")

ISSUES = [
    (101, "Check rejects a flow with a trailing comma", "open", 3),
    (102, "Document the step id format", "open", 200),
    (103, "Registry: Python binding", "open", 40),
    (104, "Loop of zero rounds panics", "closed", 10),
    (105, "Rename Construct in the proto comments", "open", 120),
    (106, "Typo in README", "closed", 300),
]


def frame(name, **fields):
    """A frame whose value has no proto: a `TypedStruct` of the type the frame names."""
    return Frame(name=name, value=typed_struct(name, fields))


def fields_of(frames, name):
    return next(config_of(f.value)[1] for f in frames if f.name == name)


def stand_ins(verdicts=None, failures=0):
    """A host's registry: the manifests, with the issue digest given a `config` type so that it
    can be used as a step, and stand-in components. `failures` is how many times a query raises
    first."""
    verdicts, archives, left = verdicts or {}, {}, [failures]
    registry = SemanticExtensionRegistry()
    digest = json.loads(DIGEST)
    digest["spec"]["config"] = "gnx.v1.IssueDigestConfig"
    for manifest in [*MANIFESTS, json.dumps(digest)]:
        registry.catalog.add(manifest)

    def survey(config):
        def run(frames, _):
            db = sqlite3.connect(":memory:")
            db.execute("CREATE TABLE issues (number INTEGER, title TEXT, state TEXT, updated TEXT)")
            db.executemany("INSERT INTO issues VALUES (?, ?, ?, date('now', '-' || ? || ' days'))", ISSUES)
            archives[config["mission"]] = db
            return [frame("type.googleapis.com/recon.v1.SurveyDocument", archive=config["mission"], tables={"issues": len(ISSUES)})]
        return run

    def query(config):
        def run(frames, _):
            if left[0] > 0:
                left[0] -= 1
                raise RuntimeError("archive busy")
            db = archives[fields_of(frames, "recon.v1.SurveyDocument")["archive"]]
            return [frame("recon.v1.QueryRows", rows=[list(row) for row in db.execute(config["sql"])])]
        return run

    async def reviewer(config, frames):  # async, as gnx's agent step is
        return [frame("matrix.v1.AgentResponse", agent=config["agent"], verdict=verdicts.get(config["agent"]), read=[f.name for f in frames])]

    def tally(config):
        def run(frames, _):
            votes = [config_of(f.value)[1]["verdict"] for f in frames]
            approve = votes.count("approve")
            rest = frame("guild.v1.Unanimity") if approve == len(votes) else frame("guild.v1.Dispute", dissent=len(votes) - approve)
            return [frame("guild.v1.Consensus", approve=approve, of=len(votes)), rest]
        return run

    registry.typed.register("recon.v1.SurveyConfig", survey)
    registry.typed.register("recon.v1.QueryConfig", query)
    registry.typed.register("matrix.v1.ModelStepConfig", lambda c: lambda frames, _: [frame("matrix.v1.model-call", text=f"[no model called] {c['prompt']}")])
    registry.typed.register("matrix.v1.AgentStepConfig", lambda c: lambda frames, _: reviewer(c, frames))
    registry.typed.register("guild.v1.TallyConfig", tally)
    registry.typed.register("guild.v1.DeliberateConfig", lambda c: lambda frames, _: [frame("guild.v1.Deliberation", text="the dissenters explained")])
    registry.typed.register("guild.v1.ChallengeConfig", lambda c: lambda frames, _: [frame("guild.v1.ChallengeAnswers", text="one dismissed concern named")])
    return registry


# A condition's frame: the name is the condition, and the value names its own type.
QUESTION = [Frame(name="question-given", value=typed_struct("example.v1.Question", {"text": "Should the kernel hand out one due step or a batch?"}))]


class TheRfcsFlows(unittest.TestCase):
    def setUp(self):
        logging.getLogger("slickit").setLevel(logging.ERROR)  # the stand-in failures are meant

    def play(self, flow, given=(), retries=0, **kw):
        registry = stand_ins(**kw)
        return asyncio.run(drive(check(registry.catalog, flow), registry.typed, given, retries=retries))

    def test_the_issue_digest_establishes_digest_written(self):
        self.assertEqual(self.play(DIGEST).established, ["digest-written"])

    def test_a_query_that_fails_once_and_is_retried_leaves_the_same_board(self):
        self.assertEqual(self.play(DIGEST, failures=1, retries=1).construct, self.play(DIGEST).construct)

    def test_with_both_queries_skipped_the_digest_is_not_written(self):
        result = self.play(DIGEST, failures=2)
        self.assertEqual((result.not_established, result.passed_over), (["digest-written"], ["digest"]))
        why = [(s.id, s.attempt, s.reason, s.message) for s in result.skipped]
        self.assertEqual(why, [("open-issues", 1, "failed", "archive busy"), ("stale-issues", 1, "failed", "archive busy")])
        self.assertNotIn("digest", [f.author for f in flat(result.construct)])

    def test_the_review_panel_when_the_reviewers_disagree(self):
        result = self.play(REVIEW, QUESTION, verdicts={"dijkstra": "approve", "vector": "reject", "lamport": "approve"})
        self.assertCountEqual(result.established, ["guild.v1.Consensus", "guild.v1.Deliberation", "lotfi-assessed", "validation-criteria"])
        self.assertCountEqual(result.not_established, ["guild.v1.Blocking", "guild.v1.ChallengeAnswers"])

    def test_the_review_panel_when_every_reviewer_approves(self):
        result = self.play(REVIEW, QUESTION, verdicts=dict.fromkeys(["dijkstra", "vector", "lamport"], "approve"))
        self.assertCountEqual(result.established, ["guild.v1.Consensus", "guild.v1.ChallengeAnswers", "validation-criteria"])
        self.assertCountEqual(result.not_established, ["guild.v1.Blocking", "guild.v1.Deliberation", "lotfi-assessed"])

    def test_a_flow_used_as_a_step_hands_back_what_it_provides_under_the_steps_name(self):
        result = self.play(WEEKLY)
        self.assertEqual(result.established, ["digest-written"])
        self.assertEqual({f.author for f in flat(result.construct)}, {"weekly"})

    def test_start_refuses_a_missing_and_an_unexpected_frame(self):
        with self.assertRaises(Refused) as missing:
            Run(check(stand_ins().catalog, REVIEW), [])
        self.assertEqual((missing.exception.refusal.code, missing.exception.refusal.names), ("missing-input", ["question-given"]))
        with self.assertRaises(Refused) as extra:
            Run(check(stand_ins().catalog, REVIEW), QUESTION + [Frame(name="guild.v1.Dispute")])
        self.assertEqual(extra.exception.refusal.code, "unexpected-input")

    def test_complete_retry_and_skip_are_refused_and_change_nothing(self):
        def refused(call, *args):
            with self.assertRaises(Refused) as refusal:
                call(*args)
            return refusal.exception.refusal.code

        run = Run(check(stand_ins().catalog, DIGEST))
        survey, wrote = run.next(), [frame("recon.v1.SurveyDocument", archive="a")]
        self.assertEqual(refused(run.complete, Due(id=survey.id, attempt=2), wrote), "wrong-attempt")
        self.assertEqual(refused(run.complete, survey, [frame("recon.v1.QueryRows", rows=[])]), "not-provided")
        self.assertEqual(refused(run.complete, survey, []), "nothing-added")
        run.retry(survey)
        self.assertEqual(refused(run.complete, survey, wrote), "not-handed-out")
        again = run.next()
        self.assertEqual((again.id, again.attempt), (survey.id, 2))
        self.assertEqual(refused(run.skip, survey, "failed"), "wrong-attempt")
        self.assertEqual(refused(run.skip, again, "fialed"), "unknown-reason")
        run.complete(again, wrote)
        self.assertEqual(refused(run.retry, again), "not-handed-out")

    def test_a_config_nothing_is_registered_for_fails_before_anything_runs(self):
        with self.assertRaises(LookupError):
            asyncio.run(drive(check(stand_ins().catalog, DIGEST), TypedExtensionRegistry()))

    def test_a_config_with_no_proto_reaches_its_builder_as_it_was_written(self):
        config = {"mission": "gh-audit", "limit": 3, "rate": 0.5, "tags": ["a", {"n": 1}], "since": None}
        self.assertEqual(json.dumps(config_of(typed_struct("recon.v1.SurveyConfig", config))[1], sort_keys=True), json.dumps(config, sort_keys=True))

    def test_a_value_is_an_object_and_not_a_bare_list(self):
        with self.assertRaises(ParseError):
            typed_struct("research.v1.claims", [])

    def test_a_flow_that_does_not_pass_raises_its_problems(self):
        with self.assertRaises(CheckFailed) as failed:
            check(stand_ins().catalog, DIGEST.replace("digest-written", "digest-writen", 1))
        self.assertTrue(failed.exception.problems)

    def test_whoever_composes_a_flow_finds_a_component_by_its_description(self):
        found = lambda description: [m.metadata.name for m in stand_ins().find(description)]
        self.assertEqual(found(""), ["recon.v1.Recon", "matrix.v1.model-step", "guild.v1.Guild", "matrix.v1.AgentStep", "gnx.v1.IssueDigest"])
        self.assertEqual(found("COUNTS every verdict"), ["guild.v1.Guild"])  # a command's description, in any case
        self.assertEqual(found("one model call"), ["matrix.v1.model-step"])  # the component's own description
        self.assertEqual(found("counts invoices"), [])


class Integrating(unittest.TestCase):
    """Two drafts made side by side and brought together. A mock: these agents do not exist."""

    def flow(self, integrator=None):
        def step(name, requires, provides, config):
            return {"config": {"name": name, "typedConfig": config}, "requires": requires, "provides": provides}

        def agent(name):
            return {"@type": "matrix.v1.AgentStepConfig", "agent": name}

        integrate = {"@type": "slick.v1alpha1.Integrate"} | ({"with": agent(integrator)} if integrator else {})
        branches = [{"steps": [step(f"draft-{x}", ["asked"], ["drafted"], agent(x))]} for x in "ab"]
        return json.dumps({"apiVersion": "slick/v1alpha1", "kind": "Flow", "metadata": {"name": "mock.v1.Drafts"}, "spec": {
            "requires": ["asked"], "provides": ["chosen"], "conditions": [{"name": n} for n in ("asked", "drafted", "chosen")],
            "steps": [{"config": {"name": "drafts", "typedConfig": {"@type": "slick.v1alpha1.Parallel", "branches": branches}}},
                      step("pick", ["drafted"], ["chosen"], integrate)]}})

    def play(self, flow):
        shown = []
        def build(config):
            def run(_, construct):
                shown.append(construct)
                return [frame("matrix.v1.AgentResponse", by=config["agent"])]
            return run
        typed = TypedExtensionRegistry()
        typed.register("matrix.v1.AgentStepConfig", build)
        result = asyncio.run(drive(check(stand_ins().catalog, flow), typed, [Frame(name="asked")]))
        return [config_of(f.value)[1]["by"] for f in flat(result.construct) if f.name == "chosen"], [c for c in shown if c is not None], result

    def test_last_by_default(self):
        by, shown, result = self.play(self.flow())
        self.assertEqual((by, shown), (["a", "b"], []))  # what each branch made last
        self.assertEqual([(p.step, p.index) for p in result.construct.parts], [("", 0), ("drafts", 1), ("drafts", 2), ("pick", 0)])

    def test_an_integrator_is_shown_the_branches(self):
        by, [shown], _ = self.play(self.flow("judge"))
        self.assertEqual(by, ["judge"])
        self.assertEqual([[f.author for f in flat(p.construct)] for p in shown.parts], [["draft-a"], ["draft-b"]])

    def test_a_component_written_for_a_step_can_integrate(self):
        # Every component is called alike. Once one that took only the frames was skipped as an integrator.
        registry = stand_ins()
        result = asyncio.run(drive(check(registry.catalog, self.flow("judge")), registry.typed, [Frame(name="asked")]))
        self.assertEqual((result.established, len(result.skipped)), (["chosen"], 0))

    def test_a_frame_handed_back_is_a_choice(self):
        # A draft picked in both rounds is one draft to the step that reads it.
        def step(name, requires, provides, config=None):
            return {"config": {"name": name, "typedConfig": config or agent}, "requires": requires, "provides": provides}

        agent = {"@type": "matrix.v1.AgentStepConfig", "agent": "mock"}
        round_ = [step("write", ["asked"], ["draft"]), step("judge", ["draft"], ["best"], {"@type": "slick.v1alpha1.Integrate", "with": agent})]
        rounds = {"config": {"name": "rounds", "typedConfig": {"@type": "slick.v1alpha1.Loop", "rounds": 2, "steps": round_}}}
        flow = check(stand_ins().catalog, json.dumps({"apiVersion": "slick/v1alpha1", "kind": "Flow", "metadata": {"name": "mock.v1.BestOfTwo"}, "spec": {
            "requires": ["asked"], "provides": ["read"], "conditions": [{"name": n} for n in ("asked", "draft", "best", "read")],
            "steps": [rounds, step("reader", ["best"], ["read"])]}}))
        typed = TypedExtensionRegistry()
        # The judge always picks the first draft. The others say how much they were handed.
        typed.register("matrix.v1.AgentStepConfig", lambda _: lambda frames, construct: [frames[0] if construct else frame("matrix.v1.AgentResponse", by=len(frames))])
        result = asyncio.run(drive(flow, typed, [Frame(name="asked")]))
        self.assertEqual([config_of(f.value)[1]["by"] for f in flat(result.construct) if f.name == "read"], [1])
        channel = Channel({"flow": flow})
        channel.post("user", "asked")
        self.assertEqual(asyncio.run(drive_channel(channel, typed, most=2)), 1)
        self.assertEqual([config_of(e.value)[1]["by"] for e in channel.entries if e.name == "read"], [1])

    def test_choose(self):
        run = Run(check(stand_ins().catalog, self.flow("judge")), [Frame(name="asked")])
        for step in [run.next(), run.next()]:
            run.complete(step, [frame("matrix.v1.AgentResponse", by=step.step.config.name)])
        pick = run.next()
        with self.assertRaises(Refused) as refused:
            run.choose(pick, [7])
        self.assertEqual(refused.exception.refusal.code, "not-handed")
        run.choose(pick, [0])
        self.assertEqual(fields_of(flat(run.result().construct), "chosen")["by"], "draft-a")


class ConfigsAsTheyAreWritten(unittest.TestCase):
    """slick takes a config as its own message or through a `TypedStruct`, with a prefix or without."""

    def built(self, config):
        catalog, typed, got = stand_ins().catalog, TypedExtensionRegistry(), []
        typed.register("matrix.v1.AgentStepConfig", lambda c: got.append(c) or (lambda *_: [frame("matrix.v1.AgentResponse")]))
        flow = json.loads(DIGEST) | {"spec": {"provides": ["matrix.v1.AgentResponse"], "steps": [{"config": {"name": "ask", "typedConfig": config}}]}}
        result = asyncio.run(drive(check(catalog, json.dumps(flow)), typed))
        self.assertEqual(list(result.established), ["matrix.v1.AgentResponse"])
        return got

    def test_each_form_reaches_the_builder_the_same(self):
        fields = {"agent": "a", "limit": 0, "say": "", "nested": {"@type": "not.a/config"}}
        for prefix in ("", "type.googleapis.com/"):
            self.assertEqual(self.built({"@type": prefix + "matrix.v1.AgentStepConfig", **fields}), [fields])
            self.assertEqual(self.built({"@type": prefix + "xds.type.v3.TypedStruct", "typeUrl": prefix + "matrix.v1.AgentStepConfig", "value": fields}), [fields])

    def test_a_message_this_process_has_is_given_with_its_defaults(self):
        packed = any_pb2.Any()
        packed.Pack(Frame(name="x"))
        self.assertEqual(config_of(packed), ("slick.v1alpha1.Frame", {"name": "x", "author": ""}))


class OnAChannel(unittest.TestCase):
    """A writer, a reviewer and a shipper live on one channel. A mock: these components do not exist."""

    def open(self, *flows):
        """Each flow is one step that uses the command of its name: `(name, requires, provides)`."""
        catalog, typed, live = stand_ins().catalog, TypedExtensionRegistry(), {}
        for name, requires, provides in flows:
            config = f"mock.v1.{name}"
            head = lambda kind, n: {"apiVersion": "slick/v1alpha1", "kind": kind, "metadata": {"name": n}}
            catalog.add(json.dumps(head("Capability", config) | {"spec": {"commands": [{"name": "run", "config": config, "requires": requires, "provides": provides}]}}))
            step = {"config": {"name": name, "typedConfig": {"@type": config}}}
            live[name] = check(catalog, json.dumps(head("Flow", config + "Flow") | {"spec": {"requires": requires, "provides": provides, "steps": [step]}}))
            typed.register(config, lambda _, p=provides: lambda frames, _: [frame(n, seen=[f.author for f in frames]) for n in p])
        return Channel(live), typed

    def test_an_approval_releases_the_draft_it_is_about_and_no_other(self):
        channel, typed = self.open(("ship", ["ticket", "draft", "approval"], ["sent"]))
        ticket = channel.post("user", "ticket")
        one, two = channel.post("alice", "draft", about=[ticket]), channel.post("carol", "draft", about=[ticket])
        self.assertEqual(channel.waiting, [])
        approval = channel.post("bob", "approval", typed_struct("mock.v1.Approval", {"by": "bob"}), about=[one])
        self.assertEqual(asyncio.run(drive_channel(channel, typed, most=10)), 1)
        sent = channel.entries[-1]
        self.assertEqual((sent.author, sent.name, list(sent.about)), ("ship", "sent", [ticket, one, approval]))
        self.assertNotIn(two, sent.about)
        self.assertEqual([(e.work.flow, e.id, e.WhichOneof("how")) for e in channel.endings], [("ship", "ship", "wrote")])

    def test_flows_pick_up_what_others_made_and_going_round_is_told(self):
        channel, typed = self.open(("writer", ["draft", "review"], ["draft"]), ("reviewer", ["draft"], ["review"]))
        self.assertEqual(channel.circular, ["writer", "reviewer"])
        channel.post("ann", "draft")
        self.assertEqual(asyncio.run(drive_channel(channel, typed, most=5)), 5)
        self.assertEqual([e.author for e in channel.entries], ["ann", "reviewer", "writer", "reviewer", "writer", "reviewer"])

    def test_the_calls_and_what_they_refuse(self):
        channel, _ = self.open(("writer", ["ticket"], ["draft"]))
        for bad in (lambda: channel.post("writer", "ticket"), lambda: channel.post("user", "ticket", about=[3])):
            self.assertRaises(Refused, bad)
        channel.post("user", "ticket")
        [work] = channel.waiting
        channel.start(work)
        self.assertRaises(Refused, channel.start, work)
        step = channel.next(work)
        channel.retry(work, step)
        self.assertRaises(Refused, channel.skip, work, step, "stopped")
        channel.skip(work, channel.next(work), "stopped", "by hand")
        [ending] = channel.endings
        self.assertEqual((len(channel.entries), ending.id, ending.skipped.attempt, ending.skipped.reason, ending.skipped.message), (1, "writer", 2, "stopped", "by hand"))
        self.assertIsNone(channel.next(work))  # the run is over

    def test_an_answer_the_step_cannot_take_is_a_failed_attempt(self):
        channel, typed = self.open(("writer", ["ticket"], ["draft"]))
        answers = []
        typed.register("mock.v1.writer", lambda _: lambda frames, _: (Frame(name="nobody-asked") for _ in [answers.append(1)]))
        channel.post("user", "ticket")
        with self.assertLogs("slickit") as log:
            self.assertEqual(asyncio.run(drive_channel(channel, typed, most=5, retries=1)), 1)
        skipped = channel.endings[0].skipped
        self.assertEqual((len(answers), len(log.records), len(channel.entries), skipped.attempt, skipped.reason), (2, 2, 1, 2, "failed"))
        self.assertIn("not-provided", skipped.message)

    def test_work_that_waits_at_once_runs_together_and_each_result_is_about_its_own(self):
        channel, typed = self.open(("writer", ["ticket"], ["draft"]))
        events = []

        async def write(frames, _):
            n = config_of(frames[0].value)[1]["n"]
            events.append(f"start {n}")
            await asyncio.sleep(0.02 - 0.01 * n)
            events.append(f"end {n}")
            return [frame("draft", of=n)]

        typed.register("mock.v1.writer", lambda _: write)
        for n in range(3):
            channel.post("user", "ticket", typed_struct("mock.v1.Ticket", {"n": n}))
        self.assertEqual(asyncio.run(drive_channel(channel, typed, most=2)), 2)
        self.assertEqual(events, ["start 0", "start 1", "end 1", "end 0"])
        self.assertEqual([(config_of(e.value)[1]["of"], list(e.about)) for e in channel.entries[3:]], [(1, [1]), (0, [0])])
        self.assertEqual([list(w.given) for w in channel.waiting], [[2]])

    def test_opening_raises_its_problems(self):
        with self.assertRaises(CheckFailed) as failed:
            self.open(("writer", [], ["draft"]))
        self.assertEqual([p.code for p in failed.exception.problems], ["requires-nothing"])


if __name__ == "__main__":
    unittest.main()
