# Review and design questions, area by area

The working order for designing a component or reviewing one, with the first tests each area
asks. A review runs each area as a question against the existing code; a new design produces
each area's output before the next. The order matters because each answer feeds the next: the
API and its types are settled before any file is laid out. Test numbers are those of the page named.

| Area | Ask | Produces | First tests | When a test fails, revisit |
|---|---|---|---|---|
| 0. The things and the claim (`ontology.md`; `aces-claims.md` §1) | Which things does the component deal in; which are kinds and which roles or configurations; what makes each itself; which relations are containment and which reference; which rules span several things and must change in one step; where does one word mean two things? What is the claim: X, Y (for whom), W, M? If what is wanted is unsettled, settle that first | the things table; the claim | ontology O1, O4, O8, O13, O17, O18; aces-claims T1, T2 | an intent-hardening skill, where one is installed |
| 1. The boundary (`boundary.md`) | Which decisions are likely to change, and which one module hides each? What crosses each boundary? Is the uses relation loop-free; is each part testable alone? Where a core is shared (`layering.md`): which named applications it serves, what each primitive's rent is, which escape hatches are expected? | the decision list with change estimates; the modules with their secrets; for a shared core, the core list (primitive, the application it serves, the escape hatches) | boundary 1, 4, 7, 9, 15; layering TL1, TL2, TL6 | 0 |
| 2. The ports (`ports-and-adapters.md` §1, §2) | One port per purposeful conversation, never per technology? Driving or driven, by who starts it? The database outside? For each port, its richest planned user and what that user needs? Any framework or provider type in a port? With several ways in, is any rule in one of them only; and who decides when a provider cannot do what is asked (`adaptable.md`)? | the port list: purpose, side, what crosses, richest user | ports HT5, HT10, HT11, HT14, HT15; Power; No framework type in a port; adaptable TW1, TW4, TW6 | 1 |
| 3. The API: interfaces and their types (`interface.md`, `types.md`) | The assumptions both sides need and nothing more, failures included; judged at the caller's end against a draft; growth by addition, update order stated; every config type closed; one source of truth per type; repeated calls, growing lists, half-done batches and concurrent callers answered for (`interface.md` §6); a third party's type used as its owner's, pinned; a port's vocabulary its own; where a model reads it (`model-readable.md`), names that mean their thing, short descriptions, parameter rules stated; where it reads input it cannot trust (`untrusted-input.md`), the input's language written down with its bounds, recognized whole before use, one recognizer | the interface statements; the type list (owner, source of truth, version); a description per operation and type URL (purpose, inputs, outputs, prerequisites) | interface D1, D4, D7, D8, D13, D15, D39, D40, D41; types T1, T5, T8, T11; model-readable TM3, TM4, TM6; untrusted-input TU1, TU2, TU5 | 2 |
| 4. Extension points (`extensions.md`) | Where implementations are plural: category and port; selection by type URL; each extension's own config type; registration in one declaration; duplicates refused; admission per slot; entries with containment and references; provider facts out of domain types; what each runtime advertises | the extension-point table | extensions TX3, TX6, TX13, TX15, TX17, TX27, TX29, TX33, TX35 | 2 or 3 |
| 5. Wiring (`composition-root.md`) | One place chooses adapters, wires ports and builds the construction graph from configuration? Per-run invariants in configuration, per-call values in requests? Every option because a policy truly varies? References between entries checked at load? No extension's fields in the root's schema? Does it close what it opened, after a failed start too (§4)? Does each composite present as a component, each loop have an entry and a bound, each backward flow its own type (`../../composing-flows/references/nesting-and-loops.md`)? Does only the root install telemetry (`observability.md`)? | the configuration keys, the request fields, the root file, the construction graph; the loop table (loop, entry, the state it reads, bound); the telemetry plan (what each part emits, under which names, what is opt-in) | composition-root: one place; per-run against per-call; a policy truly varies; no ambient authority; construction checked at load; no foreign fields in the root; stops clean; composing TC1, TC5 to TC8; observability TO1, TO2, TO5 | 3 or 4 |
| 6. Layout and map (`ports-and-adapters.md` §3 to §5) | Domain inside, ports at the edge, adapters outside (own packages where installs differ), root on top, dependencies inward? Is there a layer map, and do `layer-check.py` and `closed-config.py` pass on it, at the change and at submission, generated code included? Which of the record's decisions have a syntactic shape, and are they rules (`checks.md`)? | the layer map, versioned with the component; the rules compiled from the map and the record; the check results with their rungs | ports HT1, HT3, HT4, HT9; observability TO3, TO6 | 1 or 2 |
| 7. The three claims (`aces-claims.md`) | One row per letter, in the claim form | three verdict rows | aces-claims T3, T11, T16, T20, T21 | the area the failing test names |
| 8. Decay and failure (`stress-and-decay.md`) | How does the structure erode and what holds it? What bounds the loss per part? What changes after a failure? What needs an experiment? | the failure table: part, bound, what changes, experiment needed | aces-claims T17; stress-and-decay T29, T34, T41 | 1 for a barrier, 3 for a contract |
| 9. The contract | A slick manifest, its format from `slick --skill` and `slick --help`; if `slick` is not on PATH, the contract recorded as pending with the fields areas 2 and 3 give | the manifest, or the pending contract | | |
| 10. The record (`record.md`) | Does every output exist; is every verdict in the form? | the complete record | | |

## The plan and this table

`component.plan.json` holds the outputs of areas 0, 1, 2, 4 and 6 in the form a program can check: the
claim's "for whom", the things, the misfits, the decisions likely to change and where each lands, the
ports with their operations and who needs each, which of them others may implement and on what terms,
and the parts with their roles, from which the import rules follow. The rest of the table is what a program cannot settle, and the plan's `ask` items
are the ones chosen for this component. A review without a plan works through the table as it stands.

## How far to go

Run a reference's full test set when a first test fails, when the component is a core others
build on, or before handing to `crafting-rust`. Otherwise stop when every first test holds or
has a recorded failure with the area to revisit, and every output exists. A failed row stays in
the record; the revised output is a new row.

A component with no outside conversation (a pure library with one caller) needs areas 0, 1, 3,
7, 8, 9 and 10, its contract taking its fields from area 3 alone. Areas 2, 5 and 6 do not apply,
and area 4 applies only if it takes extensions; record why each was skipped.

The plan, or a layer map where there is none, lives at the component's root; the record with the project's design records,
beside the inquiry log when an intent inquiry produced one.
