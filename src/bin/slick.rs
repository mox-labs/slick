//! The command line tool: slick's check, for a person, a model or a script. It runs no component.

use std::error::Error;
use std::path::{Path, PathBuf};
use std::process::ExitCode;

use serde_json::{json, Value};
use slick::{bare, check, read, Catalog, Manifest, Problem};

const USAGE: &str = "usage:
  slick validate FILE                                   one manifest or flow, on its own
  slick check FLOW --catalog DIR                        a flow against the manifests in DIR
  slick search --catalog DIR --kind TYPE [--role ROLE]  the commands and flows that require or provide TYPE
                                                        (ROLE: requires, provides or any, the default)
  slick --skill                                         how to write a manifest and a flow
  slick --version

A document is JSON or YAML (.json, .yaml, .yml). The answer is JSON, and no component is run.
Exit: 0 no problems, 1 problems, 2 the command could not be carried out.";

type Outcome<T> = Result<T, Box<dyn Error>>;

fn is_yaml(path: &Path) -> bool {
    path.extension().is_some_and(|e| e == "yaml" || e == "yml")
}

/// The document in a file, or what is wrong with it. An error is a file that cannot be read.
fn document(path: &Path) -> Outcome<Result<Manifest, Problem>> {
    let text = std::fs::read_to_string(path).map_err(|why| format!("{}: {why}", path.display()))?;
    Ok(if is_yaml(path) {
        serde_yaml_ng::from_str(&text).map_err(|why| Problem {
            code: "bad-manifest".to_owned(),
            message: format!("the document is not one slick reads: {why}"),
            ..Problem::default()
        })
    } else {
        read(&text)
    })
}

/// A problem as it is printed: with the file it was found in.
fn located(path: &Path, problem: &Problem) -> Outcome<Value> {
    let mut value = serde_json::to_value(problem)?;
    value["file"] = json!(path.display().to_string());
    Ok(value)
}

/// Every manifest in a folder, and what is wrong with the ones left out.
fn catalog(folder: &Path) -> Outcome<(Catalog, Vec<Manifest>, Vec<Value>)> {
    let entries = std::fs::read_dir(folder).and_then(|all| all.map(|e| Ok(e?.path())).collect::<Result<Vec<PathBuf>, _>>());
    let mut files = entries.map_err(|why| format!("{}: {why}", folder.display()))?;
    files.retain(|f| f.is_file() && (is_yaml(f) || f.extension().is_some_and(|e| e == "json")));
    files.sort();
    let (mut catalog, mut manifests, mut problems) = (Catalog::new(), Vec::new(), Vec::new());
    for file in files {
        match document(&file)?.and_then(|m| catalog.add(m.clone()).map(|()| m)) {
            Ok(m) => manifests.push(m),
            Err(p) => problems.push(located(&file, &p)?),
        }
    }
    Ok((catalog, manifests, problems))
}

fn validate(file: &Path) -> Outcome<Value> {
    let problem = document(file)?.and_then(|m| Catalog::new().add(m)).err();
    Ok(verdict(problem.iter().map(|p| located(file, p)).collect::<Outcome<_>>()?))
}

fn check_flow(flow: &Path, folder: &Path) -> Outcome<Value> {
    let (catalog, _, mut problems) = catalog(folder)?;
    match document(flow)? {
        Err(p) => problems.push(located(flow, &p)?),
        // With a manifest left out, a step's component would be reported as unknown when it is not.
        Ok(_) if !problems.is_empty() => {}
        Ok(m) => {
            for p in check(&catalog, &m).err().iter().flatten() {
                problems.push(located(flow, p)?);
            }
        }
    }
    Ok(verdict(problems))
}

fn verdict(problems: Vec<Value>) -> Value {
    json!({"verdict": if problems.is_empty() { "pass" } else { "fail" }, "problems": problems})
}

fn search(folder: &Path, kind: &str, role: &str) -> Outcome<Value> {
    let (_, manifests, problems) = catalog(folder)?;
    let mut matches = Vec::new();
    for m in &manifests {
        let s = m.spec.clone().unwrap_or_default();
        let mut offers: Vec<_> = s.commands.iter().map(|c| (&c.config, &c.description, &c.requires, &c.provides)).collect();
        if m.kind == "Flow" {
            offers.push((&s.config, &s.description, &s.requires, &s.provides));
        }
        for (config, description, requires, provides) in offers {
            for (side, names) in [("requires", requires), ("provides", provides)] {
                if (role == "any" || role == side) && names.iter().any(|n| bare(n) == bare(kind)) {
                    matches.push(json!({"component": m.name(), "config": config, "role": side, "description": description}));
                }
            }
        }
    }
    Ok(json!({"matches": matches, "problems": problems}))
}

/// Takes `--name VALUE` or `--name=VALUE` out of the arguments.
fn option(args: &mut Vec<String>, name: &str) -> Option<String> {
    let at = args.iter().position(|a| a.strip_prefix(name).is_some_and(|rest| rest.is_empty() || rest.starts_with('=')))?;
    let given = args.remove(at);
    match given.split_once('=') {
        Some((_, value)) => Some(value.to_owned()),
        None => (at < args.len()).then(|| args.remove(at)),
    }
}

fn answer(mut args: Vec<String>) -> Outcome<Value> {
    let (folder, kind, role) = (option(&mut args, "--catalog"), option(&mut args, "--kind"), option(&mut args, "--role"));
    let args: Vec<&str> = args.iter().map(String::as_str).collect();
    match (&args[..], folder, kind, role.as_deref()) {
        (["validate", file], None, None, None) => validate(file.as_ref()),
        (["check", flow], Some(folder), None, None) => check_flow(flow.as_ref(), folder.as_ref()),
        (["search"], Some(folder), Some(kind), None | Some("any" | "requires" | "provides")) => {
            search(folder.as_ref(), &kind, role.as_deref().unwrap_or("any"))
        }
        _ => Err(USAGE.into()),
    }
}

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    match args.iter().map(String::as_str).collect::<Vec<_>>()[..] {
        ["--version"] => println!("slick {}", env!("CARGO_PKG_VERSION")),
        ["--skill"] => print!("{}", include_str!("guide.md")),
        ["--help"] => println!("{USAGE}"),
        _ => match answer(args) {
            Ok(found) => {
                println!("{found:#}");
                return ExitCode::from(u8::from(found["problems"] != json!([])));
            }
            Err(why) => {
                eprintln!("{why}");
                return ExitCode::from(2);
            }
        },
    }
    ExitCode::SUCCESS
}
