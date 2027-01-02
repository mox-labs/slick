//! The catalog and the check (RFC-0003 section 2). The check reads names only,
//! before anything runs. A [`Checked`] flow is the only thing a run starts from.

use std::collections::{BTreeMap, BTreeSet};

use serde_json::{Map, Value};

use crate::model::{bare, bare_all, Any, Command, Integrate, Loop, Manifest, Parallel, Problem, SemanticExtensionConfig};

const API: &str = "slick/v1alpha1";
const PARALLEL: &str = "slick.v1alpha1.Parallel";
const LOOP: &str = "slick.v1alpha1.Loop";
const INTEGRATE: &str = "slick.v1alpha1.Integrate";
const LAST: &str = "slick.v1alpha1.Last";
const ALL: &str = "slick.v1alpha1.All";

/// The manifests a flow is checked against, found by config type, and by description for
/// whoever composes a flow.
#[derive(Debug, Clone, Default)]
pub struct Catalog {
    /// Every manifest that brought a config type, in the order added.
    manifests: Vec<Manifest>,
    commands: BTreeMap<String, Command>,
    flows: BTreeMap<String, Manifest>,
}

impl Catalog {
    pub fn new() -> Catalog {
        Catalog::default()
    }

    /// Adds one manifest. Refused with `bad-manifest` when the document is not one of the three
    /// kinds or holds a field its kind does not use, and with `ambiguous-config` when a config
    /// type it brings already picks something else.
    pub fn add(&mut self, m: Manifest) -> Result<(), Problem> {
        let bad = |why: &str| Err(Problem::new("bad-manifest", "", vec![format!("`{}`: {why}", m.name())]));
        if m.api_version != API {
            return bad("`apiVersion` is not `slick/v1alpha1`");
        }
        let s = m.spec.clone().unwrap_or_default();
        let flow_fields = !(s.requires.is_empty() && s.provides.is_empty() && s.conditions.is_empty() && s.steps.is_empty());
        let configs: Vec<String> = match m.kind.as_str() {
            "Capability" | "Agent" => {
                if s.commands.is_empty() || flow_fields || !s.config.is_empty() {
                    return bad("a Capability or an Agent has `description` and at least one command, and nothing else");
                }
                let names: BTreeSet<&str> = s.commands.iter().map(|c| c.name.as_str()).collect();
                if names.len() != s.commands.len() || s.commands.iter().any(|c| c.config.is_empty()) {
                    return bad("each command has its own name and a `config`");
                }
                s.commands.iter().map(|c| bare(&c.config).to_owned()).collect()
            }
            "Flow" if s.commands.is_empty() => {
                s.config.split('/').next_back().filter(|c| !c.is_empty()).map(str::to_owned).into_iter().collect()
            }
            "Flow" => return bad("a Flow has no `commands`"),
            _ => return bad("`kind` is not Capability, Agent or Flow"),
        };
        for (i, c) in configs.iter().enumerate() {
            if self.picks(c) || configs[..i].contains(c) {
                return Err(Problem::new("ambiguous-config", "", vec![c.clone()]));
            }
        }
        for c in &s.commands {
            self.commands.insert(bare(&c.config).to_owned(), c.clone());
        }
        if let Some(c) = configs.first().filter(|_| m.kind == "Flow") {
            self.flows.insert(c.clone(), m.clone());
        }
        if !configs.is_empty() {
            self.manifests.push(m);
        }
        Ok(())
    }

    /// The manifests whose descriptions, the component's and its commands', hold every word of
    /// `description`, in any case, in the order they were added. With no word, all of them.
    ///
    /// PROPOSED (12-20), not settled. Settled: the lookup is by description now and by semantic
    /// similarity later. Not settled: what is handed back, and how a description is matched.
    pub fn find(&self, description: &str) -> Vec<&Manifest> {
        let words: Vec<String> = description.split_whitespace().map(str::to_lowercase).collect();
        let said = |m: &Manifest| -> String {
            let spec = m.spec.iter();
            spec.flat_map(|s| s.commands.iter().map(|c| &c.description).chain([&s.description])).map(|d| d.to_lowercase() + " ").collect()
        };
        let holds = |m: &&Manifest| {
            let said = said(m);
            words.iter().all(|w| said.contains(w))
        };
        self.manifests.iter().filter(holds).collect()
    }

    fn picks(&self, config: &str) -> bool {
        [PARALLEL, LOOP, INTEGRATE, LAST, ALL].contains(&config) || self.commands.contains_key(config) || self.flows.contains_key(config)
    }
}

/// A flow with every step's command found: what the check and the run read.
#[derive(Debug, Clone, PartialEq)]
pub struct Flow {
    pub name: String,
    pub requires: Vec<String>,
    pub provides: Vec<String>,
    /// The index: the names of the flow's conditions.
    pub index: Vec<String>,
    pub body: Vec<Member>,
}

#[derive(Debug, Clone, PartialEq)]
pub enum Member {
    Step(StepMember),
    /// A flow used as a step. `name` is the step's name.
    Flow {
        name: String,
        flow: Flow,
    },
    Parallel {
        name: String,
        branches: Vec<Vec<Member>>,
    },
    Loop {
        name: String,
        rounds: u32,
        body: Vec<Member>,
    },
}

/// What a step that integrates does with what it is handed.
#[derive(Debug, Clone, Copy, PartialEq)]
pub enum Integrator {
    /// slick chooses what was made last: by the last round that made any, and by every branch.
    Last,
    /// slick chooses every frame.
    All,
    /// A command does it, and is shown the construct.
    Command,
}

#[derive(Debug, Clone, PartialEq)]
pub struct StepMember {
    pub name: String,
    /// What the host is handed: the step as written, or, for an `Integrate` that a command does, with that
    /// command's config in place of the `Integrate`.
    pub step: SemanticExtensionConfig,
    /// What its command requires and provides, and what the step states besides.
    pub command_requires: Vec<String>,
    pub command_provides: Vec<String>,
    pub requires: Vec<String>,
    pub provides: Vec<String>,
    /// Set when the step integrates.
    pub integrator: Option<Integrator>,
}

impl StepMember {
    /// A step requires its command's names together with its own.
    pub fn all_requires(&self) -> Vec<String> {
        [self.command_requires.as_slice(), self.requires.as_slice()].concat()
    }
    fn all_provides(&self) -> Vec<String> {
        [self.command_provides.as_slice(), self.provides.as_slice()].concat()
    }
}

/// A flow that passed the check.
#[derive(Debug, Clone)]
pub struct Checked(pub(crate) Flow);

impl Checked {
    pub fn flow(&self) -> &Flow {
        &self.0
    }

    /// Every step a host will be handed, at any depth. A host hands each one's config
    /// to what it registered before a run, so a config a component refuses fails before anything
    /// runs.
    pub fn steps(&self) -> Vec<&SemanticExtensionConfig> {
        fn walk<'a>(body: &'a [Member], out: &mut Vec<&'a SemanticExtensionConfig>) {
            for m in body {
                match m {
                    Member::Step(s) if matches!(s.integrator, Some(Integrator::Last | Integrator::All)) => {}
                    Member::Step(s) => out.push(&s.step),
                    Member::Loop { body, .. } => walk(body, out),
                    Member::Flow { flow, .. } => walk(&flow.body, out),
                    Member::Parallel { branches, .. } => branches.iter().for_each(|b| walk(b, out)),
                }
            }
        }
        let mut out = Vec::new();
        walk(&self.0.body, &mut out);
        out
    }
}

/// Checks a flow against a catalog. The flow passes when there are no problems.
pub fn check(catalog: &Catalog, flow: &Manifest) -> Result<Checked, Vec<Problem>> {
    let spec = flow.spec.clone().unwrap_or_default();
    if flow.api_version != API || flow.kind != "Flow" || !spec.commands.is_empty() {
        return Err(vec![Problem::new("bad-manifest", "", vec![format!("`{}` is not a `slick/v1alpha1` Flow", flow.name())])]);
    }
    let mut problems = Vec::new();
    let inside: Vec<String> = spec.config.split('/').next_back().filter(|c| !c.is_empty()).map(str::to_owned).into_iter().collect();
    let resolved = resolve(catalog, flow, &inside, &mut problems);
    if problems.is_empty() {
        problems = check_flow(&resolved);
    }
    if problems.is_empty() {
        Ok(Checked(resolved))
    } else {
        Err(problems)
    }
}

// ---- finding each step's command ---------------------------------------------------------------

fn resolve(catalog: &Catalog, m: &Manifest, inside: &[String], problems: &mut Vec<Problem>) -> Flow {
    let (spec, mut seen) = (m.spec.clone().unwrap_or_default(), BTreeSet::new());
    let body = resolve_list(catalog, &spec.steps, inside, &mut seen, problems);
    // A condition is told from a type URL by how it is written: a type URL has a `.`.
    let urls: Vec<String> = spec.conditions.iter().map(|c| c.name.clone()).filter(|n| n.contains(['.', '/'])).collect();
    if !urls.is_empty() {
        problems.push(Problem::new("bad-manifest", "", vec![format!("a condition's name has no `.` or `/`: {}", urls.join(", "))]));
    }
    Flow {
        name: m.name().to_owned(),
        requires: bare_all(&spec.requires),
        provides: bare_all(&spec.provides),
        index: spec.conditions.iter().map(|c| c.name.clone()).collect(),
        body,
    }
}

fn resolve_list(
    catalog: &Catalog,
    steps: &[SemanticExtensionConfig],
    inside: &[String],
    seen: &mut BTreeSet<String>,
    problems: &mut Vec<Problem>,
) -> Vec<Member> {
    steps.iter().map(|u| resolve_use(catalog, u, inside, seen, problems)).collect()
}

fn resolve_use(
    catalog: &Catalog,
    u: &SemanticExtensionConfig,
    inside: &[String],
    seen: &mut BTreeSet<String>,
    problems: &mut Vec<Problem>,
) -> Member {
    let name = u.name().to_owned();
    if !seen.insert(name.clone()) {
        problems.push(Problem::new("duplicate-name", &name, vec![]));
    }
    if name.is_empty() || name.contains(['/', '#']) {
        problems.push(Problem::new("bad-manifest", &name, vec![format!("a step has a name, without `/` or `#`: `{name}`")]));
    }
    let (ty, fields) = u.config_type();
    let (rs, ps) = (bare_all(&u.requires), bare_all(&u.provides));
    if let Some(c) = catalog.commands.get(&ty) {
        return Member::Step(StepMember {
            name,
            step: u.clone(),
            command_requires: bare_all(&c.requires),
            command_provides: bare_all(&c.provides),
            requires: rs,
            provides: ps,
            integrator: None,
        });
    }
    if ty == INTEGRATE {
        return Member::Step(resolve_integrate(catalog, u, fields, rs, ps, problems));
    }
    if catalog.picks(&ty) && !(rs.is_empty() && ps.is_empty()) {
        problems.push(Problem::new("names-not-allowed", &name, [rs, ps].concat()));
    }
    if ty == PARALLEL {
        // The config is closed like the rest of a document: a misspelt field is refused, not dropped.
        let parallel = serde_json::from_value::<Parallel>(Value::Object(fields)).unwrap_or_else(|why| {
            problems.push(Problem::new("bad-config", &name, vec![why.to_string()]));
            Parallel::default()
        });
        let branches = parallel.branches.iter().map(|b| resolve_list(catalog, &b.steps, inside, seen, problems)).collect();
        return Member::Parallel { name, branches };
    }
    if ty == LOOP {
        let looped = serde_json::from_value::<Loop>(Value::Object(fields)).unwrap_or_else(|why| {
            problems.push(Problem::new("bad-config", &name, vec![why.to_string()]));
            Loop { rounds: 1, steps: Vec::new() }
        });
        if looped.rounds == 0 {
            problems.push(Problem::new("bad-config", &name, vec!["a `Loop` has at least one round".to_owned()]));
        }
        let body = resolve_list(catalog, &looped.steps, inside, seen, problems);
        return Member::Loop { name, rounds: looped.rounds, body };
    }
    match catalog.flows.get(&ty) {
        Some(_) if inside.contains(&ty) => problems.push(Problem::new("flow-contains-itself", &name, vec![ty])),
        Some(used) => {
            if !fields.is_empty() {
                problems.push(Problem::new("bad-config", &name, vec!["a step that uses a flow gives no field besides `@type`".to_owned()]));
            }
            let mut nested = Vec::new();
            let flow = resolve(catalog, used, &[inside, std::slice::from_ref(&ty)].concat(), &mut nested);
            if !nested.is_empty() {
                problems.push(Problem::new("nested-invalid", &name, vec![]));
            }
            return Member::Flow { name, flow };
        }
        None => problems.push(Problem::new("unknown-component", &name, vec![ty])),
    }
    Member::Parallel { name, branches: Vec::new() }
}

/// A step that integrates is a step of the command its config names, or of slick's own two.
fn resolve_integrate(
    catalog: &Catalog,
    u: &SemanticExtensionConfig,
    fields: Map<String, Value>,
    requires: Vec<String>,
    provides: Vec<String>,
    problems: &mut Vec<Problem>,
) -> StepMember {
    let name = u.name().to_owned();
    let with = serde_json::from_value::<Integrate>(Value::Object(fields)).unwrap_or_else(|why| {
        problems.push(Problem::new("bad-config", &name, vec![why.to_string()]));
        Integrate::default()
    });
    let with = with.with.unwrap_or_else(|| Any(Map::from_iter([("@type".to_owned(), Value::from(LAST))])));
    let (ty, fields) = with.typed();
    let command = catalog.commands.get(&ty).cloned();
    let integrator = match ty.as_str() {
        LAST => Integrator::Last,
        ALL => Integrator::All,
        _ => Integrator::Command,
    };
    if integrator == Integrator::Command && command.is_none() {
        problems.push(Problem::new("unknown-component", &name, vec![ty.clone()]));
    } else if integrator != Integrator::Command && !fields.is_empty() {
        problems.push(Problem::new("bad-config", &name, vec![format!("`{ty}` has no fields")]));
    }
    let (known, command) = (command.is_some(), command.unwrap_or_default());
    if integrator != Integrator::Command && requires.len() != 1 {
        problems.push(Problem::new(
            "bad-config",
            &name,
            vec![format!("`{ty}` brings together the frames of one name, and the step requires {}", requires.len())],
        ));
    } else if known && command.requires.is_empty() && requires.is_empty() {
        problems.push(Problem::new("bad-config", &name, vec!["an `Integrate` requires what it brings together".to_owned()]));
    }
    // The host is handed the step with the integrator's own config, and builds it as any other.
    let mut step = u.clone();
    if let Some(config) = &mut step.config {
        config.typed_config = Some(with);
    }
    StepMember {
        name,
        step,
        command_requires: bare_all(&command.requires),
        command_provides: bare_all(&command.provides),
        requires,
        provides,
        integrator: Some(integrator),
    }
}

// ---- the rules ----------------------------------------------------------------------------------

fn missing(wanted: &[String], have: &[String]) -> Vec<String> {
    wanted.iter().filter(|n| !have.contains(n)).cloned().collect()
}

pub(crate) fn provides_of(m: &Member) -> Vec<String> {
    match m {
        Member::Step(s) => s.all_provides(),
        Member::Flow { flow, .. } => flow.provides.clone(),
        Member::Parallel { branches, .. } => branches.iter().flatten().flat_map(provides_of).collect(),
        Member::Loop { body, .. } => body.iter().flat_map(provides_of).collect(),
    }
}

fn requires_of(m: &Member) -> Vec<String> {
    match m {
        Member::Step(s) => s.all_requires(),
        Member::Flow { flow, .. } => flow.requires.clone(),
        Member::Parallel { branches, .. } => branches.iter().flatten().flat_map(requires_of).collect(),
        Member::Loop { body, .. } => body.iter().flat_map(requires_of).collect(),
    }
}

fn not_fed(name: &str, requires: &[String], available: &[String], out: &mut Vec<Problem>) {
    let m = missing(requires, available);
    if !m.is_empty() {
        out.push(Problem::new("not-fed", name, m));
    }
}

fn wiring_list(available: &[String], body: &[Member], out: &mut Vec<Problem>) {
    let mut available = available.to_vec();
    for m in body {
        match m {
            Member::Step(s) => not_fed(&s.name, &s.all_requires(), &available, out),
            Member::Flow { name, flow } => {
                not_fed(name, &flow.requires, &available, out);
                if !wiring(flow).is_empty() {
                    out.push(Problem::new("nested-invalid", name, vec![]));
                }
            }
            Member::Parallel { branches, .. } => branches.iter().for_each(|b| wiring_list(&available, b, out)),
            Member::Loop { body, .. } => wiring_list(&available, body, out),
        }
        available.extend(provides_of(m));
    }
}

/// The flow rule: its body read from what it requires, and its manifest true to its steps.
fn wiring(f: &Flow) -> Vec<Problem> {
    let mut out = Vec::new();
    wiring_list(&f.requires, &f.body, &mut out);
    if f.provides.is_empty() {
        out.push(Problem::new("no-provides", "", vec![]));
    }
    let provided: Vec<String> = f.body.iter().flat_map(provides_of).collect();
    let required: Vec<String> = f.body.iter().flat_map(requires_of).collect();
    for (code, m) in [("unmet-provides", missing(&f.provides, &provided)), ("unused-requires", missing(&f.requires, &required))] {
        if !m.is_empty() {
            out.push(Problem::new(code, "", m));
        }
    }
    out
}

/// What the steps state: each provides something, and achieves only conditions of its flow's index.
fn stated(index: &[String], body: &[Member], out: &mut Vec<Problem>) {
    for m in body {
        match m {
            Member::Step(s) => {
                if s.command_provides.is_empty() && s.provides.is_empty() {
                    out.push(Problem::new("no-provides", &s.name, vec![]));
                }
                let outside = missing(&s.provides, index);
                if !outside.is_empty() {
                    out.push(Problem::new("not-a-condition", &s.name, outside));
                }
            }
            Member::Flow { name, flow } => {
                let mut inner = Vec::new();
                stated(&flow.index, &flow.body, &mut inner);
                if wiring(flow).is_empty() && !inner.is_empty() {
                    out.push(Problem::new("nested-invalid", name, vec![]));
                }
            }
            Member::Parallel { branches, .. } => branches.iter().for_each(|b| stated(index, b, out)),
            Member::Loop { body, .. } => stated(index, body, out),
        }
    }
}

/// The problems of a flow whose commands are found. `check` has refused a name used twice and a loop of no
/// rounds before this.
pub fn check_flow(f: &Flow) -> Vec<Problem> {
    let mut out = wiring(f);
    stated(&f.index, &f.body, &mut out);
    out
}
