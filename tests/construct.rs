//! Constructs made of constructs, `Loop` and `Integrate`.
//!
//! The first tests are cases to read. The last plays generated flows here and in the program built
//! from the Lean model, call by call. It needs that program, so a plain `cargo test` leaves it out:
//!
//!   (cd formal && lake build slick) && cargo test --test construct -- --ignored --nocapture
//!
//! That is search, not proof. EVERY COMPONENT AND VALUE HERE IS A STAND-IN.
#![allow(non_snake_case)]

mod common;

use std::collections::{BTreeMap, HashMap};

use common::{frame, manifest, model, tree};
use serde_json::{json, Value};
use slick::{check, Catalog, Checked, Construct, Due, Frame, Problem, Run};

fn said(f: &Frame) -> Value {
    common::said(&f.value)
}

fn agent(name: &str, requires: &[&str], provides: &[&str]) -> Value {
    json!({"config": {"name": name, "typedConfig": {"@type": "t.v1.Agent"}}, "requires": requires, "provides": provides})
}

fn integrate(name: &str, with: Value, requires: &[&str], provides: &[&str]) -> Value {
    let mut config = json!({"@type": "slick.v1alpha1.Integrate"});
    if !with.is_null() {
        config["with"] = with;
    }
    json!({"config": {"name": name, "typedConfig": config}, "requires": requires, "provides": provides})
}

fn flow(requires: &[&str], provides: &[&str], conditions: &[&str], steps: Vec<Value>) -> Result<Checked, Vec<Problem>> {
    let mut catalog = Catalog::new();
    catalog
        .add(manifest(json!({"apiVersion": "slick/v1alpha1", "kind": "Agent", "metadata": {"name": "t.v1.Agent"},
        "spec": {"commands": [{"name": "run", "config": "t.v1.Agent", "provides": ["t.v1.Saw"]}]}})))
        .expect("added");
    let conditions: Vec<Value> = conditions.iter().map(|c| json!({"name": c})).collect();
    check(
        &catalog,
        &manifest(json!({"apiVersion": "slick/v1alpha1", "kind": "Flow", "metadata": {"name": "t.v1.Top"},
        "spec": {"requires": requires, "provides": provides, "conditions": conditions, "steps": steps}})),
    )
}

fn codes(r: Result<Checked, Vec<Problem>>) -> Vec<String> {
    r.expect_err("refused").into_iter().map(|p| p.code).collect()
}

fn draft_loop(with: Value) -> Result<Checked, Vec<Problem>> {
    let round = json!({"@type": "slick.v1alpha1.Loop", "rounds": 3, "steps": [agent("revise", &["draft"], &["draft"])]});
    flow(
        &["draft"],
        &["published"],
        &["draft", "chosen", "published"],
        vec![
            json!({"config": {"name": "rounds", "typedConfig": round}}),
            integrate("pick", with, &["draft"], &["chosen"]),
            agent("publish", &["chosen"], &["published"]),
        ],
    )
}

#[test]
fn last_is_the_default_and_takes_the_last_round_that_wrote() {
    for (with, skipped) in [(Value::Null, false), (json!({"@type": "slick.v1alpha1.Last"}), true)] {
        let mut run = Run::start(&draft_loop(with).expect("passes"), vec![frame("draft", "first"), frame("draft", "second")]).unwrap();
        // Each round chooses a draft of its own, so the rounds can be told apart.
        for (id, draft) in [("revise#r1", "first"), ("revise#r2", "second")] {
            let step = run.next().unwrap();
            assert_eq!(step.id, id);
            assert!(step.construct.is_none(), "only a step that integrates is shown the construct");
            run.choose(id, 1, &[step.frames.iter().position(|f| said(f) == draft).unwrap()]).unwrap();
        }
        let third = run.next().unwrap();
        assert_eq!(third.frames.iter().map(said).collect::<Vec<_>>(), ["first", "second"], "each once, though each was chosen again");
        if skipped {
            run.skip("revise#r3", 1, "failed", "").unwrap()
        } else {
            run.choose("revise#r3", 1, &[0]).unwrap()
        }
        // `pick` is never handed out: slick does it.
        let publish = run.next().unwrap();
        assert_eq!(publish.id, "publish");
        assert_eq!(publish.frames.iter().map(said).collect::<Vec<_>>(), [if skipped { "second" } else { "first" }]);
    }
}

#[test]
fn the_rounds_stay_apart_in_the_result() {
    let mut run = Run::start(&draft_loop(Value::Null).unwrap(), vec![frame("draft", "d")]).unwrap();
    for id in ["revise#r1", "revise#r2"] {
        run.next().unwrap();
        run.choose(id, 1, &[0]).unwrap();
    }
    assert_eq!(
        json!(tree(&run.result().construct.unwrap())),
        json!([
            ["", 0, [["draft", "", "d"]]],
            ["rounds", 1, [["revise", 0, [["draft", "revise", "d"]]]]],
            ["rounds", 2, [["revise", 0, [["draft", "revise", "d"]]]]],
            ["rounds", 3, []]
        ]),
        "the third round has begun and has nothing yet"
    );
}

fn candidates(with: Value) -> Result<Checked, Vec<Problem>> {
    let branch = |n: &str| json!({"steps": [agent(&format!("design-{n}"), &["goal"], &["design"]), agent(&format!("test-{n}"), &["design"], &["evidence"])]});
    flow(
        &["goal"],
        &["chosen"],
        &["goal", "design", "evidence", "chosen"],
        vec![
            json!({"config": {"name": "candidates", "typedConfig": {"@type": "slick.v1alpha1.Parallel", "branches": [branch("a"), branch("b")]}}}),
            integrate("synthesize", with, &["design", "evidence"], &["chosen"]),
        ],
    )
}

#[test]
fn an_integrator_sees_each_candidate_with_its_own_evidence() {
    let mut run = Run::start(&candidates(json!({"@type": "t.v1.Agent", "model": "x"})).unwrap(), vec![frame("goal", "g")]).unwrap();
    for id in ["design-a", "design-b", "test-a", "test-b"] {
        while let Some(step) = run.next() {
            assert!(step.id != "synthesize");
        }
        run.complete(id, 1, vec![]).unwrap();
    }
    let step = run.next().unwrap();
    // The host is handed the integrator's own config, so its registry finds it as any component.
    assert_eq!(step.step.as_ref().unwrap().config_type().0, "t.v1.Agent");
    let branch = |i: u32, n: &str| {
        json!([
            "candidates",
            i,
            [
                [format!("design-{n}"), 0, [["design", format!("design-{n}"), null]]],
                [format!("test-{n}"), 0, [["evidence", format!("test-{n}"), null]]]
            ]
        ])
    };
    assert_eq!(json!(tree(&step.construct.clone().unwrap())), json!([branch(1, "a"), branch(2, "b")]));
    assert_eq!(step.construct.unwrap().frames().into_iter().cloned().collect::<Vec<_>>(), step.frames, "the same frames, read flat");
    assert_eq!(run.choose("synthesize", 1, &[9]).unwrap_err().code, "not-handed");
    assert_eq!(run.choose("synthesize", 1, &[]).unwrap_err().code, "nothing-added");
    run.choose("synthesize", 1, &[0, 1]).unwrap();
    assert_eq!(run.result().established, ["chosen"]);
}

#[test]
fn the_host_loop_gives_an_integrator_the_construct() {
    let typed = slick::TypedExtensionRegistryBuilder::<slick::Component, slick::Failure>::new()
        .register("t.v1.Agent", |_| {
            Ok(Box::new(|_: &[Frame], c: Option<&Construct>| {
                assert!(c.is_none_or(|c| c.parts.iter().map(|e| e.index).eq([1, 2])));
                Ok(vec![frame("t.v1.Saw", if c.is_some() { "apart" } else { "flat" })])
            }))
        })
        .build();
    let flow = candidates(json!({"@type": "t.v1.Agent"})).unwrap();
    let result = slick::drive(&flow, &typed, vec![frame("goal", "g")], 0, |_, _| ()).unwrap();
    let board = result.construct.unwrap();
    assert_eq!(said(board.frames().iter().find(|f| f.name == "chosen").unwrap()), "apart");
}

#[test]
fn all_keeps_every_item() {
    let all = json!({"@type": "slick.v1alpha1.All"});
    assert_eq!(codes(candidates(all.clone())), ["bad-config"], "a design and its evidence are two names");
    let mut run = Run::start(&draft_loop(all).unwrap(), vec![frame("draft", "d")]).unwrap();
    for id in ["revise#r1", "revise#r2"] {
        run.next().unwrap();
        run.complete(id, 1, vec![frame("t.v1.Saw", "same")]).unwrap();
    }
    run.next().unwrap();
    run.choose("revise#r3", 1, &[1]).unwrap();
    let publish = run.next().unwrap();
    assert_eq!(
        publish.frames.iter().map(said).collect::<Vec<_>>(),
        ["d", "same", "same"],
        "two that say the same are two, and one chosen again is one"
    );
}

/// A judge is told which candidate is missing and why, and that candidate keeps its place.
#[test]
fn a_judge_is_shown_the_branch_that_failed() {
    let mut run = Run::start(&candidates(json!({"@type": "t.v1.Agent"})).unwrap(), vec![frame("goal", "g")]).unwrap();
    for _ in ["design-a", "design-b"] {
        run.next().unwrap();
    }
    run.complete("design-b", 1, vec![]).unwrap();
    run.retry("design-a", 1).unwrap();
    run.next().unwrap();
    run.skip("design-a", 2, "failed", "no such model").unwrap();
    while let Some(step) = run.next().filter(|s| s.id != "synthesize") {
        run.complete(&step.id, 1, vec![]).unwrap();
    }
    run.retry("synthesize", 1).unwrap();
    let shown = json!(run.next().unwrap().construct);
    assert_eq!(
        shown["parts"][0],
        json!({"step": "candidates", "index": 1, "construct": {"parts": [
        {"step": "design-a", "skipped": [{"id": "design-a", "attempt": 2, "reason": "failed", "message": "no such model"}]},
        {"step": "test-a", "passedOver": ["test-a"]}]}})
    );
    assert_eq!(shown["parts"][1]["index"], 2);
}

/// What a flow is handed keeps its rounds, so `Last` inside it takes the last one.
#[test]
fn last_inside_a_flow_reads_the_rounds_it_was_handed() {
    let catalog = json!({"commands": {"Write": {"R": ["topic"], "P": ["draft"]}}, "flows": {
        "Best": {"R": ["draft"], "P": ["best"], "I": ["best"], "B": [{"k": "integrate", "n": "pick", "with": "last", "Rs": ["draft"], "Ps": ["best"]}]}}});
    let flow = json!({"R": ["topic"], "P": ["best"], "I": [], "B": [
        {"k": "loop", "n": "rounds", "K": 3, "B": [{"k": "use", "n": "write", "T": "Write"}]}, {"k": "use", "n": "choose", "T": "Best"}]});
    let mut run = Run::start(&common::check(&catalog, &flow).unwrap(), vec![frame("topic", "t")]).unwrap();
    for said in ["one", "two", "three"] {
        let step = run.next().unwrap();
        run.complete(&step.id, 1, vec![frame("draft", said)]).unwrap();
    }
    let result = run.result();
    let board = result.construct.unwrap();
    assert_eq!(json!(common::shown(board.frames().last().unwrap())), json!(["best", "choose", "three"]));
    let round = |i: u32, said: &str| json!(["rounds", i, [["write", 0, [["draft", "write", said]]]]]);
    assert_eq!(
        json!(tree(board.parts.last().unwrap().inside.as_ref().unwrap())),
        json!([["", null, [round(1, "one"), round(2, "two"), round(3, "three")]], ["pick", 0, [["best", "pick", "three"]]]])
    );
}

/// A judge that puts the best draft back each round is handed each draft once, where it was chosen last.
#[test]
fn a_judge_in_every_round_is_handed_each_draft_once() {
    let round = vec![agent("write", &["topic"], &["draft"]), agent("judge", &["draft"], &["draft"])];
    let flow = flow(
        &["topic"],
        &["draft"],
        &["topic", "draft"],
        vec![json!({"config": {"name": "rounds", "typedConfig": {"@type": "slick.v1alpha1.Loop", "rounds": 3, "steps": round}}})],
    )
    .expect("passes");
    let mut run = Run::start(&flow, vec![frame("topic", "t")]).unwrap();
    for (draft, handed) in [("one", vec!["one"]), ("two", vec!["one", "two"]), ("three", vec!["two", "one", "three"])] {
        let write = run.next().unwrap();
        run.complete(&write.id, 1, vec![frame("t.v1.Saw", draft)]).unwrap();
        let judge = run.next().unwrap();
        assert_eq!(judge.frames.iter().map(said).collect::<Vec<_>>(), handed);
        run.choose(&judge.id, 1, &[0]).unwrap();
    }
}

/// The host loops take a frame that is handed back for a choice: a draft picked in both rounds is one draft.
#[test]
fn a_judge_that_hands_back_a_draft_has_chosen_it() {
    let round = vec![agent("write", &["topic"], &["draft"]), integrate("judge", json!({"@type": "t.v1.Agent"}), &["draft"], &["best"])];
    let flow = flow(
        &["topic"],
        &["read"],
        &["topic", "draft", "best", "read"],
        vec![
            json!({"config": {"name": "rounds", "typedConfig": {"@type": "slick.v1alpha1.Loop", "rounds": 2, "steps": round}}}),
            agent("reader", &["best"], &["read"]),
        ],
    )
    .expect("passes");
    // The judge always picks the first draft. The others say what they were handed.
    let typed = slick::TypedExtensionRegistryBuilder::<slick::Component, slick::Failure>::new()
        .register("t.v1.Agent", |_| {
            Ok(Box::new(|handed: &[Frame], c: Option<&Construct>| {
                Ok(match c {
                    Some(_) => vec![handed[0].clone()],
                    None => vec![frame("t.v1.Saw", &handed.iter().map(|f| f.name.as_str()).collect::<Vec<_>>().join(" "))],
                })
            }))
        })
        .build();
    let board = slick::drive(&flow, &typed, vec![frame("topic", "t")], 0, |_, _| ()).unwrap().construct.unwrap();
    let read = |frames: Vec<Value>| assert_eq!(frames, ["best"], "one draft, though it was chosen twice");
    read(board.frames().into_iter().filter(|f| f.name == "read").map(said).collect());
    let mut channel = slick::Channel::open(vec![("write".to_owned(), flow)]).unwrap();
    channel.post("user", "topic", None, vec![]).unwrap();
    assert_eq!(slick::drive_channel(&mut channel, &typed, 2, 0, |_, _, _| ()).unwrap(), 1);
    read(channel.entries().iter().filter(|e| e.name == "read").map(|e| common::said(&e.value)).collect());
}

#[test]
fn what_the_check_refuses() {
    assert!(codes(draft_loop(json!({"@type": "t.v1.Nope"}))).contains(&"unknown-component".to_owned()));
    assert!(codes(draft_loop(json!({"@type": "slick.v1alpha1.Last", "count": 2}))).contains(&"bad-config".to_owned()));
    let alone = |step: Value| flow(&["draft"], &["chosen"], &["draft", "chosen"], vec![step]);
    assert!(codes(alone(integrate("pick", Value::Null, &[], &["chosen"]))).contains(&"bad-config".to_owned()));
    assert!(codes(alone(integrate("pick", Value::Null, &["draft"], &[]))).contains(&"no-provides".to_owned()));
    assert!(codes(alone(integrate("pick", Value::Null, &["design"], &["chosen"]))).contains(&"not-fed".to_owned()));
    let none = json!({"@type": "slick.v1alpha1.Loop", "rounds": 0, "steps": [agent("a", &["draft"], &["chosen"])]});
    assert!(codes(alone(json!({"config": {"name": "l", "typedConfig": none}}))).contains(&"bad-config".to_owned()));
    assert!(alone(integrate("pick", Value::Null, &["draft"], &["chosen"])).is_ok());
}

// ---- generated flows, here and in the model ----------------------------------------------------

struct Gen {
    state: u64,
    names: usize,
    catalog: Catalog,
    /// What the command under each config type provides.
    provides: HashMap<String, Vec<String>>,
}

impl Gen {
    fn below(&mut self, n: usize) -> usize {
        self.state = self.state.wrapping_add(0x9e37_79b9_7f4a_7c15);
        let mut z = self.state;
        z = (z ^ (z >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
        ((z ^ (z >> 31)) % n as u64) as usize
    }

    /// Up to `k` of `from`, and now and then a name that may be missing.
    fn some(&mut self, from: &[String], k: usize) -> Vec<String> {
        let mut out: Vec<String> = (0..k).filter(|_| !from.is_empty()).map(|_| from[self.below(from.len())].clone()).collect();
        if self.below(60) == 0 {
            out.push(format!("c{}", self.below(5)));
        }
        out.sort();
        out.dedup();
        out
    }

    fn config(&mut self, requires: &[String], provides: &[String]) -> String {
        let ty = format!("t.v1.C{}", self.provides.len());
        self.catalog
            .add(manifest(json!({"apiVersion": "slick/v1alpha1", "kind": "Capability", "metadata": {"name": ty},
            "spec": {"commands": [{"name": "run", "config": ty, "requires": requires, "provides": provides}]}})))
            .expect("added");
        self.provides.insert(ty.clone(), provides.to_vec());
        ty
    }

    /// A list of steps: as a document, as the model reads it, and the names it can add.
    fn body(&mut self, have: &[String], depth: usize) -> (Vec<Value>, Vec<Value>, Vec<String>) {
        let (mut doc, mut lean, mut have, mut out) = (Vec::new(), Vec::new(), have.to_vec(), Vec::new());
        for _ in 0..1 + self.below(4) {
            self.names += usize::from(self.names == 0 || self.below(120) != 0);
            let n = format!("m{}", self.names);
            let (d, l, o) = match self.below(if depth < 3 { 10 } else { 6 }) {
                0..=3 => self.step(n, &have, None),
                4 => {
                    let w = ["last", "all"][self.below(2)];
                    self.step(n, &have, Some(w))
                }
                5 => self.step(n, &have, Some("command")),
                6 | 7 => {
                    let k = if self.below(60) == 0 { 0 } else { 1 + self.below(2) };
                    let (d, l, o) = self.body(&have, depth + 1);
                    (
                        json!({"config": {"name": n, "typedConfig": {"@type": "slick.v1alpha1.Loop", "rounds": k, "steps": d}}}),
                        json!({"k": "loop", "n": n, "K": k, "B": l}),
                        o,
                    )
                }
                8 => {
                    let bs: Vec<_> = (0..1 + self.below(4)).map(|_| self.body(&have, depth + 1)).collect();
                    let branches: Vec<Value> = bs.iter().map(|b| json!({"steps": b.0})).collect();
                    let lean: Vec<&Vec<Value>> = bs.iter().map(|b| &b.1).collect();
                    (
                        json!({"config": {"name": n, "typedConfig": {"@type": "slick.v1alpha1.Parallel", "branches": branches}}}),
                        json!({"k": "par", "n": n, "Bs": lean}),
                        bs.iter().flat_map(|b| b.2.clone()).collect(),
                    )
                }
                _ => {
                    let ty = format!("t.v1.F{}", self.provides.len());
                    self.provides.insert(ty.clone(), Vec::new());
                    let (d, mut l, o) = self.flow(&have, &ty, depth + 1);
                    self.catalog.add(manifest(d)).expect("added");
                    l["k"] = json!("flow");
                    l["n"] = json!(n);
                    l["T"] = json!(ty);
                    l["Rs"] = json!(if self.below(40) == 0 { vec!["c0"] } else { vec![] });
                    (json!({"config": {"name": n, "typedConfig": {"@type": ty}}, "requires": l["Rs"]}), l, o)
                }
            };
            have.extend(o.iter().cloned());
            out.extend(o);
            doc.push(d);
            lean.push(l);
        }
        (doc, lean, out)
    }

    fn step(&mut self, n: String, have: &[String], with: Option<&str>) -> (Value, Value, Vec<String>) {
        let own = matches!(with, Some("last" | "all"));
        let k = self.below(3);
        let (Rc, mut Rs) = if own {
            (vec![], if self.below(20) == 0 { self.some(have, 2 * k) } else { self.some(have, 1).into_iter().take(1).collect() })
        } else {
            (self.some(have, k / 2), self.some(have, k))
        };
        if with.is_some() && Rc.is_empty() && Rs.is_empty() {
            Rs = vec![have.first().cloned().unwrap_or("c0".to_owned())];
        }
        let (types, conditions): (Vec<String>, Vec<String>) =
            ((0..3).map(|i| format!("T{i}")).collect(), (0..5).map(|i| format!("c{i}")).collect());
        let k = self.below(3);
        let Pc = if own { vec![] } else { self.some(&types, k).into_iter().filter(|t| t.starts_with('T')).collect() };
        let Ps = self.some(&conditions, 1 + k / 2);
        let ty = if self.below(150) == 0 { "t.v1.Nope".to_owned() } else { self.config(&Rc, &Pc) };
        let config = match with {
            Some(w @ ("last" | "all")) => {
                json!({"@type": "slick.v1alpha1.Integrate", "with": {"@type": format!("slick.v1alpha1.{}", if w == "last" { "Last" } else { "All" })}})
            }
            Some(_) => json!({"@type": "slick.v1alpha1.Integrate", "with": {"@type": ty}}),
            None => json!({"@type": ty}),
        };
        let lean = json!({"k": "step", "n": n, "T": ty, "with": with, "R": Rc, "P": Pc, "Rs": Rs, "Ps": Ps});
        (json!({"config": {"name": n, "typedConfig": config}, "requires": Rs, "provides": Ps}), lean, [Pc, Ps].concat())
    }

    fn flow(&mut self, have: &[String], name: &str, depth: usize) -> (Value, Value, Vec<String>) {
        let R = self.some(have, 2);
        let (doc, lean, out) = self.body(&R, depth);
        let P = if out.is_empty() { vec![] } else { self.some(&out, 2) };
        let I: Vec<String> = (0..5).map(|i| format!("c{i}")).filter(|_| self.below(60) != 0).collect();
        let conditions: Vec<Value> = I.iter().map(|c| json!({"name": c})).collect();
        // A flow may not require what none of its steps does, so ask only for what is used.
        let used = |r: &String| uses(&lean, r);
        let R: Vec<String> = R.iter().filter(|r| used(r)).cloned().collect();
        (
            json!({"apiVersion": "slick/v1alpha1", "kind": "Flow", "metadata": {"name": name},
            "spec": {"config": name, "requires": R, "provides": P, "conditions": conditions, "steps": doc}}),
            json!({"R": R, "P": P, "I": I, "B": lean}),
            P,
        )
    }
}

/// Whether a step in the list, in the same flow, requires `name`.
fn uses(body: &[Value], name: &str) -> bool {
    let holds = |m: &Value, k: &str| m[k].as_array().is_some_and(|l| l.iter().any(|x| x == name));
    body.iter().any(|m| match m["k"].as_str().unwrap() {
        "step" => holds(m, "R") || holds(m, "Rs"),
        "flow" => holds(m, "R"),
        "loop" => uses(m["B"].as_array().unwrap(), name),
        _ => m["Bs"].as_array().unwrap().iter().any(|b| uses(b.as_array().unwrap(), name)),
    })
}

/// The same flow in the model's language, its commands and flows put in `catalog`.
fn written(flow: &Value, catalog: &mut Value) -> Value {
    fn list(body: &Value, catalog: &mut Value) -> Vec<Value> {
        body.as_array().unwrap().iter().map(|m| match m["k"].as_str().unwrap() {
            "step" => {
                let ty = m["T"].as_str().unwrap();
                if ty != "t.v1.Nope" {
                    catalog["commands"][ty] = json!({"R": m["R"], "P": m["P"]});
                }
                let with = match m["with"].as_str() {
                    None => return json!({"k": "use", "n": m["n"], "T": ty, "Rs": m["Rs"], "Ps": m["Ps"]}),
                    Some("command") => json!({"command": ty}),
                    Some(w) => json!(w),
                };
                json!({"k": "integrate", "n": m["n"], "with": with, "Rs": m["Rs"], "Ps": m["Ps"]})
            }
            "flow" => {
                let flow = written(m, catalog);
                catalog["flows"][m["T"].as_str().unwrap()] = flow;
                json!({"k": "use", "n": m["n"], "T": m["T"], "Rs": m["Rs"], "Ps": []})
            }
            "loop" => json!({"k": "loop", "n": m["n"], "K": m["K"], "B": list(&m["B"], catalog)}),
            _ => json!({"k": "parallel", "n": m["n"], "Bs": m["Bs"].as_array().unwrap().iter().map(|b| list(b, catalog)).collect::<Vec<_>>()}),
        }).collect()
    }
    json!({"R": flow["R"], "P": flow["P"], "I": flow["I"], "B": list(&flow["B"], catalog)})
}

/// One call as the model reads it, with what the kernel answered and what was on the board after.
struct Did {
    call: Value,
    refused: Option<String>,
    step: Option<Due>,
    board: Vec<Value>,
    passed_over: Vec<String>,
    done: bool,
    established: Vec<String>,
}

/// A loop that feeds its own name can double the board each round, and the model prints it at every call. Three
/// loops of 3 rounds, one in another, once made 38 million frames in one call, so the loops here have 1 or 2.
const MOST: usize = 300;

/// Plays calls until the run is over or its board is too large, and says which.
fn play(g: &mut Gen, flow: &Checked, given: &[Frame]) -> (Vec<Did>, bool) {
    let mut run = Run::start(flow, given.to_vec()).expect("started");
    let large = |run: &Run| run.result().construct.unwrap().frames().len() > MOST;
    if large(&run) {
        return (Vec::new(), true);
    }
    let (mut did, mut held): (Vec<Did>, Vec<Due>) = (Vec::new(), Vec::new());
    let mut over = false;
    for t in 0..80 {
        if over {
            break;
        }
        let now = if held.is_empty() { 0 } else { g.below(9) };
        let (call, refused, step) = if now < 3 {
            match run.next() {
                Some(step) => {
                    held.push(step.clone());
                    (json!(["next"]), None, Some(step))
                }
                None => {
                    over = held.is_empty();
                    (json!(["next"]), Some("nothing-due".to_owned()), None)
                }
            }
        } else {
            let i = g.below(held.len());
            let step = held[i].clone();
            let attempt = if g.below(12) == 0 { step.attempt + 1 } else { step.attempt };
            let (call, answer) = match now {
                3..=5 => {
                    let ty = step.step.as_ref().unwrap().config_type().0;
                    let can = g.provides[&ty].clone();
                    let mut names = if can.is_empty() {
                        vec![]
                    } else {
                        let k = g.below(3);
                        g.some(&can, k)
                    };
                    if g.below(25) == 0 {
                        names.push("T9".to_owned());
                    }
                    let frames: Vec<Frame> = names.iter().enumerate().map(|(j, n)| frame(n, &format!("v{t}.{j}"))).collect();
                    let wrote: Vec<Value> = frames.iter().map(|f| json!([f.name, said(f)])).collect();
                    (json!(["complete", step.id, attempt, wrote]), run.complete(&step.id, attempt, frames))
                }
                6 => {
                    let places: Vec<usize> = (0..g.below(4)).map(|_| g.below(step.frames.len() + 1)).collect();
                    (json!(["choose", step.id, attempt, places]), run.choose(&step.id, attempt, &places))
                }
                7 => (json!(["retry", step.id, attempt]), run.retry(&step.id, attempt)),
                _ => {
                    let why = ["failed", "unanswered", "stopped"][g.below(3)];
                    (json!(["skip", step.id, attempt, why]), run.skip(&step.id, attempt, why, ""))
                }
            };
            if answer.is_ok() {
                held.remove(i);
            }
            (call, answer.err().map(|r| r.code), None)
        };
        if large(&run) {
            return (did, true);
        }
        let result = run.result();
        did.push(Did {
            call,
            refused,
            step,
            board: tree(&result.construct.unwrap()),
            passed_over: result.passed_over,
            done: run.is_done(),
            established: result.established,
        });
    }
    (did, false)
}

/// Whether the boards are the same. The model's program does not print a round that has only begun a `Parallel`,
/// which the model has and the kernel shows, empty. It is the last thing on the board.
fn same_board(mine: &[Value], theirs: &Value) -> bool {
    fn without_begun(rows: &mut Vec<Value>) {
        let Some([_, index, inner, ..]) = rows.last_mut().and_then(Value::as_array_mut).map(Vec::as_mut_slice) else { return };
        if *index == json!(0) {
            return;
        }
        match inner.as_array_mut().unwrap() {
            inner if inner.is_empty() => {
                rows.pop();
            }
            inner => without_begun(inner),
        }
    }
    let mut less = mine.to_vec();
    without_begun(&mut less);
    json!(mine) == *theirs || json!(less) == *theirs
}

#[test]
#[ignore = "needs the program built from the Lean model: (cd formal && lake build slick)"]
fn the_kernel_and_the_model_agree_call_by_call() {
    let var = |name: &str, default: u64| std::env::var(name).ok().and_then(|v| v.parse().ok()).unwrap_or(default);
    let (cases, seed) = (var("SLICK_LEAN_N", 3000) as usize, var("SLICK_LEAN_SEED", 1));
    let mut g = Gen { state: seed, names: 0, catalog: Catalog::new(), provides: HashMap::new() };
    let (mut asked, mut problems) = (Vec::new(), Vec::new());
    let (mut plays, mut played, mut cut) = (Vec::new(), Vec::new(), 0);
    let have: Vec<String> = ["T0", "c0", "c1"].map(str::to_owned).to_vec();
    for _ in 0..cases {
        (g.names, g.catalog) = (0, Catalog::new());
        g.provides.clear();
        let (doc, lean, _) = g.flow(&have, "t.v1.Top", 0);
        let mut catalog = json!({"commands": {}, "flows": {}});
        let lean = written(&lean, &mut catalog);
        asked.push(json!({"do": "check", "catalog": catalog, "flow": lean}));
        match check(&g.catalog, &manifest(doc)) {
            Err(ps) => problems.push(ps.iter().map(|p| json!([p.code, p.step, p.names])).collect::<Vec<_>>()),
            Ok(flow) => {
                problems.push(vec![]);
                let given: Vec<Frame> = flow.flow().requires.iter().flat_map(|n| [frame(n, "g1"), frame(n, "g2")]).collect();
                let (did, large) = play(&mut g, &flow, &given);
                cut += usize::from(large);
                if did.is_empty() {
                    continue;
                }
                plays.push(json!({"do": "run", "catalog": catalog, "flow": lean, "given": given.iter().map(|f| json!([f.name, said(f)])).collect::<Vec<_>>(), "calls": did.iter().map(|d| &d.call).collect::<Vec<_>>()}));
                played.push(did);
            }
        }
    }
    // The kernel stops when a flow cannot be read, where the model goes on. So then the kernel's problems
    // have to be among the model's, and otherwise they are the same. What a bad config is said to be differs.
    let unread = ["duplicate-name", "bad-config", "unknown-component", "names-not-allowed", "nested-invalid"];
    let set = |l: &[Value]| -> std::collections::BTreeSet<String> {
        l.iter().map(|p| if p[0] == "bad-config" { json!([p[0], p[1]]) } else { p.clone() }.to_string()).collect()
    };
    let mut codes: BTreeMap<String, usize> = BTreeMap::new();
    let mut differ = 0;
    for ((q, mine), theirs) in asked.iter().zip(&problems).zip(model(&asked)) {
        let theirs = theirs["problems"].as_array().unwrap_or_else(|| panic!("{theirs}"));
        let theirs: Vec<Value> = theirs.iter().map(|p| json!([common::code(p[0].as_str().unwrap()), p[1], p[2]])).collect();
        mine.iter().for_each(|p| *codes.entry(p[0].as_str().unwrap().to_owned()).or_default() += 1);
        let stopped = mine.iter().any(|p| unread.contains(&p[0].as_str().unwrap()));
        let (a, b) = (set(mine), set(&theirs));
        if a.is_empty() != b.is_empty() || !a.is_subset(&b) || (!stopped && a != b) {
            differ += 1;
            if differ < 4 {
                println!("CHECK {q}\n  kernel {mine:?}\n  model  {theirs:?}");
            }
        }
    }
    let (mut calls, mut refused, mut shown, mut apart) = (0, 0, 0, 0);
    for ((q, did), theirs) in plays.iter().zip(&played).zip(model(&plays)) {
        let states = theirs["states"].as_array().unwrap_or_else(|| panic!("{theirs}\n{q}"));
        for (d, s) in did.iter().zip(&states[1..]) {
            calls += 1;
            refused += usize::from(d.refused.is_some());
            let mut same = json!(d.refused) == s["refused"]
                && same_board(&d.board, &s["construct"])
                && json!(d.passed_over) == s["missed"]
                && json!(d.done) == s["done"];
            // Established is what the run itself made of what the flow provides.
            let made = |n: &Value| s["adds"].as_array().unwrap().iter().any(|f| f[0] == *n);
            same &= q["flow"]["P"].as_array().unwrap().iter().filter(|n| made(n)).eq(d.established.iter());
            if let Some(step) = &d.step {
                let due = s["due"].as_array().unwrap().iter().find(|x| x["id"] == step.id.as_str());
                let handed: Vec<Value> = step.frames.iter().map(|f| json!([f.name, f.author, said(f)])).collect();
                same &= due.is_some_and(|x| x["handed"] == json!(handed) && x["attempt"] == step.attempt && x["held"] == true);
                if let Some(c) = &step.construct {
                    shown += 1;
                    apart += usize::from(c.parts.iter().any(|e| e.construct.is_some()));
                    same &= due.is_some_and(|x| x["shown"] == json!(tree(c)));
                }
            }
            if !same {
                differ += 1;
                if differ < 4 {
                    println!("RUN {q}\n  at {} kernel {:?} {:?}\n  board {}\n  model {s}", d.call, d.refused, d.step, json!(d.board));
                }
                break;
            }
        }
    }
    println!("seed {seed}: {cases} flows checked, {} played ({cut} cut short for a board too large), {calls} calls, {refused} refused, {shown} constructs shown to an integrator, {apart} of them with rounds or branches; problems {codes:?}; {differ} differ", plays.len());
    assert_eq!(differ, 0, "the kernel and the model differ");
    assert!(plays.len() * 5 > cases && apart > 0, "too little was played to say anything");
}

/// A flow that revises what it is given has established nothing until it has made something.
#[test]
fn what_a_flow_was_given_is_not_what_it_established() {
    let catalog = json!({"commands": {"Revise": {"R": ["draft"], "P": ["draft"]}}, "flows": {}});
    let flow = json!({"R": ["draft"], "P": ["draft"], "I": [], "B": [{"k": "use", "n": "revise", "T": "Revise"}]});
    let flow = common::check(&catalog, &flow).unwrap();
    for (skip, established) in [(true, false), (false, true)] {
        let mut run = Run::start(&flow, vec![frame("draft", "first")]).unwrap();
        assert!(run.result().established.is_empty(), "nothing has run");
        run.next().unwrap();
        if skip {
            run.skip("revise", 1, "failed", "").unwrap()
        } else {
            run.complete("revise", 1, vec![frame("draft", "second")]).unwrap()
        }
        assert_eq!(!run.result().established.is_empty(), established);
        assert_eq!(run.result().not_established.is_empty(), established);
    }
}

/// Slick ends its own integrators one after another, however many follow each other.
#[test]
fn many_integrators_in_a_row_are_ended() {
    let all = json!([{"k": "integrate", "n": "i", "with": "all", "Rs": ["x"], "Ps": ["c"]}]);
    let flow = json!({"R": ["x"], "P": ["c"], "I": ["c"], "B": [{"k": "loop", "n": "l", "K": 2000, "B": all}]});
    let flow = common::check(&json!({"commands": {}, "flows": {}}), &flow).unwrap();
    assert!(Run::start(&flow, vec![frame("x", "x")]).unwrap().is_done());
}

/// An `Integrate` by a command that is not in the catalog has that one problem.
#[test]
fn an_unknown_integrator_is_one_problem() {
    let judge = json!({"@type": "t.v1.Nobody"});
    assert_eq!(
        codes(flow(&["draft"], &["chosen"], &["draft", "chosen"], vec![integrate("pick", judge, &[], &["chosen"])])),
        ["unknown-component"]
    );
}

#[test]
fn a_step_has_a_name() {
    assert_eq!(codes(flow(&["draft"], &["t.v1.Saw"], &[], vec![agent("", &["draft"], &[])])), ["bad-manifest"]);
}

/// Branches belong together only within one `Parallel`.
#[test]
fn last_takes_every_branch_of_the_last_parallel_and_none_of_an_earlier_one() {
    let use_ = |n: &str| json!([{"k": "use", "n": n, "T": "Write"}]);
    let flow = json!({"R": ["topic"], "P": ["best"], "I": ["best"], "B": [
        {"k": "parallel", "n": "early", "Bs": [use_("a"), use_("b")]},
        {"k": "parallel", "n": "late", "Bs": [use_("c"), use_("d")]},
        {"k": "integrate", "n": "pick", "with": "last", "Rs": ["draft"], "Ps": ["best"]}]});
    let flow = common::check(&json!({"commands": {"Write": {"R": ["topic"], "P": ["draft"]}}, "flows": {}}), &flow).unwrap();
    assert_eq!(
        flow.steps().iter().map(|s| s.name()).collect::<Vec<_>>(),
        ["a", "b", "c", "d"],
        "`Last` is slick's own, and no host is handed it"
    );
    let mut run = Run::start(&flow, vec![frame("topic", "t")]).unwrap();
    while let Some(step) = run.next() {
        run.complete(&step.id, 1, vec![frame("draft", &step.id)]).unwrap();
    }
    let board = run.result().construct.unwrap();
    assert_eq!(board.frames().iter().filter(|f| f.name == "best").map(|f| said(f)).collect::<Vec<_>>(), ["c", "d"]);
}

/// Only a step that integrates can choose. Any other that hands back what it was handed has written it.
#[test]
fn a_step_that_hands_back_its_input_has_written_it() {
    let flow = common::check(
        &json!({"commands": {"Pass": {"R": ["draft"], "P": ["draft"]}}, "flows": {}}),
        &json!({"R": ["draft"], "P": ["draft"], "I": [], "B": [{"k": "use", "n": "pass", "T": "Pass"}]}),
    )
    .unwrap();
    let same = |_: &Value| -> Result<slick::Component, slick::Failure> {
        Ok(Box::new(|given: &[Frame], _: Option<&Construct>| Ok(given.to_vec())))
    };
    let typed = slick::TypedExtensionRegistryBuilder::<slick::Component, slick::Failure>::new().register("Pass", same).build();
    let result = slick::drive(&flow, &typed, vec![frame("draft", "d")], 0, |_, _| ()).unwrap();
    assert_eq!((result.established, result.skipped.len()), (vec!["draft".to_owned()], 0));
}

#[test]
fn what_a_flow_is_given_has_no_author() {
    let flow = flow(&["draft"], &["t.v1.Saw"], &[], vec![agent("read", &["draft"], &[])]).unwrap();
    let signed = Frame { author: "read".to_owned(), ..frame("draft", "d") };
    assert_eq!(Run::start(&flow, vec![signed]).unwrap().next().unwrap().frames[0].author, "");
}
