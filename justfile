# The gates. CI runs these recipes as they stand, so a local check and the CI check cannot drift.

set shell := ["bash", "-euo", "pipefail", "-c"]

ix := "git+https://github.com/mox-labs/gnx@de3e5cd919f615efee8cf061830ccfa883cc5cc3#subdirectory=components/capabilities/ix"
maturin := "maturin==1.13.1"

default:
    @just --list

# Everything a pull request must pass.
ci: rust bindings supply-chain semver mutants experiments

# Format, lints, tests, docs, and the crate with each feature set a user can pick.
rust:
    cargo fmt --all --check
    cargo clippy --locked --workspace --all-features --all-targets -- -D warnings
    cargo test --locked --workspace --all-features
    cargo check --locked --no-default-features
    RUSTDOCFLAGS="-D warnings" cargo doc --locked --no-deps --all-features
    cargo package --locked --allow-dirty

# The wheel a user installs, imported away from the source tree; and the wasm crate on its own target.
bindings: wheel
    cd target/wheel && .venv/bin/python -I -c "import slickit; [getattr(slickit, n) for n in slickit.__all__]; print('imports:', slickit.__all__)"
    cargo check --locked --target wasm32-unknown-unknown -p slickit-crust-wasm

# Build the wheel and install it alone into target/wheel/.venv.
wheel:
    uvx {{maturin}} build --locked --release --manifest-path crusts/python/Cargo.toml --interpreter python3.12 --out target/wheel/dist
    uv venv --quiet --clear --python 3.12 target/wheel/.venv
    uv pip install --quiet --python target/wheel/.venv/bin/python --reinstall --no-index --find-links target/wheel/dist slickit

# Known vulnerabilities, licenses and sources (deny.toml); secrets in this branch's whole history; the workflows.
supply-chain:
    cargo deny --locked --workspace --all-features check
    gitleaks detect --no-banner --redact --log-opts=HEAD
    uvx zizmor@1.31.1 .github

# The public API against the version on crates.io: a break needs a version that says so.
semver:
    cargo semver-checks --package slickit --all-features

# Seed small faults in the Rust lines this branch changed; each must fail a test.
mutants:
    mkdir -p target && git diff --merge-base origin/main -- '*.rs' > target/changed.diff
    if [ -s target/changed.diff ]; then cargo mutants --package slickit --all-features --in-diff target/changed.diff -o target; else echo "no Rust changed"; fi

# The same over the whole crate.
mutants-all:
    cargo mutants --package slickit --all-features -o target

# ix searches for an input that breaks the Python binding. Exit 17 is a counterexample, and fails.
# The design is frozen here, per run: what is under test is the wheel just built.
experiments: wheel
    uv pip install --quiet --python target/wheel/.venv/bin/python pytest==9.0.2 hypothesis==6.179.0
    uvx --python 3.12 --from "{{ix}}" ix register lab/python-binding $([ ! -f lab/python-binding/experiment.registration.json ] || echo --amend --reason rebuilt)
    uvx --python 3.12 --from "{{ix}}" ix run lab/python-binding
