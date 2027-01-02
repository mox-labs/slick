# Implementing or reviewing, step by step

Open this to build a new Rust component or to review one. It has the questions in order, then a table from a single
question to the page that answers it, and a short list of what fluent Rust gets wrong. The order is our own practice
and has not been tested against outcomes. Where a step and its page differ, the page is right.

For a single question, go to the table. For a new component, take the steps in order, since each settles what the next
builds on. For a review, ask each step of the code. If the code has no recorded design, that is the first finding, and
the review goes on against the boundary the crate seems to declare, marked as inferred.

A finding records the step, the file and line, what fails, and the page that says why, with how sure that page is.

## The steps, as questions

**1. Is the boundary fixed before the Rust?** Are the ports, adapters, domain, composition root and import rules taken
from the plan (`component.plan.json`), or a layer map where there is none, that `aces` handed over, and not inferred
from the code that exists? If none is recorded, is the inferred boundary declared as inferred before anything is built
on it?

**2. Is each port a trait in domain types only?** (`ports-and-adapters.md`, `markers.md`,
`examples/matra-nlp-port.md`)
- Does the port's module import only the domain and `std`, name no other port, and declare its adapters as submodules
  it does not import from?
- Is object safety decided on purpose: no generic method on `Self` where `dyn` dispatch is wanted?
- Is the receiver decided on purpose: `&self` for shared use through `Arc` and FFI, `&mut self` only where exclusivity
  is the point?
- Are the `Send`/`Sync` bounds decided, with the reason written on the trait?
- Is every obligation the bounds do not express written on the trait, with what happens on violation?

**3. Does each adapter sit behind its port, one file per backend?** (`ports-and-adapters.md`)
- Is a heavy or unsafe dependency confined to one importing file, with no `pub` item there naming its types?
- Is the panic boundary in the adapter that wraps native code?
- Does the adapter translate external errors into domain variants?

**4. Is the public surface deliberate?** (`public-surface.md`, `pins-and-publication.md`)
- Does every `pub` item name who outside the crate needs it?
- Is every public enum and struct that may grow `#[non_exhaustive]`, and is every match on them inside the crate
  exhaustive?
- Is a trait that exists for the crate's own dispatch sealed, and a port left open?
- Are features strictly additive, with `default` chosen on purpose?
- Is generated output treated as a contract only with a snapshot test and a stated policy?

**5. Are the errors and the configuration typed?** (`errors.md`, `config-and-composition.md`)
- Is there a `#[non_exhaustive]` error enum with data-carrying variants? A stable string key per variant is our
  recommendation from one crate, matra, and its absence is no fault.
- Is library code free of `Result<_, String>` and `unwrap`, with any `expect` carrying the proof in its message, and
  the application tier and tests exempt?
- Are the types that cross the boundary generated from the component's `.proto`?
- Does every wire struct choose reject, skip or preserve for unknown fields on purpose, with a version peek before a
  closed entry point?
- Does every optional field have a default and a test?
- Is the component built from configuration in one place, and is the built value immutable afterwards?

**6. Is every binding still a binding?** (`bindings.md`, `pins-and-publication.md`,
`examples/slickit-pyo3-manifest.md`, `examples/slickit-pins.md`)
- Is there no parsing, validation or rule in the PyO3 or wasm-bindgen crate that the core does not perform? Does every
  entry point call a core function, and does `from_json` hand text to the core's conforming entry point?
- Does each class state how threads are handled (`frozen` over `Send + Sync`, or `unsendable` with the reason), and
  each conversion what crosses as JSON and what as native objects?
- Is each pin chosen by mechanism: exact where a binary format is read, caret at major.minor where a macro emits
  against a public API?
- Does the release gate build, test and smoke every artifact it publishes, from the workspace?

**7. Do the tests prove requirements, not implementation?** (`testing-and-measurement.md`)
- Does each test fail exactly when its requirement is false, and has at least one been watched failing?
- Is an independent oracle used where one exists?
- Is every cost or safety property backed by something that was run, with a control, and otherwise stated as a
  reading?

**8. Has it been checked mechanically, then by review?** (`layout-and-boundaries.md`)
- Has `component-gate.py` run against the plan or, without one, `layer-check.py` against the layer map from `aces`?
  Both are in the `aces` skill's `scripts/`. The map is JSON with `"language": "rust"`, and the script's docstring
  gives the format and exit codes.
- Does the project have its own lint rules for string errors and `unwrap`, with fixtures?
- Have `cargo test --workspace --all-features`, clippy with warnings denied, and a no-default-features build on every
  target the crate claims all run?
- Has a reader then looked for what a checker cannot see?

## Quick reference

| The question | Read first | Then |
|---|---|---|
| How to write this port as a trait; `dyn` or generic; which receiver | `ports-and-adapters.md` | `markers.md` |
| Where an adapter goes; it wraps a C library or a heavy crate | `ports-and-adapters.md` | `layout-and-boundaries.md` |
| How to keep dependencies pointing inward, and check it | `layout-and-boundaries.md` | `testing-and-measurement.md` |
| A crate split; a small trait crate; workspace members and the test gate | `layout-and-boundaries.md` | `pins-and-publication.md` |
| What to expose; `non_exhaustive`; sealed traits; a semver hazard | `public-surface.md` | `pins-and-publication.md` |
| The error type; a string error or an `unwrap` in library code | `errors.md` | `public-surface.md` |
| A serde config struct; unknown fields; defaults; the composition root | `config-and-composition.md` | `errors.md` |
| Whether `Send`, `Sync`, `Eq` or `Hash` is part of the contract | `markers.md` | `bindings.md` |
| A PyO3 or wasm-bindgen binding; what the seam costs | `bindings.md` | `pins-and-publication.md` |
| Which pin; which features; what the release gate must run | `pins-and-publication.md` | |
| How to test it; whether a cost or safety property may be claimed | `testing-and-measurement.md` | |
| What this rests on, and what it does not cover | `sources.md` | |

## What fluent Rust gets wrong, in one line each

- A trait with a generic method on `Self` cannot be a `dyn` port; a layer of erasure is the price of pretending
  otherwise. (`ports-and-adapters.md`)
- `#[derive(Eq)]` over a hand-written `PartialEq` asserts a law the compiler never checks. (`markers.md`)
- The `#[pyclass]` macro asserts `Send + Sync` at compile time; `unsendable` opts out and buys a runtime panic.
  (`markers.md`)
- `JsValue` is structurally not `Send`, restored only without the atomics target feature, and every future holding one
  inherits that. (`markers.md`)
- Zero-copy across the wasm boundary holds for borrowed paths only, and a borrowed slice still allocates one JS object
  per call. (`bindings.md`)
- An exact pin on wasm-bindgen does not pin the tool: wasm-pack checks the command line against the lockfile, never
  the lockfile against the manifest. (`pins-and-publication.md`)
- A wildcard arm over an open variant set hides which cases are unhandled and moves the failure into someone else's
  run. (`public-surface.md`)
- `deny_unknown_fields` and `#[serde(flatten)]` cannot coexist on one struct. (`config-and-composition.md`)
- The PyO3 names a model recalls may be gone: by 0.28 `with_gil` was. Read the pinned version's changelog.
  (`bindings.md`)
- A `catch_unwind` around `IndexMap::retain` hands back a map that is memory-safe and unusable; we ran one case, on
  2.14.2. (`markers.md`)
- Safe Rust still aborts: a recursive deserializer with no depth cap is reported to crash on x86 and not on ARM.
  (`errors.md`)
- Generated output is a wire contract only when the crate says so and tests it. (`public-surface.md`)
