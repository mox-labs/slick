---
name: crust-python
description: >
  How slick's Python binding is made. Use when changing crusts/python: the PyO3 side, the generated messages,
  the host loops drive and drive_channel, or the wheel.
---

# The Python binding

Two files. `src/lib.rs` is the native side, built as `slickit._native`. `python/slickit/__init__.py` is what a
person imports: the messages, `Catalog`, `check`, `Run`, `Channel`, and the host's part.

- **Only JSON text crosses.** The native side takes and gives strings, and no rule of slick is in Python. Do
  not replace the text with a conversion of values: it is what keeps the three languages the same.
- **The messages are protobuf's own classes,** built at import from `protos.binpb`, which `api/gen` writes.
  Never write one by hand.
- **A config or a value whose message this process does not have** is read as the `TypedStruct` that says the
  same. `config_of` gives the type and the fields either way.
- **The bytes of a map inside an `Any` have no fixed order,** so steps are matched by sorted JSON, not bytes.
- **One wheel for each platform** (`abi3-py311`). PyO3 is pinned exactly, because it has to match maturin.
- `extension-module` is turned on by maturin only: with it on, a bare `cargo build` does not link on macOS.

A change to `drive` or `drive_channel` is made in Rust and TypeScript too, with a test in each.

```bash
VIRTUAL_ENV=$PWD/.venv maturin develop --offline --uv     # after a change to any Rust
.venv/bin/python -m unittest discover tests
```
