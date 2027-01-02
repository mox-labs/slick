# What this skill rests on

Open this when asked where a statement comes from or how far to trust it.

## Three kinds of support

**Published crates, read at one version.** Most facts about a named crate come from its source, changelog and issues
at the version below. They were read and not run, so what they say will happen is a prediction from source. A later
version may differ: look at the version in your lockfile before relying on one. Much of this is public knowledge that
a model may already hold. The value is in the details, where answers from memory were often wrong.

**Two measurements.** We ran indexmap's `retain` through a caught panic, and we timed copies between hash maps on one
Apple machine, with one key type and one compiler.

**Two crates of ours.** matra (`github.com/mox-labs/matra`, read shortly before 0.3.0) is a text library with ports,
adapters and boundary checks. slickit (`github.com/mox-labs/slick`, read shortly before its 0.3.0; 0.2.0 was the last
release then) is this project's crate, with a Python and a wasm binding. What they do is one team's choice and may
have changed since. x.uma (`github.com/mox-nexus/x.uma`), our matcher library, supplies a few single observations.

The order of the review, the checklists and the advice drawn from a single case are our own practice, and nobody has
compared them with another way of working.

## The crates and versions

| For | Read |
|---|---|
| errors | thiserror 2.0.18, anyhow |
| traits, `dyn`, registries | serde, typetag 0.2.21, tower 0.5.3 with tower-service and tower-layer 0.3.3, hyper 1.9.0, tracing-core 0.1.36, petgraph 0.8.3, pathfinding 4.15.0, dioxus-core 0.8.0-alpha.1, cel-rust |
| schemas and the wire | prost and prost-types 0.14.3, pbjson-build, schemars 1.2.2, typify 0.7.0, dropshot 0.17.1, cargo-util-schemas 0.14.3, kube-core 4.2.0 |
| Python | PyO3 0.28.3, pythonize 0.28.0, maturin 1.13.1 |
| wasm | wasm-bindgen (schema version 0.2.121), serde-wasm-bindgen 0.6.5, wasm-pack, wit-bindgen |
| collections and hashing | indexmap 2.14.2, hashbrown 0.17, foldhash 0.2.0, rustc-hash 2.1.3 |
| features and threads | regex 1.12.3, yrs 0.26.0, tauri-runtime 2.11.3, opentelemetry-rust 0.32.0 |

Where no version is given we recorded only a commit and did not establish the release. The six codebases compared on
equality are dioxus, turborepo, hashbrown, rust-analyzer, yrs and http.

## Where the evidence is thinnest

- matra and slickit make opposite choices in several places (`unsendable` or `frozen`, exceptions by kind or one
  `ValueError`, native objects or a JSON string). The pages give both and the reason for each.
- Exact pins rest on how a mismatch fails, and not every crate agrees: serde-wasm-bindgen reads wasm-bindgen's
  internals and asks only for a minimum version.
- Crates that publish a small stable trait apart from its implementation were a pattern we can show in four (tower-service,
  tracing-core, the OpenTelemetry API crate, tantivy-tokenizer-api). When to split is our judgment.
- The statement that a JSON-string bridge is out of favour is firm for wasm-bindgen, which deprecated its own. For
  Python it is a recommendation to use pythonize.

## What it does not cover

For these, read the documentation of the version in use, and say that the answer came from there:

- async ports: `async fn` in a trait, `dyn` over it, cancellation, awaiting one from a binding;
- which posture toward unknown fields suits a contract that is not configuration;
- serde attributes on hand-written domain types, and when a field inside an error variant should be an enum;
- semver tools (`cargo-semver-checks`, `cargo-public-api`) and test harnesses (insta, trycmd, snapbox, proptest,
  quickcheck, wasm-bindgen-test, loom, miri);
- what a value costs across a component-model boundary, or across any boundary as a general figure;
- uniffi-rs, and bindings to the JVM, the BEAM or Lua.
