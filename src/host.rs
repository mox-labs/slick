//! What a Rust host needs around the kernel: a component, the registry it is built from, and
//! the loop that runs a flow.

use serde_json::Value;

use crate::{Catalog, Channel, Checked, Construct, Due, Frame, Manifest, Run, RunResult, SemanticExtensionConfig, TypedExtensionRegistry};

/// What a component, or its builder, answers when it cannot do what was asked.
pub type Failure = Box<dyn std::error::Error + Send + Sync>;

/// What a host runs for a step, built from the step's config: it is handed the frames the step
/// requires, and their construct if the step integrates, and returns the data frames its command
/// wrote. One that integrates and hands back only frames it was handed has chosen them, and nothing
/// is made anew. PROPOSED, not settled: slick's API does not define what a component is in a language.
pub type Component = Box<dyn FnMut(&[Frame], Option<&Construct>) -> Result<Vec<Frame>, Failure>>;

/// The components a host has: what each one is, in its manifest's words, and what builds it.
/// It is Envoy's registry with a different lookup. A [`TypedExtensionRegistry`] is asked by a
/// config's type URL, when a step is built. This one is asked by description, by whoever
/// composes a flow, and composes the typed one: a config written for a component that was found
/// is built through `typed`.
pub struct SemanticExtensionRegistry {
    pub catalog: Catalog,
    pub typed: TypedExtensionRegistry<Component, Failure>,
}

impl SemanticExtensionRegistry {
    /// The components that do what `description` asks for: see [`Catalog::find`].
    pub fn find(&self, description: &str) -> Vec<&Manifest> {
        self.catalog.find(description)
    }
}

/// The component of every step, built from its config.
type Built = Vec<(SemanticExtensionConfig, Component)>;

fn build(steps: Vec<&SemanticExtensionConfig>, typed: &TypedExtensionRegistry<Component, Failure>) -> Result<Built, Failure> {
    let one = |step: &SemanticExtensionConfig| {
        let (type_url, fields) = step.config_type();
        Ok((step.clone(), typed.create(&type_url, &Value::Object(fields)).map_err(|e| e.to_string())?))
    };
    steps.into_iter().map(one).collect()
}

fn attempt(built: &mut Built, due: &Due) -> Result<Vec<Frame>, Failure> {
    let component = &mut built.iter_mut().find(|(step, _)| Some(step) == due.step.as_ref()).expect("built before the run").1;
    component(&due.frames, due.construct.as_ref())
}

/// The places of the frames a step that integrates handed back, when all it answered with are frames it was
/// handed. Of two that say the same, the older.
fn chosen(due: &Due, wrote: &[Frame]) -> Option<Vec<usize>> {
    if due.construct.is_none() || wrote.is_empty() {
        return None;
    }
    let mut left: Vec<usize> = (0..due.frames.len()).collect();
    wrote.iter().map(|f| left.iter().position(|&p| due.frames[p] == *f).map(|at| left.remove(at))).collect()
}

/// Runs a checked flow to its result. Every step's component is built from its config before
/// anything runs, so a config type nothing is registered for, or a config its builder refuses,
/// fails here. A step whose component fails, or answers with what the step cannot take, is retried
/// up to `retries` times and then skipped as `failed`, with the error's text, and `failed` is told each time.
pub fn drive(
    flow: &Checked,
    typed: &TypedExtensionRegistry<Component, Failure>,
    given: Vec<Frame>,
    retries: u32,
    mut failed: impl FnMut(&Due, &Failure),
) -> Result<RunResult, Failure> {
    let mut built = build(flow.steps(), typed)?;
    let mut run = Run::start(flow, given)?;
    loop {
        let all: Vec<Due> = std::iter::from_fn(|| run.next()).collect();
        if all.is_empty() {
            return Ok(run.result());
        }
        for due in all {
            if let Err(why) = attempt(&mut built, &due).and_then(|wrote| match chosen(&due, &wrote) {
                Some(places) => Ok(run.choose(&due.id, due.attempt, &places)?),
                None => Ok(run.complete(&due.id, due.attempt, wrote)?),
            }) {
                failed(&due, &why);
                if due.attempt <= retries {
                    run.retry(&due.id, due.attempt)?
                } else {
                    run.skip(&due.id, due.attempt, "failed", &why.to_string())?
                }
            }
        }
    }
}

/// Does the work that is waiting on a channel, one run after another, until none is waiting, and says
/// how many runs that took. Flows that feed each other may never stop, so it ends after `most` runs. A
/// step whose component fails is retried and then skipped, as in [`drive`].
pub fn drive_channel(
    channel: &mut Channel,
    typed: &TypedExtensionRegistry<Component, Failure>,
    most: usize,
    retries: u32,
    mut failed: impl FnMut(&str, &Due, &Failure),
) -> Result<usize, Failure> {
    let mut built = build(channel.steps(), typed)?;
    for runs in 0..most {
        let Some(work) = channel.waiting().first().cloned() else { return Ok(runs) };
        channel.start(&work)?;
        while let Some(due) = channel.next(&work)? {
            if let Err(why) = attempt(&mut built, &due).and_then(|wrote| match chosen(&due, &wrote) {
                Some(places) => Ok(channel.choose(&work, &due.id, due.attempt, &places)?),
                None => Ok(channel.complete(&work, &due.id, due.attempt, wrote)?),
            }) {
                failed(&work.flow, &due, &why);
                if due.attempt <= retries {
                    channel.retry(&work, &due.id, due.attempt)?
                } else {
                    channel.skip(&work, &due.id, due.attempt, "failed", &why.to_string())?
                }
            }
        }
    }
    Ok(most)
}
