# Bindings to Python and wasm, kept thin

Open this at a PyO3 or wasm-bindgen seam: what may live in the binding crate, what a value loses on the way, and what
the tools do not check. Facts are for the version named, read in the source and not run unless this page says so: PyO3
0.28, pythonize 0.28, maturin 1.13, wasm-bindgen at schema version 0.2.121, serde-wasm-bindgen 0.6.5, and wasm-pack at a release we did not
record.

## A binding holds no rules

A check is easy to add in the binding, where the bad value was noticed. Then Python refuses what TypeScript accepts.
So parsing and validation live in the core, the binding imports the core and never the reverse, and `from_json` hands
its text to the core's own entry point. slickit's two bindings expose the manifest and the typed envelope and nothing
else.

The types that cross are generated from the component's `.proto`, as `aces` decides for every component. Written by
hand on each side, they part where no test looks.

The three seams between tools that we read behaved the same way. Inside one compilation unit something checks a guarantee; across, it
becomes a comment. They are PyO3 to maturin, wasm-bindgen to its command line, and wit-bindgen to its seven
backends. Two of the three are wasm tooling, and we ran none of them. Documenting harder would not have helped in any. At one, nothing could observe the
drift. At another a test fires on every edit and cannot tell which ones matter. At the third everything is in view and
a gap still has four possible reasons. Only the first is mended by adding a check. In all three the documentation we checked
(two READMEs, and PyO3's and maturin's own guides) explained none of it, so look for a mechanism in the source and the issues.

## Python

### Names move

PyO3 0.28 has `Python::attach` and `Python::detach`, where it had `with_gil` and `allow_threads`, and deprecates
`GILOnceCell` for `PyOnceLock`. Two model families asked about that version from memory gave the old names and never
the new ones. slickit pins 0.25, whose names differ again. Read the changelog of the version in the lockfile before
writing.

### Class options are a contract

`frozen` removes runtime borrow checking. `unsendable` exchanges a compile-time check for a panic on another thread
(`markers.md`). An incomplete `hash` and `eq` pair is refused when the macro expands. matra's engine is `unsendable`
because its parser holds C state, and slickit's classes are `frozen`. The type decides.

### What pythonize loses

128-bit integers come in from Python and do not go out. A `bytearray` is sent to a function that only accepts `bytes`
and fails there, and no test in the crate reaches that line. Dict keys are never turned into strings, so a derived
struct refuses a dict with integer keys; say in the binding which keys it takes. There is no depth limit
(`errors.md`).

### JSON text or native objects

slickit's envelope carries its value as a JSON string, checked on construction, and so meets none of those. matra's
results cross through pythonize as native objects. On the other side, wasm-bindgen deprecated its JSON-string bridge,
and Python bindings are generally steered to pythonize, because building the foreign value directly avoids a second
parse and keeps types JSON lacks. Those cases send a typed value through text. slickit's string is a payload the
Python side never looks into. The maintainer chooses for each type, and the class says which it is.

### A once-cell can deadlock

With the standard `OnceLock`, one thread can wait for the cell while holding the interpreter lock that the other needs
to finish. `PyOnceLock` lets go of that lock while it waits and holds it while the value is made.

### maturin

It repairs wheels by default on Linux and only warns on macOS and Windows, where its repair is newer, so read those
warnings. maturin also shipped stub generation while PyO3's guide still listed it as not done: nothing inside PyO3
shows a reader that the guide is behind.

### One wheel for many versions

slickit builds with `abi3-py311`, so one wheel per platform installs on every CPython from 3.11. Before that, its
metadata promised versions no job had built. It qualifies because it is thin: frozen classes, plain methods, nothing
outside the limited API. `extension-module` is switched on by maturin when it builds the wheel. Left on in the
manifest it breaks a plain `cargo build` on macOS.

## wasm

### Zero-copy is for borrowed values

Borrowed primitives, references and string slices pass as a pointer and length. Owned values are transferred, a `&mut
[T]` is copied in and out, and a slice of JS values costs one allocation for each. Even a borrowed slice makes one JS
object per call: a `subarray` of a cached view of memory, renewed when memory has grown.

### What the library trusts

wasm-bindgen's Rust side relies on glue written by its command line, and the command line checks a schema version for
exact equality (`pins-and-publication.md`). Whether that version was raised when the schema changed is left to a
person: a test notices that the file changed, its comment gives two instructions under the same condition, and one
commit followed the first and not the second.

### serde-wasm-bindgen

It builds JS values directly, because the trip through JSON loses `Map` and byte arrays. Bytes are copied once in each
direction. serde has no way to pass an arbitrary JS value through, so the crate recognises one special newtype for it.
`null` and `undefined` both arrive as the same thing. Where they mean different things, as "clear it" and "leave it
alone" do in an update, the difference is gone before the core sees it, so it needs a field of its own.

### slickit's choices

`Serializer::json_compatible()` on everything that emits an object: maps become plain objects, a missing value becomes
`null`, bytes become arrays, and by our reading a 64-bit integer too large for JavaScript is an error. Before that,
maps crossed as ES `Map` while the docstring promised objects, and we believe no Rust round trip could have shown it,
because the deserializer accepts both. Test such a promise from the JavaScript side. `fromObject` goes through text to
the core's entry point, so the same rules hold.

### Many small crossings

In x.uma, a matcher library of ours, six property names were made into JS strings with `JsValue::from_str` on every
call, and that dominated the call. A second entry point over the same boundary that did no such lookups showed where
the time went. Keeping the converted keys for the life of the thread fixed it; `intern` does not reach `from_str`.
That is one crate on one machine. Crossing once with everything needed, or handing out an opaque compiled object and
evaluating in Rust, avoids the question.

## Component model

wit-bindgen's seven language backends share one core of 97 instructions, of which 76 are handled alike and 21 are not.
A missing one may be not yet written, left out although the instruction is older than the backend, replaced by something in
the language, or for a role nobody here fills, and it looks the same each time. Check that the backend for your language handles what your interface uses. We have no measurement
of what a value costs across a component boundary.

## Before moving on

- Does the binding crate contain any parsing, validation or rule that the core does not also apply? Does every entry
  point call a core function?
- Does each class state its thread regime and what crosses as JSON or as native objects, with a test for each
  conversion?
- Does the release gate build and smoke every binding artifact (`pins-and-publication.md`)?
