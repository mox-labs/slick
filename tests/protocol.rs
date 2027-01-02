//! The component protocol of RFC-0003 on written documents: each refusal of its
//! table, the condition frames, a `Parallel`, and a host skip.
//!
//! EVERY VALUE HERE IS A STAND-IN: a `TypedStruct` with one field, `said`.

use serde_json::json;
use slick::{check, read, Any, Catalog, Checked, Frame, Problem, Run, Skipped};

const TOOLS: &str = r#"{
  "apiVersion": "slick/v1alpha1", "kind": "Capability", "metadata": {"name": "test.v1.Tools"},
  "spec": {
    "description": "Stand-in commands for these tests.",
    "commands": [
      {"name": "make", "description": "Writes an X from the input.", "config": "test.v1.MakeConfig", "requires": ["test.v1.In"], "provides": ["test.v1.X"]},
      {"name": "refine", "description": "Writes Xs from an X.", "config": "test.v1.RefineConfig", "requires": ["test.v1.X"], "provides": ["test.v1.X"]},
      {"name": "note", "description": "Works on whatever it is handed.", "config": "test.v1.NoteConfig"}
    ]
  }
}"#;

const SMALL: &str = r#"{
  "apiVersion": "slick/v1alpha1", "kind": "Flow", "metadata": {"name": "test.v1.Small"},
  "spec": {
    "description": "a makes an X, b refines it and states a condition, c waits for the condition.",
    "requires": ["test.v1.In"],
    "provides": ["done"],
    "conditions": [
      {"name": "picked", "description": "The refined Xs have been picked."},
      {"name": "done", "description": "The note has been written."}
    ],
    "steps": [
      {"config": {"name": "a", "typedConfig": {"@type": "type.googleapis.com/test.v1.MakeConfig"}}},
      {"config": {"name": "b", "typedConfig": {"@type": "type.googleapis.com/test.v1.RefineConfig"}}, "provides": ["picked"]},
      {"config": {"name": "c", "typedConfig": {"@type": "type.googleapis.com/test.v1.NoteConfig"}}, "requires": ["picked"], "provides": ["done"]}
    ]
  }
}"#;

/// A flow of one `Parallel` whose branches are the two lists of steps given.
fn parallel(left: &str, right: &str) -> String {
    format!(
        r#"{{
  "apiVersion": "slick/v1alpha1", "kind": "Flow", "metadata": {{"name": "test.v1.Par"}},
  "spec": {{
    "description": "Two branches.",
    "requires": ["test.v1.In"],
    "provides": ["test.v1.X"],
    "steps": [{{"config": {{"name": "both", "typedConfig": {{
      "@type": "type.googleapis.com/slick.v1alpha1.Parallel",
      "branches": [{{"steps": [{left}]}}, {{"steps": [{right}]}}]
    }}}}}}]
  }}
}}"#
    )
}

const L: &str = r#"{"config": {"name": "l", "typedConfig": {"@type": "type.googleapis.com/test.v1.MakeConfig"}}}"#;
const R: &str = r#"{"config": {"name": "r", "typedConfig": {"@type": "type.googleapis.com/test.v1.MakeConfig"}}}"#;

fn checked(flow: &str) -> Result<Checked, Vec<Problem>> {
    let mut catalog = Catalog::new();
    catalog.add(read(TOOLS).unwrap()).unwrap();
    check(&catalog, &read(flow).unwrap())
}

/// What a stand-in command wrote: a value of the type the frame names, saying one thing.
fn said(type_url: &str, what: &str) -> Option<Any> {
    let serde_json::Value::Object(fields) = json!({ "said": what }) else { unreachable!() };
    Some(Any::typed_struct(type_url, fields))
}

fn frame(name: &str, what: &str) -> Frame {
    Frame { name: name.to_owned(), value: said(name, what), ..Frame::default() }
}

fn start(flow: &str) -> Run {
    Run::start(&checked(flow).unwrap(), vec![frame("type.googleapis.com/test.v1.In", "given")]).unwrap()
}

fn codes(problems: Vec<Problem>) -> Vec<(String, String, Vec<String>)> {
    problems.into_iter().map(|p| (p.code, p.step, p.names)).collect()
}

#[test]
fn the_check_names_the_step_and_the_names() {
    let moved = SMALL.replace(r#""requires": ["picked"]"#, r#""requires": ["pikced"]"#);
    assert_eq!(codes(checked(&moved).unwrap_err()), [("not-fed".to_owned(), "c".to_owned(), vec!["pikced".to_owned()])]);
    let data = SMALL.replace(r#""provides": ["picked"]"#, r#""provides": ["picked", "test.v1.X"]"#);
    assert_eq!(codes(checked(&data).unwrap_err()), [("not-a-condition".to_owned(), "b".to_owned(), vec!["test.v1.X".to_owned()])]);
    let unknown = SMALL.replace("test.v1.NoteConfig", "test.v1.Nope");
    assert_eq!(checked(&unknown).unwrap_err()[0].code, "unknown-component");
    let unmet = SMALL.replace(r#""provides": ["done"],"#, r#""provides": ["doen"],"#);
    assert_eq!(codes(checked(&unmet).unwrap_err()), [("unmet-provides".to_owned(), String::new(), vec!["doen".to_owned()])]);
    let combinator = TOOLS.replace("Capability", "Combinator");
    assert_eq!(
        Catalog::new().add(read(&combinator).unwrap()).unwrap_err().code,
        "bad-manifest",
        "slick has its own combinators and takes no others"
    );
    assert_eq!(read(&SMALL.replace(r#""requires": ["test.v1.In"]"#, r#""require": ["test.v1.In"]"#)).unwrap_err().code, "bad-manifest");
    // A type URL is not a condition, and a step's name has no `/`.
    let url = SMALL.replace(r#"{"name": "picked","#, r#"{"name": "test.v1.X","#);
    assert_eq!(checked(&url).unwrap_err()[0].code, "bad-manifest");
    let slash = SMALL.replace(r#"{"name": "a","#, r#"{"name": "a/b","#);
    assert_eq!(codes(checked(&slash).unwrap_err())[0].0, "bad-manifest");
}

#[test]
fn start_refuses_a_missing_frame_and_an_extra_one() {
    let flow = checked(SMALL).unwrap();
    assert_eq!(Run::start(&flow, vec![]).err().unwrap().code, "missing-input");
    let extra = vec![frame("test.v1.In", "given"), frame("test.v1.X", "not asked for")];
    assert_eq!(Run::start(&flow, extra).err().unwrap().code, "unexpected-input");
}

#[test]
fn complete_retry_and_skip_are_refused_and_change_nothing() {
    let mut run = start(SMALL);
    let x = || vec![frame("test.v1.X", "from a")];
    assert_eq!(run.complete("a", 1, x()).unwrap_err().code, "not-handed-out");
    assert_eq!(run.retry("a", 1).unwrap_err().code, "not-handed-out");
    let a = run.next().unwrap();
    assert_eq!((a.id.as_str(), a.attempt, a.step.as_ref().unwrap().name()), ("a", 1, "a"));
    // The name comes back without its prefix; the value comes back as it was given.
    assert_eq!(a.frames, [Frame { name: "test.v1.In".to_owned(), ..frame("type.googleapis.com/test.v1.In", "given") }]);
    assert!(run.next().is_none());
    assert_eq!(run.complete("a", 2, x()).unwrap_err().code, "wrong-attempt");
    let refused = run.complete("a", 1, vec![frame("test.v1.Y", "no command provides a Y")]).unwrap_err();
    assert_eq!((refused.code.as_str(), refused.id.as_str(), refused.names), ("not-provided", "a", vec!["test.v1.Y".to_owned()]));
    assert_eq!(run.complete("a", 1, vec![]).unwrap_err().code, "nothing-added");
    run.retry("a", 1).unwrap();
    assert_eq!(run.complete("a", 1, x()).unwrap_err().code, "not-handed-out");
    assert_eq!(run.next().unwrap().attempt, 2);
    // An answer for the attempt before can neither end, retry nor skip the one now handed out.
    assert_eq!(run.complete("a", 1, x()).unwrap_err().code, "wrong-attempt");
    assert_eq!(run.retry("a", 1).unwrap_err().code, "wrong-attempt");
    assert_eq!(run.skip("a", 1, "failed", "").unwrap_err().code, "wrong-attempt");
    run.complete("a", 2, x()).unwrap();
    assert_eq!(run.skip("a", 2, "failed", "").unwrap_err().code, "not-handed-out");
}

#[test]
fn a_condition_frame_carries_what_the_command_wrote_one_for_each_data_frame() {
    let mut run = start(SMALL);
    assert_eq!(run.next().unwrap().id, "a");
    run.complete("a", 1, vec![frame("test.v1.X", "from a")]).unwrap();
    assert_eq!(run.next().unwrap().id, "b");
    run.complete("b", 1, vec![frame("test.v1.X", "b1"), frame("test.v1.X", "b2")]).unwrap();
    let c = run.next().unwrap();
    let picked = |what: &str| Frame { name: "picked".to_owned(), author: "b".to_owned(), value: said("test.v1.X", what) };
    assert_eq!(c.frames, [picked("b1"), picked("b2")]);
    run.complete("c", 1, vec![]).unwrap();
    assert!(run.next().is_none());
    let r = run.result();
    let board = r.construct.unwrap();
    let board = board.frames();
    let names: Vec<&str> = board.iter().map(|f| f.name.as_str()).collect();
    assert_eq!(names, ["test.v1.In", "test.v1.X", "test.v1.X", "test.v1.X", "picked", "picked", "done"]);
    assert_eq!(**board.last().unwrap(), Frame { name: "done".to_owned(), author: "c".to_owned(), ..Frame::default() });
    assert_eq!((r.flow.as_str(), r.established, r.not_established), ("test.v1.Small", vec!["done".to_owned()], vec![]));
}

#[test]
fn a_skipped_step_leaves_the_outcome_not_established_and_the_result_says_why() {
    for reason in ["failed", "unanswered", "stopped"] {
        let mut run = start(SMALL);
        run.next().unwrap();
        run.complete("a", 1, vec![frame("test.v1.X", "from a")]).unwrap();
        run.next().unwrap();
        run.retry("b", 1).unwrap();
        run.next().unwrap();
        assert_eq!(run.skip("b", 2, "fialed", "").unwrap_err().code, "unknown-reason");
        run.skip("b", 2, reason, "what the host says").unwrap();
        assert!(run.next().is_none());
        let result = run.result();
        assert_eq!((result.not_established, result.passed_over), (vec!["done".to_owned()], vec!["c".to_owned()]));
        assert_eq!(
            result.skipped,
            [Skipped { id: "b".to_owned(), attempt: 2, reason: reason.to_owned(), message: "what the host says".to_owned() }]
        );
    }
}

#[test]
fn a_parallel_hands_out_one_step_of_each_branch_and_adds_its_frames_when_all_have_ended() {
    let mut run = start(&parallel(L, R));
    let ids = [run.next().unwrap().id, run.next().unwrap().id];
    assert_eq!(ids, ["l", "r"]);
    assert!(run.next().is_none());
    run.complete("r", 1, vec![frame("test.v1.X", "r")]).unwrap();
    assert_eq!(run.result().construct.unwrap().frames().len(), 1);
    run.complete("l", 1, vec![frame("test.v1.X", "l")]).unwrap();
    let writers = |run: &Run| run.result().construct.unwrap().frames().iter().map(|f| f.author.clone()).collect::<Vec<_>>();
    assert_eq!(writers(&run), ["", "l", "r"]);
    assert!(run.next().is_none());
}

/// A `Parallel`'s config is read as closed as the document around it. Before 12-20 a misspelt
/// field in a branch's step emptied the branch without a word, and the flow passed.
#[test]
fn a_misspelt_field_inside_a_parallel_is_refused() {
    let problem = |flow: String| codes(checked(&flow).unwrap_err()).remove(0);
    let misspelt = R.replace("}}}", r#"}}, "require": ["test.v1.In"]}"#);
    assert_ne!(misspelt, R);
    assert_eq!(problem(parallel(L, &misspelt)), ("bad-config".to_owned(), "both".to_owned(), vec![]));
    assert_eq!(problem(parallel(L, R).replace(r#""branches""#, r#""branchs""#)).0, "bad-config");
    let stated = parallel(L, R).replace(r#"}}}]"#, r#"}}, "provides": ["test.v1.X"]}]"#);
    assert_eq!(problem(stated), ("names-not-allowed".to_owned(), "both".to_owned(), vec!["test.v1.X".to_owned()]));
}

/// A manifest holds what its kind uses and nothing else.
#[test]
fn what_a_catalog_refuses() {
    let named = |kind: &str, spec: serde_json::Value| {
        let text = json!({"apiVersion": "slick/v1alpha1", "kind": kind, "metadata": {"name": "test.v1.It"}, "spec": spec});
        read(&text.to_string()).unwrap()
    };
    let refused = |kind: &str, spec| Catalog::new().add(named(kind, spec)).unwrap_err();
    let command = json!({"name": "run", "config": "test.v1.Config"});
    for (field, value) in [
        ("config", json!("test.v1.Flow")),
        ("requires", json!(["a"])),
        ("provides", json!(["a"])),
        ("conditions", json!([{"name": "a"}])),
        ("steps", json!([{"config": {"name": "a"}}])),
    ] {
        let mut spec = json!({"commands": [command]});
        spec[field] = value;
        assert_eq!(refused("Capability", spec).code, "bad-manifest", "{field}");
    }
    assert_eq!(refused("Agent", json!({})).code, "bad-manifest", "no command");
    let other = json!({"name": "run", "config": "test.v1.Other"});
    assert_eq!(refused("Agent", json!({"commands": [command, other]})).code, "bad-manifest", "one name twice");
    assert_eq!(refused("Agent", json!({"commands": [{"name": "run"}]})).code, "bad-manifest", "no config");
    let flow = refused("Flow", json!({"commands": [command]}));
    assert!(flow.message.contains("a Flow has no `commands`"), "{flow:?}");
    let twice = json!({"commands": [command, {"name": "again", "config": "test.v1.Config"}]});
    assert_eq!(refused("Agent", twice).code, "ambiguous-config");
    let mut catalog = Catalog::new();
    catalog.add(named("Agent", json!({"commands": [command]}))).unwrap();
    assert_eq!(catalog.add(named("Flow", json!({"config": "test.v1.Config"}))).unwrap_err().code, "ambiguous-config");
}

#[test]
fn only_a_flow_of_this_version_is_checked_and_never_one_inside_itself() {
    let refused = |text: &str| codes(checked(text).unwrap_err())[0].0.clone();
    assert_eq!(refused(&SMALL.replace("slick/v1alpha1", "slick/v2")), "bad-manifest");
    let mut flow = read(TOOLS).unwrap();
    assert_eq!(check(&Catalog::new(), &flow).unwrap_err()[0].code, "bad-manifest", "a Capability");
    flow.kind = "Flow".to_owned();
    assert_eq!(check(&Catalog::new(), &flow).unwrap_err()[0].code, "bad-manifest", "a Flow with commands");
    let round = r#"{"apiVersion": "slick/v1alpha1", "kind": "Flow", "metadata": {"name": "test.v1.Round"}, "spec": {"config": "test.v1.Round",
        "steps": [{"config": {"name": "again", "typedConfig": {"@type": "test.v1.Round"}}}]}}"#;
    let round = read(round).unwrap();
    let mut catalog = Catalog::new();
    catalog.add(round.clone()).unwrap();
    assert_eq!(codes(check(&catalog, &round).unwrap_err())[0].0, "flow-contains-itself");
}
