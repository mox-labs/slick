# slick plugin

The slick kit for Claude Code:
- skills for designing components others build on, for implementing them in Rust, and for
  writing and checking slick manifests and flows;
- an agent that reviews an existing component independently;
- a mod that exposes the kit's checks and `slick` as tools;
- hooks: one states what the kit is for at the start of each session, one says what a file will
  pass on when component work reads or changes it, one asks the user once
  whether `slick` may be installed, and one keeps a local log of what the kit did.

How the parts fit, and why: `ARCHITECTURE.md`.

**Alpha.** Three skills: `aces` and `crafting-rust` (written), and
`composing-flows` (thin: it loads the guide the `slick` binary prints). The validate-on-save
hook is parked until an experiment decides whether it ships. `hardening-intent` left the
plugin on 2026-11-19: it is a general inquiry skill, with little in it about components, and a
catalog that carries its own intent skill would have two with the same trigger phrases
(`ARCHITECTURE.md` §9).

## The idea

Code is cheap to generate and costly to understand, so attention is what runs short when a person
and Claude build together. A component with a boundary that holds and a contract that can be checked
lets both of them build on it without rereading it, and thought spent on it once comes back in every
composition. The same is true of its faults: a component is copied as the pattern for the next one,
so a quiet defect in it spreads. The kit keeps an agent building components on a tested method rather than on its
first reading: design questions drawn from the software-design canon, checks that read the code
against the declared layout, and a review by a context that did not write the component. Each
check reports what it ran on, and one that did not run says so.

## The loop

1. **Design, in rounds.** `component.plan.json` at the component's root: who it is for, what would make it wrong,
   which changes are coming and where each lands, the things it deals in, its ports with who needs each
   operation, which ports others may implement, the domain, adapters and root, another division that was considered.
   `plan-check.py --new` prints a blank one with the reason for each field. Before anything is built Claude presses on
   it with changes, callers and outside authors, mends the weakest place and goes round again, until it is good enough by
   levels stated first. You read it and correct it. Where a choice is close and matters, `ix` can decide it by experiment.
2. **Build.** As Claude reads and changes files, a hook sets beside each one what it would pass on.
3. **Gate.** `component-gate.py` compares the code with the plan and says what comes next: keep
   building, go back to the plan because a fault survived its fix, or bring it to you after three rounds.
4. **Review.** Your tests, then `component-reviewer`, which has not seen the reasoning and answers what no
   program can.

The gate never says "pass". What has been measured so far, and how little it settles, is in `ARCHITECTURE.md` §9.

## Skills

| Skill | Status | Load it when | What it gives |
|---|---|---|---|
| `crafting-rust` | written | implementing or reviewing a Rust component: ports and adapters, the public surface, errors, PyO3 and wasm-bindgen bindings, pins, the release gate | the Rust shape of a settled component boundary, each claim carrying its standing in a verified corpus |
| `aces` | written | designing, extending or reviewing a component whose structure others will depend on: the things and their identity, boundaries, ports, the API and its types, extension points and registries, wiring and the construction graph, the layout, failure bounds, what belongs in a shared core, contracts a model reads and wires, built-in telemetry | a body that reasons through the work (collaborating on a component, where the work starts, thinking about a design, cutting, ports and types, extension points after xDS, wiring, layout, the ACES claims, the contract); the review questions in order, API before layout, in `review.md`; a page for each of adaptable, composable and extensible and one for antifragile, each following one component through its changes; layering and the core, model-readable contracts and observability from gated research (`layering.md`, `model-readable.md`, `observability.md`); checks for dependency direction (Rust, Python, TypeScript) and closed config types; semgrep and ast-grep rule templates, including telemetry placement; compiling the record's decisions into rules |
| `composing-flows` | thin | writing or changing a slick manifest or flow, or fixing a problem `slick check` reports | the route to the guide the `slick` binary prints (`slick --skill`) and the write, check, fix loop, so the text followed matches the binary that runs |

Status: *written*, complete on disk with every reference present; *thin*, a short skill whose
substance is loaded from the `slick` binary.

`slick --skill` is the tool's own guide, printed by the `slick` binary. It is not copied into
this plugin: `composing-flows` loads it, so the text followed matches the binary that runs.

```
skills/aces/
  SKILL.md                     the understanding, in prose: why components and slick, what each
                               brings, joining an existing seam, the loop, finding the parts,
                               boundaries, extension points, wiring, the ACES claims
  references/                  review (the questions, area by area, in order); record (the row and the
                               provenance marks); ontology, boundary, ports-and-adapters, interface,
                               types, extensions, composition-root; adaptable, composable, extensible and antifragile (why, one
                               component followed through its changes, weaker and stronger code); aces-claims,
                               design-loop (pressing on a design before it is built), untrusted-input, stress-and-decay (each
                               with its tests); layering, model-readable, observability
                               (gated research, each with its questions); checks (the checks, the ladder, the rule templates); sources
  scripts/plan-check.py        whether a component plan is whole and agrees with itself; --new prints one
  scripts/component-gate.py    the build against its plan: what is wrong, what survived, what comes next
  scripts/change-check.py      which parts a change really touched, and whether a port moved
  scripts/seam-check.py        faults in a file that spread to whatever is added to it
  scripts/layer-check.py       dependency direction from a JSON layer map (Rust, Python, TypeScript)
  scripts/closed-config.py     whether config types refuse unknown fields (pydantic, dataclasses,
                               msgspec, serde; zod at a weaker rung)
  scripts/tests/               vectors for the scripts and for every rule template
  templates/                   semgrep rules (Python) and ast-grep rules (Rust) for closed config types,
                               last-wins registries, framework types in ports and the OpenTelemetry SDK
                               outside the root; sgconfig.yml
  examples/                    two real layer maps (slick's crate and matra) and one plan, read back from slick's
                               kernel at 5cccbc1 by Claude, not written before it was built
skills/composing-flows/
  SKILL.md                     the route to the guide the `slick` binary prints, and the write, check, fix loop
  references/                  nesting-and-loops (when a flow holds another, loops or retries)
skills/crafting-rust/
  SKILL.md                     the understanding, in prose: the surface others depend on, the seams to
                               Python and TypeScript, ports as traits, errors, config, markers, pins,
                               evidence; hand-offs
  references/                  review (the steps as questions, the quick reference, what fluent Rust
                               gets wrong); ports-and-adapters, layout-and-boundaries, public-surface,
                               errors, config-and-composition, markers, bindings, pins-and-publication,
                               testing-and-measurement; sources (with the label key)
  examples/                    verbatim excerpts from matra and slickit, each with its path and commit
```

## Agents

| Agent | Role |
|---|---|
| `component-reviewer` | reviews an existing component in a fresh context that did not write it: reconstructs the design from the code (marked inferred), runs the bundled checks and every `aces` review question, and returns a findings record (scope and commit, check results with their rungs, failures with file and line and the direction of each fix, what is insufficient, what would change each verdict, an order of fixes). It never edits code. Runs on Opus and preloads `aces`. |

## Hooks

A `SessionStart` hook prints `hooks/framing.md` into the session. It states what the kit is
for and when each skill loads, in plain terms: `aces` before designing,
structuring or reviewing a component others will depend on; `crafting-rust` before implementing
or reviewing Rust; `composing-flows` before writing or changing a slick manifest or flow. It
also says why: answering straight
from prior knowledge is the experiment's untested arm. On blind prompts this framing, not the
descriptions, is what made the skills load reliably (see Evals).

A `PostToolUse` hook, `scripts/seam-hook.py`, runs the seam check on a source file when Claude reads
or changes it, but only once `aces` or `crafting-rust` has loaded in the session or where a
`component.plan.json` sits above the file. With a plan it also says when an edit reaches past the
plan. It speaks once per finding, runs nothing from the project, blocks nothing, and keeps only which
findings it has said, under `~/.local/state/slick-plugin/`.

## Install consent and telemetry

At session start the plugin looks for `slick` on PATH (`slick --version`). If it is missing, or
older than `0.4.0-alpha.1`, Claude asks you once whether it may install it, and says what that
enables and what declining means:
- Installing: real verdicts from `slick validate`, `check` and `search`.
- Declining: the skills still work; every slick check is reported "not run" with its reason, the
  contract is recorded as pending, and nothing is reported as passing.

The plugin never installs anything itself, and the decision is yours alone: it is kept for all
your projects in `~/.local/state/slick-plugin/consent.json` (`$XDG_STATE_HOME` if set), outside
every repository. No file inside a project is read as a setting, so a cloned repository cannot
claim you agreed or supply a command. Claude records your answer with `slick-hooks.py consent
set no|ask|yes --checkout DIR`.

The alpha is not tagged yet, so the only command offered is
`cargo install --locked --path <DIR> --features cli`, where DIR is the absolute path of your local
slick checkout (it must hold a `Cargo.toml` naming the package `slickit`). The hook builds the
command itself; Claude shows it to you and asks again before running it, even if you said yes
in an earlier session. Once `v0.4.0-alpha.1` exists the git form
`cargo install --locked --git https://github.com/mox-labs/slick --tag v0.4.0-alpha.1 --features cli slickit`
is offered instead.

**Telemetry.** While the plugin is on, a local log, under
`~/.local/state/slick-plugin/telemetry/` (one file per project), records which `slick:` skills
loaded, which slick checks ran or did not (the tool, rung, verdict, problem codes, the
class of not-run reason) and which `slick <verb>` commands ran with their exit code, with the
project's path. It never records tool inputs, file contents, command arguments, environment
values or messages, and it never leaves your machine. Turn it off with
`python3 -I scripts/slick-hooks.py consent telemetry off` (or `SLICK_TELEMETRY=off`). Read it with
`python3 -I scripts/telemetry-report.py [--session latest] [--all-projects]`. Run both from the
plugin's folder. The consent is read at each session start and before anything is logged. Tests: `uv run --with pytest python -I -m pytest scripts/tests`.

## Needs

Python 3.10 or newer as `python3`; 3.11 to record a slick checkout. On an older one the affected checks say they did not run.

## Mod

`mod/register.tsx` (TypeScript, loaded by Claude Code directly; needs 2.1.286 or later) registers
seven tools whose results are the checks' own JSON plus the rung that ran:

| Tool | Runs | Rungs |
|---|---|---|
| `mcp__slick__slick_validate` (`file`), `slick_check` (`flow`, `catalog`), `slick_search` (`catalog`, `kind`, `role`) (prefix `mcp__slick__`) | `slick validate`, `check --catalog`, `search --catalog --kind [--role]` (0.4.0-alpha.1 CLI; JSON on stdout, exit 0 pass, 1 problems, 2 could not run) | `slick` on an absolute PATH entry → not run (no `cargo run`: a repository's build config and `build.rs` run code) |
| `mcp__slick__aces_component_gate` | `component-gate.py` | python3 → not run |
| `mcp__slick__aces_layer_check` | `layer-check.py` | python3 → not run |
| `mcp__slick__aces_closed_config` | `closed-config.py` | python3 → not run |
| `mcp__slick__aces_rule_templates` | the rule templates in `templates/` | `semgrep` (Python rules) or `ast-grep` (Rust rules) on PATH → not run; a semgrep run that scanned no file is could-not-run |

Status is `clean`, `findings`, `could-not-run` or `not-run`; a pass is never reported without a
verdict. The list counts problems, and search's matches. `/slick-checks` opens a pane of this session's results (text when no pane can be
drawn). The tools answer their own calls, so they skip the permission prompt: their bound is in
the code (a fixed argv per tool, no shell, paths refused outside the working directory). Tests:
`claude plugin test .` (24), plus `bun test ./mod/tests/slick-e2e.spec.ts`, which runs the real binary this repository builds and skips, saying why, when it is absent. Without mods the skills call the scripts with `python3 -I` and
lose only the pane.

## Checking the plugin itself

`python3 -I scripts/check-plugin.py` fails when the framing, the README and
`ARCHITECTURE.md` §2 disagree on the skills, when a SKILL.md names a file that does not
exist or leaves a reference unnamed, when an agent preloads a missing skill, or when a
script's vectors fail. Then `claude plugin validate --strict .`.

## What the kit refuses

- To assert what the user meant: it proposes readings; the user commits.
- To treat fluency as warrant: a reason earns its conclusion by surviving the named defeats.
- To stop on its own say-so: a stop is a recommendation with its reason.
- To paraphrase the user into the log.
- To fill a missing anchor with inference, or to call a negative observed without its search.
- To invent components or examples.

## Install

The marketplace `slick-local` is this repository's `.claude-plugin/marketplace.json`.
`/plugin marketplace add <path-to-slick>` then `/plugin install slick@slick-local`.

## Evals

Two eval directories:
- `evals/`: routing (below).
- `evals-gnx/`: behaviour. Eleven cases on real code (gnx at `c5816fb`, x.uma at
  `dca83b81`), each a request in a user's voice that does not name the defect, graded by
  whether the answer finds the defect and proposes the right repair. Run with
  `--ablation with-without` to score the plugin against the bare agent. The fixtures are private
  code, kept out of git, and regenerated by `evals-gnx/tools/build_fixtures.py`. See
  `evals-gnx/README.md`.

`evals/` holds routing cases: a skill must fire on a prompt it owns, and not on an unrelated
question, a fully specified task or another skill's prompt. Prompts state their situation in
full, since the eval workspace is empty. Run:
`claude plugin eval . --ablation none --runs 1 --no-publish`.

Three sets:
- `route-*`: written by each skill's author; in-sample. They include the boundary probes (a
  sibling must stay silent; a TypeScript or npm question must not load `crafting-rust`).
- `holdout-*`: 18 prompts written by an agent that never saw the skills. The `aces`
  description was later revised from a brief written after these were read, so for that skill
  this set is no longer blind.
- `holdout2-*`: 18 further prompts, written blind, across eight languages and domains. This is
  the fair set.

The two holdout sets are not published. A blind prompt tests routing only while nobody who
writes a description has seen it, and a public repository is read by people and models alike.
They live in `evals-holdout/`, outside git, on the maintainer's machine, and run with
`claude plugin eval . --eval-dir evals-holdout --ablation none --runs 1 --no-publish`. The
table below names them so the results can be read; it does not give their prompts.

Measured on 2026-10-12 with Sonnet, two runs per prompt, on `holdout2-*`: with descriptions
alone, `aces` 11/16, `crafting-rust` 5/6, `hardening-intent` 4/8; with the session
framing above, 16/16, 6/6 and 8/8; no skill loaded on any negative in either case. `route-*`
passed 22/22 on one run with the framing. Small samples: a direction, not a rate.

Measured again on 2026-12-29 with Sonnet, one run each, after the `aces` description
changed: the `route-aces-*` and `route-crafting-rust-*` cases passed 20 of 21, two of
them new (`finding-ports`, `who-may-add`). The one that failed, `none-api-before-design`, expects the
question to go to `hardening-intent`, which has left the plugin; on 2026-12-31 it became `api-before-design`
and expects `aces`. The blind sets were not rerun.

The table below describes the first two sets. Its rows that expect `hardening-intent` are cases
for a skill that left the plugin on 2026-11-19; they fail against this plugin until they move
with it, and `composing-flows` has no case yet.

| Case | Situation | Expected |
|---|---|---|
| `route-aces-finding-ports` | a new service: its pieces, and which conversations deserve an interface | `aces` |
| `route-aces-who-may-add` | other teams want to contribute; which parts to open | `aces` |
| `route-fuzzy-ask` | a one-line ask with no cue word | `hardening-intent` |
| `route-api-before-design` | pinning down what slick's API should be before designing it | `hardening-intent` |
| `route-understand-before-change` | understanding matra before changing it; the code is not present yet | `hardening-intent` |
| `route-odd-retry-loop` | why an odd retry loop might exist, before deleting it | `hardening-intent` |
| `holdout-hardening-intent-1` to `-5` | a vague feature ask, a "one-flag" ask, a system just inherited, a leftover to delete, a format decision others will build on | `hardening-intent` |
| `route-crafting-rust-port-adapters`, `-published-surface`, `-pyo3-binding`, `-wasm-binding`; `holdout-crafting-rust-1` to `-4` | ports and adapters in a crate, a first publication, a Python binding, a wasm-bindgen binding, an error type, a settings loader | `crafting-rust` |
| `route-crafting-rust-none-boundary`, `-none-rust-in-passing` | a language-neutral boundary question, once with Rust mentioned in passing | `crafting-rust` must not fire |
| `route-crafting-rust-none-ts-adapter`, `-none-npm-semver` | a port and adapters in a TypeScript service; a semver question on an npm library | `crafting-rust` must not fire |
| `route-aces-api-growth`, `-boundary-decision`, `-composition-root`, `-failure-bounds`, `-new-layout`; `holdout-aces-1` to `-5` | an interface that must grow, a boundary choice, where wiring lives, what bounds a failure, a new layout, swapping a store | `aces` |
| `route-aces-none-specified` | a fully specified small Rust function | `aces` must not fire |
| `route-aces-api-before-design` | settling what an API takes, returns and refuses, before code | `aces` |
| `route-aces-none-ci-failure` | a test that fails only in CI | `aces` must not fire |
| `route-none-unrelated`, `holdout-none-1` to `-4` | unrelated questions and fully specified small tasks | no kit skill |
| `route-none-specified-task` | a fully specified small Python function | `hardening-intent` must not fire |

## Provenance

Distilled from published work on software design and from the source of public Rust crates, put in terms of building components.
Each skill carries what it needs; `sources.md` in `aces` and in `crafting-rust` lists the works and says how far to trust them.
Examples use real components only.
