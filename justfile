# The gates. CI runs these recipes as they stand, so a local check and the CI check cannot drift.

set shell := ["bash", "-euo", "pipefail", "-c"]

ix := "git+https://github.com/mox-labs/gnx@de3e5cd919f615efee8cf061830ccfa883cc5cc3#subdirectory=components/capabilities/ix"
maturin := "maturin==1.13.1"

default:
    @just --list

# Everything a pull request must pass.
ci: rust generated formal bindings plugin handbook supply-chain semver mutants experiments

# Format, lints, tests, docs, and the crate with each feature set a user can pick. The bindings are workspaces of their own.
rust:
    for m in Cargo.toml crusts/python/Cargo.toml crusts/wasm/Cargo.toml api/gen/Cargo.toml; do cargo fmt --all --check --manifest-path $m; done
    for m in Cargo.toml crusts/python/Cargo.toml crusts/wasm/Cargo.toml; do cargo clippy --locked --all-features --all-targets --manifest-path $m -- -D warnings; done
    cargo test --locked --all-features
    cargo check --locked --no-default-features
    RUSTDOCFLAGS="-D warnings" cargo doc --locked --no-deps --all-features
    cargo package --locked --allow-dirty

# The types in all three languages are what the protos generate, with nothing edited by hand.
generated:
    cd api && buf lint
    cargo run --locked --manifest-path api/gen/Cargo.toml
    cd crusts/wasm && bun install --frozen-lockfile && buf generate ../../api/proto
    git diff --exit-code -- src/gen crusts/python/python/slickit/protos.binpb crusts/wasm/gen
    test -z "$(git ls-files --others --exclude-standard -- src/gen crusts/wasm/gen)"

# The proofs hold, and the kernel answers as the model does on generated flows and channels. A search, not a proof.
formal:
    cd formal && lake build && lake env lean Audit.lean
    cmp formal/Cases/cases.jsonl tests/cases.jsonl
    cargo test --locked --test construct --test channel -- --ignored

# The wheel a user installs, tested away from the source tree; and the TypeScript binding on its own target.
bindings: wheel
    .wheel/bin/python -I -m unittest discover crusts/python/tests
    cd crusts/wasm && bun install --frozen-lockfile && wasm-pack build --target nodejs --out-dir pkg && bun test

# Build the wheel and install it alone into .wheel, emptied first. Not under target/: CI caches
# that, and a wheel left from an earlier run must never be the one tested.
wheel:
    uv venv --quiet --clear --python 3.12 .wheel
    uvx {{maturin}} build --locked --release --manifest-path crusts/python/Cargo.toml --interpreter python3.12 --out .wheel/dist
    uv pip install --quiet --python .wheel/bin/python --find-links .wheel/dist --no-index --no-deps slickit
    uv pip install --quiet --python .wheel/bin/python "protobuf>=7.35"

# The Claude Code plugin: its hooks, its own consistency, and its tools against the slick command built here.
plugin:
    uvx --python 3.12 pytest@9.0.2 -q plugin/scripts/tests
    python3 -I plugin/scripts/check-plugin.py
    cargo build --locked --features cli --bin slick
    bun test ./plugin/mod/tests/slick-e2e.spec.ts

# CHANGELOG.md, from the commits since the first release. Run it before tagging; the release refuses a version it lacks.
changelog:
    uvx git-cliff@2.14.2 --tag "v$(sed -n 's/^version = "\(.*\)"$/\1/p' Cargo.toml | head -1)" -o CHANGELOG.md

# The documentation: its figures run the kernel, so it is built from this tree's own.
handbook:
    cd handbook && bun install --frozen-lockfile && bun run kernel && bun run check && bun run build

# Known vulnerabilities, licenses and sources (deny.toml); secrets in this branch's whole history; the workflows.
supply-chain:
    for m in Cargo.toml crusts/python/Cargo.toml crusts/wasm/Cargo.toml; do cargo deny --locked --all-features --manifest-path $m --config "$PWD/deny.toml" check; done
    gitleaks detect --no-banner --redact --log-opts=HEAD
    uvx zizmor@1.31.1 .github

# The public API against the version on crates.io: a break needs a version that says so.
semver:
    cargo semver-checks --package slickit --all-features

# Seed small faults across the crate; each must fail a test. All of it, every time: limited to
# the changed lines, a run that found nothing it could build would pass having tested nothing.
# CI gives each of eight machines a part. Exit 3 is a fault that made a test hang, which is caught; a missed one is in the list.
mutants part="0/1":
    cargo mutants --package slickit --all-features --shard {{part}} -o target || test $? -eq 3
    test ! -s target/mutants.out/missed.txt

# ix searches for an input that breaks the Python binding. Exit 17 is a counterexample, and fails.
# The design is frozen here, per run: what is under test is the wheel just built.
experiments: wheel
    uv pip install --quiet --python .wheel/bin/python pytest==9.0.2 hypothesis==6.179.0
    uvx --python 3.12 --from "{{ix}}" ix register lab/python-binding $([ ! -f lab/python-binding/experiment.registration.json ] || echo --amend --reason rebuilt)
    uvx --python 3.12 --from "{{ix}}" ix run lab/python-binding
