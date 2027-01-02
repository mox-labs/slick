# Send, Sync, Eq, Hash: markers are part of the contract

Open this when a marker trait or a derived equality may be part of what a component promises. The compiler checks the
bound and never the meaning. Facts about public crates are for the version named, read in the source and not run
except where this page says so.

## Thread markers on ports and factories

Adding `Send + Sync` to a port later can break implementors, and leaving it off surprises the first caller who needs a
thread. So it is chosen when the trait is written, and the reason goes on it. matra's ports are `Send`, so a `Box<dyn
Port>` can move. slickit's factories are `Fn + Send + Sync + 'static`, so the built registry can be shared through
`Arc` with no lock.

## What each binding enforces

**PyO3.** A `#[pyclass]` asserts `Send + Sync` at compile time. `unsendable` opts out, and a use from another thread
then panics at run time, by comparison with the thread that created the object. What is never `Send` is the
interpreter token `Python<'py>`. Notes that call every pyclass value "not `Send`" have this wrong, and one of ours
did. matra's engine is `unsendable` because its parser holds C state; slickit's classes are `frozen` over types that
are `Send + Sync`.

**wasm-bindgen.** `JsValue` holds a `PhantomData` of a raw pointer, which takes away `Send` and `Sync`. Both are given
back only when the `atomics` target feature is off. Every type that holds one inherits this, futures included, which
is why async code over a `JsValue` needs `#[async_trait(?Send)]` or the like. Code that compiles today may stop
compiling when a target turns atomics on.

## Where the marker is only a comment

tauri-runtime 2.11.3 requires its `Runtime` to be made on the main thread. The trait has no `Send` bound either way,
and the rule is a doc comment, with a constructor for other threads that is compiled on Windows, Linux and the BSDs
and never on Apple platforms. A thread rule the type does not carry is one every caller has to remember, so put it in
the type where you can.

A marker can also cost those who did not ask for it. yrs (0.26.0) has a `sync` feature that makes its types shareable,
and an issue reports that single-threaded builds pay for the locks as well.

## Equality and hashing as contract

You are about to write `PartialEq` by hand because the derived one compares too much. We looked at six codebases that
turn away from derived equality (dioxus, turborepo, hashbrown, rust-analyzer, yrs, http). In none had it made the
comparison itself cheaper. The contract had moved: to the container, the caller, the framework, the type, or nobody.
So the question to ask is who now holds the half that was dropped.

`Eq` has no methods, so deriving it over a hand-written `PartialEq` claims an equivalence that nothing checks. In
dioxus two types have an `Eq` and an `Ord` that disagree. They are sound because both live only in ordered sets, which
use `Ord` alone. No comment says so and no test asserts it, and a change to a hash set would break them silently. We
saw the structure and did not produce a failure.

indexmap 2.14.2 looks a key up by any type that is `Hash + Equivalent<K>`. That type must hash exactly as the key
does, and its source states that nowhere. Anyone writing a borrowed key has to know it.

A caught panic may leave a collection half changed. We ran this on indexmap 2.14.2: after a panic inside
`retain` was caught, the map was memory-safe, reported its old length, and failed or panicked on almost every lookup.
Nothing in the crate restores it. So after `catch_unwind` around a collection, throw the collection away unless its
documentation promises otherwise.

## Copying between hash maps

Copying one map into a fresh one that hashes the same way can be far slower than expected. We measured it on hashbrown
0.17, with random `u64` keys, on one Apple machine with one compiler. The copy is normal while the source is less than
half full, turns slow above that, and recovers when the source is nearly full. What matters is whether the two maps
visit keys in related orders. A destination created with the source's count as its capacity avoided it at every point
we measured, and is the simple remedy.

Changing the seed is a poor one. rustc-hash 2.1.3 was as slow with its seeded and randomised states as with none.
foldhash 0.2.0 with a fixed seed was safe only when the two seeds differed in many bits; its random state was fine.
String keys and x86 were not measured.

A fixed seed does not give the same hashes everywhere, either. foldhash mixes differently on 32-bit targets, and on
wasm32 it depends on a target feature, so stored hashes do not travel.

## Before moving on

- Does each port state its thread markers with the reason, and each binding class which regime it is under?
- Does a hand-written `PartialEq`, `Hash` or `Ord` have a test of the laws it still claims, and a statement of which
  containers the type may enter?
- Where one hash map is filled from another, is the destination sized first, or has the copy been measured?
