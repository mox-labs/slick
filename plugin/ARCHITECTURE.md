# The slick plugin's architecture

The plugin is a component like any other, so it is designed by the procedure it ships
(`aces`). This file is that design. It decides where things go; the README says
what the plugin offers. Nothing here is ratified. Each row's standing is given: **principal** for
the principal's own rulings, **measured** for an eval result, **proposed** for the rest. Paths under `scratch/` name records kept on the
maintainers' machine; they are not in this repository.

It builds on the skill architecture of 2026-10-12 (`scratch/plugin-architecture-2026-10-12.md`,
revision 3, tested by inquiry in `inquiry/slick-kit-skills/`): skills named by the caller's task,
each body of knowledge a reference inside the skill that needs it, API design a reference of
`crafting-aces` (the principal's entry 010), since renamed `aces`. That revision deferred mods; this one adds them.

**Done means** (principal, 2026-12-14): the plugin helps build and review ACES components, whoever's
they are. gnx was its first use and stays its acceptance case (§7), not its scope.

## 1. The claim

The plugin (X) keeps an agent building components on a tested method rather than on its
first reading (Y: for the agent, and for the user who builds on what it makes), against:

- new skills, checks, languages and cases being added;
- the user's machine lacking any optional tool;
- Claude Code's plugin format changing (W).

The measures (M):
- routing holdouts: the right skill loads, and no other;
- behaviour cases, scored with and without the plugin: the kit catches a known defect that
  the bare agent misses;
- every check reports the tool it ran on.

**Why it is shaped this way.** Three rewrites of the skill's text left one result unchanged (§9): the
skill loads, no reference is opened, and a fault in the seam being extended goes unnoticed. So the
work is divided by what each means does well. Text carries the reasons, checks carry the rules and
speak when a file is read or written, and the loop (§4b) joins them (proposed, 2026-12-29).

## 2. Stages: the router

A skill is divided from another by what would change it, and not by the step of the work it serves
(principal, 2026-12-29, from Parnas). What makes a good boundary, how Rust expresses one, and what the `slick` binary accepts change
for different reasons and have a skill each. Finding a design and pressing on it change together, so they share one. How one contract crosses
Rust, Python and TypeScript is a fourth such matter: it sits in `crafting-rust`'s bindings for now and is to
move to a skill of its own. The plan is what the parts have in common, so a field is added to it only when something fails without one.
"Stage" below is the older word for a skill's place in the router.

Skills are cut by the **task the agent is doing**, never by topic (principal, 2026-10-26: skills
scoped to domains; extensions and types fold into design). Each stage is one skill.

| Stage | Skill | Loads when | Hands off to |
|---|---|---|---|
| design | `aces` | designing, structuring, extending or reviewing anything others depend on, an extension included: boundaries, ports, extension points, types at boundaries, wiring, the API, layering and the core, observability | `crafting-rust` to implement; `composing-flows` to write the manifest or flow; an intent-hardening skill, where one is installed, when the ask is unclear; the `component-reviewer` agent for an independent review of an existing component |
| implement (Rust) | `crafting-rust` | implementing or reviewing Rust, or its Python or TypeScript bindings | `aces` when a boundary is unsettled |
| compose | `composing-flows` | writing or changing a slick manifest or flow, nesting or looping one, or fixing what `slick check` reports | `aces` when a needed component does not exist |

**The router is two parts with one source.**
- Each skill's `description` is its contract, written in the plugin-dev form: third person,
  trigger phrases, one why-clause.
- `hooks/framing.md` is printed at session start and names every stage.

Measured 2026-10-12 on the blind `holdout2-*` set: descriptions alone routed `crafting-aces` (now `aces`)
11/16 and `hardening-intent` 4/8; with the framing, 16/16 and 8/8, with no false loads in
either condition. So the framing is load-bearing, and it is the router.

The framing is router text, so it stays directive, in the plugin-dev form, like the
descriptions; only skill bodies take the constitution's form (measured 2026-10-26: a reasoned,
softer framing lost `holdout-hardening-intent-5` and `holdout2-aces-6`, 0 of 3
each; the directive text restored both, 3 of 3).

**The stage table above is the source.** Two things must follow it and must not drift
(case X1, one source of truth, applied to ourselves):
- `framing.md`;
- the README's skill table.

`scripts/check-plugin.py` fails if they disagree (proposed).

Skills never route to each other by loading one another; they hand off by naming the next
stage in their own text.

## 3. Boundaries: what each part hides

| Part | Hides (its secret) | Crosses its boundary |
|---|---|---|
| a skill | its domain's method, references and examples | the description (in), hand-offs and the record (out) |
| `agents/component-reviewer` | the review of an existing component, in a fresh context that did not write it | the findings record (scope and commit, check results with rungs, failures with file and line and the direction of each fix) |
| `mod/` | how a check or `slick` is invoked and which rung ran | tools Claude calls (`mcp__slick__*`) whose results are the checks' JSON plus `rung`; the `/slick-checks` pane |
| `scripts/` (plugin root) | the plugin's own consistency check | `check-plugin.py`'s problems list |
| `hooks/` | when the kit speaks unprompted | the framing text; the consent text; the mod's module entry |
| `scripts/slick-hooks.py` | how the install decision is read and how a log line is cut from a hook payload | the session-start text; one JSONL line (§4a) |
| `scripts/seam-hook.py` | when a finding is said, and to which session | a few lines of context beside a file |
| `evals/` | how the plugin is judged | the scores; never read by a skill |

Skill-specific scripts stay in their skill (`plan-check.py`, `component-gate.py`, `change-check.py`, `seam-check.py`, `layer-check.py`, `closed-config.py`). A script moves to
the plugin root only when two skills use it.

## 4. Ports and adapters inside the plugin: checks that degrade, never lie

A mechanical check is a port; each tool that can answer it is an adapter, tried in order, and
the result names the rung that ran (principal, 2026-10-26: fallbacks that depend on the
environment). A rung exists only where it adds a language or precision; a ladder with one real
rung is not padded with others.

| Check | Rungs, in order | What the lower rung loses |
|---|---|---|
| plan, seam, gate and change (`plan-check.py`, `seam-check.py`, `component-gate.py`, `change-check.py`) | builtin (Python by AST; Rust and TypeScript by pattern) → none | none → the review questions by hand; an unusual spelling in Rust or TypeScript is missed |
| dependency direction (`layer-check.py`) | builtin (python3 stdlib: Python by AST, Rust and TypeScript by tokenizer) → none | none → the pass's manual question; TypeScript path aliases and run-time specifiers are not seen at builtin |
| closed config types (`closed-config.py`) | builtin (Python by AST; Rust serde; TypeScript zod) → none | TypeScript is reported `degraded`: zod object literals only |
| rule templates (`templates/`, tool `aces_rule_templates`) | `semgrep` or `ast-grep` on PATH, whichever is asked for → none | none → the review question by hand; a semgrep run includes the telemetry-placement rule; the templates also ship for a project's own CI (`references/checks.md`) |
| manifest and wiring (`slick validate`, `check`, `search`; the 0.4.0-alpha.1 CLI, JSON on stdout; exit 0 → `clean`, 1 → `findings`, 2 or no JSON → `could-not-run`) | `slick` on PATH (an absolute entry only) → none | none → the contract is recorded as pending (`aces`, the contract); the not-run remedy is the consent flow below, never a bare `cargo install` |

- **A check that could not run is never reported as a pass.** This is SD-06's coverage rule
  applied to the plugin: `not-run` carries its remedy.
- **semgrep and ast-grep are not required by anything.** They run the rule templates where they
  are installed (principal, 2026-10-26: guidelines and shareable templates for deterministic
  checkers), and they are never the only way a question gets answered.
- **Where the ladder lives.** The mod (`mod/`) resolves rungs when a tool is called. The
  scripts report `rung` themselves when run directly.
- **One probe runs at session start: is `slick` there?** (principal, 2026-11-02; this reverses the
  earlier rule that no probe runs at session start.) The principal's words: ask the user when the
  plugin runs whether installing the slick binaries is okay, be transparent about what it
  enables and what not having it does, so the user decides whether Claude installs it. The
  reason it has to be at session start: the question must be asked before the first slick
  check, and a check that fails silently into "not run" teaches the user nothing about what
  they could have. The probe reads `slick --version` from PATH and nothing else; it takes no
  part in a check's own rung, which is still resolved when the check runs.
- **No `cargo run` rung.** A repository's `.cargo/config.toml` (`build.rustc-wrapper`, `[env]`,
  alias) and its `build.rs` run code at build time, so running `cargo run` inside whatever
  repository is open is running that repository's code. The slick rung is `slick` on PATH, found
  by walking only absolute, non-empty PATH entries (a relative entry such as `node_modules/.bin`
  would execute a binary the repository planted), else none.
- **Consent is the user's, never the repository's.** `scripts/slick-hooks.py session-start`
  finds `slick` and its version. When it is absent or older than `0.4.0-alpha.1` and the user's
  decision is `ask` (the default), its output tells Claude to ask once with AskUserQuestion,
  gives the text to be transparent with (what installing enables, what declining means, what
  would run, telemetry), and tells Claude to record the answer with
  `slick-hooks.py consent set ...`. The decision is stored outside every project, in
  `${XDG_STATE_HOME:-~/.local/state}/slick-plugin/consent.json` (directory 0700, file 0600,
  never opened through a symlink, owner-checked). **No file in a project directory is read as a
  setting**: a committed `.claude/slick.local.md` is ignored, so a repository cannot assert
  "the user agreed", switch telemetry, or supply a command. The review that found this is
  `SECURITY-REVIEW-alpha.md` (F-02, F-08, F-09, I-1).
- **The install command is rendered, not read.** There is no free-text command anywhere. The
  hook builds one fixed argv: `cargo install --locked --path <DIR> --features cli`, where DIR is
  an absolute directory the user gives, validated by `consent set yes --checkout DIR` (plain path
  characters, exists, its `Cargo.toml` `[package] name` is `slickit`) and printed back; or, once
  `v0.4.0-alpha.1` exists (a constant in the script, off until then),
  `cargo install --locked --git https://github.com/mox-labs/slick --tag v0.4.0-alpha.1 --features cli slickit`.
  A recorded "yes" is not consent for a later
  session: the hook tells Claude to show the exact argv and ask again before running it, and
  to run exactly it under the user's own Bash permission prompt. No repository-controlled text is
  ever echoed into Claude's context.

  | `consent.json` key | Values | Default |
  |---|---|---|
  | `install` | `yes`, `no`, `ask` | `ask` |
  | `checkout` | absolute path of a local slick checkout | none |
  | `telemetry` | `on`, `off` | `on` |

  Once decided it never prompts again; `no` costs one line a session.

## 4a. Telemetry: a local log of what the kit did

The principal asked for transparency: the user should be able to see components being built,
violations detected and graphs generated. The first step is a record; mod panels are later
views of it. Proposed, not ratified.

- **Where.** `${XDG_STATE_HOME:-~/.local/state}/slick-plugin/telemetry/<sha256(project dir)[:16]>.jsonl`,
  one JSON object per line, appended by `scripts/slick-hooks.py post-tool-use`. It is outside the
  project on purpose: a repository can plant a symlink at an in-repo path and turn an append
  into a write to any file the user can write (F-08). The file is opened `O_NOFOLLOW|O_APPEND|O_CREAT`
  at 0600 in 0700 directories, and a symlinked `slick-plugin/` or `telemetry/` is refused. Each
  line carries the project's real path in `project`. It never leaves the machine; nothing reads it
  except `scripts/telemetry-report.py` (`python3 -I scripts/telemetry-report.py [--all-projects]
  [--session ID|latest] [--json]`) and, later, the mod.
- **Events** (PostToolUse on `Skill`, `Bash` and `mcp__slick__*`; PostToolUseFailure on `Bash`,
  because a non-zero `slick` exit arrives there; SessionStart for the presence line, the
  denominator for "checks run against not run"):

  | `event` | `name` | Other fields |
  |---|---|---|
  | `skill_loaded` | `slick:<skill>` | none |
  | `mcp_tool` | the tool (`slick_validate`, ...) | `status` (clean, findings, could-not-run, not-run, unknown), `rung`, `reason` (a closed class, when not run), `verdict` (pass, fail), `codes` (from the alpha Result's `problems`, `<owner>.<UPPER_SNAKE>` such as `slick.REQUIRE_UNFED`, or 0.3's `SLICK-E###`/`W###`, nothing else) |
  | `slick_cli` | the verb (`validate`, `check`, `search`) | `exit_code` |
  | `session_start` | `slick-presence` | `slick_present`, `slick_version`, `decision` |

  Every line carries `ts` (UTC), `session_id` and `project`.
- **What is never recorded.** Tool inputs, file contents or paths, command arguments beyond the
  verb, environment values, stderr, finding messages or remedies, and any free text from a
  result. The script does not copy a field and then filter it: each logged value is built from
  a closed set or a strict pattern (a not-run remedy becomes a reason class; a code must match
  `^[a-z]+(-[a-z]+){1,5}$`, anything else is dropped; a session id must match a plain-id pattern). The tests plant a secret in
  every input and result field and assert it is absent from the log.
- **Off.** `slick-hooks.py consent telemetry off` (writes `telemetry: off` to the user-level
  `consent.json`), or `SLICK_TELEMETRY=off` in the environment. A project file cannot change it. Default on; the consent text and README say so.
- **Never breaks a session.** Malformed input, an unwritable path or any exception exits 0 and
  writes nothing.
- **Unverified.** The payload shapes (a Bash failure's `error` text, an MCP result's content
  list) follow the hook docs and were exercised by tests with sample payloads, not by a live
  session.

## 4b. The loop: improve the design, then hold the build to it

Proposed 2026-12-29, on the principal's ask for a plan, design, evaluate and improve loop with
deterministic logic at each generation.

- **One file, `component.plan.json`, at the component's root.** It holds the design and is the source of the
  import rules, so there is no second layout file to drift from it. A layer map still works alone,
  for a tree with no plan. JSON, because it needs no parser and the fields are closed.
- **The plan is written in the terms the design is made in** (principal, 2026-12-29: the plugin is there to
  help Claude define the domain, the ports, the adapters and the extension points). The first format had
  only "parts", and the plans written with it divided a package by kind of file. Now a part has a role,
  a port says its purpose, its operations with who fails without each, its failures and what it leaves
  out, and an extension point exists only where an outside author is named. The import rules between
  parts follow from the roles.
- **What it rests on.** Ports by purpose and by who starts: Cockburn. A port as wide as its most demanding real
  user: Lampson. Each operation against a named use, and what is left out said openly: Beck's hourglass
  and the measured bypasses (`references/layering.md`). A change that arrives instead of touching: Parnas on
  families. Writing for an extension point from outside: Bloch. A port without a second implementation
  is fine if it hides a decision likely to change: the principal's ruling for gnx. Turning these into
  fields and checks is this kit's own step and has no study behind it.
- **`links` between misfits is gone.** It was Alexander's formal route to the parts, which he later called
  unnecessary; the idea stays in the skill's text.
- **The loop explores before it improves** (principal, 2026-12-31: "it's the exploration loop, validating design"). Two or three
  divisions that differ in kind meet the same cases, and one is carried forward.
- **The loop is inside the design** (principal, 2026-12-29: an evaluator and optimizer loop, and not an evaluation after the
  build). Each round presses on the page with changes, callers, outside authors and failures, mends the worst
  case, and stops at levels stated beforehand (`references/design-loop.md`). Stopping at a level, looking at the
  whole, and distrusting the first headings come from the design synthesis (DQ F9, F13, F15, F16, F18).
- **`ix` is the evaluator for comparisons, and is optional.** It sits behind a question, "which division holds up
  better", so nothing here depends on it, and its format is read from `ix --skill`. No experiment of this kind has been run yet.
- **Each port says what always holds.** Without it there is nothing for generated tests to test, and nothing to say
  whether one adapter can stand in for another.
- **The plan's operations are compared with the port in the code.** Before this, "who fails without it" was
  asked of the plan alone, and an operation added while building was never asked about.
- **`change-check.py` measures where a change landed**, from two folders and without git, so it runs nothing
  from either. A plan's `touches` is a claim, and this is its test.
- **Some of it is asked, not found.** Whether a port is named for a technology, whether a change really
  lands behind it and whether a library belongs in the domain are questions, since each has honest exceptions.
- **The tool teaches the format.** `plan-check.py --new` prints the reason for each field, since
  agents did not open references (0 of 14 runs).
- **The gate compares rounds.** A finding that survives a change to the files sends the work back to
  the plan; three changed rounds with findings send it to the person. Three is a choice, not a
  measurement: we found no study giving a best number, and some report quality falling with more rounds.
  A rerun with nothing changed is not a round, and a part not yet written is not a fault.
- **It ends in `review`, never in a pass.** Reports of loops whose judge is the maker are poor
  (checks on finished answers breaking more than they repaired; judges sharing the maker's errors), so
  the reading goes to a context that did not write the design, which rebuilds it before opening the plan.
- **The hook speaks beside the file.** This unparks the save hook, for these checks only. It is silent
  outside component work, since a note about every file of every project would be ignored within a day.
- **What a hostile repository can do.** A plan is project text. Its paths must stay under its folder,
  links out are not followed, its test commands are listed and never run, and what the hook says is
  fixed text with a line number and a name cut to plain characters.
- **Considered and not taken.** Splitting planning into its own skill (the task is the same one, and
  descriptions would compete); a rule engine as a requirement (a machine without it would get nothing);
  a check for optional members found by `getattr` (the best evidence of the candidates, but it needs
  the whole tree and still mixes true and false reports after gnx fixed the real ones).

## 5. Extension points

Each extension point names what you add and what must come with it.

| To add | Add | Must come with |
|---|---|---|
| a stage | a skill directory and a row in §2 | a description; framing and README rows (checked); routing cases, positive and negative; at least one behaviour case |
| a reference | a file under the skill's `references/` and a row in the skill's router table | its tests, each with a provenance mark from the skill's legend |
| a check | a script in the skill's `scripts/` that prints JSON with `rung` (exit 0 clean, 1 findings, 2 could not run), a row in §4, and a mod tool when Claude calls it during ordinary work | vectors in `scripts/tests/`: an input it must flag and one it must pass, per language; a false positive found becomes a vector |
| a rung | an adapter and its place in the order | its `lost` statement |
| a language to a check | a parser in the builtin rung | vectors in that language |
| a case | `evals/<case>/` with prompt and graders | the defect it encodes, cited to real code at a commit |

## 6. The composition root

Three files:
- `.claude-plugin/plugin.json` (identity);
- `hooks/hooks.json`: the SessionStart framing and consent probe, the seam hook, the telemetry hooks, and the mod's module entry;
- `mod/` (the tools' argv and the slick ladder).

Nothing else chooses behaviour.

**Mods.** The mod is TypeScript, loaded by Claude Code directly (no build). It registers real
tools so Claude and the agents stop parsing CLI text, and a pane that is opened on request,
never unprompted. Where mods do not run (they are off, or Claude Code is older than 2.1.286),
the skills call the scripts with `python3 -I` and the plugin loses nothing but the pane. Mods
run under `claude -p`, so the evals exercise them. Mods are not sandboxed, and a tool that answers its own call skips
the permission prompt (the mods docs), so `--allowedTools` does not gate these tools. Their bound
is in the code: a fixed argv per tool, no shell, and every path refused unless it resolves
inside the session's working directory (symlinks included).

## 7. Oracles

| What | Oracle | Independent of the subject? |
|---|---|---|
| routing | `tool_used: Skill` graders on blind holdouts | yes: the prompts were written without sight of the skills |
| behaviour | the X and C cases (below), scored with and without the plugin; deterministic graders where the defect is mechanical, a rubric judge keyed to the known defect otherwise | yes: the defects are real and fixed before the skill was written |
| checks | each check's vectors, per rung | yes |
| plugin consistency | `scripts/check-plugin.py`, shown to fail on planted drift | yes |
| the checks themselves | `skills/aces/scripts/tests/` (vectors per language) and the mod's `claude plugin test` suite | yes |
| done (§ top) | `component-reviewer` run on a real gnx component, its findings checked by hand against the code | yes: the defects were found before the reviewer existed |

**The cases the kit must handle** (real code; full statements in `evals/`):

| Case | Defect |
|---|---|
| X1 | a third-party SDK's option types hand-copied (gnx matrix `claude_sdk.py:69,89,92-164`); its check compares option names with the installed SDK, not types or allowed values. ix repeats the session fields and a prose list, but passes options through to matrix's check (the right pattern) |
| X2 | an extension's config in the root's schema (`MatrixConfig.models`) |
| X3 | a port too narrow for its main user, bypassed (gnx `ModelRequest`) |
| X4 | a framework type leaked into a domain port and on to a second consumer (`pydantic_ai_model`) |
| X5 | one provider's facts made domain fields (`ModelCall.row`) |
| X6 | references between extensions not modelled (agent runtime → model runtime) |
| X7 | every adapter inside the core package |
| X8 | silent duplicate registration (x.uma `registry.rs:180`; slick `register`, last-wins) |
| C1–C6 | the compose lab's findings, 2026-10-24 |

## 8. Failure bounds

| Part fails | Bound | What changes after |
|---|---|---|
| a tool is missing | its check degrades a rung and says so | nothing; this is designed |
| a skill misroutes | the hand-off names the right stage; the routing cases catch it | a new holdout case |
| a skill's content is wrong | the behaviour case for it fails with the plugin | the reference is fixed; the case stays |
| the framing drifts from §2 | `check-plugin.py` fails | — |

## 9. Known decay and open items

- **Two provenance legends.** `hardening-intent` uses verified, synthesis, reading,
  practice, gap. `crafting-components` uses verified, attested, frame, gated (with its tier), reading, practice, gap (in its `record.md`). Both
  are named; unifying them is open.
- **Measured 2026-10-26 (sonnet, 3 runs per arm, `evals-gnx`):**
  - **Review asks gain.** `review-claude-sdk-runtime` scored 1.00 against 0.33 without the
    plugin, `review-model-runtime-port` 0.78 against 0.22, and `x2` 1.00 against 0. The
    reviewer was spawned in every review run.
  - **Task asks don't.** In the task cases, `crafting-aces` loaded in 12 of 12 runs and missed
    the defect in 12 of 12 (x1, x4, x5, x7). So the gap is in what the skill says, not in
    routing.
  - **A fix was tried and reverted.** I added a rule asking an agent to judge what an addition
    extends before building it. It changed nothing in 21 runs, an in-sample test, so it was
    removed.
  - **Two graders are contestable.**
    - x1: the hand-copied options are also a deliberate allowlist.
    - x7: gnx's maintainer ruled "no extras".

    Their premises need the maintainer's word before their zeros count against the kit.
  - **Open:** how a task-shaped ask should get pass 4's rules applied to the existing seam.
  - **Why, measured 2026-10-26 (sonnet, 2 runs per task case, traces kept,
    `scratch/plugin-acceptance-2026-10-26/reads-probe.json`):** `crafting-aces` loaded in 12 of
    14 runs; no run Read a reference, and one ran a single Grep on `extensions.md`. The rules
    the missed defects need live in references, so they never reached the agent. Defect caught
    1 of 14 (x2, without opening a reference).
- **The rewritten body, measured 2026-10-26 (sonnet, 2 runs per task case, traces kept,
  `scratch/plugin-acceptance-2026-10-26/task-r3.json`):** `crafting-components` loaded in 12 of
  14 runs; the defect was caught in 2 of 14 (both x2), against 1 of 14 before, and in-sample: the
  body's examples describe these very defects. The answers changed in kind (closed config types,
  growth by addition, a stated falsifier) but not in whether the seam was judged: x5's answer
  fills hardline-only fields with None for Ollama without calling that a fault, x4's quotes the
  optional framework member and implements it. Three content attempts (the passes, the
  check-first paragraph, the rewritten body) have now failed the same way, so the open item
  is no longer wording: the agent, reading a seam in order to fit into it, does not review it.
- **Renamed and rewritten 2026-10-26.** `crafting-aces` became `crafting-components` (principal: extensions are components too, so one skill; skills are cut by the caller's task, and the ACES qualities and antifragility are what its body reasons about, not skills). Its body is now written the constitution's way (situation, stakes, considerations), the passes table moved to `references/review.md`, the legend to `references/record.md`. The measured bullets above ran on the old body.
- **`composing-flows` went live on 2026-11-19, thin (proposed).** It holds no copy of the format: it loads
  the guide the `slick` binary prints (`slick --skill`), so the text an agent follows matches the
  binary it runs. Not measured: it has no routing case yet.
- **`hardening-intent` left the plugin on 2026-11-19 (principal).** It is a general inquiry skill, with
  little in it about components, and a catalog that carries its own intent skill would have two with
  the same trigger phrases. The measurements in this file that name it record the plugin as it then
  was, and the routing cases that expect it fail against this plugin until they move with it.
- **Validating manifests on save is parked**: Experiment A decides whether it ships. The seam hook (§4b)
  is separate and reads source files only.
- **The loop, measured 2026-12-29 (sonnet; `scratch/plugin-loop-2026-12-29/trial/`).** Three new task
  asks on real code, each joining a seam with a fault the ask does not mention, 4 runs an arm; counted
  as raised when the answer names the fault as a problem. Read by the session that wrote the plugin,
  not blind.

  | Fault | no plugin | plugin at `4f2c57e` | this one |
  |---|---|---|---|
  | slick's Python registry replaces in silence | 4 of 4, and built the same into the new method | 4 of 4, and refused duplicates in it | 4 of 4, and refused duplicates in it |
  | x.uma's string matcher config ignores unknown fields | 0 of 4 | 2 of 4 | 4 of 4 |
  | x.uma's resolver registry replaces in silence | 2 of 4 | 4 of 4 | 4 of 4 |

  The hook spoke in all 12 runs of its arm. Only the second row separates the two plugins, by two runs, so this is a
  direction and no more. The earlier plugin does far better here than the 1 to 2 of 14 above, on
  other cases and a later model, so the two sets are not comparable.
- **Building from nothing, same day.** One ask, a package other teams extend. All 6 runs with the loop wrote a plan and ran the
  gate; none called the reviewer. The first 3 showed a fault in the plan check itself: it refused a change that touches no
  part, which is the best case, and one agent reworded its plan to quiet it. Fixed, with a
  test; the next 3 reached `review` with no such rewording reported. No arm's result was clearly better than another's, so the loop's
  effect on a new design is **not shown**.
- **The rework around domain, ports, adapters and extension points, measured the same day (sonnet, from nothing, 3 runs an arm; the job log was run twice with the plugin, hence its 6; read by the session that wrote the plugin, not blind).** Two asks written after the text: a job log on SQLite
  that will move to Postgres, one team only; a feed watcher where two other teams add sources and nobody adds ways
  of sending.

  | | no plugin | reworked plugin |
  |---|---|---|
  | Job log: the rules can run without the storage technology | 0 of 3 | 6 of 6 |
  | Job log: SQLite's errors stay behind the store | 0 of 3 | 5 of 6 |
  | Job log: an extension point nobody asked for | 0 of 3 | 0 of 6 |
  | Feed watcher: fetching, sending and remembering are ports, run from a part that knows none of their technologies | 0 of 3 | 3 of 3 |
  | Feed watcher: open to others at sources and nowhere else | 3 of 3 | 3 of 3 |
  | Mean cost of a run | $0.28 and $0.33 | $0.49 and $0.51 |

  So the gain is in the domain and the ports. Extension points came out sound without the plugin too. Whether the
  better shape pays for itself when the change comes was not tested: nobody has yet done the move to Postgres.
- **What the gate added in those runs: little.** In the first six its messages were bookkeeping, and two were wrong: it
  refused a command line as a part of its own, which pushed three builds into one large root, and it
  refused two adapters that keep one promise. Both are fixed with tests, and two rules that only made noise are
  gone. Afterwards it caught one real fault, a command line that wired things and caught SQLite's errors; the agent left it and
  said so.
- **Three scored rounds, 2026-12-29 to 31.** Gemini Neon read the plugin against one fixed rubric, fresh each round and not told what
  had changed; each claim about the code was checked before anything was edited. Teaching 30, 31, 31 of 40; coverage
  22, 23, 24 of 36; text and scripts agreeing 17, 19, 19 of 32. The scores hardly moved: every round's findings were mended, and a new
  reader found others. Round 3's mends were not scored. Left open from it: `extensions.md` holds both general advice and slick's
  undecided rulings, and should be two files.
- **Building from nothing again, 2026-12-31** (sonnet, 3 runs an arm, read by the session that wrote the plugin, not blind). A stock
  counter fed by files that can arrive twice. Ports stated for storage, stock and chat: 3 of 3 with the plugin, 0 of 3 without.
  `component-reviewer` was called in 3 of 3, where earlier builds never did, and led to real repairs. The plugin did **worse** at
  one thing: 2 of 3 took a digest of the file as a count's identity, against 0 of 3 without it, probably
  after the one worked example of identity in `ontology.md`. With that example answered by its contrast, 3 of 3 were right, but the contrast
  names this very case, so it shows only that the text is read. $0.70 to $0.98 a run, against $0.33 to $0.37.
- **The same question on a subject the text never names, 2026-12-31** (adding up van trips from exports that can repeat; 3 runs an arm).
  All 9 identified a trip by van and time: without the plugin, with it before the identity text, and after. So the text did no
  harm here and its benefit is **not shown**. Ports were stated for both storage and the fleet system in 6 of 6 with
  the plugin and 0 of 3 without (one stated the fleet system alone). Two of the 3 without it also refused trips that overlap in time, a stricter guard
  than any plugin run had. $0.74 to $0.91 a run, against $0.25 to $0.27.
- **Routing, 2026-12-31:** 21 of 21, one run each, after `api-before-design` was made to expect `crafting-components`.
- **Several ways in, 2026-12-31** (sonnet, 3 runs an arm, read by the session that wrote the plugin, not blind). Parcel labels from a
  command line and a web shop, on two printers of which one cannot print the barcode express parcels need. The behaviour was right in
  9 of 9: the weight rule held for every caller, and express was refused on the text-only printer. Where the barcode rule lived
  differed. Without the plugin it sat in that printer's adapter, 3 of 3, so another printer without barcodes would take the
  parcel and say nothing. With it the printer states `prints_barcodes` and the core decides, 3 of 3. `several-ways.md` and its
  passage in the skill made **no difference here**: the plugin from before them did the same, 3 of 3, and no
  build opened the new page. $0.65 to $0.97 a run, against $0.27.
- **Open:** a note reaches an agent
  only through Read, Edit and Write, so a file read with `cat` says nothing until it is edited.
- **The seam checks on real code, 2026-12-29.** gnx's capabilities, 476 files: 7 findings, six of them
  imports of other packages' private modules. slick's kernel, 45 files: 3, the last-wins registry in
  each of its languages, documented in the Rust one. matra, 163 files: 0.
- **bodhi is parked (principal, 2026-10-27)**, with its relay: the agent, `relay-and-log.md` and the `inquiry` script are in `parked/bodhi/`, outside what Claude Code loads. `hardening-intent` runs its inquiry in session. Existing logs under the repository's `inquiry/` stay as records.
- **Waiting on research** (scope: `scratch/research-wave-2026-10-26/`):
  - `crafting-components`' ontology area (area 0 of `review.md`);
  - its `types.md`.
- **The pages were cut again, 2026-12-31 (proposed, after two drafts written apart, one by Claude and one by Gemini Neon, each then
  criticising the other).** Both kept one design skill. They disagreed about a page for each letter, and settled on three that
  carry the reason, the settings, one component followed through several changes and the code, while the tests stay where the reviewer
  looks for them. A fourth, `antifragile.md`, says what the three add up to (principal). Nesting and loops went to `composing-flows`. Slick's own
  undecided rulings, and the notes on its crate, left the plugin: it is for anyone's components, and they quoted private conversations. The review pages were kept
  whole, since the reviewer reads them and builders seldom do.
- **`plan-check.py` lists what each expected change makes one check again**, and stops at a port that did not move. Both drafts
  asked for a number here. That it tells a good division from a poor one has not been tried. A plan also cannot know about coupling it does not
  state, and the limit holds only where the port's promises are tests that run.
- **Left for the lab:** whether a fresh agent pressing on the plan finds more than the same session does; whether later changes
  come out cheaper; how long the skill's body should be. **Left undone:** the shared scripts stay under `crafting-components`
  though another skill and a hook use them, against §3's own rule, because moving them changes no behaviour and touches every caller.
- **`crafting-components` became `aces`, 2026-12-31 (principal's preference, measured).** One skill for the three, since a design needs all of them
  at once. The fear was a clash with the `antifragile` plugin's own `aces` skill. With both plugins installed, 14 requests written for the purpose (7 component
  designs, 3 platform diagnoses, one each for Rust and flows, 2 for neither), 3 runs each on sonnet: 42 of 42 under either name.
  The requests were written by the session that made the change. Entries above this one use the old name.
- **Proto first for every component (principal, 2026-12-31; for slick's own API since 2026-11-19).** What crosses a component's boundary is
  defined in its own `.proto` under buf, and native types and JSON Schema are generated. `types.md` §2 had still called the direction open. Checked:
  the JSON mapping refuses a misspelt field in the Python runtime, and the binary form keeps it silently. Details still being worked out. No trial has
  shown yet that Claude does it, and the example plan and the code pairs show hand-written types.
- **The main skill was put in working order, 2026-12-31.** Each part opens on the situation Claude is in, what goes wrong there, and the other
  way with when it wins. "Claude will forget" left the opening: the advice was often present and passed over, and whether Claude
  sees it bearing on the task is the better guess, untested. `composing-flows` now also asks how several components act together.
- **Two reviews by plugin-dev, 2026-12-31**, fixed: three wrong statements, an old Python on which a hook went silent, a description over the 1,024 limit.
- **The pages carry their own knowledge, 2026-12-31.** They pointed at our corpora by finding and frame id, which nobody who installs the
  plugin can open. Each page now explains the point where it is used, names public works by author and year, and says in words how
  sure it is. `check-plugin.py` fails on a private id. What traces a claim back to our research is the version before this change,
  kept with the maintainers and not shipped. The corpora stay the place to distil from.
