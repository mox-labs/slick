> **A record.** This is the specification of an earlier draft of 0.4.0-alpha.1, which was never released, and it
> does not describe what is here. The messages are in [`proto/slick/v1alpha1`](proto/slick/v1alpha1).

# slick core API, alpha 0.4.0-alpha.1 (2026-11-06)

> **This document specifies the prototype's shape, which is deprecated** (`schema_version: 1`
> manifests and flow YAMLs). The `slick/v1` documents, the formal definition's check and run, and
> their wire definition replace it: start from the [README](../README.md) and `slick --skill`.
> The one section about `slick/v1` here is [The wire definition](#the-wire-definition-slickv1).

## Start here

slick checks component manifests and flows before anything runs: what each component reads and
writes, whether a composition of them is wired, and what order it can run in. A host (matrix) runs
what slick checked; slick runs nothing.

    cargo install slickit --version 0.4.0-alpha.1 --features cli   # the `slick` binary
    slick --skill                          # how to write a manifest and a flow: read this first
    slick validate my.manifest.yaml        # one component's manifest
    slick check my.flow.yaml --catalog catalog/   # a flow against the manifests it uses
    slick search --catalog catalog/ --kind mudge.v1.fact-store   # who reads or writes a kind

Output is JSON; each problem says where it is and what to write instead (§5). Exit 0 pass, 1 fail,
3 incomplete, 2 could not run. The Python and npm packages call the same checks (§7). The rest of
this document is the specification: the documents (§1 to §6), the CLI (§7), the conformance vectors
(§8), and the bounds and the security record (§3, §9).

Status: **alpha, not ratified.** Built to the pragmatic alpha spec of 2026-11-06
(`scratch/architect-core-api-2026-11-06/alpha-spec.md` in the main tree, on the owner's rulings of the
same day). It replaces the 2026-11-03 alpha on this branch. What it changes against the ratified ledger
(`DECISIONS.md`) is listed in [`AMENDMENTS.md`](AMENDMENTS.md), unsigned; until the owner signs, this
branch does not land on main.

**slick checks; a host runs.** matrix 0.8 already runs slick's wiring model, so the alpha takes matrix's
shapes wherever the fit tests found them right, and matrix conforms with no change.

| Document | Source of truth | Written by |
|---|---|---|
| Manifest (§2) | [`schema/slick/v1/manifest.schema.json`](schema/slick/v1/manifest.schema.json) | component authors, models |
| Flow YAML (§3) | [`schema/slick/v1/flow.schema.json`](schema/slick/v1/flow.schema.json) | composers, models |
| Common field types (§4) | [`schema/slick/v1/common.schema.json`](schema/slick/v1/common.schema.json) (`$defs/Artifact`) | kind schemas |
| Result (§5) | [`schema/slick/v1/result.schema.json`](schema/slick/v1/result.schema.json) | slick |
| Construct (§4) | [`prototype/core.proto`](prototype/core.proto) (proto3; JSON by the proto3 mapping, described for authors by [`schema/slick/v1/construct.schema.json`](schema/slick/v1/construct.schema.json), `slick schema construct`) | hosts |
| Component protocol (§1) | `src/protocol.rs` (Rust, provisional), `crusts/python/python/slickit/protocol.py`, `crusts/wasm/protocol.d.ts` | slick |

Every document is YAML or JSON and passes one door first: UTF-8, at most 16 MiB, one document, no
duplicate keys, integers within ±2^53 (`slick.INPUT_TOO_LARGE`, `DOCUMENT_MALFORMED`, `DUPLICATE_KEY`,
`NUMBER_OUT_OF_RANGE`). A document whose first non-blank character is `{` or `[` is read as JSON, any
other as YAML, **as the subset in §9** that YAML 1.1 and 1.2 readers read alike (`slick.YAML_UNSUPPORTED`
otherwise). Then its schema: an unknown `schema_version` is refused before anything else
(`slick.SCHEMA_VERSION_UNSUPPORTED`), then closed world (`slick.UNKNOWN_FIELD`, `SCHEMA_VIOLATION`).

## 1. Component protocol

What a host calls; structural in every language (matrix's shape, `component.py:102-262`).

- `requires`, `provides`: the kinds read and written. `run(inputs, ctx)`.
- `inputs` holds **only the kinds the component requires**, read-only, each a list of rows in record
  order, empty when nothing was written; reading another kind is an error. "For each" is the
  component's loop.
- `ctx`: `run_id`, `component` (the member's name), `stopping`, `provide(kind, row, sessions?)`
  (durable on return; provided kinds only), `defer(release)` (once at run end, reverse order),
  `sessions()`, `attributed()`. matrix's `emit` / `measure` / `span` are telemetry, outside the protocol.
- Rows leave through `ctx.provide` or are returned as `kind -> rows`, or both.
- Config is given once, at build, by the factory. Raising means failed; a verdict is a row.
- Rust (provisional, no Rust host yet): `trait Component: Send { fn declaration(&self) -> &Declaration;
  fn run<'a>(&'a self, &'a Inputs, &'a dyn RunContext) -> Pin<Box<dyn Future<Output = Result<Rows,
  Failure>> + Send + 'a>> }`. `Inputs` and `RunContext` are `Sync`, so the future is `Send`. A
  component around a `!Send` engine (matra's `Engine`) owns it on a worker thread and keeps a channel
  sender; `src/protocol.rs` shows the pattern as a compiled doc test. `attributed()` is not in the Rust
  trait: its meaning (a task-local scope) has no settled Rust shape.
- TypeScript: the same as interfaces; `stopping` is an `AbortSignal`.
- Registry: a host builds from `create(point, type_url, config, *, needs)` (matrix `registry.py:343-350`);
  the shipped `TypedRegistry` stays, one per extension point, its factories closing over their needs.
  `slick check` needs no factories: it checks against manifests.

## 2. Manifest

One shape for every kind; no check branches on `kind`.

| Field | | |
|---|---|---|
| `schema_version` | required | `1` |
| `kind` | required | `capability`, `agent`, `skill` or `flow`: a label |
| `type_url` | required | the registry key and the member `type` (§6) |
| `summary` | required | one sentence a model reads to decide whether to use it |
| `config` | | the JSON Schema of the config it takes; absent: none |
| `requires` | | kind -> `{description?, optional?}` |
| `provides` | | kind -> `{description?}` |
| `requires_from`, `provides_from` | | JSON pointers into a member's config whose values are kinds (`/inputs/*`, `/response`) |
| `skill` | | argv of the command that prints its skill (`[matrix, --skill, -r, agents]`): at most 16 items, the first a bare command name, the rest only ASCII letters, digits and `% + , - . / : = @ ^ _` |
| | | `requires` and `provides` hold at most 64 kinds each and `requires_from` / `provides_from` at most 16 pointers each (the real manifests: at most 3, 4 and 2); a member resolves at most 256 kinds |

**`skill` is a command from whoever wrote the manifest.** A consumer (a model, a host, a catalog UI)
never runs it without the user's yes, and never through a shell. slick only checks its shape.

A member's kinds are the union of the static ones and those its pointers find in its config. Pointers
are read **through the config schema's `default`s** (matrix's model-step reads `matrix.v1.prompt`
unless told otherwise, and its manifest says so as a default); `*` matches every key or item; a `null`
on the way or at the end names no kind; a key that is neither present nor defaulted is
`slick.KIND_POINTER_UNRESOLVED`.

**The config schema dialect** (security review alpha.3, N-02). A `config` is held, before anything
compiles or validates with it, to the subset of JSON Schema 2020-12 that real components emit (the
catalog's schemas, and every config model of matrix and ix as pydantic v2 writes it). Allowed:

- applicators `properties`, `additionalProperties` (boolean or schema), `items`, `prefixItems`,
  `anyOf`, `oneOf`, `allOf`;
- assertions `type`, `enum` and `required` (at most 64 items each; the catalog's longest list is 4,
  the 35 pydantic schemas' 6; each item counts as a schema node), `const`, `minimum`, `maximum`, `exclusiveMinimum`,
  `exclusiveMaximum`, `multipleOf`, `minLength`, `maxLength`, `minItems`, `maxItems`, `uniqueItems`,
  `minProperties`, `maxProperties`, each with a value of its own shape; a `const` or `enum` literal is at
  most 1 KiB serialized, and a schema's literals at most 64 KiB in all;
- `pattern`: printable ASCII, at most 256 bytes, no `\p`, `\P`, `\c`, `\u`, `\x`; read as the
  validator reads it (translated from ECMA-262 by `jsonschema-regex`), every counted repetition
  (`{n}`, `{n,}`, `{n,m}`) at most 64, at most 256 positions with its repetitions unrolled (a literal
  character or a class is one position, `x{n,m}` is x's positions times the larger count), compiled
  within a 64 KiB program and a 2 MiB lazy-DFA cache; at most 64 patterns;
- annotations `title`, `description`, `default`, `examples`, `$comment`, `deprecated`, `readOnly`,
  `writeOnly`, `format` (never asserted: only draft 2020-12 can be named, by an exact root `$schema`);
- `$defs` at the root only, and `$ref` **only** as the literal `#/$defs/<name>` (`<name>` in
  `[A-Za-z0-9_.-]{1,128}`, no percent-encoding or escapes) naming an entry of that `$defs`, or
  `urn:slick:schema:v1:common#/$defs/Artifact`.

Everything else is `slick.CONFIG_SCHEMA_UNSUPPORTED`, at its pointer, naming the keyword and never a value:
`$id`, `$anchor`, `$dynamicRef`, `$dynamicAnchor`, `$recursiveRef`, every other `$ref` form, unknown
keywords (`if`, `not`, `patternProperties`, ...), and recursion through `$defs`. Because the only
reference is trivial, the walker resolves exactly what the validator resolves; its unfolded node count
(at most 4096, else `slick.CONFIG_SCHEMA_TOO_COMPLEX`) is the validation budget's unit. A catalog's
manifests get this structural read only; a schema is compiled when a check uses it, once per check and
schema digest, and by `slick validate`. Recursive config schemas
are not supported. One case stays open on purpose: a `config` that is only a `$ref` to another document
(the output of `matrix describe` saved beside the manifest) is a schema slick does not hold. Nothing is
compiled or validated with it; `validate` and every member using it report `slick.CONFIG_UNCHECKED` (a
warning: the result is `incomplete`, never a pass). Not a JSON Schema is `slick.CONFIG_SCHEMA_INVALID`.

**Digest:** `sha256:` + hex SHA-256 over RFC 8785 of the manifest without `summary` and every
`description` (entry descriptions, and the `description` keyword at schema positions in `config`; a
config property named `description` stays). It is a function of meaning (SD-03 as amended): an empty
`requires` / `provides` / `requires_from` / `provides_from` is the same as none, `optional: false` the
same as no `optional`. A flow YAML's digest is over the whole document. No authored document carries a
digest; `check` prints them.

## 3. Composition

A flow is two documents: the flow manifest (`kind: flow`), describing it from outside, and the flow
YAML, composing and configuring it: `{schema_version: 1, flow: <the manifest's type_url>, members:
[{name, type, config?}]}`. Nothing else: no `when`, no `repeat`, no digests, no edges. A member's
`type` may be a flow's: flows nest, each a scope. Order is derived from kinds.

`slick check FLOW --catalog DIR` reads every `*.json`, `*.yaml`, `*.yml` under DIR (a document with a
top-level `members` is a flow YAML, any other a manifest), and reports every problem at once:

| Code | | When |
|---|---|---|
| `slick.TYPE_UNKNOWN` | error | a member's `type`, or the flow's `flow`, has no manifest in the catalog (with the nearest type URL when one is a likely misspelling; a missing flow manifest is one problem, whose fix says to write it, and the reads it would declare are not reported one by one) |
| `slick.CONFIG_INVALID` | error | config fails its manifest's `config` schema (absent config is checked as `{}`) |
| `slick.CONFIG_UNEXPECTED` | error | non-empty config for a component that takes none |
| `slick.CONFIG_UNCHECKED` | warning | the config was not validated: its schema is only a `$ref` to a document slick does not hold, or the check's validation budget was spent |
| `slick.KIND_POINTER_UNRESOLVED` | error | a `*_from` pointer finds nothing, or something not a kind; and at `validate`, a pointer that names no property the config schema declares (`allowed` lists those declared there) |
| `slick.REQUIRE_UNFED` | error | a non-optional read no member provides and the flow manifest does not require (the fix names up to 3 catalog components that provide it) |
| `slick.PROVIDE_UNREAD` | warning | a member provides a kind no member of its scope reads and the flow manifest does not provide: the member is not connected to the rest of the flow. A warning, and it keeps the pass: the wiring is legal, and a host may want a side output |
| `slick.WRITER_DUPLICATE` | error | two members of one flow provide one kind |
| `slick.CYCLE` | error | the read/write graph has a cycle (named with its members; acyclic *for now*), or a flow nests itself |
| `slick.FLOW_REQUIRES_MISMATCH` | error | the flow manifest's `requires` is not exactly what members read and no member provides |
| `slick.FLOW_PROVIDES_UNKNOWN` | error | the flow manifest provides a kind no member writes |
| `slick.SECRET_LIKE_VALUE` | error | a config value shaped like a credential (a heuristic; references `env:` `file:` `secret:` pass) |
| `slick.TYPE_URL_INVALID` | error | a type URL outside the grammar, anywhere |
| `slick.MEMBER_NAME_DUPLICATE` | error | two members of one flow share a name |
| `slick.TYPE_URL_DUPLICATE` | error | the flow uses a type URL that catalog documents with different content claim (or one slick could not read): ambiguous, naming the files; never settled by walk order. Identical copies (equal digests) are one document and a `slick.CATALOG_DOCUMENT_SKIPPED` note |
| `slick.CATALOG_DOCUMENT_UNKNOWN` | warning | slick cannot know what a catalog entry declares: it did not load (door or schema), is too large, lies past the walk's depth, or is a symlink or special file. The result cannot be `pass`: it is `incomplete`, unless it is already `fail` |
| `slick.CATALOG_DOCUMENT_SKIPPED` | warning | a loadable catalog document repeats a type URL another one claims (what it claims is known: it fails only a flow that uses the type URL); or the catalog holds another flow YAML for the checked flow's own `flow` (N5-05: the check reads the flow it was given; a host must bind the root scope by the circuit's `flow_digest`, not resolve the name from the catalog) |
| `slick.CATALOG_UNREADABLE` | error | the catalog holds a document slick could not read at all: any member's type could be its, so every check fails closed |
| `slick.OUTPUT_TOO_LARGE` | warning | the circuit is over 4 MiB serialized, so it is not given (the result is `incomplete`) |
| `slick.FLOW_TOO_LARGE` | error | more than 32 levels of nesting or 4096 members in all, the root's included (nothing past the bound is checked), or a circuit of more than 65 536 resolved kinds |
| `slick.INPUT_TOO_LARGE` | error | (on a member) its config holds more than 65 536 values, or nests deeper than 32 levels, so it was not validated |

A member whose kinds are not all known (an unknown type, a pointer that found nothing, a config that
fails its schema) makes the conclusions that depend on every member's kinds (unfed reads, unread
provides, the flow manifest's requires and provides) guesses, so they are not reported for its scope:
the cause is, before them. A member's config is checked where the member is read, so its problem comes
before the wiring problems of its scope. The catalog walk is recursive (every `*.json`, `*.yaml`, `*.yml`
under DIR, eight directories deep); the flow checked is not read as a catalog entry, even inside DIR. A
`check` given a manifest, or a `validate` given a flow YAML, is one problem naming the command that reads
it. A broken catalog document is one
`slick.CATALOG_DOCUMENT_SKIPPED` warning on its file (its first problem in the message), and a flow that
does not use it is still checked. **slick does not assume an entry it could not read declares nothing**
(N4-03): every entry whose declarations slick cannot know (a document the door or the schema refused, one
too large, a directory past the depth bound, a symbolic link, a special file) is one
`slick.CATALOG_DOCUMENT_UNKNOWN` warning naming the file, and a result that would pass is `incomplete`.
Where such a document's type URL can still be read, from its value or by a minimal scan of its text, it
also counts as a second claim on that type URL, so a flow that uses it fails with
`slick.TYPE_URL_DUPLICATE` (N-05). Catalog warnings come after the flow's own problems, unknown entries
first, at most 16, then a count. A flow manifest's mismatch is reported in the manifest. Wiring is near-linear in the members' declarations: one writer-duplicate
problem per kind, naming its writers.

**One validator** (security review alpha.5). Every schema verdict, on a document or a config, comes from
one validator, `jsonschema` 0.60.0 (draft 2020-12, retrieval off, the linear-time `regex` engine for
`pattern`), and the dialect walker reads patterns through that validator's own translation: two readers
of one input never disagree about it. A config's verdict is the validator's `is_valid`, which holds no
error tree. A failing config is **one** `slick.CONFIG_INVALID`, at the first place it fails: slick steps
from the schema's root into the first subschema that fails, asking only `is_valid`, and asks the
validator for an error only at a node whose subschemas all hold, where the failure is one of the node's
own assertions (never under an `anyOf` or `oneOf`, whose first error would gather every branch's errors).
A document (manifest, flow) gets every problem: slick's own schemas hold no `anyOf` or `oneOf`, so their
errors are a few per value, and the door bounds the values.

**The input language and its bounds.** What a check costs follows from what its inputs can express, so
each bound is part of the language, checked where the input is read, before anything runs on it:

| Bound | Where | Why |
|---|---|---|
| a document: 16 MiB, one document, 262 144 values, no YAML aliases | the door | memory is linear in the input, and an alias would let bytes build gigabytes |
| a document nests at most **64** levels (`slick.INPUT_TOO_LARGE`) | the door | what a validator, a pointer walk or a problem path does per value is proportional to depth; the deepest real document (a pydantic schema in a manifest) nests 9 |
| a member's config nests at most **32** levels (`slick.INPUT_TOO_LARGE`) | reading the flow | locating a failure steps once per level, so a failing config costs at most 32 validations; the deepest real config nests 2 |
| a config holds at most 65 536 values to be validated | the check | one factor of a pair's cost |
| a config schema unfolds to at most 4096 nodes, `enum` and `required` at most 64 items | the dialect | the other factor of a pair's cost |
| a `const` or `enum` literal at most **1 KiB**, a schema's literals at most **64 KiB** | the dialect | a literal is compared against every value it applies to and copied into `allowed`; a megabyte literal made each failure a megabyte (N5-01) |
| a pattern at most **256** bytes, counted repetitions at most **64**, at most **256** positions unrolled | the dialect | the regex engine is linear in the string, with a cost per byte that grows with the positions live at once: 4 ns per position per byte measured on patterns that defeat its DFA, so a pattern costs at most about 1 us per byte (N5-04: `a[ab]{850}c` was 3.8 us) |
| a check validates at most **400 000 000** work units | the check | the one meter left, for time only (below) |
| a check compiles at most **262 144** schema nodes (a schema's validator costs its nodes, the validators that locate a failure in it 3 times that), charged before compiling; past it `slick.CONFIG_UNCHECKED` | the check | compiled validators are kept for the check: measured 530 B per node for a validator and 1.6 KB per node for the locating ones, so at most about 140 MB (alpha.6, R6-03) |
| the manifests one check loads hold at most **524 288** values in all; a member whose manifest would pass it is `slick.FLOW_TOO_LARGE` | the check | a loaded manifest is kept parsed for the check: measured 180 B per value (a 101 KB manifest of a 4001-node schema parses to 2.2 MB), so at most about 95 MB (alpha.6, found measuring R6-03: parsing, not compiling, was most of its 845 MB) |
| "did you mean": at most the first **8** unknown keys of a config, **64** suggestions per check (config keys and type URLs together), words and candidates of at most **128** bytes | the check | each suggestion compares one word against up to 4096 names; uncharged, 8 configs of 8000 long keys took 34 s (alpha.6, R6-02) |
| the providers `REQUIRE_UNFED` names come from an index the catalog builds as it is read (at most 8 per kind) | the catalog | a lookup re-read the whole catalog: 16 lookups over 61 MB took 38 s (alpha.6, R6-01) |

**Validation budget** (N-03, N4-01; re-sized in alpha.5). Configs are validated after the wiring, each
distinct (manifest digest, config digest) pair once however many members or nested instances use it, in
member order. A pair costs:

    units = schema nodes x (config values + config string bytes / 16)
          + 2 x pattern positions x config string bytes

and locating a failing pair's problem costs one more pass per step. The sum over the check is at most
**400 000 000** units, about one second of validation (measured, release build, `tests/bounds.rs`:
4004 nodes over 65 000 values is 260 M units in 0.54 s; four 249-position patterns over 200 KB is
398 M units in 0.78 s). This part of the old budget stays because time is a product: every factor is
bounded by the language, but a check multiplies them and sums over its pairs. What goes is the memory
reasoning (boon's error tree, 240 bytes per failing node and value): the verdict holds no error tree and
a failing pair is one problem, so memory is the inputs and the compiled schemas. A pair past the budget
is not validated: each member using it gets `slick.CONFIG_UNCHECKED` and the result is `incomplete`,
never a hang. Locating a failure is charged too (a pass per step, and one more for the validator's
error): when the budget leaves no room, the problem is reported at the config's root, and the verdict
is still the validator's. `allowed` lists at most 32 values of at most 128 bytes.

On **pass**, the result carries the circuit: every leaf member in derived order (a member after every
member that writes a kind it reads, ties by YAML order; a nested flow's members take its place), each
with its path (`outer/inner`), scope, type, manifest digest and resolved kinds (each read with what
feeds it: `fed_by: {member: PATH}`, the member of its scope that writes the kind, or `{parent: true}`,
the flow manifest's requires); and per scope (`""` the root) the flow, its YAML's digest, its
manifest's digest, and the kinds that cross its boundary.
Running it is the host's. Agent runtime bindings are host config, never the flow's.

## 4. Construct

Append-only tables, one per kind; the host is the only writer, one writer per kind per scope. A
component sees only its `inputs`, never the Construct. A nested flow is a namespace: its requires are
read from its parent, its provides appended to it. **Large outputs are referenced, not carried:** a row
may hold `{uri, media_type, digest, size}` (`urn:slick:schema:v1:common#/$defs/Artifact`), a field
type, never a kind. Wire form: `slick.v1.Construct` of `prototype/core.proto` (namespace -> frames in write order, each an `Any`
holding an `xds.type.v3.TypedStruct` whose `type_url` is the row's kind). slick reads its proto3 JSON
form (`src/construct.rs`, hand-mapped; no protobuf codegen in the crate).

## 5. Results

`{verdict: pass|fail|incomplete, coverage, problems, circuit?}`. A problem is gnx's error-envelope
record (`gnx/components/capabilities/error-envelope.json`) minus `got`, which would quote a value
(SD-06), plus `severity`: `{code, severity: error|warning, path (RFC 6901 pointer), message, fix,
allowed?, source?}`. No message quotes a config or row value. Verdict: `fail` if any error, else
`incomplete` if something could not be checked (`schema-unresolvable`, or a problem that leaves
something unchecked, reported or dropped), else `pass`. Past 256 problems the rest are dropped with one
`slick.PROBLEMS_TRUNCATED`, which by itself changes nothing: a dropped error still fails the result, a
dropped "unchecked" warning keeps it `incomplete`, and dropped plain warnings leave a pass a pass
(alpha.6, R6-04). Coverage: `values-checked` (every config schema resolved and
validated), `schema-unresolvable`, `type-match-only` (no schemas given: no member takes config, or the
check stopped at the door). Never a bare pass. A result is bounded whatever the input: a message is cut
at 1 KiB, a path at 4 KiB, `allowed` at 32 values, and the problems at 256 or 1 MiB in all, then
`slick.PROBLEMS_TRUNCATED`; the verdict is taken over every problem before the cut. No message quotes a
config or row value (a type URL found in config is described, not quoted).

## 6. Type URL grammar

matrix's (`ids.py:1-132`), ported with its tests (`src/type_url.rs`): dot-separated lowercase kebab
segments; no `/`; no segment is `capability`, `skill`, `flow` or `agent`; `slick.*` reserved; one
version segment (`v1`, `v1alpha1`, `v2beta1`) after at least one namespace segment and before at least
one resource segment. For the owners: recon's grammar (`type_url.py:19, 36-37`) accepts a subset, so
recon's names stay valid; hardline's `hardline.v1/completion` is invalid and needs a rename hardline
publishes.

## 7. CLI and bindings

```
slick validate MANIFEST
slick check FLOW --catalog DIR
slick digest MANIFEST|FLOW
slick search --catalog DIR --kind KIND [--role requires|provides|any]
slick falsify MANIFEST --before C --after C [--config FILE] [--namespace NS]
slick schema manifest|flow|common|result|construct
slick --skill
```

JSON on stdout; exit 0 pass, 1 fail, 3 incomplete, 2 could not run (usage, an unreadable file, on
stderr; or the heap backstop, §9, with one `slick.RESOURCE_LIMIT` result line on stdout). `search`
holds `--kind` to the type URL grammar (`slick.TYPE_URL_INVALID`) and marks how each component matches: `declared`, `default` (a pointer finds the kind
through the schema's defaults) or `configurable` (a member's config may name it there). `falsify`
checks that the rows `after` holds beyond `before` in the component's namespace are of kinds it
provides (`slick.UNDECLARED_WRITE`) and that `before` is a prefix of `after` (`slick.CONSTRUCT_REWRITTEN`);
`--config` gives the member's config, for provides that come from it (an addition to the spec's flags).

Python (`slickit`) and TypeScript (`crusts/wasm`): `validate(manifest)`, `check(flow, catalog)`,
`digest(document)`, text in and JSON text out, calling `slick::facade`. The protocol definitions ship
with them (`slickit.protocol`; `protocol.d.ts`, inlined in the package's `.d.ts`).

## 8. Conformance vectors

`vectors/`, run by `tests/vectors.rs`, the CLI gate and both crusts' smoke tests.

- `catalog/`: the eleven real components' manifests (matrix agent-step and model-step; ix environment,
  trials, sense; recon survey and query; matra analyze and keyphrases; mudge pull and check) and seven
  flows (ix experiment run, mudge campaign audit, recon -> model-step, recon -> matra, a nested flow over
  it, matrix's draft-and-triage, the gnx smoke call). Every field cites its source file:line in the
  file's comments. Names a component does not yet publish (all of mudge's, all of matra's, recon's
  adapter type URLs, every flow's) are marked as the owner's to decide.
- `check/`: a positive vector per flow, and a negative per §3 code, each asserting the exact set of
  (code, pointer, source); `check-catalogs/` holds the catalogs a case needs.
- `manifest/`, `falsify/`, `search/`: their verbs. `digest/digests.json` is pinned by
  `tools/pin_digests.py`, which shares no code with the crate; `tools/schema_oracle.py` holds the crate's
  reading of every document to the JSON Schemas with Python's `jsonschema`.

## 9. Security

**Threat model** (security review alpha.2, F-00). Assets: the availability of the process calling slick
(a CLI in CI, a Python host, a browser or Node tab); the integrity of the verdict (a `pass` means the host
wires what slick checked); the confidentiality of secrets authors put in configs by mistake (SD-06). The
attacker controls any manifest, flow, Construct or catalog directory slick is given (a model writing
documents, a fork's PR checked in CI, a third-party catalog), not the command line or the host's code.
The trust boundary is the door (`src/door.rs`) and the catalog walk (`src/catalog.rs`). Acceptable:
refusing a document, `fail`, `incomplete`. Unacceptable: being killed by memory, running for minutes on a
small input, a `pass` the host does not honour, a secret in output. slick runs no code, makes no network
call, never fetches a `$ref`, and reads no file outside what it is given.

**Bounds.** The input language's bounds are in §3, with their reasons. The rest: catalogs: 4096 files,
256 MiB, 8 directories deep; a document is kept as bytes and parsed when a check uses it, never kept
parsed, and its config schema gets a structural read only until a check uses it. Flows: 32 deep, 4096
members in all. Manifests: 64 kinds per side, 16 pointers per side, 4096 matches per pointer, 256 kinds per
member. Circuits: 65 536 resolved kinds, 4 MiB. Type URLs: 256 bytes. Member names: 128 characters.
Results: as in §5; problems are written into a sink that stores nothing past the cap (only whether
what it dropped was an error, or left something unchecked), and every string a problem holds is sized
to what it shows. Reading a catalog costs about 60 ms per MB of manifests (release; about 15 s at the
256 MiB bound), linear, and is not metered: the bound on the catalog's bytes is the bound.

**Measured** (`tests/bounds.rs`, every round-3 and round-5 input under a counting allocator and a clock,
each with a stated peak and wall bound): the largest peak is 47 MiB (15 000 long enum near-misses, a
15 MB flow) and the longest check 0.78 s (release). Before alpha.5 the same inputs reached 3.9 GB
(a 15 MiB `const`), over 4 GB (a 7 MiB key, 32 pairs of a 1 MiB `const`), 896 MB (config depth 115),
17 s (256 unused large schemas compiled at load) and 6.8 s (`a[ab]{850}c`).

**The CLI's backstops.** The `slick` binary also counts the bytes it asks the allocator for, and runs a
watchdog on the wall clock. Past a generous ceiling (2 GiB requested, or `SLICK_MEMORY_LIMIT_MIB`; 60 s,
or `SLICK_TIME_LIMIT_S`) it writes one fixed result line (`incomplete`, one `slick.RESOURCE_LIMIT`
warning) and exits 2. They are backstops for what the bounds above missed, not bounds: they guard the CLI
only (the library and the crusts run on their host's allocator and clock); the heap one counts bytes
requested, not pages resident (a request the system never backs with memory still counts); time is wall
clock, not CPU, so it also ends a read that blocks (a catalog file swapped for a FIFO, below) and needs no
platform call; and either ends the process without a partial result. Once the result is being written,
the clock no longer stops it.

**The YAML subset.** slick reads YAML 1.2; matrix reads with PyYAML (YAML 1.1). So a document passes the
door only where both read the same data. Refused, as `slick.YAML_UNSUPPORTED` with the line:

- U+0085 (NEL), U+2028 and U+2029 anywhere, in YAML and JSON alike: YAML 1.1 reads them as line breaks
  and YAML 1.2 does not, so a comment could hide a key from slick and show it to the host (N-01); and a
  byte-order mark anywhere but offset 0 (one at offset 0 is stripped, N-10);

- anchors, aliases and merge keys (`&a`, `*a`, `<<`): besides reading differently, an alias lets a few
  bytes build gigabytes;
- tags (`!!str`, `!custom`);
- plain (unquoted) scalars a YAML 1.1 host reads as something else: `yes`, `no`, `on`, `off` in any
  case; `0777`, `0o17`, `0x1f`, `0b1`; `1_000`; `12:30`; `1e3`, `1.5e3`; `-.5`; `.inf`, `.nan`; dates and
  times (`2019-01-01`); `=`;
- keys that are not strings: plain `1:`, `~:`, `true:`, and lists or maps as keys.

Everything else is read by YAML 1.2's core schema, which PyYAML then agrees with: `~`, `null` and empty
are null, `true`/`false` booleans, decimal integers and fractions numbers, the rest strings; quoted and
block scalars are strings. Quote a value to keep it a string. `y` and `n` stay strings, as PyYAML reads
them; a host that reads them as booleans (the YAML 1.1 spec's own type list) is outside what slick
checks. JSON documents are held to the same reading: a number with an exponent (`1e3`, which a YAML 1.1
host reads as a string) is refused by the JSON door too (N-09). Value differences that remain, and
change no wiring: a fraction with a zero fractional part (`1.0`) is the integer `1` to slick and the float
`1.0` to PyYAML; a `|` or `>` block scalar at the end of a document without a final line break keeps a
`\n` that PyYAML drops (N-10). Inputs PyYAML refuses and slick reads (a trailing tab, a bare `...`)
fail at the host, not silently. `tools/strict_yaml.py` states the same rule independently, and the
vectors' digests hold the two readers to the same values.

**Known limits** (documented, not closed, in this alpha):

- **Crusts (F-12).** The Python functions hold the GIL for the whole call. Deep documents recurse in the
  validator: call from a thread with at least 8 MiB of stack (the main thread has it; a small worker
  stack can crash the process with SIGBUS). A wasm trap (allocation failure) leaves the module's linear
  memory allocated: drop the instance and load a fresh one. The wasm `check` reads its catalog map with
  plain `serde_json`, so a repeated source name is last-wins.
- **Memory (N-07, measured on macOS arm64, release build).** A document is refused past 262 144 values,
  so one 16 MiB document of tiny values (the review's `[a,a,...]`) peaks at 52 MB RSS and is refused
  (`slick.INPUT_TOO_LARGE`, 0.36 s), where it peaked at 2.48 GB before. A catalog keeps bytes, not
  parsed documents: a small flow checked against a catalog holding 1, 4, 8 and 16 such 16 MiB flows it
  does not use peaks at 54 MB, 161 MB, 304 MB and 572 MB (before: 2.28 GB, 4.51 GB, 9.48 GB, not run).
  The remaining growth, about 35 MB per large document, is the system allocator keeping freed pages
  (nothing is retained: `Catalog::retained_values` is 0, `leaks` finds none, and the same loop under
  mimalloc stays flat at 34 MB). A host that loads very large catalogs can choose its allocator.
- **The secret heuristic (F-13)** misses common shapes (Anthropic keys, `Authorization` headers, DSN
  user:password, 64-hex keys, values under `pass`/`pwd` keys, non-string values under secret-like keys)
  and is an error on what it does catch. It is a fence, not a secrets control: reference secrets
  (`env:`, `file:`, `secret:`), never write them.
- **falsify (F-14)** checks the component's own namespace only: rows written to another namespace,
  including one `before` lacks, are not seen.
- **Control characters (F-15).** C1 controls, bidi overrides and DEL in a key reach `path` and a key's
  quoted name unescaped (JSON escapes only C0). Render results as data, never raw to a terminal.
- **The catalog walk (F-16)** does not follow symbolic links or read special files; since alpha.4 it
  names each one as `slick.CATALOG_DOCUMENT_UNKNOWN`, and a check over the catalog cannot pass. A file
  swapped for a FIFO between the walk and the read can still block the read: give slick a catalog
  directory nobody else writes to while it runs. The catalog is what slick reads: `*.json`, `*.yaml` and
  `*.yml` files (any case) under eight directory levels. A host that reads other files or follows other
  rules is outside what slick checks.
- **Fail-closed availability (N4-04).** A catalog document slick cannot read at all (mode 000), or more
  than 4096 files, fails every check over the catalog (`slick.CATALOG_UNREADABLE`, naming the files);
  junk it can read keeps every check `incomplete`. Whoever can write into the catalog can stop its owner
  from getting a pass. That needs the same write access that already lets them fail any used type URL
  with a shadow document; it is loud, and it names the files. Fail-closed is the default on purpose.
- **`skill` arguments (N-08)** are printable ASCII without whitespace or shell metacharacters, so the argv
  a user approves is the argv that runs; that is all slick checks. `npx --yes pkg`, `sh -c /tmp/x` and
  `curl -o/path URL` are valid argv: the consumer asks the user before running any of them.
- **The release gate (N-11)** refuses a tag that is not exactly `v` + Cargo.toml's version, and decides
  prerelease from that version; nothing publishes while it is `0.4.0-alpha.1`.

## Next (left out, with the reason)

- Flow-level loops, in Dijkstra's shape (declared, a guard over written state, a typed feedback kind, a
  bound): owner ruling 6.
- `when` gating: needs an x.uma domain over board rows, not built.
- Reading a kind while it is still being written (recon's `read_since`, unbounded streams): needs a
  `streams` declaration and host support.
- Declaring determinism, model fingerprints and hidden user-config defaults (matra).
- Generated proto bindings in Python and TypeScript.
- A component's own disk state as contention (recon's mission lock).
- Effects stay unmodeled (SD-12): **an absent effects declaration is not an effect-free component.**

## The wire definition (`slick/v1`)

`proto/slick/v1` defines, in proto3, the wire shapes of the `slick/v1` documents and of what the
Rust core writes: the document specs (`Component`, `Combinator`, `Skill`, `Flow`, `Member`,
`LoopConfig`, `ParallelConfig`), the board (`Frame`, `Construct`, `Reference`), a check's answer
(`CheckResult`, `Problem`, `Circuit` and its members, with `fed_by`, who can end each loop, who is
handed each type and the config's message name), and a run's (`Step`, `TypedConfig`, `Why`,
`Waiting`, `Skipped`, `Ended`, `Status`). `buf lint` and `buf build` pass in this directory. The
prototype's Construct is `prototype/core.proto`, outside the buf module, kept as it was.

The JSON names are the ones slick writes, in snake_case where a field has a `json_name` that
says so. Three things a proto3 message cannot say are in the comments instead: a circuit member's
`form` is a string for a named flow (so the field is a `Value`, with the forms as messages beside
it), a feeder is the string `flow_input` or an object, and a Construct is written as the bare list
of its frames.

**The protos are written by hand and kept in step with the Rust types by a test**,
`tests/proto_names.rs`, until types are generated from them. For every message it compares the
JSON field names the Rust core writes (collected from real values: the reader's own field lists,
the check's result and circuit, a run stepped to its end) with the JSON names parsed from the
`.proto` text, in both directions, and it fails on a message nothing compares. It compares names,
not shapes: a field of the wrong type is the Python smoke test's and the CLI tests' to catch.
