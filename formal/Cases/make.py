"""Cases with their right answers, for testing an implementation: python3 Cases/make.py

Writes cases.jsonl, one {"name","why","ask","answer"} per line. The answers are what the program built from the
Lean (`lake build`) says; `expect` below is what a person says, and the script fails if the two differ.
"""
import json, subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parent
EXE = HERE.parent / ".lake/build/bin/slick"
CAT = {"commands": {"Write": {"R": ["topic"], "P": ["draft"]}, "Draft": {"R": ["topic"], "P": ["draft", "evidence"]},
                    "Review": {"R": ["draft"], "P": ["review"]}, "Judge": {"R": ["review"], "P": ["verdict"]},
                    "Test": {"R": ["commit"], "P": ["test-result"]},
                    "Monitor": {"R": ["test-result"], "P": ["seen", "tests-pass"]},
                    "Ship": {"R": ["commit", "tests-pass"], "P": ["shipped"]}},
       "flows": {}}
use = lambda n, T, Rs=(), Ps=(): {"k": "use", "n": n, "T": T, "Rs": list(Rs), "Ps": list(Ps)}
integ = lambda n, w, Rs=(), Ps=(): {"k": "integrate", "n": n, "with": w, "Rs": list(Rs), "Ps": list(Ps)}
loop = lambda n, K, *B: {"k": "loop", "n": n, "K": K, "B": list(B)}
par = lambda n, *Bs: {"k": "parallel", "n": n, "Bs": list(Bs)}
flow = lambda R, P, I, *B: {"R": R, "P": P, "I": I, "B": list(B)}
best = flow(["draft"], ["best"], ["best"], par("p", [use("r1", "Review")], [use("r2", "Review")], [use("r3", "Review")]),
            integ("pick", "last", ["review"], ["best"]))
CAT["flows"] = {"Best": best, "Self": flow(["a"], ["b"], [], use("x", "Self")),
                "A": flow(["a"], ["a"], [], use("x", "B")), "B": flow(["a"], ["a"], [], use("x", "A"))}
out = []


def ask(j):
    r = json.loads(subprocess.run([EXE], input=json.dumps(j) + "\n", capture_output=True, text=True).stdout)
    assert "error" not in r, (j, r)
    return r


def case(name, why, j, got, expect):
    a = ask(j)
    assert got(a) == expect, (name, got(a), expect)
    out.append({"name": name, "why": why, "ask": j, "answer": a})


def check(name, why, f, *codes):
    case(name, why, {"do": "check", "catalog": CAT, "flow": f}, lambda a: sorted({p[0] for p in a["problems"]}), sorted(codes))


N = ["next"]
done = lambda s, a=1, **d: ["complete", s, a, [[k.replace("_", "-"), v] for k, v in d.items()]]


def run(name, why, f, given, calls, last, missed=()):
    """`last` is the board at the end of the frames under each name in it; `missed` the steps passed over."""
    def got(a):
        s = a["states"][-1]
        assert s["done"], (name, s)
        return {n: [x[2] for x in s["adds"] if x[0] == n] for n in last}, s["missed"]
    case(name, why, {"do": "run", "catalog": CAT, "flow": f, "given": given, "calls": calls}, got, (last, list(missed)))


check("a flow in a flow", "valid", flow(["topic"], ["best"], [], use("w", "Write"), use("s", "Best")))
check("integrate requires nothing", "it would never end", flow([], ["fin"], ["fin"], integ("i", "last", [], ["fin"])), "bad-config")
check("last with two names", "nothing would say which is which", flow(["a", "b"], ["fin"], ["fin"], integ("i", "last", ["a", "b"], ["fin"])), "bad-config")
check("a judge may take what its command requires", "valid", flow(["review"], ["verdict"], [], integ("i", {"command": "Judge"})))
check("a branch needs another's result", "branches do not see each other", flow(["topic"], ["review"], [], par("p", [use("w", "Write")], [use("r", "Review")])), "not-fed")
check("a round needs a later step's result", "the first round has to be fed", flow(["topic"], ["draft"], [], loop("l", 2, use("r", "Review"), use("w", "Write"))), "not-fed")
check("a flow uses itself", "no such flow is valid", flow(["a"], ["b"], [], use("x", "Self")), "nested-invalid")
check("two flows use each other", "no such flow is valid", flow(["a"], ["a"], [], use("x", "A")), "nested-invalid")
check("a loop of no rounds", "refused", flow(["topic"], ["draft"], [], loop("l", 0, use("w", "Write"))), "bad-config")
check("a condition outside the index", "refused", flow(["topic"], ["draft"], [], use("w", "Write", (), ["ok"])), "not-a-condition")
check("a flow step states conditions", "refused", flow(["draft"], ["best"], ["c"], use("s", "Best", (), ["c"])), "stated-twice")

L = flow(["topic"], ["fin"], ["fin"], loop("l", 3, use("d", "Draft")), integ("i", "last", ["draft"], ["fin"]))
T = [["topic", "t"]]
run("last after a loop", "the last round that made any", L, T,
    [N, done("d#r1", draft="d1", evidence="e1"), N, done("d#r2", draft="d2"), N, ["skip", "d#r3", 1]], {"fin": ["d2"], "evidence": ["e1"]})
run("all after a loop", "every round", flow(["topic"], ["fin"], ["fin"], loop("l", 2, use("d", "Write")), integ("i", "all", ["draft"], ["fin"])), T,
    [N, done("d#r1", draft="d1"), N, done("d#r2", draft="d2")], {"fin": ["d1", "d2"]})
I = lambda w: flow(["topic", "draft"], ["fin"], ["fin"], loop("l", 2, use("d", "Write")), integ("i", w, ["draft"], ["fin"]))
G = [["topic", "t"], ["draft", "d0"]]
run("all counts the input", "what was there under the name was made before", I("all"), G, [N, done("d#r1", draft="d1"), N, done("d#r2", draft="d2")], {"fin": ["d0", "d1", "d2"]})
run("last falls back to the input", "no round made any", I("last"), G, [N, ["skip", "d#r1", 1], N, ["skip", "d#r2", 1]], {"fin": ["d0"]})
B3 = [N, N, N, done("r2", review="b"), done("r1", review="a"), done("r3", review="c")]
run("last after branches", "every branch, in the order written and not the order finished", best, [["draft", "d"]], B3, {"best": ["a", "b", "c"]})
run("last in a flow used as a step", "the same as alone", flow(["topic"], ["best"], [], use("w", "Write"), use("s", "Best")), T,
    [N, done("w", draft="d")] + [[c[0], *(["s/" + c[1]] + c[2:] if len(c) > 1 else [])] for c in B3], {"best": ["a", "b", "c"]})
M = flow(["commit"], ["shipped"], [], use("run-tests", "Test"), use("monitor", "Monitor"), use("ship", "Ship"))
C = [["commit", "c1"]]
run("a monitor says yes", "the step that relies on it runs", M, C, [N, done("run-tests", test_result="0 failed"), N, done("monitor", seen="212 of 212", tests_pass="yes"), N, done("ship", shipped="ok")], {"shipped": ["ok"]})
run("a monitor says no", "it leaves the outcome out, and the step that relies on it is passed over", M, C, [N, done("run-tests", test_result="3 failed"), N, done("monitor", seen="3 failed")], {"seen": ["3 failed"], "shipped": []}, ["ship"])

E = ["topic"]
CAT["commands"].update({"Evidence": {"R": ["draft"], "P": ["evidence"]}, "Publish": {"R": ["kept-draft", "kept-evidence"], "P": ["published"]},
                        "Pair": {"R": ["draft", "evidence"], "P": ["candidate"]}})
CAT["flows"]["Round"] = flow(E, ["candidate"], [], use("w", "Write"), use("e", "Evidence"), use("pair", "Pair"))
run("two lasts can take two rounds", "each looks at its own name, so draft 2 goes with the evidence of draft 1", flow(E, ["published"], ["kept-draft", "kept-evidence"],
    loop("l", 2, use("w", "Write"), use("e", "Evidence")), integ("i1", "last", ["draft"], ["kept-draft"]), integ("i2", "last", ["evidence"], ["kept-evidence"]), use("p", "Publish")), T,
    [N, done("w#r1", draft="d1"), N, done("e#r1", evidence="e1"), N, done("w#r2", draft="d2"), N, ["skip", "e#r2", 1], N, done("p", published="ok")],
    {"kept-draft": ["d2"], "kept-evidence": ["e1"]})
run("what belongs together is one result", "a round is a flow that ends in one result, so a round without evidence gives none", flow(E, ["fin"], ["fin"],
    loop("l", 2, use("round", "Round")), integ("i", "last", ["candidate"], ["fin"])), T,
    [N, done("round#r1/w", draft="d1"), N, done("round#r1/e", evidence="e1"), N, done("round#r1/pair", candidate="d1+e1"), N, done("round#r2/w", draft="d2"), N, ["skip", "round#r2/e", 1]],
    {"fin": ["d1+e1"]}, ["round#r2/pair"])



def shown(name, why, f, given, calls, step, handed, rows):
    """What the step that is due at the end is handed, as values, and the construct it is shown."""
    def got(a):
        d = next(d for d in a["states"][-1]["due"] if d["id"] == step)
        return [x[2] for x in d["handed"]], d["shown"]
    case(name, why, {"do": "run", "catalog": CAT, "flow": f, "given": given, "calls": calls}, got, (handed, rows))


CAT["commands"].update({"Rate": {"R": ["draft"], "P": ["verdict"]}, "Note": {"R": ["topic"], "P": ["note"]}})
rate = integ("rate", {"command": "Rate"})
d = lambda w, v: ["draft", w, v]
# Rounds and branches stay apart when a flow used as a step is handed them.
CAT["flows"]["PickLast"] = flow(["draft"], ["kept"], ["kept"], integ("i", "last", ["draft"], ["kept"]))
CAT["flows"]["RateAll"] = flow(["draft"], ["verdict"], [], rate)
W2 = loop("l", 2, use("w", "Write"))
TWO = [N, done("w#r1", draft="d1"), N, done("w#r2", draft="d2")]
run("last in a flow handed two rounds", "the last round, as outside the flow", flow(E, ["kept"], [], W2, use("p", "PickLast")), T, TWO, {"kept": ["d2"]})
shown("a judge in a flow handed two rounds", "it sees two rounds", flow(E, ["verdict"], [], W2, use("p", "RateAll")), T, TWO,
      "p/rate", ["d1", "d2"], [["", None, [["l", 1, [["w", 0, [d("w", "d1")]]]], ["l", 2, [["w", 0, [d("w", "d2")]]]]]]])
# An integrator is told what is missing, and why.
P3 = par("p", [use("a", "Write")], [use("b", "Write")], [use("c", "Write")])
shown("a judge of three when one never answered", "the second branch is there, empty, with the reason", flow(E, ["verdict"], [], P3, rate), T,
      [N, N, N, done("a", draft="A"), ["skip", "b", 1, "unanswered"], done("c", draft="C")], "rate", ["A", "C"],
      [["p", 1, [["a", 0, [d("a", "A")]]]], ["p", 2, [["b", 0, [], [["b", "unanswered"]]]]], ["p", 3, [["c", 0, [d("c", "C")]]]]])
CAT["commands"]["Polish"] = {"R": ["rough", "facts"], "P": ["draft"]}
CAT["commands"].update({"Rough": {"R": ["topic"], "P": ["rough"]}, "Facts": {"R": ["topic"], "P": ["facts"]}})
CAT["flows"]["Full"] = flow(E, ["draft"], [], use("r", "Rough"), use("f", "Facts"), use("s", "Polish"))
shown("a round that is a flow and came to nothing", "the step that failed and the one passed over because of it", flow(E, ["verdict"], [], loop("l", 2, use("full", "Full")), rate), T,
      [N, done("full#r1/r", rough="r1"), N, done("full#r1/f", facts="f1"), N, done("full#r1/s", draft="d1"), N, done("full#r2/r", rough="r2"), N, ["skip", "full#r2/f", 1, "failed"]],
      "rate", ["d1"], [["l", 1, [["full", 0, [d("full", "d1")]]]], ["l", 2, [["full", 0, [], [["full#r2/f", "failed"], ["full#r2/s", "passed-over"]]]]]])
shown("a parallel that has nothing to do with it", "branches that only make notes are not shown to a judge of drafts",
      flow(E, ["verdict"], [], par("notes", [use("m", "Note")], [use("n", "Note")]), P3, rate), T,
      [N, N, done("m", note="1"), done("n", note="2"), N, N, N, done("a", draft="A"), done("b", draft="B"), done("c", draft="C")], "rate", ["A", "B", "C"],
      [["p", 1, [["a", 0, [d("a", "A")]]]], ["p", 2, [["b", 0, [d("b", "B")]]]], ["p", 3, [["c", 0, [d("c", "C")]]]]])
shown("a parallel with one branch that has nothing to do with it", "the branch that makes notes is not shown, and is not a silent judge",
      flow(E, ["verdict"], [], par("p", [use("a", "Write")], [use("n", "Note")]), rate), T,
      [N, N, done("a", draft="A"), ["skip", "n", 1, "failed"]], "rate", ["A"], [["p", 1, [["a", 0, [d("a", "A")]]]]])
shown("a judge inside a round whose writer was stopped", "the round before, and in this one the step that was stopped",
      flow(E, ["verdict"], [], loop("l", 2, use("w", "Write"), rate)), T,
      [N, done("w#r1", draft="d1"), N, done("rate#r1", verdict="ok"), N, ["skip", "w#r2", 1, "stopped"]], "rate#r2", ["d1"],
      [["l", 1, [["w", 0, [d("w", "d1")]]]], ["w", 0, [], [["w#r2", "stopped"]]]])
# The same item counts once under a name.
SELF = flow(["x"], ["x"], ["x"], loop("l", 12, integ("i", "all", ["x"], ["x"])))
run("all feeding itself", "one item, so one frame a round and not twice as many", SELF, [["x", "v"]], [], {"x": ["v"] * 12})
SEE = flow(["draft"], ["verdict"], ["draft"], loop("l", 3, integ("i", "all", ["draft"], ["draft"])), use("see", "Rate"))
shown("the same item made four times", "it is handed over once", SEE, [["draft", "v"]], [], "see", ["v"], [["", 0, [d("", "v")]]] + [["l", i, [["i", 0, [d("i", "v")]]]] for i in (1, 2, 3)])
shown("two writers who say the same", "two items, so both are handed over", flow(E, ["verdict"], [], P3, rate), T,
      [N, N, N, done("a", draft="same"), done("b", draft="same"), done("c", draft="other")], "rate", ["same", "same", "other"],
      [["p", 1, [["a", 0, [d("a", "same")]]]], ["p", 2, [["b", 0, [d("b", "same")]]]], ["p", 3, [["c", 0, [d("c", "other")]]]]])
CAT["commands"]["Pick"] = {"R": ["draft"], "P": []}
BACK = flow(["draft"], ["kept"], ["draft", "kept"], loop("l", 2, use("r", "Pick", (), ["draft"])), integ("i", "last", ["draft"], ["kept"]))
run("the last round goes back to the first draft", "chosen again, so it is what the last round made", BACK, [["draft", "one"], ["draft", "two"]],
    [N, ["choose", "r#r1", 1, [1]], N, ["choose", "r#r2", 1, [0]]], {"kept": ["one"]})
VOTE = flow(["draft"], ["verdict"], ["vote"], par("p", [use("a", "Pick", (), ["vote"])], [use("b", "Pick", (), ["vote"])], [use("c", "Pick", (), ["vote"])]),
            integ("count", {"command": "Count"}))
CAT["commands"]["Count"] = {"R": ["vote"], "P": ["verdict"]}
v = lambda w, x: ["vote", w, x]
shown("three who choose between two drafts", "two drafts are handed over, and the construct says who chose which", VOTE, [["draft", "one"], ["draft", "two"]],
      [N, N, N, ["choose", "a", 1, [0]], ["choose", "b", 1, [0]], ["choose", "c", 1, [1]]], "count", ["one", "two"],
      [["p", 1, [["a", 0, [v("a", "one")]]]], ["p", 2, [["b", 0, [v("b", "one")]]]], ["p", 3, [["c", 0, [v("c", "two")]]]]])

st = lambda n, R, P: {"k": "step", "n": n, "R": R, "P": P, "Rs": [], "Ps": []}
fl = lambda n, R, P: {"name": n, "R": R, "P": P, "I": [], "B": [st("x", R, P)]}
post = lambda a, n, v, *about: ["post", a, n, v, list(about)]
REST = ["rest"]


def live(name, why, flows, turns, sent):
    """`sent` is what the flows put on the channel: who, what, about which entries."""
    who = [f["name"] for f in flows]
    case(name, why, {"do": "live", "flows": flows, "turns": turns},
         lambda a: [(e[0], e[1], e[3]) for e in a["states"][-1]["channel"] if e[0] in who], sent)


ship = fl("ship", ["ticket", "draft", "approval"], ["sent"])
live("an approval of one of two drafts", "only that one ships", [ship],
     [post("u", "ticket", "T"), post("a", "draft", "v1", 0), post("c", "draft", "v2", 0), post("b", "approval", "ok", 0, 1), REST], [("ship", "sent", [0, 1, 3])])
live("the other draft came later", "still only the approved one", [ship],
     [post("u", "ticket", "T"), post("a", "draft", "v1", 0), post("b", "approval", "ok", 0, 1), post("c", "draft", "v2", 0), REST], [("ship", "sent", [0, 1, 2])])
live("two tickets", "never mixed", [ship],
     [post("u", "ticket", "T"), post("u", "ticket", "U"), post("a", "draft", "t", 0), post("a", "draft", "u", 1), post("b", "approval", "ok", 3), REST], [("ship", "sent", [1, 3, 4])])
live("through several flows", "each starts on what the one before made", [fl("f1", ["ticket"], ["draft"]), fl("f2", ["draft"], ["review"]), fl("f3", ["ticket", "review"], ["decision"])],
     [post("u", "ticket", "T"), REST], [("f1", "draft", [0]), ("f2", "review", [1]), ("f3", "decision", [0, 2])])
two = [fl("legal", ["ticket"], ["ok-legal"]), fl("budget", ["ticket"], ["ok-budget"])]
live("joining with the thing", "both checks of one ticket", two + [fl("plan", ["ticket", "ok-legal", "ok-budget"], ["plan"])],
     [post("u", "ticket", "T"), REST], [("legal", "ok-legal", [0]), ("budget", "ok-budget", [0]), ("plan", "plan", [0, 1, 2])])
live("joining without the thing", "nothing says what it is about, so it never starts", two + [fl("plan", ["ok-legal", "ok-budget"], ["plan"])],
     [post("u", "ticket", "T"), REST], [("legal", "ok-legal", [0]), ("budget", "ok-budget", [0])])
live("going round", "a new draft for each review, and the approved one ships", [fl("writer", ["draft", "review"], ["draft"]), fl("ship", ["draft", "approval"], ["sent"])],
     [post("ann", "draft", "d1"), post("bob", "review", "no", 0), REST, post("bob", "review", "still no", 2), REST, post("bob", "approval", "ok", 4), REST],
     [("writer", "draft", [0, 1]), ("writer", "draft", [2, 3]), ("ship", "sent", [4, 5])])
live("two checks of a revised draft", "each answers for the draft it looked at, and the draft for the failed test it was made from", [fl("ship", ["ticket", "draft", "ci", "legal"], ["sent"])],
     [post("u", "ticket", "T"), post("w", "draft", "v1", 0), post("c", "ci", "fail", 0, 1), post("r", "draft", "v2", 0, 1, 2), post("c", "ci", "pass", 0, 3), post("l", "legal", "ok", 0, 3), REST], [("ship", "sent", [0, 3, 4, 5])])
PAIR = [fl("test", ["ticket", "front", "back"], ["report"])]
live("two things revised apart", "each was made in sight of the old other, so the two new ones do not meet", PAIR,
     [post("u", "ticket", "T"), post("f", "front", "1", 0), post("b", "back", "1", 0), post("c", "result", "fail", 0, 1, 2), post("f", "front", "2", 0, 1, 3), post("b", "back", "2", 0, 2, 3), REST],
     [("test", "report", [0, 1, 2]), ("test", "report", [0, 1, 5]), ("test", "report", [0, 4, 2])])
live("two things in one result", "the new version is tested", [fl("test", ["ticket", "change"], ["report"])],
     [post("u", "ticket", "T"), post("w", "change", "1", 0), post("c", "result", "fail", 0, 1), post("w", "change", "2", 0, 1, 2), REST],
     [("test", "report", [0, 1]), ("test", "report", [0, 3])])
live("approving twice", "two sets, so two runs", [fl("ship", ["draft", "approval"], ["sent"])],
     [post("a", "draft", "d"), post("b", "approval", "ok", 0), post("b", "approval", "ok", 0), REST], [("ship", "sent", [0, 1]), ("ship", "sent", [0, 2])])
live("a step is given up", "nothing comes, and the channel says how the step ended", [fl("w", ["ticket"], ["draft"])], [post("u", "ticket", "T"), ["rest", {"x": 1}]], [])

(HERE / "cases.jsonl").write_text("".join(json.dumps(c) + "\n" for c in out))
print(len(out), "cases")
