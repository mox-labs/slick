# Tests that verify requirements, and the cost claims that may be made

Open this when asking whether a test proves what it is meant to, or whether a claim about speed or safety may be
stated. Most of it is practice from our own crates and has not been compared with other ways of working.

## Requirements, not implementation

A test written from the code agrees with the code. slickit keeps its requirements as pairs of files: an artifact, and
what must be found in it, with the status, how much was checked, the exact set of finding codes and words that must
appear in a message. They ship with the crate, so another implementation can run them. One case cannot be a file, a
resolver that lies, and it is a unit test.

A verdict says how much it covers. slickit's is `values-checked`, `type-match-only` or `schema-unresolvable`, and
looking harder can turn a pass into a failure and never the reverse. The number of findings is capped, with a mark
when it was cut, so that a small hostile input cannot produce an endless report. A test that asserts a pass without
its coverage asserts less than it seems to.

Each finding of slickit's security review has a test that would show it. Behaviour that is known to be wrong is pinned
as it is, so the fix has to turn that test round on purpose.

Judge with something that does not share the author's mistake. slickit compares its graph code with petgraph, used
only in tests. Its wheel smoke computes a digest in Python and compares it with Rust's.

Every boundary rule in matra has a line it must flag and a line it must allow, and these run before the scan.
Generated output is committed and compared in CI, as cargo-util-schemas does. If you publish such output, publish the
test too.

A branch can exist, and tests can exist, and the requirement still be untested. pythonize 0.28 routes `bytearray` to a
function that rejects it, and no test constructs one (`bindings.md`). Its errors work with `serde_path_to_error`, and
only a test says so. List the inputs the contract names and look for each in the tests.

## Checks that cannot fail

A new test is green on the first run, which is also how a broken test looks. Make the requirement false and watch it
fail. For a rule, the fixture does this. For a fix, the old test turned round does. Three checks in our own research
tooling could not fail, and reading their code had not shown it (`layout-and-boundaries.md`).

An explanation needs the same treatment. In the same work we named the wrong mechanism three times from careful
reading, once by trusting the maintainer's comment. Building the crate and deleting the suspect took under a minute
and showed it made no difference. To claim why something is slow or wrong, remove the cause and look again.

When an answer about a crate comes to mind quickly, it is often the well-known headline, and the mechanism is
different. When we asked models about wasm-bindgen and wit-bindgen without the source, the general statement was right
and the mechanism behind it wrong. One search in the source settles it.

## Performance and safety claims

A cost claim needs something that was run and a control beside it: the same path without the suspected cause. It is
stated as a verdict against a threshold ("slower above half full"), with the machine and the input, and a threshold
chosen after the runs is said to be so. A timing copied without those misleads on the next machine. These pages give
no timings for that reason.

The control often exists already. In x.uma, a second entry point over the same boundary did no property lookups and
cost far less. That named the cause without a profiler (`bindings.md`).

Predictions go wrong even with care. Before measuring copies between hash maps we wrote down six predictions, and at
least four were partly false, our first mechanism among them. indexmap's maintainer was right that its map stays
memory-safe after a caught panic, and only running it showed us that the map is then nearly unusable (`markers.md`). A
safety property read from source is a reading until it has been run.

Measure before adding a fast path as well. regex already optimises literals itself.

## Test tools

We have no checked findings about the usual harnesses (insta, trycmd, snapbox, proptest, quickcheck,
wasm-bindgen-test, loom, miri), so take their use from their own documentation. What is here is about what a test
should assert.

## Before moving on

- Does each requirement in the contract have a test that fails exactly when the requirement is false, and has at least
  one been watched failing?
- Does every published verdict or report carry its coverage and its bound?
- Does every stated cost or safety property point to something that was run, with a control? If not, is it stated as a
  reading?
