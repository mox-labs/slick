# Errors: typed, matchable, never a string, never a panic in the library

Open this when shaping the error type of a published component, or deciding what an error becomes at the application's
top level and at a binding. Facts about public crates are for the version named, read in the source and not run.

## Who may match

A library's caller may want to treat one failure differently from another. An application's top level only wants to
show it. So a library returns a typed enum, which keeps the variant for the caller, and the application collects
everything into one erased error. thiserror and anyhow are built as that pair. `?` carries the one into the other
through `From`, and a handler at the top that needs one library's variant gets it back by downcasting. Attaching
free-form context, as anyhow's `.context()` does, belongs to the application. In a library it would hide the variant,
or make every consumer pay for the erased type.

Whether the library uses thiserror or writes the impls by hand is a small matter. thiserror (2.0.18) puts the impls on
your own type and shows none of its own, so changing either way breaks nobody. matra, a text tool of ours, took the
derive because it replaced about thirty-five lines and adds nothing public. slickit writes its registry error by hand,
because that enum is generic over the consumer's error type and, by our reading, the derive is awkward there.

## No strings, no `unwrap`

`Result<_, String>` is the quick way out of a function with two kinds of failure. The caller can then print it and
nothing else. matra flags any `Result` in library code whose error is `String` or `&str`, and exempts the application
tier and tests.

It flags `.unwrap()` and `.expect(` the same way. A panic in a library is a crash in the caller's process, and through
the Python binding an uncaught one ends the interpreter. The fix is `?` into a domain variant, or a type that says the
value cannot be absent. slickit keeps two `expect`s whose message is the proof that they cannot fire (writing into a
`String`, and serialising a type that always serialises). matra's rule would flag both. If one is kept, its message
states the proof so that a reviewer can check it. Restructuring is better.

## The enum's shape

Variants carry data, and the sentence is made from it: `InputTooLarge { limit, actual, what }`, `Io(#[from]
std::io::Error)`, `UnsupportedFormat(Format)`. The enum is `#[non_exhaustive]`.

matra adds a `kind()` method that returns a fixed string key for each variant. Its match has no wildcard, and a file
of cases pins the keys, so every language names a failure the same way, including one that cannot carry the enum
across. We recommend this from that one case. slickit's validator gives each finding a stable code, a JSON pointer, a
message and a remedy.

A string inside a variant deserves a second look. matra's `what: &'static str` names which size limit was hit, and
callers may start matching on its values. Making it an enum later is a major version. We found no guidance on when a
payload field should be a closed enum. matra documents the full set of values on the field; where callers will plainly
branch on it, we would start with the enum.

A variant that wraps a cause implements `source()`. slickit's registry error has a field named `source` and an empty
`Error` impl, so a handler printing the chain loses the cause. It is easy to miss because everything compiles.

Registering the same name twice is an error someone will meet. slickit offers last-wins and a panic. typetag records
the clash and fails when that name is decoded. `aces` asks for a refusal that names both claimants.

## Panics at boundaries

An adapter around native code converts a panic into a domain error, with `catch_unwind` around the call and the
message taken from the payload. Confining the dependency to that file is what makes this the only way in. Catching
does not repair what was interrupted (`markers.md` has a map that was unusable afterwards).

Safe Rust can still abort. pythonize 0.28 reads nested Python objects recursively with no depth limit and no `unsafe`.
An open issue reports a dict about a thousand levels deep crashing on x86 while the same code succeeded on ARM. A
comment there points to serde_json's remedy, a counter of remaining depth capped at 128. Bound the depth of anything
that recurses over input. slickit returns a parse error for deep nesting and has a test for it.

## Through a binding

matra maps each variant to a Python exception in one match without a wildcard: `ModelNotFound` to `FileNotFoundError`,
I/O to `OSError`, a broken contract to `ValueError`, parse and model failures to `RuntimeError`. The enum is
`non_exhaustive` outside the crate and still matched exhaustively inside, so a new variant stops the build until
someone chooses its exception.

slickit turns every failure into `ValueError` with the error's text, and its wasm binding returns the message as a
string. That is simpler, and a Python caller cannot tell two failures apart without reading the sentence. Map by kind
when callers will handle failures differently.

## Before moving on

- Does a rule flag `Result<_, String>` and `.unwrap()`/`.expect(` in library code, with the application tier and tests
  excluded, and has it been tried on a fixture (`layout-and-boundaries.md`)?
- Is the enum `#[non_exhaustive]`, every match on it inside the crate exhaustive, and `source()` implemented wherever
  a variant wraps a cause?
- Is the binding's mapping one exhaustive match, with a test that pins the keys across languages?
