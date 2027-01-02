# Deterministic checks

A defect a rule can find should be found by the rule, on every change, rather than by a
reviewer who might be tired, new or a model on its first reading. A rule written once keeps
paying; a review finding is paid for again each time. This reference covers the checks the
skill ships, the ladder they run on, and rule templates a project can adopt into its own CI.

## Contents

- The shipped checks
- Tools that see what these cannot
- The ladder: what runs when a tool is missing
- Rule templates for semgrep and ast-grep
- Adopting a template
- Writing a new rule
- From the design record to rules
- Limits

## The shipped checks

Paths are from the `aces` skill's folder, the one this page's `references/` sits in. Python 3.10 or newer.

| Check | Command | Judges |
|---|---|---|
| the plan | `python3 -I scripts/plan-check.py PLAN.json [--json]`; `--new` prints the guide and a blank plan | that `component.plan.json` is whole and agrees with itself: every misfit has one way to be settled and one part answering for it, no loop among parts, every port with what always holds there, another division considered |
| the build against the plan | `python3 -I scripts/component-gate.py PLAN.json [--json]` | the plan check, the dependency check with its rules read from the plan, and the seam check (not `closed-config.py`, which also reports the types nobody could judge: run it beside this), over the files the plan names; each port's operations in the code against those the plan gives a user; what survived since the last round; what to do next. It lists the plan's tests and the project's own tools, and runs neither |
| what a change touched | `python3 -I scripts/change-check.py PLAN.json --before DIR [--change ID] [--json]` | two copies of a component: the parts edited, files outside every part, and each port whose operations or signatures moved; with `--change`, whether it landed where the plan said |
| faults that spread | `python3 -I scripts/seam-check.py FILE... [--root DIR] [--json]` | config types that drop unknown fields, registries that replace in silence, a technology imported into a port, and in Python imports of another package's private modules and decisions made by reading an error's text |
| dependency direction | `python3 -I scripts/layer-check.py MAP.json --root DIR [--json]` | that every import points the way the layer map allows: Python by AST, Rust and TypeScript by tokenizer; `--help` prints the map format; `examples/` holds real maps |
| closed config types | `python3 -I scripts/closed-config.py ROOT [--glob G]... [--name REGEX] [--json]` | that types named like configuration refuse unknown fields: pydantic, dataclasses, msgspec, serde; zod reported `degraded` |

All use only the Python standard library and print JSON that names the rung that ran. Exit 0 means no findings, which is less than clean when `questions` remain: a port the gate or the change check could not find by name is listed there as not compared. 1 is findings, and 2 means the check could not run or did not judge every file (a dead
glob, an unparsable file, a scanned file no layer claims). With the plugin's mod loaded they are
also tools, `mcp__slick__aces_component_gate`, `mcp__slick__aces_layer_check` and
`mcp__slick__aces_closed_config`, whose results add the rung. Their vectors are in `scripts/tests/`.

A hook runs the seam check on a file as it is read or changed, while component work is under way (a
crafting skill has loaded, or a plan sits above the file), and says each finding once a session. The
standalone layer map is still the way to check a tree that has no plan.

## Tools that see what these cannot

The checks above read shapes in one tree at one moment. Whether a change breaks someone who already
depends on the component is a comparison of two versions, and a tool that understands the language
answers it best. The gate lists each one the project has a use for, and says when it is not installed.

| Question | Tool | Note |
|---|---|---|
| does this Rust change break a caller | `cargo semver-checks` | compares with the published crate, or with `--baseline-rev` |
| does this Python change break a caller | `griffe check PACKAGE --against REF` | defaults to the latest tag |
| does this proto change break a reader | `buf breaking --against REF` | |
| the project's own rules | `semgrep`, `ast-grep`, import-linter, tach, dependency-cruiser | run whichever the project has configured |

Some of these build the project, which runs its code, so they are run by Claude under the person's
permission and never by a hook or a tool of this plugin. Between the two pattern engines, ast-grep
answered in 0.02 seconds on one file and semgrep in about 2 on another (one run each), which suggests
ast-grep for every edit and semgrep for a gate or CI.

## The ladder: what runs when a tool is missing

A check is a question; each tool that can answer it is a rung, tried in order, and the result
names the rung that answered. A rung exists only where it adds a language or precision.

| Question | Rungs, in order | What a lower rung loses |
|---|---|---|
| dependency direction | builtin → the project's own import linter (import-linter, eslint-plugin-boundaries, cargo-deny's bans) → none | none: the area's manual question (`review.md` area 6) |
| closed config types | builtin → a project rule from `closed-config-*` below → none | TypeScript at builtin is zod object literals only |
| duplicate registration | builtin (`seam-check.py`) → a project rule from `registry-last-wins-*` below → none | builtin reads functions named `register` or `register_*` (any `register…` in Rust and TypeScript) only; none: extensions TX13 asked by hand |
| framework type in a port | builtin (`seam-check.py`, a fixed list of packages) → builtin layer map with the framework as a forbidden layer → `framework-type-in-port` below → none | the template sees imports only, not re-exports |
| telemetry installed outside the root | `otel-sdk-outside-root` below → none (the builtin map cannot split a package's API from its SDK in Python) | none: `observability.md` TO1 asked by hand |

semgrep and ast-grep are never required. A check that did not run is reported as not run, never
as a pass, and the question it would have answered is asked by hand.

## Rule templates for semgrep and ast-grep

Under `templates/`. Each was written from a real defect or a real component's recorded
decision, has a fixture it must flag and one it must pass (`scripts/tests/fixtures/rules/`),
and runs in `scripts/tests/test_rule_templates.py`, which skips a rule whose tool is not on PATH
and says so.

| Template | Tool | Flags | Passes |
|---|---|---|---|
| `semgrep/closed-config-pydantic.yml` | semgrep (Python) | a pydantic model named `*Config`, `*Settings` or `*Options` without `extra="forbid"` | `ConfigDict(extra="forbid")` or the dict form |
| `semgrep/registry-last-wins-python.yml` | semgrep (Python) | `register()` (or `add`, `register_*`) assigning into a mapping with no duplicate check | a check by `in`, or by `.get()` before assigning |
| `semgrep/framework-type-in-port.yml` | semgrep (Python) | a module under `ports/` or `domain/` importing a listed framework or provider package | imports of the domain's own modules |
| `semgrep/otel-sdk-outside-root.yml` | semgrep (Python) | an `opentelemetry.sdk` or `opentelemetry.exporter` import, or a call installing a global tracer, meter or logger provider, outside the root paths | API imports (`opentelemetry.trace`, `.metrics`, `.context`) anywhere; the SDK under the root |
| `ast-grep/closed-config-serde.yml` | ast-grep (Rust) | a struct named `*Config`, `*Settings` or `*Options` deriving `Deserialize` without `#[serde(deny_unknown_fields)]` | the attribute present, in any order among the struct's attributes |
| `ast-grep/registry-last-wins-rust.yml` | ast-grep (Rust) | a bare `insert` statement in a `register*` function, or into a field named like a registry (`factories`, `codecs`, `handlers`, `plugins`) | a function that checks `contains_key` first; code that inspects the returned `Option` |

What they found on real code shows how to read a hit. The Rust registry rule reported slick's
`register`, which is documented as letting the last one win, and four registrations in another
project, x.uma, each a bare `insert`. It passed slick's `register_unique`, which panics on a duplicate.
The pydantic rule reported one config with no `extra` setting, and two options types
left open on purpose. The first version of the Python registry rule flagged a registry that does refuse
duplicates, by a `.get()` before assigning; that false positive is now a pass fixture. The telemetry
rule reported nothing in matrix, which runs agents and models, and two deliberate placements elsewhere, where the
provider is installed by a function in an adapter module that only the command or root calls
(`observability.md` §6).

## Adopting a template

1. Copy the rule into the project: semgrep rules into a directory such as `.semgrep/`, ast-grep
   rules into a `rules/` directory named by an `sgconfig.yml` (`ruleDirs: [rules]`).
2. Edit what each template marks as editable: the type-name regex, the registry field names, the
   framework list, the port paths.
3. Add the project's own flag and pass cases, taken from its code: the defect as it was, and the
   fix.
4. Run it over the whole tree and read every hit before turning it on in CI. A hit that is
   deliberate (an options type left open on purpose) gets an inline suppression with its reason
   (`# nosemgrep: <id>` and a comment; ast-grep's `// ast-grep-ignore: <id>`), so the decision is
   visible where it was made.
5. In CI: `semgrep scan --config .semgrep/ --error --metrics off` and `ast-grep scan`, failing
   the build on a finding.

Two behaviours of semgrep catch people out. Its default ignore list skips paths under `tests/`,
and inside a git repository it scans only tracked files, so a new file is not scanned until it is
added. Both silently shrink what was checked; `--json` reports the scanned paths, and a CI step
can assert the count.

## Writing a new rule

Start from a real defect, not an imagined one. Write the flag fixture from the defect as it
appeared and the pass fixture from its fix, then run the rule over the real tree and read every
hit. A false positive becomes a new pass fixture and the rule is narrowed; a miss on a known case
becomes a new flag fixture. A rule that has never been run on real code has been tested only
against its author's expectations.

## From the design record to rules

The record (`record.md`) and the layer map hold decisions, and a decision that has a syntactic
shape can be checked on every change instead of re-argued at every review. The work is to name
the shape the decision forbids, the place it is allowed, and the reason, and to carry all three
into the rule, so that a hit explains itself and leads back to the decision.

**A layer of the map is already a rule.** Each layer's `files` are the paths a rule covers, its
`allow` list the import roots it accepts, its `forbid` list the names it refuses, and
`layer-check.py` runs them. A project whose CI runs semgrep rather than the script can compile
the same map into rules. matra, a text tool of ours, does: one semgrep rule is its domain layer's allow
list, and another is the `forbid: ["tracing"]` of `examples/matra-layers.json`. What it learned on
the way, for Rust:

- Write regex rules (`languages: [regex]`). semgrep's Rust patterns miss brace groups and deep
  paths, and skip a file the parser rejects with only a warning.
- Put an allow list in negative lookaheads inside the regex. A `metavariable-regex` filter rejects
  the first candidate on a line and does not go on to the next.
- Skip comment lines in the positive regex, and keep `pattern-not-regex` for ranges that a finding
  sits wholly inside, such as a `#[cfg(test)]` module.

Compile to a rule as well when a decision is finer than an import root, as the telemetry decision is.

**A decision in the record becomes a rule** when its claim says where something may or may not
appear. The steps:

1. Write the decision's shape (an import, a call, a missing attribute), the paths it is allowed
   in, and the remedy, and put the record row's reason in the rule's `message`.
2. Write the flag fixture from the shape as it appeared in real code, and the pass fixture from
   the place the decision allows it, under `scripts/tests/fixtures/rules/`.
3. Add the rule to `EXPECT` in `scripts/tests/test_rule_templates.py` with the exact
   `(path, line)` pairs it must report, and a test method; the test fails on any other hit.
4. Run it over the whole tree and read every hit, as under "Adopting a template". Check the
   tool's `errors` too: a file the tool could not parse was not judged.
5. Name the rule id in the record row's evidence, and the row in the suppression comment of any
   deliberate exception, so each leads to the other.

The worked case is `otel-sdk-outside-root`. matrix decided that a library uses the telemetry API and
only the application installs the SDK. That has a syntactic shape: an SDK or
exporter import, or a provider installed, outside the root. The pass fixture is matrix's own
shape (the observer adapter importing the API, the root importing the SDK inside the function an
application calls). The flag fixture is an SDK import and a provider installed in an adapter module. Another
of our components does that deliberately, and a project holding matrix's decision would flag it. The builtin layer check
could not express it: it reads `from opentelemetry import trace` as a reach to `opentelemetry`,
so no allow list admits the API and refuses the SDK.

A decision with no syntactic shape (that each option exists because a policy truly varies, that
a loop's feedback depends on state already written) stays a review question; writing a rule for
it would check a name and claim a behaviour.

## Limits

These rules are syntactic. They see names, imports and statement shapes, not intent: an options
type left open on purpose and one left open by mistake look the same. A name heuristic misses a
registry whose method or field is named otherwise, and a structural rule misses a duplicate
check written in a form it does not know. So a hit is a question to put to the collaborator, and
a clean run says only that these shapes are absent. The design questions in `review.md` still
stand.
