//! Generated flows, played two ways.
//!
//! **Against the executable built from the Lean model (`formal/lean`)**, the kernel's check and
//! run. Ignored by a plain `cargo test`, because it needs the executable:
//!
//!   (cd formal/lean && lake build slickcheck)
//!   cargo test --offline --test lean -- --ignored --nocapture
//!
//! For `SLICK_LEAN_N` generated flows (2000; the seed is `SLICK_LEAN_SEED`) it compares the
//! check's problems (code, step, names), in order. For each flow that passes and whose steps
//! state no condition as achieved, it also compares the Construct at the end of a run with about
//! one step in eight skipped: the name and writer of every frame, in order. The components are
//! the executable's `testOracle`. This is search, not proof.
//!
//! Not compared, because the model does not have them: the spelling rules, the problems of
//! finding a step's command, and the condition frames (the executable's components
//! choose which conditions they write; the kernel adds every condition a step states). `Loop`
//! is in the model and held back in the kernel.
//!
//! **Against itself, with a host that keeps no order.** RFC-0003 section 4 lets a host end the
//! steps it holds in any order and retry them. For each flow that passes, steps that state
//! conditions included, a run by a host that ends each step as it is handed out is compared with
//! a run by one that holds steps, ends them in any order and retries some: the same board, the
//! same frames handed to every step, and an answer for an attempt that was retried refused.
#![allow(non_snake_case)]

use std::collections::{BTreeMap, BTreeSet, HashMap};
use std::io::Write;
use std::process::{Command, Stdio};

use serde::Serialize;
use serde_json::{json, Value};
use slick::{check, Catalog, Checked, Due, Frame, Manifest, Run};

/// A member as the executable reads it: `R` and `P` are a command's, `Rs` and `Ps` what the
/// step states, `I` a flow's index.
#[derive(Clone, Serialize)]
#[serde(tag = "k", rename_all = "lowercase")]
enum Mem {
    Step { n: String, R: Vec<String>, P: Vec<String>, Rs: Vec<String>, Ps: Vec<String> },
    Flow { n: String, R: Vec<String>, P: Vec<String>, I: Vec<String>, B: Vec<Mem> },
    Par { n: String, Bs: Vec<Vec<Mem>> },
}

// ---- generated flows: the space of the design package's `simulations/semantics/gen.ts`, without
// `Loop`, and with names a condition may have --------------------------------------------------------

struct Gen {
    seed: u32,
    names: usize,
    commands: Vec<(Vec<String>, Vec<String>)>,
    flows: Vec<Mem>,
}

fn set(mut names: Vec<String>) -> Vec<String> {
    names.sort();
    names.dedup();
    names
}

fn outs(body: &[Mem]) -> Vec<String> {
    let of = |m: &Mem| match m {
        Mem::Step { P, Ps, .. } => [P.clone(), Ps.clone()].concat(),
        Mem::Flow { P, .. } => P.clone(),
        Mem::Par { Bs, .. } => Bs.iter().flat_map(|b| outs(b)).collect(),
    };
    body.iter().flat_map(of).collect()
}

/// What a body requires that nothing before provides.
fn needs(have: &[String], body: &[Mem]) -> Vec<String> {
    let (mut have, mut need) = (have.to_vec(), Vec::new());
    for m in body {
        match m {
            Mem::Step { R, .. } | Mem::Flow { R, .. } => need.extend(R.iter().filter(|t| !have.contains(t)).cloned()),
            Mem::Par { Bs, .. } => Bs.iter().for_each(|b| need.extend(needs(&have, b))),
        }
        have.extend(outs(std::slice::from_ref(m)));
    }
    need
}

impl Gen {
    fn next(&mut self) -> f64 {
        self.seed = self.seed.wrapping_add(0x6d2b_79f5);
        let mut t = self.seed;
        t = (t ^ (t >> 15)).wrapping_mul(t | 1);
        t ^= t.wrapping_add((t ^ (t >> 7)).wrapping_mul(t | 61));
        f64::from(t ^ (t >> 14)) / 4_294_967_296.0
    }

    fn int(&mut self, lo: usize, hi: usize) -> usize {
        lo + (self.next() * (hi - lo + 1) as f64) as usize
    }

    fn sample(&mut self, from: &[String], k: usize) -> Vec<String> {
        let mut from = from.to_vec();
        (0..k.min(from.len())).map(|_| from.remove(self.int(0, from.len() - 1))).collect()
    }

    fn name(&mut self) -> String {
        format!("T{}", self.int(0, 5))
    }

    fn body(&mut self, depth: usize) -> Vec<Mem> {
        (0..self.int(1, 4))
            .map(|_| {
                self.names += 1;
                let (n, x) = (format!("m{}", self.names), self.next());
                if depth < 3 && x < 0.15 {
                    Mem::Par { n, Bs: (0..self.int(1, 3)).map(|_| self.body(depth + 1)).collect() }
                } else if !self.flows.is_empty() && x < 0.30 {
                    let i = self.int(0, self.flows.len() - 1);
                    let Mem::Flow { R, P, I, B, .. } = self.flows[i].clone() else { unreachable!() };
                    Mem::Flow { n, R, P, I, B }
                } else {
                    let i = self.int(0, self.commands.len() - 1);
                    let (R, P) = self.commands[i].clone();
                    Mem::Step { n, R, P, Rs: Vec::new(), Ps: Vec::new() }
                }
            })
            .collect()
    }

    /// A flow around a body. What it requires and provides is right about two times in three.
    fn flow(&mut self, B: Vec<Mem>) -> Mem {
        let (mut R, o) = (set(needs(&[], &B)), set(outs(&B)));
        let k = self.int(1, o.len());
        let (mut P, x) = (self.sample(&o, k), self.next());
        if x < 0.12 {
            R.push(self.name());
        } else if x < 0.24 && !R.is_empty() {
            R.remove(0);
        } else if x < 0.32 {
            P.push(self.name());
        }
        Mem::Flow { n: "top".to_owned(), R: set(R), P: set(P), I: Vec::new(), B }
    }

    /// The member as its author writes it: a step states some of the names itself, and a flow's
    /// index holds most of what its steps state as achieved. With `conditions` off no step
    /// states that it achieves anything.
    fn written(&mut self, m: Mem, conditions: bool, stated: &mut Vec<String>) -> Mem {
        match m {
            Mem::Step { n, R, P, .. } => {
                let x = self.next();
                if x < 0.03 {
                    return Mem::Step { n, R, P: Vec::new(), Rs: Vec::new(), Ps: Vec::new() };
                }
                let (Rs, R): (Vec<_>, Vec<_>) = R.into_iter().partition(|_| self.next() < 0.3);
                let (mut Ps, P): (Vec<_>, Vec<_>) = P.into_iter().partition(|_| conditions && self.next() < 0.4);
                if conditions && x < 0.08 {
                    Ps.push(format!("c_{n}"));
                }
                stated.extend(Ps.iter().cloned());
                Mem::Step { n, R, P, Rs, Ps }
            }
            Mem::Par { n, Bs } => {
                Mem::Par { n, Bs: Bs.into_iter().map(|b| b.into_iter().map(|m| self.written(m, conditions, stated)).collect()).collect() }
            }
            Mem::Flow { n, R, P, B, .. } => {
                let mut here = Vec::new();
                let B = B.into_iter().map(|m| self.written(m, conditions, &mut here)).collect();
                let I = set(here).into_iter().filter(|_| self.next() >= 0.06).collect();
                Mem::Flow { n, R, P, I, B }
            }
        }
    }

    fn case(&mut self, conditions: bool) -> Mem {
        self.names = 0;
        self.flows.clear();
        self.commands = (0..self.int(4, 8))
            .map(|_| {
                let (r, p) = ([0, 0, 1, 1, 2][self.int(0, 4)], [1, 1, 2][self.int(0, 2)]);
                let all: Vec<String> = (0..6).map(|i| format!("T{i}")).collect();
                (self.sample(&all, r), self.sample(&all, p))
            })
            .collect();
        for _ in 0..self.int(0, 3) {
            let body = self.body(1);
            let flow = self.flow(body);
            self.flows.push(flow);
        }
        let body = self.body(1);
        let top = self.flow(body);
        self.written(top, conditions, &mut Vec::new())
    }
}

// ---- the same flow as manifests: a Capability with one command for each step, and a Flow for
// each flow used as a step, each under a config type of its own ------------------------------------

#[derive(Default)]
struct Docs {
    catalog: Catalog,
    /// What the command under each config type provides.
    provides: HashMap<String, Vec<String>>,
}

impl Docs {
    fn add(&mut self, doc: Value) {
        self.catalog.add(serde_json::from_value(doc).expect("a manifest")).expect("added");
    }

    fn step(&mut self, m: &Mem) -> Value {
        let ty = format!("t.v1.C{}", self.provides.len());
        let at = format!("type.googleapis.com/{ty}");
        self.provides.insert(ty.clone(), Vec::new());
        match m {
            Mem::Step { n, R, P, Rs, Ps } => {
                self.add(json!({"apiVersion": "slick/v1alpha1", "kind": "Capability", "metadata": {"name": ty},
                    "spec": {"commands": [{"name": "run", "config": ty, "requires": R, "provides": P}]}}));
                self.provides.insert(ty, P.clone());
                json!({"config": {"name": n, "typedConfig": {"@type": at}}, "requires": Rs, "provides": Ps})
            }
            Mem::Flow { n, .. } => {
                let flow = self.flow(m, &ty);
                self.add(flow);
                json!({"config": {"name": n, "typedConfig": {"@type": at}}})
            }
            Mem::Par { n, Bs } => {
                let branches: Vec<Value> =
                    Bs.iter().map(|b| json!({"steps": b.iter().map(|m| self.step(m)).collect::<Vec<_>>()})).collect();
                json!({"config": {"name": n, "typedConfig": {"@type": "type.googleapis.com/slick.v1alpha1.Parallel", "branches": branches}}})
            }
        }
    }

    fn flow(&mut self, m: &Mem, config: &str) -> Value {
        let Mem::Flow { R, P, I, B, .. } = m else { unreachable!() };
        let steps: Vec<Value> = B.iter().map(|m| self.step(m)).collect();
        let conditions: Vec<Value> = I.iter().map(|c| json!({"name": c})).collect();
        json!({"apiVersion": "slick/v1alpha1", "kind": "Flow", "metadata": {"name": config},
            "spec": {"config": config, "requires": R, "provides": P, "conditions": conditions, "steps": steps}})
    }
}

// ---- the executable, and its components --------------------------------------------------------

fn lean(lines: Vec<String>) -> Vec<Value> {
    let bin = std::env::var("SLICK_LEAN_BIN")
        .unwrap_or_else(|_| concat!(env!("CARGO_MANIFEST_DIR"), "/formal/lean/.lake/build/bin/slickcheck").to_owned());
    let mut child = Command::new(&bin).stdin(Stdio::piped()).stdout(Stdio::piped()).spawn().unwrap_or_else(|e| panic!("{bin}: {e}"));
    let (mut stdin, asked) = (child.stdin.take().expect("stdin"), lines.len());
    let writer = std::thread::spawn(move || stdin.write_all((lines.join("\n") + "\n").as_bytes()));
    let out = child.wait_with_output().expect("slickcheck ran");
    writer.join().expect("written").expect("written");
    let answers: Vec<Value> =
        String::from_utf8(out.stdout).expect("text").lines().map(|l| serde_json::from_str(l).expect("JSON")).collect();
    assert_eq!(answers.len(), asked, "slickcheck answered {} lines for {asked}", answers.len());
    answers
}

fn writer(f: &Frame) -> Value {
    if f.author.is_empty() {
        Value::Null
    } else {
        json!(f.author)
    }
}

/// The name and writer of every frame a step is handed.
fn handed(step: &Due) -> Vec<String> {
    step.frames.iter().map(|f| format!("{},{}", f.name, if f.author.is_empty() { "-" } else { &f.author })).collect()
}

/// What a run left: the name and writer of every frame on the board, in order, what the flow
/// established, and what each step that ended was handed.
#[derive(Debug, Default, PartialEq)]
struct Played {
    board: Vec<Value>,
    established: Vec<String>,
    handed: BTreeMap<String, Vec<String>>,
}

/// Plays a checked flow to its end with the stand-in components of `oracle`, and says which
/// steps were skipped and how many attempts were retried. Without `chaos` the host ends each
/// step as it is handed out. With it, the host holds the steps it is handed, ends any one of
/// them, and retries about one attempt in seven.
fn play(
    checked: &Checked,
    given: &[String],
    provides: &HashMap<String, Vec<String>>,
    skip: &mut dyn FnMut(&str) -> bool,
    mut chaos: Option<&mut Gen>,
) -> (Played, Vec<String>, usize) {
    let mut run = Run::start(checked, given.iter().map(|t| Frame { name: t.clone(), ..Frame::default() }).collect()).expect("started");
    let (mut played, mut skipped, mut held) = (Played::default(), Vec::new(), Vec::<Due>::new());
    let mut retries: HashMap<String, u32> = HashMap::new();
    loop {
        if held.is_empty() || chaos.as_mut().is_some_and(|g| g.next() < 0.5) {
            match run.next() {
                Some(step) => held.push(step),
                None if held.is_empty() => break,
                None => {}
            }
            continue;
        }
        let step = held.swap_remove(chaos.as_mut().map_or(0, |g| g.int(0, held.len() - 1)));
        let before = retries.get(&step.id).copied().unwrap_or(0);
        assert_eq!(step.attempt, before + 1, "one more attempt for each retry");
        if before > 0 {
            assert_eq!(run.skip(&step.id, before, "failed", "").unwrap_err().code, "wrong-attempt", "an answer for the attempt before");
        }
        if before < 2 && chaos.as_mut().is_some_and(|g| g.next() < 0.15) {
            run.retry(&step.id, step.attempt).expect("retried");
            assert_eq!(
                run.complete(&step.id, step.attempt, Vec::new()).unwrap_err().code,
                "not-handed-out",
                "an answer for an attempt that was retried"
            );
            retries.insert(step.id, before + 1);
            continue;
        }
        assert!(played.handed.insert(step.id.clone(), handed(&step)).is_none(), "a step ends once");
        if skip(&step.id) {
            run.skip(&step.id, step.attempt, "failed", "").expect("skipped");
            skipped.push(step.id);
        } else {
            let wrote = oracle(&step, &provides[&step.step.as_ref().expect("the step as written").config_type().0]);
            run.complete(&step.id, step.attempt, wrote).expect("completed");
        }
    }
    let result = run.result();
    played.board = result.construct.unwrap_or_default().frames().into_iter().map(|f| json!([f.name, writer(f)])).collect();
    played.established = result.established;
    (played, skipped, retries.values().sum::<u32>() as usize)
}

/// `testOracle` of `formal/lean/Main.lean`: what a step writes depends on its id and on the
/// name and writer of every frame it is handed.
fn oracle(step: &Due, provides: &[String]) -> Vec<Frame> {
    let hash = |x: String| x.chars().fold(7u64, |acc, c| (acc * 31 + u64::from(c)) % 1_000_003);
    let key = format!("{}|{}", step.id, handed(step).join(";"));
    let mut chosen: Vec<&String> = provides.iter().filter(|t| hash(format!("{key}#{t}")) % 3 != 0).collect();
    if chosen.is_empty() {
        chosen = provides.iter().take(1).collect();
    }
    chosen.into_iter().map(|t| Frame { name: t.clone(), ..Frame::default() }).collect()
}

#[test]
#[ignore = "needs the Lean executable: (cd formal/lean && lake build slickcheck)"]
fn the_kernel_agrees_with_the_lean_model() {
    let var = |name: &str, default: u32| std::env::var(name).ok().and_then(|v| v.parse().ok()).unwrap_or(default);
    let (cases, seed) = (var("SLICK_LEAN_N", 2000) as usize, var("SLICK_LEAN_SEED", 1));
    let mut g = Gen { seed, names: 0, commands: Vec::new(), flows: Vec::new() };

    let (mut terms, mut problems) = (Vec::new(), Vec::new());
    let (mut runs, mut constructs) = (Vec::new(), Vec::new());
    let (mut completed, mut skipped_steps) = (0, 0);
    for i in 0..cases {
        let conditions = i % 2 == 0;
        let top = g.case(conditions);
        let mut docs = Docs::default();
        let flow: Manifest = serde_json::from_value(docs.flow(&top, "t.v1.Top")).expect("a flow");
        let term = serde_json::to_value(&top).expect("a term");
        terms.push(term.clone());
        let checked = match check(&docs.catalog, &flow) {
            Ok(checked) => checked,
            Err(ps) => {
                problems.push(
                    ps.iter()
                        .map(|p| {
                            json!([
                                if p.code == "unmet-provides" { "exports-not-provided" } else { &p.code },
                                if p.step.is_empty() { Value::Null } else { json!(p.step) },
                                p.names
                            ])
                        })
                        .collect(),
                );
                continue;
            }
        };
        problems.push(Vec::<Value>::new());
        if conditions {
            continue;
        }
        let Mem::Flow { R, .. } = &top else { unreachable!() };
        let (played, skip, _) = play(&checked, R, &docs.provides, &mut |_| g.next() < 0.125, None);
        completed += played.handed.len() - skip.len();
        skipped_steps += skip.len();
        let mut line = term;
        line["mode"] = json!("run");
        line["skip"] = json!(skip);
        runs.push(line);
        constructs.push(played.board);
    }

    let lean_check = lean(terms.iter().map(Value::to_string).collect());
    let lean_run = lean(runs.iter().map(Value::to_string).collect());
    let mut codes: BTreeMap<String, usize> = BTreeMap::new();
    for p in lean_check.iter().flat_map(|a| a["problems"].as_array().expect("problems")) {
        *codes.entry(p[0].as_str().expect("a code").to_owned()).or_default() += 1;
    }
    let differ = |mine: &[Vec<Value>], lean: &[Value], field: &str, asked: &[Value]| -> BTreeSet<usize> {
        let differ: BTreeSet<usize> = (0..mine.len()).filter(|&i| json!(mine[i]) != lean[i][field]).collect();
        for &i in differ.iter().take(3) {
            println!("DIFFERS on {field}\n  asked  {}\n  kernel {}\n  lean   {}", asked[i], json!(mine[i]), lean[i][field]);
        }
        differ
    };
    let (check_differs, run_differs) =
        (differ(&problems, &lean_check, "problems", &terms), differ(&constructs, &lean_run, "construct", &runs));
    println!(
        "seed {seed}: check {cases} flows, {} pass, {} differ, problems {codes:?}; run {} flows, {completed} steps completed, {skipped_steps} skipped, {} frames, {} differ",
        problems.iter().filter(|p| p.is_empty()).count(),
        check_differs.len(),
        runs.len(),
        constructs.iter().map(Vec::len).sum::<usize>(),
        run_differs.len(),
    );
    assert!(check_differs.is_empty() && run_differs.is_empty(), "the kernel and the Lean model differ");
}

#[test]
fn a_host_that_ends_steps_in_any_order_and_retries_leaves_the_same_board() {
    let var = |name: &str, default: u32| std::env::var(name).ok().and_then(|v| v.parse().ok()).unwrap_or(default);
    let (cases, seed) = (var("SLICK_LEAN_N", 2000) as usize, var("SLICK_LEAN_SEED", 1));
    let mut g = Gen { seed, names: 0, commands: Vec::new(), flows: Vec::new() };
    let mut host = Gen { seed: seed ^ 0x5eed, names: 0, commands: Vec::new(), flows: Vec::new() };
    let (mut ran, mut ended, mut skips, mut retries) = (0, 0, 0, 0);
    for i in 0..cases {
        let top = g.case(i % 2 == 0);
        let mut docs = Docs::default();
        let flow: Manifest = serde_json::from_value(docs.flow(&top, "t.v1.Top")).expect("a flow");
        let Ok(checked) = check(&docs.catalog, &flow) else { continue };
        let Mem::Flow { R, .. } = &top else { unreachable!() };
        let (orderly, skipped, _) = play(&checked, R, &docs.provides, &mut |_| g.next() < 0.125, None);
        let (any_order, _, retried) = play(&checked, R, &docs.provides, &mut |id| skipped.iter().any(|s| s == id), Some(&mut host));
        assert_eq!(any_order, orderly, "flow {i} of seed {seed}: {}", serde_json::to_string(&top).expect("a term"));
        (ran, ended, skips, retries) = (ran + 1, ended + orderly.handed.len(), skips + skipped.len(), retries + retried);
    }
    println!("seed {seed}: {cases} flows, {ran} pass and were run twice, {ended} steps ended, {skips} of them skipped, {retries} attempts retried by the host that keeps no order");
    assert!(ran > cases / 5 && retries > 0, "too few flows ran to say anything");
}
