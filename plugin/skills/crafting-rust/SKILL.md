---
name: crafting-rust
description: >-
  This skill should be used when the user asks to "implement this in Rust", "write a
  Rust crate", "define this port as a trait", "add a PyO3 binding", "add a wasm-bindgen
  binding", "keep the binding thin" or "review this Rust API", asks "what should this
  crate expose", "should this be non_exhaustive", "is this a breaking change for the
  crate", "dyn or generic", "thiserror or anyhow", "how do I pin pyo3 or wasm-bindgen",
  "should I use deny_unknown_fields" or "does this need Send + Sync", or is implementing
  or reviewing a Rust library crate or its PyO3/maturin or wasm-bindgen/wasm-pack
  bindings, slick's crate and crusts included, since fluent Rust gets a public surface
  and its binding seams wrong without the compiler noticing. Provides the Rust shape of
  a settled design: ports as traits, adapters, public surface and semver, error types,
  serde configuration, marker contracts, thin bindings, pins and the release gate. Not
  for language-neutral design (aces) or a binding's Python or TypeScript side.
version: 0.1.0
---

# Crafting Rust components

## What is at stake in a Rust component

A Rust crate others depend on is judged twice. The compiler judges it first, and fluent Rust
passes easily. Its users judge it afterwards, over years: whether the surface they built on
holds still, whether its errors can be matched, whether its Python and TypeScript bindings
behave as the Rust does. The second judgment is where fluent Rust fails with nothing noticing.
A published `pub` item is a promise withdrawn only by a major version; a trait bound says which
methods exist and nothing about what they mean. We read three seams closely, from PyO3 to
maturin, from wasm-bindgen to its command line, and from wit-bindgen to its language backends,
and each showed the same thing: inside one compilation unit a machine keeps a guarantee, and where
a value crosses, the machine is replaced by a doc comment or a README that no test holds to account.

This skill gives a settled design its Rust shape. It rests on a reading of published crates at
fixed versions, and on two real crates as worked cases: matra, a text tool of ours whose
boundaries are checked mechanically, and slickit, this project's crate with its two thin
bindings. The care is worth it because of what it saves. A crate whose surface can be trusted is
used from its signatures, by a person or by Claude in a later session, without anyone reading its
inside, and that attention is free for what only they can judge. The collaborator brings what
neither holds: who the callers are, which changes are coming, which costs they will accept. Where
Claude sees a better shape it says what and why; where the collaborator chooses otherwise, Claude
builds their choice well.

## Starting from the design, not the code

The boundary comes from the recorded design aces hands over, `component.plan.json` at the component's
root: its things, ports, parts and what each hides. The existing code is what may be wrong, and a boundary
inferred from it inherits its faults and then defends them. When no design is recorded, Claude
declares the boundary it infers as inferred, so the collaborator can correct the assumption
before anything rests on it. In a review that absence is the first finding, since every later
finding is measured against the boundary.

## Ports as traits

A port becomes a trait in domain types only. Its module imports the domain and `std`, names no
other port, and declares its adapters as submodules it never imports from. Whatever a contract
imports becomes a requirement on every implementor, so a port naming one backend's types can be
implemented only by someone carrying that backend, and a port naming another port has taken
over ordering that belongs to the composition root.

The trait's shape is a decision. A generic method on `Self` cannot go through a vtable. serde's
own traits have such methods, which is why typetag must build a layer of erasure before a
registry can store one. So a port meant for `dyn` dispatch has none, or it ends in a poor
re-invention of that layer or a closed enum that loses the open set. The receiver is a trade too:
`&self` allows shared use through `Arc` and across a binding, and `&mut self` gives that up for
exclusivity. Whether the trait requires `Send` or `Sync` is part of its contract, with the reason
written on it. For an async port this skill has no worked design, so that one is settled from the
documentation of the pinned crates, and said to be.

What the bounds cannot express goes in the trait's doc comment, with what happens on violation.
matra's parser port is worth reading whole: it states the invariants every returned sentence
satisfies, that nothing validates them on the way in, that a cycle makes the depth function
return `usize::MAX` rather than loop, and that failure is an `Err`, never a panic. An
implementor who reads that knows what they owe; one who reads a bare signature guesses, and
guesses diverge.

## Adapters, and where dangerous dependencies live

Each adapter sits behind its port, one file per backend. A heavy or unsafe dependency is named
in exactly one file, and no `pub` item there names its types, because one re-export lets
another file hold the backing value while the single-importer check stays green. That file is
where the panic boundary goes: matra's parser adapter wraps the native call in `catch_unwind`
and maps the payload to a domain error. The adapter also translates external errors into domain
variants, so no caller learns the backend's vocabulary. Catching a panic is not a repair,
though: when we ran it on indexmap 2.14.2, a panic caught inside `IndexMap::retain` left a map that
was memory-safe and almost unusable.

## The public surface

Callers rely on whatever they can reach, so every `pub` item needs an answer to who outside the
crate needs it, and one without an answer is `pub(crate)`. Public types that may grow carry
`#[non_exhaustive]`, so a new variant or field is an addition rather than a break, and inside
the crate every match on them is exhaustive. A wildcard arm over an open variant set hides which
cases are unhandled and moves the failure from the crate's build into someone else's run, as it
does in three of wit-bindgen's seven backends. A trait other crates implement grows only by
methods with defaults, since a new required method breaks every implementor at once.

A trait that exists for the crate's own dispatch can be sealed, as thiserror seals its derive's
helpers; a port stays open, since outsiders implement it. Features stay additive, with
`default` chosen deliberately. Generated output is a contract only when the crate says so and
tests it: in schemars 1.2.2 the names of definitions depend on the order types are visited, and its
documentation does not say so. prost has two producers of a type URL that emit different strings,
so unpacking has to parse both, and changing their return type from `String`, which an open issue
proposes, would be a breaking release. Identifiers are cheapest to normalise
in a parser before the signature ships, which is why slickit's `TypeUrl` is a validating newtype.

## Errors

A caller in a library's position may want to match on what went wrong, and an application's top
level only wants to report it. So a producer returns a typed enum, and the application erases it at
the top; thiserror and anyhow are built as that pair. A crate's error type is therefore a
`#[non_exhaustive]` enum whose variants carry data rather than sentences. matra's also has a
`kind()` method returning a stable key per variant, so every binding names a failure the same way;
we recommend it from that one case.

A `Result<_, String>` in library code discards the variant a caller would have matched, leaving
only something to print. An `unwrap` is a crash in the caller's process, and through a Python
binding an uncaught panic ends the interpreter. So both stay out of library code, with the
application tier and tests exempt. An `expect` is defensible only when its message states why
it cannot fire; slickit keeps two such sites, which matra's rule would flag, though
restructuring so the type says the value cannot be absent is better. Safe Rust still aborts:
pythonize 0.28 has no depth limit when it reads Python objects, and an open issue reports a
deeply nested dict crashing the process on x86 and not on ARM. A variant wrapping a cause
implements `source()`, or the chain is lost; slickit's registry error still lacks it.

## Configuration on the wire

Every wire struct takes one of three postures toward a field it does not know: reject, skip or
preserve. The choice is deliberate because a plain derive with neither attribute drops the
field silently, and because `deny_unknown_fields` and `#[serde(flatten)]` cannot coexist on one
struct. slickit closed its world with `deny_unknown_fields` on every wire struct, after a
`schema_version` peek, so an artifact from a newer revision is reported as newer rather than
malformed. For configuration `aces` asks for the closed posture; for other contracts nothing we read
settles the choice, so it is made with the collaborator.

`#[serde(default)]` is how two crates with no dependency edge tolerate each other's drift, and
the same attribute makes that drift invisible, so each optional field has a stated default and a
test that reads an older document. The component is built from configuration in one place, the
composition root, and is immutable afterwards: slickit's registry consumes its builder in
`build(self)` and is `Send + Sync` with no lock.

## Markers are part of the contract

A marker trait is a claim the compiler checks only in part. `#[derive(Eq)]` over a hand-written
`PartialEq` asserts an equivalence nothing checks. In the six codebases where we looked at types that decline
derived equality, the contract had only moved to another party, sometimes to nobody. So a
hand-written `PartialEq`, `Hash` or `Ord` needs a test of the laws it still claims.

Thread markers at bindings are easy to get backwards, and an earlier note of ours did. The
`#[pyclass]` macro asserts `Send + Sync` at compile time; `unsendable` opts out and buys a
runtime panic on cross-thread access instead. `JsValue` is structurally not `Send`, restored
only without the atomics target feature, and every future holding one inherits that. The two
crates show both legitimate choices: matra's engine class is `unsendable` because its parser
holds C state, and slickit's classes are `frozen` over `Send + Sync` types. The type decides,
and the reason goes on the class.

## Bindings that stay bindings

A PyO3 or wasm-bindgen crate is a binding, never a second implementation. If it parses,
validates or applies a rule the core does not, the languages disagree, and the disagreement
surfaces in a user's program rather than a test. So every entry point calls a core function,
and `from_json` hands its text to the core's conforming entry point. Each conversion states
what crosses as JSON and what as native objects. slickit's envelope crosses into Python as a
JSON string validated on construction, which keeps it clear of pythonize's blind spots, such as
128-bit integers that deserialise but do not serialise. Against it stands that wasm-bindgen
deprecated its own JSON-string bridge and that Python bindings are steered to pythonize, so the
maintainer decides per type.

On the wasm side, zero-copy holds only on borrowed paths, and even the borrowed-slice path
allocates one JS object per call. slickit's binding once let maps cross as ES `Map` while its
docstring promised plain objects; by our reading no Rust-side round trip could detect it, since
the deserializer accepts both. PyO3's names move between versions: `with_gil`, which two model
families gave when asked from memory, was gone by 0.28, and slickit's 0.25 names differ again, so the
changelog of the pinned version is the authority, not memory.

A value can also lose its meaning on the way with no error at all: `null` and `undefined` arrive in Rust as
one thing, and a once-cell that is right in Rust can deadlock under Python's lock. `references/bindings.md`
has these, and the types that cross are generated from the component's `.proto`, as `aces` says under its ports.

## Pins and the release gate

A pin follows the mechanism of the coupling. wasm-bindgen's library and its command line must agree
on a schema version exactly, so slickit pins `wasm-bindgen = "=0.2.114"`. Where a proc-macro emits
against stable public API, a caret at major.minor suffices, because skew becomes a compile error, as
with slickit's `pyo3 = "0.25"`. Even an exact pin does not pin the tool: wasm-pack checks the
command line against the lockfile, never the lockfile against the manifest.

The release gate builds, tests and smokes every artifact it publishes, from the workspace.
slickit learned this the hard way: a `default-members` entry kept the test gate from
compiling the bindings, and a wheel shipped that could not be imported. Its gate now runs
`cargo test --workspace --all-features`, clippy with warnings denied, and a wheel smoke that
pins the digest across languages.

## Tests as evidence

A test is evidence for a requirement when its failure would mean the requirement is false, and
only once it has been watched failing. In our own research tooling three checks turned out to be
unable to fail. They were found by breaking what they guarded or reading what they output, never by
reading their code. An independent oracle beats a self-authored test where one exists: slickit checks
its graph code against a graph crate used only in tests, and attaches a coverage level to every
verdict so a pass never stands bare. A cost or safety property is stated only with something that was
run and a control beside it, and as a verdict; anything else is a reading of source, and is called
that. A number the collaborator measured is theirs.

## Checking the layout mechanically

Rust has no directional import control between modules of one crate, so a layout holds only if
something checks it. Where there is a plan, `component-gate.py` in `${CLAUDE_PLUGIN_ROOT}/skills/aces/scripts/`
derives the import rules from it. Where there is none, `layer-check.py` there reads the code against a layer map (JSON with
`"language": "rust"`; the docstring gives format and exit codes). Lint rules for string errors
and `unwrap` follow matra's regex rules with fixtures; then the workspace tests, clippy with
warnings denied, and a no-default-features build on every target the crate claims. A check that
did not run is reported as not run, since a collaborator reading "pass" builds on it. Review
then reads for what no checker sees: a port shaped around one adapter, raw text where parsed
structure is meant.

## Saying how sure it is

The pages here say where each statement comes from. A fact about a named crate holds for the version
named, and nearly all of them were read in the source and not run; where something was run, the page
says so and under what limits. What matra or slickit does is one real crate's choice and no rule.
Passing those differences on lets the collaborator weigh what they are told. Where these pages are
silent, Claude says so and answers from the pinned crate's docs or source, naming which, because
general knowledge presented as if it had been checked is the most convincing false foundation. For
the same reason a README is not cited as a mechanism, and crates are never invented as evidence.

## Where to go deeper

The references and examples live under `${CLAUDE_PLUGIN_ROOT}/skills/crafting-rust/`. They are
worth opening when a choice is close, when the collaborator doubts a claim and the crate behind it
should settle it, when a review must cover every question in order, or when the compiler is silent
about something that still matters.

| When | Open |
|---|---|
| implementing a settled design or reviewing a crate: the questions in order, and which page answers a single one | `references/review.md` |
| a port becomes a trait: `dyn` or generic, which receiver | `references/ports-and-adapters.md` |
| arranging modules and crates so nothing outer is reachable from inside, and checking that by machine | `references/layout-and-boundaries.md` |
| deciding what is `pub`, and whether a change needs a major version | `references/public-surface.md` |
| shaping the error type, and what crosses a binding as an error | `references/errors.md` |
| a serde struct that crosses the wire, its unknown fields and defaults; the one place that names adapters | `references/config-and-composition.md` |
| `Send`, `Sync`, `Eq` or `Hash` may be part of the contract | `references/markers.md` |
| a PyO3 or wasm-bindgen seam, and what it costs | `references/bindings.md` |
| a pin, a feature, or what a release gate must run | `references/pins-and-publication.md` |
| whether a test proves the requirement, or a cost claim may be made | `references/testing-and-measurement.md` |
| what this rests on, how far to trust it, what it does not cover | `references/sources.md` |

The examples are taken from real crates, and they help when the collaborator wants to see the
shape rather than read about it: `examples/matra-nlp-port.md` for a port whose contract is
written on the trait, `examples/slickit-pyo3-manifest.md` for a thin frozen PyO3 class, and
`examples/slickit-pins.md` for exact and caret pins side by side, and why one `abi3` wheel serves
every Python version the package claims.

## Hand-offs

When what the component is for is inferred rather than established, establishing it comes
first (with an intent-hardening skill where one is installed), since an implementation of a misread intent is precise about the wrong thing. The design
comes from `aces` with its plan, its recorded judgments and its contract. This
skill implements them and hands any boundary question back, because settling a boundary while
writing its Rust is how the code ends up deciding the design.

## Limits

Most of what is here was read in source and never built or run, the reading of the three seams
included, so what it predicts is a prediction. The one study that measured anything ran on one
machine with one key type. The worked cases are two crates, both ours, and the review order is our
own practice, untested against outcomes: the test would be to build one component with and without
this skill and compare what breaks first.
