# Ports as traits, adapters behind them

Open this once `aces` has decided where the boundary is, and the question is how to write the port and its adapters in
Rust so that the compiler and a checker hold it. Facts about public crates are for the version named, read in the
source and not run.

## The port is a trait written in domain types only

You are writing the first port, and the backend's types are already imported. Whatever the contract imports becomes a
requirement on everyone who implements it, so a port that names a backend's types can be implemented only by someone
who carries that backend.

matra, a text tool of ours, has four port traits (`Source`, `Decomposer`, `NlpProvider`, `Embedder`) of one or two
methods each. Each sits in a `mod.rs` that imports `crate::domain` and `std` and nothing else, and declares its
adapters as submodules it never imports from. Someone can implement one without having read the crate's adapters. No
port names another port, because the order of the stages belongs to the composition root.

What the types cannot say is written on the trait. `NlpProvider` lists the invariants every returned sentence
satisfies, says that nothing validates them on the way in, and says what happens when they are broken: a cycle makes
`tree_depth` return `usize::MAX` rather than loop. `Embedder` promises one vector per input, in input order, and an
`identity()` so that a score can be traced to the model that made it. A failure is an `Err` and never a panic.

## Object safety and the receiver decide the shape

### `dyn` or generic

A generic method on `Self` cannot be called through a vtable, since each concrete type is a different function body.
serde's `Serializer` and `Deserializer` have such methods by design, so typetag (0.2.21) has to go through
`erased_serde` to get one function-pointer type a registry can store. A port meant for `dyn` therefore has no generic
method on `Self`. Otherwise it ends in a bad copy of `erased_serde`, or an enum that nobody outside can add to. Where
every implementation is known when the crate is compiled, we would use a generic parameter.

### Generic at the door, erased inside

slickit's registry takes `impl Fn(&Value) -> Result<T, E> + Send + Sync + 'static` when a factory is registered and
stores a `Box<dyn Fn(...) + Send + Sync>`. The caller writes an ordinary closure, and after `build(self)` no generic
parameter of the factory is left to spread.

### `&self` or `&mut self`

With `&self` a port can be shared through `Arc` and across a binding. With `&mut self` one call excludes the next,
which is right where exclusivity is the point and costs the sharing. hyper's `Service::call` takes `&self` so that one
service can handle several outstanding requests, which is one of the two reasons its maintainer gave; the
other is that it makes clear a service can be cloned. tower's `Service::call`
takes `&mut self`, and `poll_ready` has to be called before it.

### Async

We have no worked design for an async port: `async fn` in the trait, `dyn` over it, cancellation, or how a binding
awaits one. tower-service 0.3.3 has not adopted `async fn`, and its issues wait for a language feature (return-type
notation) that would let the `Send` bound be written. Settle the `Send` and `dyn` questions from the documentation of
the toolchain in use, and say that is where the answer came from.

### A trait or a closure for input

petgraph 0.8.3 describes a graph by small traits, and each algorithm asks for the ones it needs, so an algorithm that
walks edges backwards does not compile for a graph that cannot. pathfinding 4.15.0 has no graph traits and takes a
closure that returns a node's neighbours. The closure also works for a graph computed as it goes. By our inference it
gives the type system less to hold, so more rests on tests.

### Owned or borrowed results

A port that looks values up and returns them owned makes every caller pay for a copy. cel-rust has an open issue about
this: its variable resolver returns an owned value, so each lookup clones. x.uma, a matcher library of ours, has a
port of the same shape. Returning `Cow<'a, _>` lets values taken from the context be borrowed and computed ones be
owned. What it would save in x.uma has not been measured, so measure before reshaping a port for it.

## Adapters: where they live, what they may touch

You have a C library or a heavy crate to wrap. matra keeps one file per backend, in a submodule of its port
(`nlp/udpipe.rs`, `embed/model2vec.rs`, `source/file.rs`), behind a feature flag when it brings a dependency.

The heavy or unsafe dependency is named in exactly that file, and nothing `pub` in it names one of its types, whether
by re-export, alias, signature or field. Otherwise another file can hold the backing value while a check for a single
importer still passes. The reason is worth recording, because it differs: a C++ library behind FFI is a place where
panics must stop, and a pure-Rust model crate is confined so that it can be swapped and its vocabulary stays out.

The adapter also translates. In matra a `catch_unwind` around the native call turns a panic into `Error::ParseFailed`
(`errors.md`), and external errors become domain variants. What one adapter guarantees beyond the port is documented
on that adapter.

A choice among adapters can be data. matra's `Decomposers` is a vector of `(Format, Box<dyn Decomposer>)`. An
unsupported format is an entry that is not there, each decomposer handles everything of its own format, and the table
is filled only in the composition root.

Sometimes the runtimes are too different for one trait: a handler function, a set of lifecycle callbacks, a gRPC
stream. Then each adapter is a module that turns its runtime's types into the core's and back and calls one shared
pipeline. The question that decides is whether every runtime can implement one method signature. If so, they implement
the port. This is our own reading of two projects, and no study stands behind it.

## What a trait bound cannot enforce

A port over an open set of variants needs more than its signature. wit-bindgen generates bindings in seven languages
from one core, which hands each backend 97 kinds of instruction through an `emit` method. The core asserts the number
of operands and results at every call. Nothing asserts that a backend handles every instruction: that depends on
whether its `match` has a wildcard arm, in a file the trait never sees. Matching exhaustively did not make a backend
more complete, since one that did had nine gaps. It made the gaps findable with one search, and a new instruction
breaks that backend's build instead of someone else's run.

dioxus-core (0.8.0-alpha.1) shows the same from another side. Three implementors of its `WriteMutations` trait meet
the same leftover attribute values: one panics, one calls them unreachable, one handles a case the others do not. Nothing in
the trait stops a fourth from doing something else. So when you write such a port, state on the trait what must be handled,
and test it.

`Eq`, `Hash` and `Ord` carry obligations of this kind too (`markers.md`).

## Before moving on

- Does the port import only the domain and `std`, and name no other port? Does the heavy dependency have one importer,
  and appear in no `pub` item? A script can check these (`layout-and-boundaries.md`).
- Is the port shaped around one adapter's needs? Does a method take raw text where parsed structure is meant? Is
  anything wired outside the composition root? These take a reader.
