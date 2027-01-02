//! Flows written in the JSON the Lean model's program reads, as manifests, and what the tests need to
//! compare the two. EVERY COMPONENT AND VALUE HERE IS A STAND-IN.
#![allow(dead_code)]

use std::io::Write;
use std::process::{Command, Stdio};

use serde_json::{json, Map, Value};
use slick::{Any, Catalog, Checked, Construct, Frame, Manifest, Problem};

const API: &str = "slick/v1alpha1";

pub fn manifest(v: Value) -> Manifest {
    serde_json::from_value(v).expect("a manifest")
}

pub fn value(v: &Value) -> Option<Any> {
    (!v.is_null()).then(|| Any(Map::from_iter([("v".to_owned(), v.clone())])))
}

pub fn frame(name: &str, v: &str) -> Frame {
    Frame { name: name.to_owned(), value: value(&json!(v)), ..Frame::default() }
}

/// The frames of `[[name, value]]`.
pub fn frames(list: &Value) -> Vec<Frame> {
    list.as_array()
        .unwrap()
        .iter()
        .map(|w| Frame { name: w[0].as_str().unwrap().to_owned(), value: value(&w[1]), ..Frame::default() })
        .collect()
}

pub fn said(v: &Option<Any>) -> Value {
    v.as_ref().map_or(Value::Null, |v| v.0["v"].clone())
}

pub fn shown(f: &Frame) -> Value {
    json!([f.name, f.author, said(&f.value)])
}

/// A construct as `[step, index, frames or parts]`, and a fourth field `[id, why]` for the steps that added
/// nothing. What a flow used as a step was given has `null` for its index. A flow that has added nothing yet is
/// left out.
pub fn tree(c: &Construct) -> Vec<Value> {
    let entry = |e: &slick::construct::Part| match &e.construct {
        Some(c) if e.step.is_empty() => Some(json!(["", null, tree(c)])),
        Some(c) => Some(json!([e.step, e.index, tree(c)])),
        None => {
            let frames: Vec<Value> = e.frames.iter().map(shown).collect();
            let skipped = e.skipped.iter().map(|s| json!([s.id, s.reason]));
            let lost: Vec<Value> = skipped.chain(e.passed_over.iter().map(|id| json!([id, "passed-over"]))).collect();
            match (frames.is_empty(), lost.is_empty()) {
                (true, true) => None,
                (_, true) => Some(json!([e.step, 0, frames])),
                _ => Some(json!([e.step, 0, frames, lost])),
            }
        }
    };
    c.parts.iter().filter_map(entry).collect()
}

fn step(m: &Value) -> Value {
    let list = |b: &Value| b.as_array().unwrap().iter().map(step).collect::<Vec<_>>();
    let config = match m["k"].as_str().unwrap() {
        "use" => json!({"@type": m["T"]}),
        "integrate" => {
            let with = match m["with"].as_str() {
                Some("last") => json!("slick.v1alpha1.Last"),
                Some("all") => json!("slick.v1alpha1.All"),
                _ => m["with"]["command"].clone(),
            };
            json!({"@type": "slick.v1alpha1.Integrate", "with": {"@type": with}})
        }
        "loop" => json!({"@type": "slick.v1alpha1.Loop", "rounds": m["K"], "steps": list(&m["B"])}),
        "parallel" => {
            json!({"@type": "slick.v1alpha1.Parallel", "branches": m["Bs"].as_array().unwrap().iter().map(|b| json!({"steps": list(b)})).collect::<Vec<_>>()})
        }
        k => panic!("a step of kind {k}"),
    };
    let names = |k: &str| m.get(k).cloned().unwrap_or(json!([]));
    json!({"config": {"name": m["n"], "typedConfig": config}, "requires": names("Rs"), "provides": names("Ps")})
}

fn flow(name: &str, f: &Value) -> Manifest {
    let conditions: Vec<Value> = f["I"].as_array().unwrap().iter().map(|c| json!({"name": c})).collect();
    let steps: Vec<Value> = f["B"].as_array().unwrap().iter().map(step).collect();
    manifest(json!({"apiVersion": API, "kind": "Flow", "metadata": {"name": name},
        "spec": {"config": name, "requires": f["R"], "provides": f["P"], "conditions": conditions, "steps": steps}}))
}

/// Checks a flow against a catalog, both as the model reads them.
pub fn check(catalog: &Value, f: &Value) -> Result<Checked, Vec<Problem>> {
    let mut known = Catalog::new();
    for (name, c) in catalog["commands"].as_object().unwrap() {
        known
            .add(manifest(json!({"apiVersion": API, "kind": "Capability", "metadata": {"name": name},
            "spec": {"commands": [{"name": "run", "config": name, "requires": c["R"], "provides": c["P"]}]}})))
            .expect("added");
    }
    for (name, f) in catalog["flows"].as_object().unwrap() {
        known.add(flow(name, f)).expect("added");
    }
    slick::check(&known, &flow("Top", f))
}

/// Asks the model's program, built from `formal/`, one question a line.
pub fn model(lines: &[Value]) -> Vec<Value> {
    let bin = concat!(env!("CARGO_MANIFEST_DIR"), "/formal/.lake/build/bin/slick");
    let mut child = Command::new(bin).stdin(Stdio::piped()).stdout(Stdio::piped()).spawn().unwrap_or_else(|e| panic!("{bin}: {e}"));
    let mut stdin = child.stdin.take().expect("stdin");
    let text: String = lines.iter().map(|l| format!("{l}\n")).collect();
    let writer = std::thread::spawn(move || stdin.write_all(text.as_bytes()));
    let out = child.wait_with_output().expect("the model ran");
    writer.join().expect("written").expect("written");
    let answers: Vec<Value> =
        String::from_utf8(out.stdout).expect("text").lines().map(|l| serde_json::from_str(l).expect("JSON")).collect();
    assert_eq!(answers.len(), lines.len(), "one answer for each line");
    answers
}

/// A problem's code as the kernel writes it. The model writes two by the names they had before 2027-01-01.
pub fn code(of_the_model: &str) -> &str {
    match of_the_model {
        "exports-not-provided" => "unmet-provides",
        "stated-twice" => "names-not-allowed",
        same => same,
    }
}

/// A random number below `n`, and the state after it.
pub fn below(state: &mut u64, n: usize) -> usize {
    *state = state.wrapping_add(0x9e37_79b9_7f4a_7c15);
    let mut z = *state;
    z = (z ^ (z >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
    z = (z ^ (z >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
    ((z ^ (z >> 31)) % n as u64) as usize
}

// ---- a channel, as the model's program prints one ------------------------------------------------

/// The channel, the work that is waiting in the order of the flows, and how steps ended.
pub fn state(names: &[String], channel: &slick::Channel) -> Value {
    let at = |flow: &str| names.iter().position(|n| n == flow).unwrap();
    let mut waiting: Vec<(usize, &Vec<u64>)> = channel.waiting().iter().map(|w| (at(&w.flow), &w.given)).collect();
    waiting.sort();
    let entries: Vec<Value> = channel.entries().iter().map(|e| json!([e.author, e.name, said(&e.value), e.about])).collect();
    let ends: Vec<Value> = channel
        .endings()
        .iter()
        .map(|e| {
            let work = e.work.as_ref().unwrap();
            let how = match e.how.as_ref().unwrap() {
                slick::ending::How::Wrote(_) => "wrote".to_owned(),
                slick::ending::How::Chose(_) => "chose".to_owned(),
                slick::ending::How::Skipped(s) => format!("skipped: {}", s.reason),
            };
            json!([work.flow, work.given, e.id, how])
        })
        .collect();
    json!({"channel": entries, "waiting": waiting, "ends": ends})
}
