# slickit: the two binding crates' dependency pins

From `github.com/mox-labs/slick`, this project's crate, as it stood shortly before 0.3.0. slick
calls a binding crate a crust. The settings are unedited; two comments lost a reference to internal records.

## The wasm crust: `crusts/wasm/Cargo.toml`, the whole file

What it shows: an exact pin on the crate whose ABI the CLI must match, with the reason
beside it; caret pins on the crates that emit against public API; `cdylib` as the only
crate type; the core pulled in by path with one feature.

```toml
[package]
name = "slickit-crust-wasm"
description = "SLICK TypeScript crust — wasm-bindgen bindings for slickit"
version = "0.3.0"
edition = "2021"
license = "Apache-2.0"
repository = "https://github.com/mox-labs/slick"
authors = ["yzavyas"]

[lib]
crate-type = ["cdylib"]

[dependencies]
# Exact pin: wasm-bindgen couples the crate ABI to the CLI version —
# a floating caret here is an ABI break waiting to happen.
wasm-bindgen = "=0.2.114"
js-sys = "0.3"
serde = { version = "1", features = ["derive"] }
serde-wasm-bindgen = "0.6"
serde_json = "1"
slickit = { path = "../..", features = ["manifest"] }
```

## The Python crust: `crusts/python/Cargo.toml`, the `[dependencies]` section

What it shows: a caret pin on a macro crate that emits against stable public API; the
`abi3` feature with the reason it makes the wheel's metadata honest and why the crust is
eligible for it; `extension-module` deliberately left to the wheel builder.

```toml
[dependencies]
# `extension-module` is NOT unconditional: maturin enables it at wheel-build
# time (pyproject `[tool.maturin] features`). Leaving it on here breaks bare
# `cargo build` on macOS (unresolved libpython symbols at cdylib link).
#
# `abi3-py311` IS unconditional, and it is what makes the wheel's metadata
# honest: pyproject declares `requires-python = ">=3.11"`, and the release
# workflow builds with a single interpreter (`-i python3.12`). Without abi3
# that pairing promises a wheel for 3.11 that no job ever produces.
# With it, one build per platform emits a `cp311-abi3` wheel that every
# CPython 3.11+ installs — the limited API is a forward-compatibility
# guarantee, so a 3.14 interpreter loads the same artifact. The crust is
# eligible because it is thin: `#[pyclass(frozen)]`, plain `#[pymethods]`,
# `#[pymodule]`, `PyValueError` — no `dict`/`weakref` slots, no C-struct
# field access, nothing outside Py_LIMITED_API.
pyo3 = { version = "0.25", features = ["abi3-py311"] }
slickit = { path = "../..", features = ["manifest"] }
serde_json = "1"
```
