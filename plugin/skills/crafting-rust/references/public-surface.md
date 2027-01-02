# The public surface of a published crate

Open this when deciding what is `pub`, or whether a change needs a major version. Facts about public crates are for
the version named, read in the source and not run.

## What is exposed

A `pub` is one word to write and a major version to take back. In matra the domain types and ports are public and no
adapter's dependency types are; a check reads every `pub` item in the adapter for the dependency's name. slickit's
bindings expose the manifest and the typed envelope, and never the registry.

A contributor adds the next adapter by reading the port and one existing adapter, so the text on public items is part
of the surface. matra warns on `missing_docs` and `unreachable_pub`, and puts an example on every public function.

A `lib.rs` that only re-exports is the one place the public surface passes through. pythonize's, twelve lines
re-exporting thirteen items, has to be edited each time the trait set it names changes. It is a list to keep in step,
and no place to extend the crate.

## Growing without breaking

Public types that may grow carry `#[non_exhaustive]`, so that a new variant or field is an addition. matra marks every
public type and treats removing the mark as a change that needs a proposal. slickit marks the public types of its graph
module and still not its registry error, which would have been free to mark early.

Inside the crate, a match on such a type is exhaustive. matra's mapping to Python exceptions and its table of error
keys both fail to compile when a variant is added, so a new failure cannot quietly inherit another's name. With a
wildcard arm the missing case shows up in someone else's run. In wit-bindgen, four backends match exhaustively and
list their gaps as `todo!()` arms, and the gaps of the three with a wildcard can only be found by reconstructing the
whole instruction set.

A trait that other crates implement grows only by methods with a default, because a new required method breaks all of
them at once. tracing-core has grown this way, by six methods; tower-service has not grown at all. Its two-method file has been revised 45
times, fewer than ten of them structural and most of the rest explanation: once the signature is frozen, the
documentation is where the contract gets clearer.

## Sealed traits

Seal a trait that exists for the crate's own dispatch, and leave a port open, since outsiders implement it. thiserror
2.0.18 seals the three helper traits its derive calls, so that the generated calls always resolve one way. The helpers
are hidden from the documentation behind a path that carries the patch version. So no thiserror type shows in a user's
signatures, and adopting or dropping the derive is not a breaking change.

## Semver hazards

### An identifier with two spellings

In prost, the default `type_url()` yields `/full_name`, and prost-types (0.14.3) yields
`type.googleapis.com/full_name` for its own types. Comparing the strings would fail, so unpacking an `Any` parses both
and compares the name inside. Returning an allocated `String` has an open proposal against it, and changing that is a
breaking release. Normalise identifiers in a parser before the signature ships. slickit's `TypeUrl` is a validating
newtype for this reason, with `FromStr` and `TryFrom`.

### Generated output that people treat as a contract

schemars 1.2.2 says that a change in the shape of its schemas is not a breaking change, and that its default dialect may
change in a future version. It does not say that the names of definitions depend on the order in which types are visited, so two types called
`Config` can swap names. Someone who publishes such a schema names the dialect, pins the exact version and compares
the output with a stored snapshot. schemars does that last in its own tests. cargo-util-schemas commits its generated
schemas and compares them in CI, so a drift that compiles still fails. cargo itself builds on that crate, which holds
it steady better than a sentence in a README.

### A macro that emits paths into helpers

Two versions of such a crate in one build can collide without a word, so thiserror and typetag put the patch version
into the private module's name. This is needed when three things hold: it is a procedural macro, it emits paths to
internal helpers, and ordinary crates use it. PyO3's macros emit against its public API, so a mismatch is a compile
error and no such module is needed. A crate that ships no procedural macro has nothing to do here.

### A description that can go stale beside the thing it describes

In dropshot 0.17.1 the OpenAPI document is built from the same field that becomes the live router, and
`into_router(self)` takes the description by value. After that no second document can be generated from it, and the
borrow checker holds the rule. Where a published description and a live table must agree, ownership may do what a
runtime check would otherwise do.

## Checking it

We have no experience to report with `cargo-semver-checks` or `cargo-public-api`, so read their own documentation if
the project wants the check automated. Our own habit, untested against outcomes, is to compare the rustdoc surface of
the last tag with the working tree before a release.

- For every `pub` item: who outside the crate needs it, and what would a change cost them? With no answer it is
  `pub(crate)`.
- Does every public enum and struct that may grow carry `#[non_exhaustive]`, and is every match on one inside the
  crate exhaustive?
- Does anything generated and published, a schema, a stub, a manifest, have a snapshot test and a stated stability
  policy, or a stated disclaimer?
