# Dependencies, pins, features, and what a release gate must cover

Open this when choosing a version requirement or a feature, or deciding what must run before anything is published.

## Pin by mechanism, not by habit

One pin style copied across a workspace is too tight in one place and too loose in another. What decides is how a
mismatch would show.

| The coupling | Requirement | Example |
|---|---|---|
| a tool or crate reads the other's binary format or private helpers, so a mismatch may be silent or refused | exact | thiserror 2.0.18 and schemars 1.2.2 pin their own derive crates with `=`; slickit has `wasm-bindgen = "=0.2.114"` |
| a macro emits code against a stable public API, so a mismatch is a compile error | caret at major.minor | slickit's `pyo3 = "0.25"` |
| an ordinary library API | caret | `serde = "1"` |

The wasm-bindgen row rests on its own check: the command line refuses a library whose schema version is not exactly
its own. Not every crate near that format pins it. serde-wasm-bindgen relies on wasm-bindgen's internal table index
and still asks only for a minimum version. For PyO3, one of our earlier readings wanted an exact pin. We went with the
caret, since skew there breaks the build.

An exact pin in the manifest does not fix the tool. wasm-pack installs the command line that matches the
lockfile, and never compares the lockfile with the manifest. Release the library and the tool from one tree.

A requirement at the workspace level binds every member. opentelemetry-rust (0.32.0) sets its tonic version at the
root, so every crate there that uses tonic moves with it, and an application using its gRPC exporter is tied to the
same line.

## Features

Any consumer may switch a feature on, so each has to be additive: more surface, never different behaviour. slickit has
`default = []`, one feature for the manifest module and its dependencies, and a `cli` feature that adds clap and that
the binary requires. matra has a default parser and compiles without it in CI, for wasm too. It pushes back on a
feature that switches on another unless the need was measured.

Additive in surface can still cost. In yrs, lock types that came with a `sync` feature are reported to slow builds
that did not want them (`markers.md`). regex (1.12.3) gives each performance engine its own feature and leaves one out
of the default group, with a comment that its compile time outweighs the gain for most users. cargo-util-schemas has a
single feature, off unless asked for, whose name `unstable-schema` says that its surface is outside the semver
promise.

## The dependency floor

Each dependency of a library is one its consumers get too. slickit needs serde and serde_json, and its manifest
feature adds indexmap, sha2 and thiserror. A heavy or unsafe one has one importing file and shows in no public item.
One used only in tests can be the independent judge: slickit checks its graph code against petgraph, and the manifest
says why it is there.

## The release gate covers every published artifact

slickit's test gate ran on the root package and passed. The binding crates had not been compiled, and a wheel shipped
whose package imported names the module no longer had. The gate now runs `cargo test --workspace --all-features`,
`cargo clippy --workspace --all-features -- -D warnings`, then builds the wheel, imports it, round-trips a manifest
and compares its digest with Rust's.

The root manifest holds the version and the binding crates follow, all three raised together. That suits one artifact
in three packages. It would be the wrong claim for a crate sold as stable apart from the rest.

matra declares `rust-version` and a CI job builds on it, with and without default features. Its lints warn on missing
docs, unreachable `pub` and unused must-use values, and clippy on `dbg!`, `todo!` and `unimplemented!`. schemars
forbids `unsafe` in its own crate, and its derive must generate code that compiles in a consumer's crate that forbids it too.

Both crates write down which files they publish and why. matra's exclude list names the tests that read files it does
not ship, since those would fail from the published package.

## Before moving on

- Does each exact pin have a comment naming the format or helper it protects, and each caret on a macro crate the
  public API it emits against?
- Does `cargo tree --edges features` show any feature that changes behaviour?
- Does the release workflow build, test and smoke every artifact it publishes, from the workspace, with all features?
