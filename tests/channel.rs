//! Flows live on a channel (RFC-0004): what it refuses, the host loop, and random channels played here
//! and in the program built from the Lean model, call by call. The last needs that program:
//!
//!   (cd formal && lake build slick) && cargo test --test channel -- --ignored --nocapture
//!
//! That is search, not proof. EVERY COMPONENT AND VALUE HERE IS A STAND-IN.
#![allow(non_snake_case)]

mod common;

use common::{below, check, frame, model, state, value};
use serde_json::{json, Value};
use slick::{ending::How, Channel, Component, Construct, Due, Failure, Frame, Refusal, Results, TypedExtensionRegistryBuilder, Work};

/// A flow of one step that uses the command `name`.
fn one(name: &str, requires: &[&str], provides: &[&str]) -> (String, slick::Checked) {
    let catalog = json!({"commands": {name: {"R": requires, "P": provides}}, "flows": {}});
    let flow = json!({"R": requires, "P": provides, "I": [], "B": [{"k": "use", "n": "x", "T": name}]});
    (name.to_owned(), check(&catalog, &flow).expect("passes"))
}

fn work(flow: &str, given: &[u64]) -> Work {
    Work { flow: flow.to_owned(), given: given.to_vec() }
}

#[test]
fn what_opening_refuses() {
    let codes = |flows| Channel::open(flows).err().unwrap().into_iter().map(|p| p.code).collect::<Vec<_>>();
    assert_eq!(codes(vec![one("a", &["x"], &["y"]), one("a", &["y"], &["z"])]), ["duplicate-name"]);
    assert_eq!(codes(vec![one("a", &[], &["y"])]), ["requires-nothing"]);
    assert_eq!(codes(vec![one("a", &["x", "x"], &["y"])]), ["requires-twice"]);
}

#[test]
fn what_is_told_and_stops_nobody() {
    let round = Channel::open(vec![one("writer", &["review", "draft"], &["draft"]), one("reviewer", &["draft"], &["review"])]).unwrap();
    assert_eq!(round.circular(), ["writer", "reviewer"]);
    let late = Channel::open(vec![one("reviewer", &["draft"], &["review"]), one("ship", &["review", "draft"], &["sent"])]).unwrap();
    assert!(late.circular().is_empty());
    assert_eq!(
        late.hints().iter().map(|p| (p.code.as_str(), p.flow.as_str(), p.names.as_slice())).collect::<Vec<_>>(),
        [("order", "ship", ["draft".to_owned()].as_slice())]
    );
    assert_eq!(late.hints()[0].step, "", "the hint is about the flow, not about a step");
    let ship = || one("ship", &["review", "draft"], &["sent"]);
    let through = Channel::open(vec![one("noter", &["draft"], &["notes"]), one("reviewer", &["notes"], &["review"]), ship()]).unwrap();
    assert_eq!(through.hints().len(), 1, "a review comes from a draft through the notes");
    let apart = Channel::open(vec![one("reviewer", &["ticket"], &["review"]), ship()]).unwrap();
    assert!(apart.hints().is_empty(), "this review does not come from a draft");
}

#[test]
fn each_piece_of_work_has_a_run_of_its_own_and_what_it_makes_is_sent_once() {
    let catalog = json!({"commands": {"Write": {"R": ["ticket"], "P": ["draft"]}}, "flows": {}});
    let steps = json!([{"k": "use", "n": "first", "T": "Write"}, {"k": "use", "n": "second", "T": "Write"}]);
    let flow = check(&catalog, &json!({"R": ["ticket"], "P": ["draft"], "I": [], "B": steps})).unwrap();
    let mut c = Channel::open(vec![("w".to_owned(), flow)]).unwrap();
    for _ in 0..2 {
        c.post("u", "ticket", None, vec![]).unwrap();
    }
    let both = [work("w", &[0]), work("w", &[1])];
    for w in &both {
        c.start(w).unwrap();
    }
    for step in ["first", "second"] {
        for w in &both {
            assert_eq!(c.next(w).unwrap().unwrap().id, step);
            c.complete(w, step, 1, vec![frame("draft", step)]).unwrap();
        }
    }
    let sent: Vec<_> = c.entries()[2..].iter().map(|e| (common::said(&e.value), e.about.clone())).collect();
    assert_eq!(sent, [(json!("first"), vec![0]), (json!("first"), vec![1]), (json!("second"), vec![0]), (json!("second"), vec![1])]);
    assert_eq!(c.endings().iter().map(|e| e.id.as_str()).collect::<Vec<_>>(), ["first", "first", "second", "second"]);
}

#[test]
fn what_a_call_refuses_changes_nothing() {
    let mut c = Channel::open(vec![one("w", &["ticket"], &["draft"])]).unwrap();
    assert_eq!(c.post("w", "ticket", None, vec![]).unwrap_err().code, "author-is-a-flow");
    assert_eq!(c.post("u", "ticket", None, vec![0]).unwrap_err().code, "no-such-entry");
    let w = work("w", &[0]);
    assert_eq!(c.start(&w).unwrap_err().code, "not-its-work");
    assert_eq!(c.next(&w).unwrap_err().code, "no-run");
    assert!(c.entries().is_empty());
    c.post("u", "ticket", None, vec![]).unwrap();
    c.start(&w).unwrap();
    assert_eq!(c.start(&w).unwrap_err().code, "already-started");
    let step = c.next(&w).unwrap().unwrap();
    assert_eq!(step.frames[0].author, "u", "a run is told who put an entry there");
    assert_eq!(c.complete(&w, "x", 2, vec![]).unwrap_err().code, "wrong-attempt");
    c.retry(&w, "x", 1).unwrap();
    assert_eq!(c.complete(&w, "x", 1, vec![]).unwrap_err().code, "not-handed-out");
    assert_eq!((c.entries().len(), c.endings().len()), (1, 0));
}

#[test]
fn the_host_loop_does_the_work_and_stops_at_its_limit() {
    let typed = || {
        let says = |name: &'static str| {
            move |_: &Value| -> Result<Component, Failure> {
                Ok(Box::new(move |_: &[Frame], _: Option<&Construct>| Ok(vec![frame(name, "v")])))
            }
        };
        TypedExtensionRegistryBuilder::<Component, Failure>::new()
            .register("writer", says("draft"))
            .register("reviewer", says("review"))
            .build()
    };
    let mut c = Channel::open(vec![one("reviewer", &["draft"], &["review"])]).unwrap();
    c.post("ann", "draft", value(&json!("d")), vec![]).unwrap();
    assert_eq!(slick::drive_channel(&mut c, &typed(), 10, 0, |_, _, _| ()).unwrap(), 1);
    assert_eq!((c.entries()[1].author.as_str(), c.entries()[1].about.as_slice()), ("reviewer", [0].as_slice()));
    // A writer and a reviewer who never approves go round until the host stops them.
    let mut c = Channel::open(vec![one("writer", &["draft", "review"], &["draft"]), one("reviewer", &["draft"], &["review"])]).unwrap();
    c.post("ann", "draft", value(&json!("d")), vec![]).unwrap();
    assert_eq!(slick::drive_channel(&mut c, &typed(), 7, 0, |_, _, _| ()).unwrap(), 7);
    assert_eq!(c.entries().len(), 8);
}

#[test]
fn an_ending_says_what_was_written_or_chosen() {
    let body =
        json!([{"k": "use", "n": "write", "T": "Write"}, {"k": "integrate", "n": "pick", "with": "last", "Rs": ["draft"], "Ps": ["best"]}]);
    let flow = json!({"R": ["ticket"], "P": ["best"], "I": ["best"], "B": body});
    let flow = check(&json!({"commands": {"Write": {"R": ["ticket"], "P": ["draft"]}}, "flows": {}}), &flow).unwrap();
    let mut c = Channel::open(vec![("w".to_owned(), flow)]).unwrap();
    c.post("u", "ticket", None, vec![]).unwrap();
    let w = work("w", &[0]);
    c.start(&w).unwrap();
    c.next(&w).unwrap().unwrap();
    c.complete(&w, "write", 1, vec![frame("draft", "one"), frame("draft", "two")]).unwrap();
    let by_write = |v| Frame { author: "write".to_owned(), ..frame("draft", v) };
    let results = || Results { frames: vec![by_write("one"), by_write("two")] };
    let how: Vec<_> = c.endings().iter().map(|e| (e.id.as_str(), e.how.clone().unwrap())).collect();
    assert_eq!(how, [("write", How::Wrote(results())), ("pick", How::Chose(results()))]);
}

#[test]
fn an_answer_the_step_cannot_take_is_a_failed_attempt() {
    let wrong = |_: &Value| -> Result<Component, Failure> {
        Ok(Box::new(|_: &[Frame], _: Option<&Construct>| Ok(vec![frame("nobody-asked", "v")])))
    };
    // Registered with a prefix, and asked for without one.
    let typed = TypedExtensionRegistryBuilder::<Component, Failure>::new().register("type.googleapis.com/writer", wrong).build();
    let mut c = Channel::open(vec![one("writer", &["ticket"], &["draft"])]).unwrap();
    c.post("u", "ticket", None, vec![]).unwrap();
    let mut failures = Vec::new();
    assert_eq!(slick::drive_channel(&mut c, &typed, 5, 1, |_, step, _| failures.push(step.attempt)).unwrap(), 1);
    assert_eq!(failures, [1, 2]);
    let Some(How::Skipped(skipped)) = &c.endings()[0].how else { panic!("skipped") };
    assert_eq!((skipped.id.as_str(), skipped.attempt, skipped.reason.as_str()), ("x", 2, "failed"));
    assert!(skipped.message.starts_with("not-provided: "), "{}", skipped.message);
}

/// The channel lets go of a run that is over, and still knows that its work was started.
#[test]
fn work_that_is_over_is_not_started_again() {
    let mut c = Channel::open(vec![one("w", &["ticket"], &["draft"])]).unwrap();
    c.post("u", "ticket", None, vec![]).unwrap();
    let w = work("w", &[0]);
    c.start(&w).unwrap();
    c.next(&w).unwrap().unwrap();
    c.complete(&w, "x", 1, vec![frame("draft", "d")]).unwrap();
    assert_eq!(c.next(&w).unwrap(), None);
    assert_eq!(c.start(&w).unwrap_err().code, "already-started");
    assert_eq!(c.skip(&w, "x", 1, "stopped", "").unwrap_err().code, "not-handed-out");
    assert_eq!((c.entries().len(), c.endings().len(), c.waiting().len()), (2, 1, 0));
}

// ---- random channels, here and in the model ------------------------------------------------------

/// Flows over five names, and the catalog they are written against: one step, two steps, rounds and `Last`,
/// branches and `All`, or a flow used as a step.
fn flows(s: &mut u64) -> (Value, Vec<Value>) {
    let mut catalog = json!({"commands": {}, "flows": {}});
    let mut out = Vec::new();
    for i in 0..1 + below(s, 4) {
        let mut names: Vec<String> = (0..5).map(|n| format!("n{n}")).collect();
        let mut pick = |s: &mut u64, k: usize| (0..k).map(|_| names.remove(below(s, names.len()))).collect::<Vec<_>>();
        let k = 1 + below(s, 3);
        let mut requires = pick(s, k);
        let k = 1 + below(s, 2);
        let mut provides = pick(s, k);
        if below(s, 3) == 0 {
            provides[0] = requires[below(s, requires.len())].clone();
        }
        if below(s, 30) == 0 {
            requires.push(requires[0].clone());
        }
        let ty = format!("C{i}");
        let (mid, last) = (json!("mid"), &provides[0]);
        let using = |n: &str| json!({"k": "use", "n": n, "T": ty});
        let (P, I, B) = match below(s, 5) {
            0 => {
                catalog["commands"][&ty] = json!({"R": requires, "P": provides});
                (json!(provides), json!([]), json!([using("x")]))
            }
            1 => {
                catalog["commands"][&ty] = json!({"R": requires, "P": ["mid"]});
                (
                    json!([last]),
                    json!([last]),
                    json!([{"k": "loop", "n": "l", "K": 2, "B": [using("x")]}, {"k": "integrate", "n": "i", "with": "last", "Rs": [mid], "Ps": [last]}]),
                )
            }
            2 => {
                catalog["commands"][&ty] = json!({"R": requires, "P": ["mid"]});
                (
                    json!([last]),
                    json!([last]),
                    json!([{"k": "parallel", "n": "p", "Bs": [[using("x")], [using("y")]]}, {"k": "integrate", "n": "i", "with": "all", "Rs": [mid], "Ps": [last]}]),
                )
            }
            3 => {
                catalog["commands"][&ty] = json!({"R": requires, "P": provides});
                (json!(provides), json!([]), json!([using("x"), using("y")]))
            }
            _ => {
                catalog["commands"][&ty] = json!({"R": requires, "P": provides});
                let inner = format!("F{i}");
                catalog["flows"][&inner] = json!({"R": requires, "P": provides, "I": [], "B": [using("x")]});
                (json!(provides), json!([]), json!([{"k": "use", "n": "f", "T": inner}]))
            }
        };
        out.push(json!({"name": format!("f{i}"), "R": requires, "P": P, "I": I, "B": B}));
    }
    (catalog, out)
}

#[test]
#[ignore = "needs the program built from the Lean model: (cd formal && lake build slick)"]
fn the_kernel_and_the_model_agree_turn_by_turn() {
    let var = |name: &str, default: u64| std::env::var(name).ok().and_then(|v| v.parse().ok()).unwrap_or(default);
    let (cases, seed) = (var("SLICK_LEAN_N", 1000), var("SLICK_LEAN_SEED", 1));
    let mut s = seed;
    let (mut asked, mut did) = (Vec::new(), Vec::new());
    for _ in 0..cases {
        let (catalog, flows) = flows(&mut s);
        let names: Vec<String> = flows.iter().map(|f| f["name"].as_str().unwrap().to_owned()).collect();
        let checked = flows
            .iter()
            .map(|f| (f["name"].as_str().unwrap().to_owned(), check(&catalog, f).unwrap_or_else(|p| panic!("{p:?}\n{f}"))))
            .collect();
        let mut turns: Vec<Value> = Vec::new();
        // For each call: the code it was refused with, or the state after it, and where that is in the model's turns.
        let mut seen: Vec<(usize, Option<String>, Value)> = Vec::new();
        let told = match Channel::open(checked) {
            Err(problems) => json!(problems.iter().map(|p| json!([p.code, p.flow, p.names])).collect::<Vec<_>>()),
            Ok(mut c) => {
                let (mut held, mut started): (Vec<(Work, Due)>, Vec<Work>) = (Vec::new(), Vec::new());
                let at = |w: &Work| names.iter().position(|n| *n == w.flow).unwrap();
                for t in 0..80 {
                    let there = c.entries().len();
                    if there > 13 {
                        break;
                    }
                    let before = state(&names, &c);
                    let (turn, own, refused) = match below(&mut s, 13) {
                        0..=2 => {
                            let author = if below(&mut s, 20) == 0 { names[0].clone() } else { format!("u{}", below(&mut s, 2)) };
                            let (name, v) = (format!("n{}", below(&mut s, 5)), format!("p{t}"));
                            let mut about: Vec<u64> =
                                (0..below(&mut s, 4)).filter(|_| there > 0).map(|_| below(&mut s, there) as u64).collect();
                            if below(&mut s, 30) == 0 {
                                about.push(there as u64);
                            }
                            (json!(["post", author, name, v, about]), false, c.post(&author, &name, value(&json!(v)), about).map(|_| ()))
                        }
                        3..=5 => {
                            let w = if below(&mut s, 15) == 0 || c.waiting().is_empty() {
                                match started.first() {
                                    Some(w) => w.clone(),
                                    None => Work { flow: names[0].clone(), given: vec![0] },
                                }
                            } else {
                                c.waiting()[below(&mut s, c.waiting().len())].clone()
                            };
                            let r = c.start(&w);
                            if r.is_ok() {
                                started.push(w.clone());
                            }
                            (json!(["start", at(&w), w.given]), true, r)
                        }
                        6..=8 if !started.is_empty() => {
                            let w = started[below(&mut s, started.len())].clone();
                            match c.next(&w).unwrap() {
                                Some(step) => {
                                    held.push((w.clone(), step.clone()));
                                    (json!(["inside", at(&w), w.given, ["next"]]), false, Ok(()))
                                }
                                None => (
                                    json!(["inside", at(&w), w.given, ["next"]]),
                                    false,
                                    Err(Refusal { code: "nothing-due".to_owned(), ..Refusal::default() }),
                                ),
                            }
                        }
                        what if !held.is_empty() => {
                            let i = below(&mut s, held.len());
                            let (w, step) = held[i].clone();
                            let attempt = step.attempt + u32::from(below(&mut s, 15) == 0);
                            let (call, r) = match what {
                                6..=10 => {
                                    let ty = step.step.as_ref().unwrap().config_type().0;
                                    let can: Vec<String> = serde_json::from_value(catalog["commands"][&ty]["P"].clone()).unwrap();
                                    let wrote: Vec<(String, String)> = (0..below(&mut s, 4))
                                        .map(|j| (can[below(&mut s, can.len())].clone(), format!("v{t}.{j}")))
                                        .collect();
                                    (
                                        json!(["complete", step.id, attempt, wrote]),
                                        c.complete(&w, &step.id, attempt, wrote.iter().map(|(n, v)| frame(n, v)).collect()),
                                    )
                                }
                                12 => {
                                    let places: Vec<usize> = (0..below(&mut s, 3)).map(|_| below(&mut s, step.frames.len() + 1)).collect();
                                    (json!(["choose", step.id, attempt, places]), c.choose(&w, &step.id, attempt, &places))
                                }
                                _ if below(&mut s, 2) == 0 => (json!(["retry", step.id, attempt]), c.retry(&w, &step.id, attempt)),
                                _ => (json!(["skip", step.id, attempt]), c.skip(&w, &step.id, attempt, "failed", "")),
                            };
                            if r.is_ok() {
                                held.remove(i);
                            }
                            (json!(["inside", at(&w), w.given, call]), true, r)
                        }
                        _ => continue,
                    };
                    turns.push(turn);
                    if refused.is_err() {
                        assert_eq!(before, state(&names, &c), "a refused call changed something");
                    }
                    let refused = refused.err().map(|r| if r.code == "author-is-a-flow" { "a-flow's-name".to_owned() } else { r.code });
                    if own && refused.is_none() {
                        turns.push(json!(["own"]));
                    }
                    seen.push((turns.len() - 1, refused, state(&names, &c)));
                }
                let hints: Vec<Value> = c.hints().iter().map(|p| json!([p.code, p.flow, p.names])).collect();
                json!({"onward": c.circular().is_empty(), "hints": hints})
            }
        };
        asked.push(json!({"do": "live", "catalog": catalog, "flows": flows, "turns": turns}));
        did.push((told, seen));
    }
    let (mut calls, mut refused, mut works, mut differ, mut mixed) = (0, 0, 0, 0, 0);
    for ((q, (told, seen)), theirs) in asked.iter().zip(&did).zip(model(&asked)) {
        let same = if told.is_array() {
            theirs["problems"] == *told
        } else {
            theirs["problems"] == json!([]) && theirs["onward"] == told["onward"] && theirs["hints"] == told["hints"]
        };
        let wrong = (!same).then(|| format!("opening: kernel {told}")).or_else(|| {
            seen.iter().find_map(|(at, code, state)| {
                calls += 1;
                let want = &theirs["states"][*at];
                let same = match code {
                    Some(code) => {
                        refused += 1;
                        want["refused"] == code.as_str()
                    }
                    None => want == state,
                };
                (!same).then(|| format!("turn {at} {}: kernel {code:?} {state}\n  model {want}", q["turns"][*at]))
            })
        });
        if let Some((_, _, last)) = seen.last() {
            works += last["waiting"].as_array().unwrap().len();
            mixed += last["waiting"].as_array().unwrap().iter().filter(|w| w[1].as_array().unwrap().len() == 3).count();
        }
        if let Some(wrong) = wrong {
            differ += 1;
            if differ < 4 {
                println!("{q}\n  {wrong}\n");
            }
        }
    }
    println!("seed {seed}: {cases} channels, {calls} calls, {refused} refused, {works} pieces of work left waiting at the end, {mixed} of them of three entries; {differ} differ");
    assert_eq!(differ, 0, "the kernel and the model differ");
    assert!(calls > cases && mixed > 0, "too little was played to say anything");
}
