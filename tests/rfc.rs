//! Runs two flows, the issue digest and the review panel, with the Rust host loop, and checks each
//! run against the table of RFC-0002, where both flows were first printed. The same five runs are
//! made from Python (`crusts/python/tests`) and TypeScript (`crusts/wasm/tests`).
//!
//! The documents are in `tests/manifests/`. The flows and the recon and model-step manifests are
//! that RFC's listings, in JSON and with each config written as its own message. The guild and
//! agent-step manifests were written for these tests.
//!
//! EVERY COMPONENT HERE IS A STAND-IN, not the gnx component, and every value is a `TypedStruct`.

use std::sync::atomic::{AtomicU32, Ordering};
use std::sync::Arc;

use serde_json::{json, Value};
use slick::{
    check, drive, read, Any, Catalog, Component, Failure, Frame, Manifest, Run, RunResult, SemanticExtensionRegistry,
    TypedExtensionRegistryBuilder,
};

fn document(name: &str) -> Manifest {
    read(&std::fs::read_to_string(format!("tests/manifests/{name}.json")).unwrap()).unwrap()
}

fn frame(name: &str, value: Value) -> Frame {
    let Value::Object(fields) = value else { panic!("a value with no proto is a `TypedStruct`, whose value is an object") };
    Frame { name: name.to_owned(), value: Some(Any::typed_struct(name, fields)), ..Frame::default() }
}

/// A host's registry: the manifests, with the issue digest given a `config` type so that it can
/// be used as a step, and stand-in components. `verdicts` are the three reviewers' in the order
/// dijkstra, vector, lamport; `failures` is how many times a query fails first.
fn registry(verdicts: [&'static str; 3], failures: u32) -> SemanticExtensionRegistry {
    let mut catalog = Catalog::new();
    for name in ["recon.v1.Recon", "matrix.v1.model-step", "guild.v1.Guild", "matrix.v1.AgentStep"] {
        catalog.add(document(name)).unwrap();
    }
    let mut digest = document("gnx.v1.IssueDigest");
    digest.spec.as_mut().unwrap().config = "gnx.v1.IssueDigestConfig".to_owned();
    catalog.add(digest).unwrap();
    let left = Arc::new(AtomicU32::new(failures));
    let answer = |name: &'static str, value: Value| -> Result<Component, Failure> {
        Ok(Box::new(move |_: &[Frame], _: Option<&slick::Construct>| Ok(vec![frame(name, value.clone())])))
    };
    let typed = TypedExtensionRegistryBuilder::<Component, Failure>::new()
        .register("recon.v1.SurveyConfig", move |c| answer("type.googleapis.com/recon.v1.SurveyDocument", json!({"archive": c["mission"]})))
        .register("recon.v1.QueryConfig", move |c| {
            let (sql, left) = (c["sql"].clone(), left.clone());
            Ok(Box::new(move |_: &[Frame], _: Option<&slick::Construct>| {
                if left.fetch_update(Ordering::SeqCst, Ordering::SeqCst, |n| n.checked_sub(1)).is_ok() {
                    return Err("archive busy".into());
                }
                Ok(vec![frame("recon.v1.QueryRows", json!({"rows": [{"asked": sql}]}))])
            }) as Component)
        })
        .register("matrix.v1.ModelStepConfig", move |c| {
            answer("matrix.v1.model-call", json!({"text": format!("[no model called] {}", c["prompt"])}))
        })
        .register("matrix.v1.AgentStepConfig", move |c| {
            let who = c["agent"].as_str().unwrap_or("").to_owned();
            let verdict = ["dijkstra", "vector", "lamport"].iter().position(|a| *a == who).map(|i| verdicts[i]);
            answer("matrix.v1.AgentResponse", json!({"agent": who, "verdict": verdict}))
        })
        .register("guild.v1.TallyConfig", |_| {
            Ok(Box::new(|frames: &[Frame], _: Option<&slick::Construct>| {
                let approve = frames.iter().filter(|f| f.value.as_ref().unwrap().typed().1["verdict"] == "approve").count();
                let rest = if approve == frames.len() {
                    frame("guild.v1.Unanimity", json!({}))
                } else {
                    frame("guild.v1.Dispute", json!({"dissent": frames.len() - approve}))
                };
                Ok(vec![frame("guild.v1.Consensus", json!({"approve": approve, "of": frames.len()})), rest])
            }) as Component)
        })
        .register("guild.v1.DeliberateConfig", move |_| answer("guild.v1.Deliberation", json!({"text": "the dissenters explained"})))
        .register("guild.v1.ChallengeConfig", move |_| answer("guild.v1.ChallengeAnswers", json!({"text": "one dismissed concern named"})))
        .build();
    SemanticExtensionRegistry { catalog, typed }
}

/// Checks a flow against the registry's manifests and runs it with the registry's components.
fn play(flow: &Manifest, given: Vec<Frame>, verdicts: [&'static str; 3], failures: u32, retries: u32) -> RunResult {
    let registry = registry(verdicts, failures);
    drive(&check(&registry.catalog, flow).unwrap(), &registry.typed, given, retries, |_, _| ()).unwrap()
}

fn sorted(mut names: Vec<String>) -> Vec<String> {
    names.sort();
    names
}

#[test]
fn the_issue_digest_with_a_retry_and_with_both_queries_skipped() {
    let digest = document("gnx.v1.IssueDigest");
    let plain = play(&digest, vec![], [""; 3], 0, 0);
    assert_eq!(plain.established, ["digest-written"]);
    assert_eq!(
        play(&digest, vec![], [""; 3], 1, 1).construct,
        plain.construct,
        "a query that fails once and is retried leaves the same board"
    );
    let skipped = play(&digest, vec![], [""; 3], 2, 0);
    assert_eq!(skipped.not_established, ["digest-written"]);
    let why: Vec<_> = skipped.skipped.iter().map(|s| (s.id.as_str(), s.attempt, s.reason.as_str(), s.message.as_str())).collect();
    assert_eq!(why, [("open-issues", 1, "failed", "archive busy"), ("stale-issues", 1, "failed", "archive busy")]);
    assert_eq!(skipped.passed_over, ["digest"]);
    assert!(skipped.construct.unwrap().frames().iter().all(|f| f.author != "digest"), "digest is never handed out");
}

#[test]
fn the_review_panel_as_the_table_in_a_run() {
    let review = document("guild.v1.ArchitectureReview");
    // A condition's frame: the name is the condition, and the value names its own type.
    let question = || {
        vec![Frame {
            name: "question-given".to_owned(),
            ..frame("example.v1.Question", json!({"text": "Should the kernel hand out one due step or a batch?"}))
        }]
    };
    let split = play(&review, question(), ["approve", "reject", "approve"], 0, 0);
    assert_eq!(sorted(split.established), ["guild.v1.Consensus", "guild.v1.Deliberation", "lotfi-assessed", "validation-criteria"]);
    assert_eq!(sorted(split.not_established), ["guild.v1.Blocking", "guild.v1.ChallengeAnswers"]);
    let agreed = play(&review, question(), ["approve"; 3], 0, 0);
    assert_eq!(sorted(agreed.established), ["guild.v1.ChallengeAnswers", "guild.v1.Consensus", "validation-criteria"]);
    assert_eq!(sorted(agreed.not_established), ["guild.v1.Blocking", "guild.v1.Deliberation", "lotfi-assessed"]);
    let checked = check(&registry([""; 3], 0).catalog, &review).unwrap();
    assert_eq!(Run::start(&checked, vec![]).err().unwrap().code, "missing-input");
}

#[test]
fn a_flow_used_as_a_step_hands_back_what_it_provides_under_the_steps_name() {
    let result = play(&document("example.v1.Weekly"), vec![], [""; 3], 0, 0);
    assert_eq!(result.established, ["digest-written"]);
    assert!(result.construct.unwrap().frames().iter().all(|f| f.author == "weekly"));
}

#[test]
fn a_config_nothing_is_registered_for_fails_before_anything_runs() {
    let checked = check(&registry([""; 3], 0).catalog, &document("gnx.v1.IssueDigest")).unwrap();
    let why = drive(&checked, &TypedExtensionRegistryBuilder::new().build(), vec![], 0, |_, _| ()).unwrap_err().to_string();
    assert!(why.contains("nothing is registered for the config type recon.v1.SurveyConfig"), "{why}");
}

#[test]
fn whoever_composes_a_flow_finds_a_component_by_its_description() {
    let registry = registry([""; 3], 0);
    let found = |description: &str| registry.find(description).into_iter().map(Manifest::name).collect::<Vec<_>>();
    assert_eq!(found(""), ["recon.v1.Recon", "matrix.v1.model-step", "guild.v1.Guild", "matrix.v1.AgentStep", "gnx.v1.IssueDigest"]);
    assert_eq!(found("COUNTS every verdict"), ["guild.v1.Guild"], "a command's description, in any case");
    assert_eq!(found("one model call"), ["matrix.v1.model-step"], "the component's own description");
    assert!(found("counts invoices").is_empty());
}
