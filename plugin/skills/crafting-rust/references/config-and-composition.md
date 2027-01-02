# Configuration with serde, and the composition root that builds from it

Open this when a struct is about to cross the wire, when a field may be unknown or missing, or when deciding where the
adapters are named. The shape itself comes from the component's `.proto`, as `aces` has it (`references/types.md`
there). This page is about what the Rust side does with it. slickit's wire structs, used as examples, are written by
hand with serde.

## Three postures toward a field the struct does not know

A plain `#[derive(Deserialize)]` accepts an unknown field and drops it. If the value is then written back, the field
is gone from the file. slickit did this once, reading eight fields and writing five. So the posture is chosen.

**Reject.** `#[serde(deny_unknown_fields)]` on every wire struct. A misspelling is heard, and a newer document cannot
be read by an older reader. slickit looks at `schema_version` before anything else, so that a newer document is
reported as newer and not as malformed. This is what `aces` asks of configuration.

**Skip.** The field is ignored on purpose, because writers may be ahead of readers. Code generated from a proto has
its own switch for this: pbjson-build has `ignore_unknown_fields`, where a plain serde derive ignores them without being asked. Expect a
skipped value to be lost on the next write unless a round-trip test shows otherwise.

**Preserve.** A `#[serde(flatten)]` field holding a `serde_json::Value` or a map keeps what it does not know.
kube-core 4.2.0 does this in one type, `DynamicObject`, whose shape cannot be known when the crate is compiled, and
its other object types do not keep unknown fields. What is kept lasts only as long as that value: parsed into a stricter type, the
unknown keys are dropped. Catching fields does not always mean keeping them, either. In cargo-util-schemas two of the
four flattened fields are skipped on writing and serve only to report what was unused.

Reject and preserve cannot be had on one struct, because `deny_unknown_fields` and `flatten` are incompatible in
serde. typify 0.7.0, which generates Rust from JSON Schema, runs into this and gives up rejection, with a comment that
it does not seem quite right.

Outside configuration, nothing we read says which posture a contract should take. One distinction may help. In cargo's
schemas, files a machine writes (the lockfile, the registry index) carry a version number for the whole document and
add optional fields, and the manifest people write by hand treats unknown keys field by field.

## Defaults and drift

`#[serde(default)]` lets an older document be read after a field is added. It also hides that two sides have drifted.
PyO3 0.28 passes type information to a separate reader as JSON, with a default on every optional field, so a field
the other side did not send becomes a default and not an error. The two sides have in fact come to disagree on part of the format,
and no compiler looks at it. So each optional field has a stated default, and a test reads an older document.

Some questions on hand-written domain types we cannot answer from what we read: how to choose an enum's
representation, and whether a type that defends its invariants in its constructor should derive `Deserialize` at all.
The second needs care, since a derive is another way in that skips the constructor. slickit closes that door by
enforcing the same rules in its own `Deserialize`.

The wire can need rules beyond fields. slickit refuses duplicate keys and numbers outside the range JavaScript
holds exactly on every way in, and its byte entry point also refuses input over a size limit before parsing it. The first two had been missed on one path
until a security review found it.

When settings come in profiles, each profile needs its own defaults. wasm-pack has four build profiles and merges the
user's partial settings into the defaults of that profile, at the price of four parallel impl blocks. One shared
`Default` would have erased the difference.

## The composition root

One file names concrete adapters. matra's engine holds a `Box<dyn NlpProvider>` and a table of decomposers;
`Engine::from_config` builds both, and nothing else does. The command line reaches only the public surface, and a
check holds it to that.

matra's `Config` resolves locations and defaults and never behaviour; everything in it could have been passed as an
argument. Each key is looked up in the arguments, then the environment, then the file, then the compiled defaults, and
the result records where it came from, so a caller can print it. An unknown algorithm name is refused when the
configuration is resolved and not at the first call. When a model has to be downloaded, the library hands the facts
(what, how large, where to, under what licence) to a closure the caller supplied, since a library does not write to
anyone's terminal.

Setup may change things and running may not. slickit's `build(self)` consumes the builder, so the registry needs no
lock and is `Send + Sync`.

Validating at construction allows the hot path to trust its input. It holds only for values that came that way, and a
bare constructor that skips `validate()` carries no guarantee. Our preference, strongest first, is an enum that cannot
hold the bad state, a method that consumes `self` to move to the checked type, and a check at one chokepoint. matra's
parser port does not validate what a provider returns, and says so on the trait.

Configuration crosses a binding as JSON or a plain object, and the binding hands the text to the core's own entry
point.

## Before moving on

- Does one file name the adapters, and does the application tier reach only the public surface?
- Is each wire struct's posture toward unknown fields chosen, with a test that gives it an extra key, and a round trip
  with one?
- Does every optional field have a stated default, and does a test read an older document?
- Can the loader say where each value came from?
