//! The command line tool, as a person, a model or the Claude Code plugin runs it: what it answers and how it exits.
//!   cargo test --offline --features cli --test cli

use std::path::Path;
use std::process::Command;

use serde_json::Value;

const COMPONENT: &str = "apiVersion: slick/v1alpha1
kind: Capability
metadata: {name: mock.v1.Writer}
spec:
  commands:
    - {name: write, config: mock.v1.WriteConfig, requires: [mock.v1.Ticket], provides: [mock.v1.Draft]}
";
const FLOW: &str = "apiVersion: slick/v1alpha1
kind: Flow
metadata: {name: mock.v1.Revise}
spec:
  requires: [mock.v1.Ticket]
  provides: [mock.v1.Draft]
  steps:
    - config:
        name: rounds
        typedConfig:
          '@type': slick.v1alpha1.Loop
          rounds: 2
          steps:
            - config: {name: write, typedConfig: {'@type': mock.v1.WriteConfig, tone: plain}}
";

/// Runs slick and gives its exit code and the JSON it answered, or nothing when it printed none.
fn slick(at: &Path, args: &[&str]) -> (i32, Value) {
    let out = Command::new(env!("CARGO_BIN_EXE_slick")).current_dir(at).args(args).output().unwrap();
    (out.status.code().unwrap(), serde_json::from_slice(&out.stdout).unwrap_or_default())
}

/// Checks a flow against a folder holding these files.
fn run(test: &str, flow: &str, files: &[(&str, &str)]) -> (i32, Value) {
    let root = Path::new(env!("CARGO_TARGET_TMPDIR")).join(test);
    std::fs::create_dir_all(root.join("manifests")).unwrap();
    std::fs::write(root.join("flow.yaml"), flow).unwrap();
    for (name, text) in files {
        std::fs::write(root.join("manifests").join(name), text).unwrap();
    }
    slick(&root, &["check", "flow.yaml", "--catalog=manifests"])
}

fn here() -> &'static Path {
    Path::new(env!("CARGO_MANIFEST_DIR"))
}

#[test]
fn a_flow_that_passes_exits_0() {
    let (code, said) = run("passes", FLOW, &[("writer.yaml", COMPONENT), ("notes.txt", "not a manifest")]);
    assert_eq!((code, said), (0, serde_json::json!({"verdict": "pass", "problems": []})));
}

#[test]
fn the_example_passes_against_the_manifests_it_uses() {
    let (code, said) = slick(here(), &["check", "examples/issue-digest/flow.json", "--catalog", "tests/manifests"]);
    assert_eq!(code, 0, "{said}");
}

#[test]
fn a_problem_names_the_file_the_step_the_code_and_what_to_do_and_exits_1() {
    let (code, said) = run("unfed", &FLOW.replace("  requires: [mock.v1.Ticket]\n", ""), &[("writer.yaml", COMPONENT)]);
    assert_eq!((code, &said["verdict"], said["problems"].as_array().unwrap().len()), (1, &"fail".into(), 1), "{said}");
    let p = &said["problems"][0];
    assert_eq!(
        (&p["file"], &p["step"], &p["code"], &p["names"][0]),
        (&"flow.yaml".into(), &"write".into(), &"not-fed".into(), &"mock.v1.Ticket".into())
    );
    assert!(p["message"].as_str().unwrap().contains("add a step that provides it"), "{said}");
}

#[test]
fn a_manifest_that_is_not_read_is_named_and_the_flow_is_not_judged_without_it() {
    let (code, said) = run("misspelt", FLOW, &[("writer.yaml", &COMPONENT.replace("requires", "require"))]);
    assert_eq!((code, said["problems"].as_array().unwrap().len()), (1, 1), "{said}");
    let p = &said["problems"][0];
    assert_eq!((&p["file"], &p["code"]), (&"manifests/writer.yaml".into(), &"bad-manifest".into()));
    assert!(p["message"].as_str().unwrap().contains("require"), "{said}");
}

#[test]
fn a_command_that_cannot_be_carried_out_exits_2_and_gives_no_verdict() {
    let manifests = "--catalog=tests/manifests";
    for args in [
        &["check", "tests/manifests/nobody.json", manifests][..],
        &["check", "examples/issue-digest/flow.json", "--catalog=nowhere"],
        &["check", "examples/issue-digest/flow.json"],
        &["check", "examples/issue-digest/flow.json", "--catalog"],
        &["validate", "examples/issue-digest/flow.json", manifests],
        &["search", manifests, "--kind=recon.v1.QueryRows", "--role=both"],
        &["run", "examples/issue-digest/flow.json"],
        &[],
    ] {
        assert_eq!(slick(here(), args), (2, Value::Null), "{args:?}");
    }
}

#[test]
fn validate_reads_one_document_on_its_own() {
    assert_eq!(slick(here(), &["validate", "tests/manifests/recon.v1.Recon.json"]).0, 0);
    let (code, said) = slick(here(), &["validate", "examples/issue-digest/mission.yaml"]);
    assert_eq!((code, &said["problems"][0]["code"]), (1, &"bad-manifest".into()), "{said}");
}

#[test]
fn search_finds_what_requires_or_provides_a_type() {
    let found = |role: &str| {
        let (code, said) = slick(here(), &["search", "--catalog=tests/manifests", "--kind=type.googleapis.com/recon.v1.QueryRows", role]);
        assert_eq!(code, 0, "{said}");
        said["matches"].as_array().unwrap().iter().map(|m| (m["config"].clone(), m["role"].clone())).collect::<Vec<_>>()
    };
    assert_eq!(found("--role=provides"), [("recon.v1.QueryConfig".into(), "provides".into())]);
    assert_eq!(found("--role=requires"), []);
    let (_, said) = slick(here(), &["search", "--catalog=tests/manifests", "--kind=guild.v1.Consensus", "--role=provides"]);
    assert!(
        said["matches"].as_array().unwrap().iter().any(|m| m["component"] == "guild.v1.ArchitectureReview"),
        "a flow is found too: {said}"
    );
}

/// The guide is what a model writes from, so its example has to be one slick accepts.
#[test]
fn the_guides_own_manifest_and_flow_pass_the_check() {
    let out = Command::new(env!("CARGO_BIN_EXE_slick")).arg("--skill").output().unwrap();
    let guide = String::from_utf8(out.stdout).unwrap();
    let written: Vec<&str> = guide.split("```json\n").skip(1).map(|rest| rest.split("```").next().unwrap()).collect();
    let [manifest, flow] = written[..] else { panic!("the guide has one manifest and one flow") };
    let (code, said) = run("guide", flow, &[("writer.json", manifest)]);
    assert_eq!(code, 0, "{said}");
}

#[test]
fn help_says_how_it_is_used() {
    let out = Command::new(env!("CARGO_BIN_EXE_slick")).arg("--help").output().unwrap();
    assert!(out.status.success() && String::from_utf8(out.stdout).unwrap().contains("slick check"));
}

#[test]
fn version_is_the_crates() {
    let out = Command::new(env!("CARGO_BIN_EXE_slick")).arg("--version").output().unwrap();
    assert_eq!(String::from_utf8(out.stdout).unwrap(), format!("slick {}\n", env!("CARGO_PKG_VERSION")));
}
