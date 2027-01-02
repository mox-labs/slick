//! The cases of the formal model, with its answers: `cases.jsonl` is a copy of
//! `formal/Cases/cases.jsonl`, which `Cases/make.py` there writes.

mod common;

use std::collections::BTreeSet;

use common::{check, frames, shown, state, tree, value};
use serde_json::{json, Value};
use slick::{Channel, Run, Work};

/// Plays the calls of a run, and compares the board and every due step that is handed out.
fn run(ask: &Value, answer: &Value) {
    let flow = check(&ask["catalog"], &ask["flow"]).expect("the flow passes");
    let mut run = Run::start(&flow, frames(&ask["given"])).expect("started");
    for (call, want) in ask["calls"].as_array().unwrap().iter().zip(&answer["states"].as_array().unwrap()[1..]) {
        let id = call[1].as_str().unwrap_or("");
        let attempt = call[2].as_u64().unwrap_or(0) as u32;
        match call[0].as_str().unwrap() {
            "next" => {
                let step = run.next().expect("a step is due");
                let due = want["due"].as_array().unwrap().iter().find(|d| d["id"] == step.id.as_str()).expect("the model has it due");
                assert_eq!(json!(step.frames.iter().map(shown).collect::<Vec<_>>()), due["handed"], "{call}");
                if let Some(c) = &step.construct {
                    assert_eq!(json!(tree(c)), due["shown"], "{call}");
                }
            }
            "complete" => run.complete(id, attempt, frames(&call[3])).expect("completed"),
            "skip" => run.skip(id, attempt, call[3].as_str().unwrap_or("failed"), "").expect("skipped"),
            "choose" => run.choose(id, attempt, &serde_json::from_value::<Vec<usize>>(call[3].clone()).unwrap()).expect("chosen"),
            other => panic!("the cases have no {other} yet"),
        }
        let result = run.result();
        assert_eq!(json!(tree(&result.construct.unwrap())), want["construct"], "{call}");
        assert_eq!(json!(result.passed_over), want["missed"], "{call}");
        assert_eq!(json!(run.is_done()), want["done"], "{call}");
    }
}

/// Plays the turns on a channel. For `rest` it is the small host of the model's program: it starts the
/// work that is first in the order of the flows, and gives every step a made-up answer.
fn live(ask: &Value, answer: &Value) {
    let (mut flows, mut names) = (Vec::new(), Vec::new());
    for f in ask["flows"].as_array().unwrap() {
        let s = &f["B"][0];
        let catalog = json!({"commands": {"C": {"R": s["R"], "P": s["P"]}}, "flows": {}});
        let body = json!([{"k": "use", "n": s["n"], "T": "C"}]);
        names.push(f["name"].as_str().unwrap().to_owned());
        flows.push((
            names.last().unwrap().clone(),
            check(&catalog, &json!({"R": f["R"], "P": f["P"], "I": f["I"], "B": body})).expect("the flow passes"),
        ));
    }
    let mut channel = Channel::open(flows).expect("opened");
    assert_eq!(json!(channel.circular().is_empty()), answer["onward"]);
    assert_eq!(json!(channel.hints().iter().map(|p| json!([p.code, p.flow, p.names])).collect::<Vec<_>>()), answer["hints"]);
    for (turn, want) in ask["turns"].as_array().unwrap().iter().zip(answer["states"].as_array().unwrap()) {
        if turn[0] == "post" {
            let about = turn[4].as_array().unwrap().iter().map(|a| a.as_u64().unwrap()).collect();
            channel.post(turn[1].as_str().unwrap(), turn[2].as_str().unwrap(), value(&turn[3]), about).expect("posted");
        } else {
            let order = |w: &&Work| (names.iter().position(|n| *n == w.flow), w.given.clone());
            while let Some(work) = channel.waiting().iter().min_by_key(order).cloned() {
                channel.start(&work).expect("started");
                while let Some(step) = channel.next(&work).expect("it has a run") {
                    if turn[1].get(&step.id).is_some() {
                        channel.skip(&work, &step.id, step.attempt, "failed", "").expect("skipped");
                        continue;
                    }
                    let handed: Vec<String> = step.frames.iter().map(|f| common::said(&f.value).as_str().unwrap().to_owned()).collect();
                    let provides =
                        ask["flows"].as_array().unwrap().iter().find(|f| f["name"] == work.flow.as_str()).unwrap()["P"].as_array().unwrap();
                    let wrote =
                        provides.iter().map(|p| json!([p, format!("{}<{}>", p.as_str().unwrap(), handed.join(","))])).collect::<Vec<_>>();
                    channel.complete(&work, &step.id, step.attempt, frames(&json!(wrote))).expect("completed");
                }
            }
        }
        assert_eq!(state(&names, &channel), *want, "{turn}");
    }
}

#[test]
fn every_case_has_the_models_answer() {
    let (mut checks, mut runs, mut lives) = (0, 0, 0);
    for line in include_str!("cases.jsonl").lines() {
        let case: Value = serde_json::from_str(line).unwrap();
        println!("{}: {}", case["name"], case["why"]);
        let (ask, answer) = (&case["ask"], &case["answer"]);
        match ask["do"].as_str().unwrap() {
            "check" => {
                let found: BTreeSet<String> = check(&ask["catalog"], &ask["flow"]).err().into_iter().flatten().map(|p| p.code).collect();
                let want: BTreeSet<String> =
                    answer["problems"].as_array().unwrap().iter().map(|p| common::code(p[0].as_str().unwrap()).to_owned()).collect();
                assert_eq!(found, want);
                checks += 1;
            }
            "run" => {
                run(ask, answer);
                runs += 1;
            }
            "live" => {
                live(ask, answer);
                lives += 1;
            }
            other => panic!("unknown case {other}"),
        }
    }
    assert_eq!((checks, runs, lives), (11, 22, 12), "every case was played");
}
