# Contributing

## Setup

```bash
# Clone and test
git clone https://github.com/mox-labs/slick.git
cd slick
cargo test --all-features
```

## Conventions

**Commits**: [Conventional Commits](https://www.conventionalcommits.org/)

```
feat(manifest): add invoke field
fix(registry): handle empty config
refactor(wasm): simplify Kind conversion
```

Types: `feat`, `fix`, `docs`, `refactor`, `test`, `chore`, `perf`

**Versioning**: [SemVer](https://semver.org/). The version in root `Cargo.toml` is the source of truth. Crust versions follow.

**Branching**: One branch per change, branch from `main`.

```bash
git checkout -b feat/your-feature origin/main
```

## Structure

```
src/
  lib.rs          # re-exports
  registry.rs     # TypedConfig, TypedRegistry, TypedRegistryBuilder
  manifest.rs     # Kind, Manifest (feature = "manifest")
crusts/
  python/         # PyO3 bindings → PyPI
  wasm/           # wasm-bindgen bindings → npm
```

Rust is canonical. Crusts are thin wrappers — no logic, just type bridging.

## Testing

`just ci` runs what a pull request must pass, and CI runs the same recipes. It needs just, uv, cargo-deny, cargo-mutants,
cargo-semver-checks and gitleaks, and the `wasm32-unknown-unknown` target.

| Recipe | What it holds |
|---|---|
| `just rust` | format, lints, tests, docs, the crate without features, and the package as crates.io would build it |
| `just bindings` | the wheel imports when installed alone; the wasm crate compiles for its target |
| `just supply-chain` | no known vulnerability, unexpected license or source; no secret in history; no unsafe workflow |
| `just semver` | no break in the public API since the published version, unless the version says so |
| `just mutants` | a small fault seeded in the Rust you changed fails a test; `just mutants-all` tries the whole crate |
| `just experiments` | [ix](https://github.com/mox-labs/gnx) searches for an input that breaks the Python binding |

When ix finds one it prints the smallest it found. Add it to the test as an `@example` along with the fix. Finding none is
not proof that there is none; the report says how much a clean search shows.

## Releasing

Push a version tag to trigger the release workflow:

```bash
# Update version in Cargo.toml, crusts/python/Cargo.toml, crusts/wasm/Cargo.toml
git tag v0.1.0
git push origin v0.1.0
```

Publishes to crates.io, PyPI, and npm.

## License

By contributing, you agree that your contributions will be licensed under Apache-2.0.
