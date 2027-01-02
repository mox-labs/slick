"""The cases of the formal model, with its answers, played from Python: `tests/cases.jsonl`, as
`tests/cases.rs` plays them. EVERY COMPONENT AND VALUE HERE IS A STAND-IN."""

import json
import unittest
from pathlib import Path

from slickit import Catalog, Channel, CheckFailed, Due, Frame, Run, check, config_of, typed_struct

CASES = [json.loads(line) for line in (Path(__file__).parent / "../../../tests/cases.jsonl").read_text().splitlines()]
# The model writes two codes by the names they had before 2027-01-01.
RENAMED = {"exports-not-provided": "unmet-provides", "stated-twice": "names-not-allowed"}


def value(v):
    return None if v is None else typed_struct("mock.v1.Said", {"v": v})


def said(holder):
    return config_of(holder.value)[1]["v"] if holder.HasField("value") else None


def frames(pairs):
    return [Frame(name=name, value=value(v)) for name, v in pairs]


def shown(frame):
    return [frame.name, frame.author, said(frame)]


def tree(construct):
    """A construct as `[step, index, frames or parts]`, and a fourth field `[id, why]` for the steps that added
    nothing. What a flow used as a step was given has `None` for its index. A flow that has added nothing yet is
    left out."""
    rows = []
    for p in construct.parts:
        lost = [[s.id, s.reason] for s in p.skipped] + [[id, "passed-over"] for id in p.passed_over]
        if p.HasField("construct"):
            rows.append([p.step, p.index if p.step else None, tree(p.construct)])
        elif p.frames or lost:
            rows.append([p.step, 0, [shown(f) for f in p.frames], *([lost] if lost else [])])
    return rows


def step(m):
    config = lambda type_url: {"@type": type_url}
    steps = lambda body: [step(s) for s in body]
    match m["k"]:
        case "use":
            typed = config(m["T"])
        case "integrate":
            own = {"last": "slick.v1alpha1.Last", "all": "slick.v1alpha1.All"}
            typed = {"@type": "slick.v1alpha1.Integrate", "with": config(m["with"]["command"]) if isinstance(m["with"], dict) else {"@type": own[m["with"]]}}
        case "loop":
            typed = {"@type": "slick.v1alpha1.Loop", "rounds": m["K"], "steps": steps(m["B"])}
        case "parallel":
            typed = {"@type": "slick.v1alpha1.Parallel", "branches": [{"steps": steps(b)} for b in m["Bs"]]}
    return {"config": {"name": m["n"], "typedConfig": typed}, "requires": m.get("Rs", []), "provides": m.get("Ps", [])}


def document(kind, name, spec):
    return json.dumps({"apiVersion": "slick/v1alpha1", "kind": kind, "metadata": {"name": name}, "spec": spec})


def flow(name, f):
    return document("Flow", name, {"config": name, "requires": f["R"], "provides": f["P"], "conditions": [{"name": c} for c in f["I"]], "steps": [step(s) for s in f["B"]]})


def checked(catalog, f):
    known = Catalog()
    for name, c in catalog["commands"].items():
        known.add(document("Capability", name, {"commands": [{"name": "run", "config": name, "requires": c["R"], "provides": c["P"]}]}))
    for name, used in catalog["flows"].items():
        known.add(flow(name, used))
    return check(known, flow("Top", f))


class TheModelsCases(unittest.TestCase):
    def test_every_case_has_the_models_answer(self):
        for case in CASES:
            with self.subTest(case["name"]):
                {"check": self.check, "run": self.run_, "live": self.live}[case["ask"]["do"]](case["ask"], case["answer"])
        self.assertEqual(len(CASES), 45)

    def check(self, ask, answer):
        try:
            checked(ask["catalog"], ask["flow"])
            found = set()
        except CheckFailed as failed:
            found = {p.code for p in failed.problems}
        self.assertEqual(found, {RENAMED.get(p[0], p[0]) for p in answer["problems"]})

    def run_(self, ask, answer):
        run = Run(checked(ask["catalog"], ask["flow"]), frames(ask["given"]))
        for (call, *of), want in zip(ask["calls"], answer["states"][1:]):
            if call == "next":
                due = run.next()
                wanted = next(d for d in want["due"] if d["id"] == due.id)
                self.assertEqual([shown(f) for f in due.frames], wanted["handed"])
                if due.HasField("construct"):
                    self.assertEqual(tree(due.construct), wanted["shown"])
            elif call == "complete":
                run.complete(Due(id=of[0], attempt=of[1]), frames(of[2]))
            elif call == "choose":
                run.choose(Due(id=of[0], attempt=of[1]), of[2])
            else:
                self.assertEqual(call, "skip")
                run.skip(Due(id=of[0], attempt=of[1]), *(of[2:] or ["failed"]))
            result = run.result()
            self.assertEqual((tree(result.construct), list(result.passed_over), run.is_done), (want["construct"], want["missed"], want["done"]))

    def live(self, ask, answer):
        provides = {f["name"]: f["P"] for f in ask["flows"]}
        place = list(provides).index
        flows = {}
        for f in ask["flows"]:
            [s] = f["B"]
            flows[f["name"]] = checked({"commands": {"C": {"R": s["R"], "P": s["P"]}}, "flows": {}}, f | {"B": [{"k": "use", "n": s["n"], "T": "C"}]})
        channel = Channel(flows)
        self.assertEqual((not channel.circular, [[p.code, p.flow, list(p.names)] for p in channel.hints]), (answer["onward"], answer["hints"]))
        for (turn, *of), want in zip(ask["turns"], answer["states"]):
            if turn == "post":
                channel.post(of[0], of[1], value(of[2]), of[3])
            else:
                while waiting := channel.waiting:
                    work = min(waiting, key=lambda w: (place(w.flow), list(w.given)))
                    channel.start(work)
                    while due := channel.next(work):
                        if of and due.id in of[0]:
                            channel.skip(work, due, "failed")
                        else:
                            handed = ",".join(said(f) for f in due.frames)
                            channel.complete(work, due, frames([p, f"{p}<{handed}>"] for p in provides[work.flow]))
            self.assertEqual({
                "channel": [[e.author, e.name, said(e), list(e.about)] for e in channel.entries],
                "waiting": sorted([place(w.flow), list(w.given)] for w in channel.waiting),
                "ends": [[e.work.flow, list(e.work.given), e.id, f"skipped: {e.skipped.reason}" if e.HasField("skipped") else e.WhichOneof("how")] for e in channel.endings],
            }, want)


if __name__ == "__main__":
    unittest.main()
