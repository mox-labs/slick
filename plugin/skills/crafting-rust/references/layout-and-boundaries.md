# Crate layout that keeps dependencies pointing inward, and checking it

Open this when deciding where modules and crates go so that nothing outer is reachable from anything inner, and how a
machine checks it. The worked cases are two crates of ours, matra and slickit, and one crate's choice is not a rule.

## The shape, in one real crate

matra is a single crate. `src/domain.rs` is innermost: it depends on `serde`, `thiserror` and `std`, and imports
nothing from the rest of the crate. Four port modules import only the domain, and adapters sit in submodules of their
port, behind feature flags. Pure computation (`metrics/`, `extraction/`) imports the domain and one shared utility
module, so it runs with no model loaded, for someone who parsed elsewhere. `src/lib.rs` is the composition root.
`src/cli/` is the application tier and may reach only the public surface, so that a command line cannot become a
second place that knows the wiring.

Rust has no directional import control between modules of one crate, so the compiler enforces none of this except what
a build without default features happens to catch. Eight written rules hold the layout: seven are checked by regular
expressions with fixtures and one by compiling. Each rule says where it applies, why it is drawn there, what the check
catches and what a reviewer still has to look for.

One of them keeps `tracing` out of the domain and the ports. A domain type that emits spans has an opinion about the
host's subscriber, and a port that traces forces it on every implementor. matra adopted the rule in advance; it does
not depend on `tracing`. Traces come from adapters and the root, and the domain reports through its typed errors (`errors.md`).

## The check, and the ways a check can lie

A boundary check that scans nothing passes. matra's `check-boundaries.sh` runs four steps, each built to fail loudly:

1. **Path scopes.** Every path a rule is limited to must name a tracked file or match one. A rule scoped to a file
   that has moved scans nothing. This step runs in the commit hook too, since the hook is what commits the move.
2. **Rule tests.** Every rule has a fixture with at least one line it must flag and one it must allow, and `semgrep
   --test` passes on the pair. The pairs are listed by name, because the tool's discovery skips dot-directories and
   reports no tests with exit 0.
3. **The scan**, with findings as errors.
4. **Coverage.** The scan must have read every tracked Rust file under `src/` with no tool error, because the tool
   drops files quietly (a size cap, a default ignore list) and reports a rule that timed out as an error and not a
   finding.

It refuses to run outside the root of a git work tree, where its paths would match nothing. Every finding names the
rule, the reason, the fix and the page to read. The rules are regular expressions because syntax patterns missed brace
groups and paths deeper than the pattern, and a Rust-language rule skips any file the parser rejects with only a
warning. Exceptions are negative lookaheads inside the expression. A filter applied afterwards rejects the first match
on a line and does not go on to the next.

In our own research tooling we found three checks that could not fail: one skipped its own test, one cut off its
output and reported success, one gave the same score to everything. All three were found by breaking what they guarded
or by looking at the spread of their results, and none by reading the code. So break the thing a new check guards and
watch it fire.

## When to split a crate

A split is being proposed because it would look cleaner. What a separate crate can buy is stability for people
outside: a small trait, published apart from any implementation, with a stated promise to hold still. tower-service
and tower-layer stayed at 0.3.3 through four major series of tower, with no runtime dependencies and `#![no_std]`, so
a crate that only implements `Service` was untouched by tower's breaking releases. tracing-core, with no required
dependency, has kept the ten required methods of its `Subscriber` unchanged through 0.1.x, while the macros above it
change about four times as often.

Both halves are needed, and real crates often have one. schemars 1.2.2 publishes its macro apart and keeps the trait
in the main crate. kube-core 4.2.0 is its own package and moves in lockstep with kube. typify's three crates (0.7.0)
share a version because a proc-macro crate cannot export ordinary items. cargo-util-schemas (0.14.3) keeps semver
carefully for a set of types and holds no trait at all. Each is a reasonable choice, and none insulates an
implementor.

So we split when outside implementors exist who need to pin independently of the main crate's churn. That trigger is
our judgment. A crate split out with no written stability promise buys little.

A feature flag does less than a split. Turning one off shrinks what a consumer compiles and does not protect them from
a breaking release. It can mark a surface as outside the promise: cargo-util-schemas names its one feature
`unstable-schema`.

## Workspace members and what is published

slickit once listed `default-members` without its two binding crates. The root test gate never compiled them, and a
wheel shipped that could not be imported. Now `members` lists all three with no `default-members`, and the release
runs `cargo test --workspace --all-features` and imports the built wheel. x.uma, another crate of ours, leaves its
bindings out of `default-members` and tests them through the Python toolchain. That can work where such a gate exists;
we prefer the first because we have seen the other fail.

The published file set is worth writing down with reasons. slickit uses an allowlist anchored at the root, because
cargo matches patterns as gitignore does and a bare name matches at any depth; an unanchored entry once made the
package grow. matra uses an `exclude` list with the reason for each entry.

slickit's command line is a binary behind a feature with `required-features`, so clap never enters a library
consumer's dependency graph. Its manifest module and that module's dependencies sit behind one additive feature, with
`default = []`.

## Before moving on

- Does a checker with the four steps run from the task runner, the commit hook and CI?
- Does CI compile `--no-default-features`, on every target the crate claims? matra compiles `wasm32-unknown-unknown`
  with and without an optional adapter.
- Is `unreachable_pub = "warn"` set under `[lints.rust]`, so that a `pub` nobody can reach is reported?
