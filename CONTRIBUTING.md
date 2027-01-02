# Contributing

One branch per change, from `main`, with [Conventional Commits](https://www.conventionalcommits.org/)
(`feat(check): …`, `fix(python): …`).

The rules of slick are in the kernel, in Rust. A binding carries them to its language and adds only what a
host needs there: the two registries and the loops `drive` and `drive_channel`. A change to one of those
loops is made in all three languages, with a test in each.

## Building

```bash
cargo test --all-features                      # the kernel and the command line tool

# Python: in a virtual environment of its own
cd crusts/python && uv venv .venv && VIRTUAL_ENV=$PWD/.venv maturin develop --uv
.venv/bin/python -m unittest discover tests

# TypeScript
cd crusts/wasm && bun install && wasm-pack build --target nodejs --out-dir pkg && bun test

# the handbook, with its own build of the kernel
cd handbook && bun install && bun run kernel && bun run dev
```

The types are generated from the protos and never edited by hand. After a change to a proto:

```bash
(cd api && buf lint)
cargo run --manifest-path api/gen/Cargo.toml                # Rust and Python
cd crusts/wasm && buf generate ../../api/proto              # TypeScript
```

A change to the check or to a run is compared with the formal model, on generated flows and channels. It needs
[Lean](https://lean-lang.org). `just formal` runs it once; for a longer search:

```bash
(cd formal && lake build slick)
cargo test --test construct --test channel -- --ignored --nocapture      # SLICK_LEAN_N, SLICK_LEAN_SEED
```

The plugin has its own tests: `plugin/README.md`, "Checking the plugin itself".

## What a pull request must pass

`just ci` runs it, and CI runs the same recipes. It needs just, uv, bun, buf, Lean, wasm-pack, cargo-deny, cargo-mutants,
cargo-semver-checks and gitleaks, and the `wasm32-unknown-unknown` target.

| Recipe | What it holds |
|---|---|
| `just rust` | format, lints, tests, docs, the crate without features, and the package as crates.io would build it |
| `just generated` | the types in every language are what the protos generate |
| `just formal` | the proofs hold, and the kernel answers as the Lean model does on generated flows and channels |
| `just bindings` | the Python tests pass on the wheel installed alone, and the TypeScript tests on a fresh build |
| `just plugin` | the plugin's hooks, its own consistency, and its tools against the `slick` command built here |
| `just handbook` | the handbook's types are right and it builds on this kernel |
| `just supply-chain` | no known vulnerability, unexpected license or source; no secret in history; no unsafe workflow |
| `just semver` | no break in the public API since the published version, unless the version says so |
| `just mutants` | a small fault seeded anywhere in the crate fails a test |
| `just experiments` | [ix](https://github.com/mox-labs/gnx) searches for an input that breaks the Python binding |

When ix finds one it prints the smallest it found. Add it to the test as an `@example` along with the fix. Finding none is
not proof that there is none; the report says how much a clean search shows.

## Releasing

The version in the root `Cargo.toml` is the source of truth, and the bindings' follow it. `just changelog` writes
`CHANGELOG.md` from the commits, so a commit's first line is what a reader of the release sees. A tag `v<version>` on
main, alphas included, starts the release workflow: it builds the crate and the Python wheels, signs where they came from
(SLSA build provenance), and, once a reviewer approves, publishes them to crates.io and PyPI. It refuses a commit whose
`gate` has not passed. The
handbook goes on GitHub Pages only when the `site` workflow is started by hand.

By contributing, you agree that your contributions will be licensed under Apache-2.0.
