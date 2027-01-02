//! The documents and messages. The types are generated from the protos in
//! `api/proto` (`src/gen`, written by `api/gen`) and read and written in protobuf's JSON form
//! (lowerCamelCase). A document is closed: an unknown field and a repeated field are refused
//! when it is read.
//!
//! This file holds what the generator does not write: the JSON objects the kernel carries
//! without reading, and what reads a name or a type URL out of a message.

use serde::{Deserialize, Serialize};
use serde_json::{Map, Value};

#[allow(clippy::all)]
#[rustfmt::skip]
mod gen {
    // The nesting is the protos' packages: the generated code names one message from another by it.
    pub mod xds {
        pub mod core { pub mod v3 { include!("gen/xds.core.v3.rs"); include!("gen/xds.core.v3.serde.rs"); } }
        pub mod r#type { pub mod v3 { include!("gen/xds.type.v3.rs"); include!("gen/xds.type.v3.serde.rs"); } }
    }
    pub mod slick { pub mod v1alpha1 { include!("gen/slick.v1alpha1.rs"); include!("gen/slick.v1alpha1.serde.rs"); } }
}

pub use gen::slick::v1alpha1::{
    construct, parallel, All, CheckResult, Command, Condition, Construct, Frame, Integrate, Last, Loop, Manifest, Metadata, Parallel,
    Problem, Refusal, RunResult, SemanticExtensionConfig, Spec,
};
pub use gen::slick::v1alpha1::{ending, Due, Ending, Entry, Results, Skipped, Work};
pub use gen::xds::core::v3::TypedExtensionConfig;
pub use gen::xds::r#type::v3::TypedStruct;

const JSON_ONLY: &str = "slick keeps a config or a value as the JSON object it was written as, and has no binary form of it";

/// A message the kernel carries as the JSON object it was written as. Writing its binary form
/// takes the message's descriptor, and the kernel holds no component's messages.
macro_rules! carried {
    ($(#[$doc:meta])* $name:ident) => {
        $(#[$doc])*
        #[derive(Debug, Clone, Default, PartialEq, Serialize, Deserialize)]
        #[serde(transparent)]
        pub struct $name(pub Map<String, Value>);

        impl prost::Message for $name {
            fn encode_raw(&self, _: &mut impl prost::bytes::BufMut) {
                unimplemented!("{JSON_ONLY}")
            }
            fn merge_field(&mut self, _: u32, _: prost::encoding::WireType, _: &mut impl prost::bytes::Buf, _: prost::encoding::DecodeContext) -> Result<(), prost::DecodeError> {
                Err(prost::DecodeError::new(JSON_ONLY))
            }
            fn encoded_len(&self) -> usize {
                unimplemented!("{JSON_ONLY}")
            }
            fn clear(&mut self) {
                self.0.clear()
            }
        }
    };
}

carried! {
    /// `google.protobuf.Any` in its JSON form: a step's config, or a frame's value. It names its
    /// own type under `@type`. slick reads that name from a config and nothing from a value.
    Any
}
carried! {
    /// `google.protobuf.Struct`: the value of a `TypedStruct`.
    Struct
}

const TYPED_STRUCT: &str = "xds.type.v3.TypedStruct";

impl Any {
    /// The type URL the object names, without its prefix, and its fields: written as its own
    /// message (`@type` beside its fields) or through xDS's `TypedStruct`.
    pub fn typed(&self) -> (String, Map<String, Value>) {
        let mut fields = self.0.clone();
        let at = fields.shift_remove("@type");
        let at = bare(at.as_ref().and_then(Value::as_str).unwrap_or("")).to_owned();
        if at != TYPED_STRUCT {
            return (at, fields);
        }
        let carried: TypedStruct = serde_json::from_value(Value::Object(fields)).unwrap_or_default();
        (bare(&carried.type_url).to_owned(), carried.value.unwrap_or_default().0)
    }

    /// A config or a value that has no proto, written through xDS's `TypedStruct`.
    pub fn typed_struct(type_url: &str, value: Map<String, Value>) -> Any {
        let carried = TypedStruct { type_url: type_url.to_owned(), value: Some(Struct(value)) };
        let mut object = Map::from_iter([("@type".to_owned(), Value::from(format!("type.googleapis.com/{TYPED_STRUCT}")))]);
        if let Ok(Value::Object(fields)) = serde_json::to_value(carried) {
            object.extend(fields);
        }
        Any(object)
    }
}

/// A name without a type URL's prefix. Two type URLs are the same when the text after the last
/// `/` is the same; a condition has no `/` and is returned whole.
pub fn bare(name: &str) -> &str {
    name.rsplit('/').next().unwrap_or(name)
}

pub(crate) fn bare_all(names: &[String]) -> Vec<String> {
    names.iter().map(|n| bare(n).to_owned()).collect()
}

impl Construct {
    /// The construct read flat: every frame that is part of it, in order.
    pub fn frames(&self) -> Vec<&Frame> {
        self.parts.iter().flat_map(|p| p.frames.iter().chain(p.construct.iter().flat_map(Construct::frames))).collect()
    }
}

impl Manifest {
    pub fn name(&self) -> &str {
        self.metadata.as_ref().map_or("", |m| &m.name)
    }
}

impl SemanticExtensionConfig {
    /// The step's name.
    pub fn name(&self) -> &str {
        self.config.as_ref().map_or("", |c| &c.name)
    }

    /// The type URL the step's config names, without its prefix, and the config's fields.
    pub fn config_type(&self) -> (String, Map<String, Value>) {
        self.config.as_ref().and_then(|c| c.typed_config.as_ref()).map(Any::typed).unwrap_or_default()
    }
}

impl Problem {
    pub(crate) fn new(code: &str, step: &str, names: Vec<String>) -> Problem {
        let list = names.join(", ");
        let message = match code {
            "not-fed" => format!("step `{step}` requires {list}, which the flow is not given and no earlier step provides: add a step that provides it before this one, or have the flow require it"),
            "not-a-condition" => format!("step `{step}` states it provides {list}, which is not in the flow's index of conditions: add it to `conditions`, or remove it if it is data the command writes"),
            "no-provides" if step.is_empty() => "the flow provides nothing: list in `provides` what it is meant to end with".to_owned(),
            "no-provides" => format!("neither step `{step}` nor its command provides anything: state a condition the step achieves"),
            "unmet-provides" => format!("the flow provides {list}, which none of its steps provides: add a step that provides it or take it out of `provides`"),
            "unused-requires" => format!("the flow requires {list}, which none of its steps requires: take it out of `requires`"),
            "nested-invalid" => format!("the flow that step `{step}` uses does not pass the check: check that flow on its own"),
            "bad-config" => format!("the config of step `{step}` is not one slick accepts: {list}"),
            "names-not-allowed" => format!("step `{step}` uses a flow or a combinator and states {list} itself: remove the step's own `requires` and `provides`"),
            "unknown-component" => format!("the config type {list} of step `{step}` is the `config` of no command, flow or combinator in the catalog"),
            "duplicate-name" => format!("the name `{step}` is used more than once: give each its own"),
            "flow-contains-itself" => format!("step `{step}` uses {list}, a flow that contains this one"),
            "requires-nothing" => format!("the flow `{step}` requires nothing, so nothing on the channel would ever start it"),
            "requires-twice" => format!("the flow `{step}` requires {list} more than once, and is given one entry for each name"),
            "order" => format!("the flow `{step}` requires a name before {list}, which it comes from: put the thing its work is about first, and each name after what it is made from"),
            "bad-manifest" => format!("the document is not one slick reads: {list}"),
            "ambiguous-config" => format!("the config type {list} already picks another command, flow or combinator in the catalog"),
            _ => list.clone(),
        };
        // For these two the list is the reason, in words, and not names a reader can match on.
        let names = if matches!(code, "bad-manifest" | "bad-config") { Vec::new() } else { names };
        Problem { code: code.to_owned(), step: step.to_owned(), names, message, flow: String::new() }
    }
}
