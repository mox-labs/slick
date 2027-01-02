---
name: crust-wasm
description: >
  How slick's TypeScript binding is made. Use when changing crusts/wasm: the wasm-bindgen side, slickit.ts, the
  generated types, the host loops drive and driveChannel, or the kernel that handbook/ runs.
---

# The TypeScript binding

`src/lib.rs` is the native side. `slickit.ts` is what a person imports: the types, `Catalog`, `check`, `Run`,
`Channel`, and the host's part.

- **Only JSON text crosses.** A failed check and a refusal are thrown by the native side as JSON text, and
  `slickit.ts` turns them into `CheckFailed` and `Refused`. Do not put `serde-wasm-bindgen` in its place: by
  default it hands a map over as an ES `Map`, which `JSON.stringify` writes as `{}`.
- **The types are generated** by buf into `gen/` and never edited. `slickit.ts` only narrows them where a field
  is always there.
- **An empty field is left out** of protobuf's JSON, so a reader takes an absent one as empty.
- **wasm-bindgen is pinned exactly:** the crate has to match its command line tool.
- **Registration is a call.** What a static initialiser registers is missing on wasm32, with no error.

A change to `drive` or `driveChannel` is made in Rust and Python too, with a test in each.

```bash
wasm-pack build --target nodejs --out-dir pkg --mode no-install -- --offline    # after a change to any Rust
bun test
(cd ../../handbook && bun run kernel)                                           # the handbook's own copy
```
