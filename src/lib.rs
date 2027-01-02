//! slickit: the Semantic, LLM-Interpretable Component Kit, as RFC-0003 and RFC-0004 specify it.
//!
//! A component declares what it requires and provides. A flow composes components, and slick
//! checks the flow before anything runs and says which step of a run is due. A host builds the
//! components and runs them: slick runs nothing.
//!
//! | Part | What |
//! |---|---|
//! | [`read`] | one JSON document, read strictly |
//! | [`Manifest`], [`SemanticExtensionConfig`], [`Frame`], [`Due`], [`RunResult`] | the written documents and the messages, generated from the protos |
//! | [`Catalog`], [`check`] | the manifests a flow is checked against, and the check |
//! | [`Run`] | the component protocol: `start`, `next`, `complete`, `choose`, `retry`, `skip`, `result` |
//! | [`Channel`] | flows live on a channel (RFC-0004): what belongs together, and the run for each piece of work |
//! | [`TypedExtensionRegistry`] | a config's type URL to what builds an extension from a typed extension config |
//! | [`SemanticExtensionRegistry`], [`Component`], [`drive`], [`drive_channel`] | the Rust host's part: a lookup of components by description, composed with the typed registry, and the loops that run a flow and a channel |
#![forbid(unsafe_code)]

mod channel;
mod check;
mod host;
mod model;
mod registry;
mod run;

pub use channel::Channel;
pub use check::{check, check_flow, Catalog, Checked, Flow, Integrator, Member, StepMember};
pub use host::{drive, drive_channel, Component, Failure, SemanticExtensionRegistry};
pub use model::{
    bare, construct, parallel, All, Any, CheckResult, Command, Condition, Construct, Frame, Integrate, Last, Loop, Manifest, Metadata,
    Parallel, Problem, Refusal, RunResult, SemanticExtensionConfig, Spec, Struct, TypedExtensionConfig, TypedStruct,
};
pub use model::{ending, Due, Ending, Entry, Results, Skipped, Work};
pub use registry::{RegistryError, TypedExtensionRegistry, TypedExtensionRegistryBuilder};
pub use run::Run;

/// Reads one manifest, written in JSON. A document is closed: an unknown field and a repeated
/// field are refused.
pub fn read(text: &str) -> Result<Manifest, Problem> {
    serde_json::from_str(text).map_err(|why| Problem::new("bad-manifest", "", vec![why.to_string()]))
}
