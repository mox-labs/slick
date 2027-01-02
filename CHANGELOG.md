# Changelog

Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versioning: [SemVer](https://semver.org/spec/v2.0.0.html).

The entry for 0.3.0 is of a version that was written and never released. The decisions (`SD-*`), pages and finding codes (`SLICK-E*`, `SLICK-W*`) it cites are not in this repository.

## [0.4.0-alpha.1] — unreleased

**Alpha.** slick is written anew. 0.3 manifests do not parse and there is no migration. Two earlier drafts of
this version were never released, and nothing of them is left in the code.

### Added

- **Flows.** A component has one manifest, which describes the commands it can be asked to do. A flow is
  steps in order, each a typed config, a description of this use and the conditions it waits for and achieves.
  Documents are JSON, `slick/v1alpha1`, and closed: a field slick does not know is refused.
- **Composition.** `Parallel`, `Loop` (a set number of rounds), `Integrate` (a component of yours, `Last` or
  `All`), and a flow used as a step.
- **`check`** gives every problem at once, each with a code and what would put it right, or a checked flow.
- **`Run`**: `start`, `next`, `complete`, `choose`, `retry`, `skip`, `result`. What the steps made is a
  construct, which keeps rounds, branches and flows apart. An item that is there more than once under a name
  is handed over once. The result says what was established, what was not, and which steps were skipped, with
  a reason (`failed`, `unanswered`, `stopped`) and a message, or passed over.
- **`Channel`** (proposed): flows live on a channel, and the work that is waiting for each.
- **The host's part in Rust, Python and TypeScript**: `TypedExtensionRegistry`, `SemanticExtensionRegistry`,
  `drive` and `drive_channel` (`driveChannel`). In those loops a component that integrates and hands back only
  frames it was handed has chosen them, and is recorded with `choose`.
- **Types generated from the protos** in all three languages.
- **The `slick` command**, behind the feature `cli`: `validate`, `check` and `search`, which read JSON and YAML and
  answer in JSON, and `--skill`, which prints how to write a manifest and a flow.
- **A Claude Code plugin** in `plugin/`, with those three as tools and skills for designing and composing components.
- **The handbook** in `handbook/`, whose figures run the kernel.
- **The semantics in Lean** in `formal/`, and the RFCs in `rfcs/`.
- `examples/issue-digest`: a flow on the real recon and matrix, with matrix's mock for the model.

### Removed

- The manifest of 0.3 and those of the earlier drafts, with their commands, their conformance vectors
  (`vectors/`) and the tools that checked them. `tests/cases.jsonl` has the cases in use now.
- The documentation under `docs/`. `handbook/` replaces it.

## [0.3.0] — unreleased

**Pre-alpha.** This is the dirt road (SD-01 scope line): local filesystem resolution,
flat Flows, no cryptography, no remote stores, no tree hashing. `attestations` is
schema-present and unverified; skill package digests are an empty-string sentinel
until P-02 lands. The wire format is schema revision 1 and may still change before
1.0 — a revision that breaks reading moves `schema_version`, and manifests written
today are not guaranteed to validate against a later revision. Digests are stable
for what revision 1 can read, and the cross-host byte-equality gate (SD-03) has not
yet been run across all three bindings, so digests are not yet public fact.

0.3.0 replaces the five-field manifest of 0.2.0 wholesale. There is no migration
path: 0.2.0 artifacts do not parse.

### Added

- **The v1 manifest** — exactly seven fields: `schema_version, name, summary, kind,
  spec, supersedes?, attestations?` (SD-02). Closed world at every level: an unknown
  member is rejected with `SLICK-E001`.
- **Identity by digest** — `SHA-256( JCS( manifest minus attestations ) )` over
  pinned I-JSON, RFC 8785 (SD-03). No `id` field and no locations in any artifact
  (SD-11). `supersedes` pins prior revisions by digest and is the only inter-revision
  relation.
- **Four kinds** — `Capability`, `Skill`, `Flow`, `Agent`; `kind` gates the `spec`
  shape and nothing else (SD-04). Agent is live as of 2026-08-18: its spec pins an
  agent-definition file by digest and carries optional `capabilities`, `skills`,
  `requires`, and `provides`. Agent ports are boundary I/O only — the middle is
  unmodelled by design.
- **Named-map ports** — `requires` / `provides` are `port-name → type_url` per
  endpoint, disjoint per endpoint; Flow bindings key on port names (SD-05).
- **The validate kernel** (`src/validate.rs`) — pure, no fs or io: WF-COMMON,
  WF-CAP, WF-SKILL, and the Flow wiring kernel FW-1..FW-7, FW-10, FW-C, judged
  against a `Resolver` snapshot. Every finding carries a stable code
  (`SLICK-E001`…`E027`, `W001`…`W004`), a JSON pointer, and a remedy.
- **Coverage on every verdict** — `values-checked | type-match-only |
  schema-unresolvable`. A bare PASS is forbidden output (SD-06). Coverage describes
  config resolution depth only; it never attests that pinned constituents were
  resolved (SD-10).
- **Bounded verdicts** — findings are capped per artifact with an explicit truncation
  sentinel; a truncated verdict says so rather than reading as exhaustive. Per-finding
  text never embeds input-sized content (SD-10, security F-07).
- **Flow wiring, v0** — members are Capabilities pinned by digest and resolved from
  local-directory stores. Sources are derived, not declared; there is no entry-point
  field (SD-08). Ordering edges (`after: [alias…]`) join the same run graph as data
  edges, and FW-10 covers both in one acyclicity pass.
- **Acyclicity as a recoverable placeholder** — the rejection diagnostic names the
  cycle's members *and* the placeholder status, so "slick forbids feedback" cannot
  harden into doctrine (SD-09).
- **The secrets fence** — secret values never appear in an artifact; config values
  reference environment or secret-manager keys (SD-06). `SLICK-W002` flags likely
  secrets by known shape and by an entropy fallback, and one conformance vector
  enforces the fence.
- **Conformance vectors** (`vectors/`) — 48 artifact + `.expected.json` pairs
  asserting reasons, not just verdicts: exact code sets and message substrings, with
  negative and adversarial cases (SD-10). Run by `tests/vectors.rs`.
- **A falsification suite** (`tests/security.rs`) — findings carry a falsifying test,
  not vibes (SD-14).
- **The `slick` CLI**, feature-gated behind `cli`: `validate`, `digest`, `new`.
  Feature-gated so the default build, the crusts, and every wasm target never see
  clap.
- **The store shell** (`src/store.rs`) — `LocalDirStore` indexes `*.json` by computed
  digest, with 16 MB per-file and 256 MB aggregate ceilings surfaced as issues.
- **`docs/`** — the published spec line, rewritten to the ratified floor: concise
  core, comprehensive reference under `docs/reference/`.
- **This changelog.**

### Changed

- **Identity is computed over the canonical re-emission** (SD-03, amended 2026-08-26,
  owner-ratified option A). Parse through the conforming door, re-serialize
  canonically, strip `attestations`, JCS, hash. Identity is a function of manifest
  *meaning*: key order, whitespace, and the declared synonymy *empty collection ≡
  absent field* cannot move a digest, and `digest_bytes(b) = parse(b).digest()` holds
  by construction. The prior parse-then-reserialize path moved the digest of any
  manifest carrying an empty optional collection — on the exact repair-loop path the
  design was motivated by. Exactly one public identity function per binding; no tool
  hashes bytes directly as identity.
- **The synonymy is now enforced for every optional collection**, not just the bare
  ones. `Manifest.supersedes`, `CapabilitySpec.skills`, `FlowSpec.skills`,
  `Instance.after`, and `AgentSpec.{capabilities, skills, requires, provides}`
  serialized under `Option::is_none`, which let a present-but-empty collection survive
  canonical re-emission and move the digest — so one component authored two equally
  legal ways got two identities. All eight now emit under an absent-or-empty
  predicate. Guarded by a per-field twin-law test
  (`tests/identity.rs::empty_and_absent_share_identity_for_every_optional_collection`)
  and by the cross-host matrix, where the corresponding twin laws went from 14/22 to
  **22/22**. No shipped artifact's digest moved: the empty form collapses onto the
  absent form's existing identity.
- **`type_url` grammar unified** — one grammar, dotted kebab-case with the
  kind-segment fence (`SLICK-E022`). Examples, templates, and vectors mint `gnx.*`
  (SD-13). Type URLs never dereference and no artifact's validity depends on DNS
  state.
- **`config` is a `type_url`, not an inline schema** (SD-06); instance config travels
  as the `TypedStruct` envelope `{type_url, value}`.
- **Single-producer relaxed to fan-in** — ≥1 producer per consumed topic is legal;
  merge order is runtime-owned (SD-09). Topic delivery is broadcast; competing-consumer
  semantics are non-conforming for v0 executors.
- **Python and WASM crusts rebuilt against the v1 surface.** Both expose `Manifest`
  and `TypedStruct` only — never the registry — and bind the core rather than
  reimplementing it (SD-14).
- Root `Cargo.toml`, `crusts/python/Cargo.toml`, and `crusts/wasm/Cargo.toml` bumped
  `0.2.0 → 0.3.0` together.

### Fixed

- **The Python wheel is now `abi3`** (`abi3-py311` on pyo3). `pyproject.toml` declares
  `requires-python = ">=3.11"` while the release workflow builds one interpreter
  (`-i python3.12`), so a 3.11 user was promised a wheel that no job produced. One
  build per platform now emits a `cp311-abi3` wheel that installs on every CPython
  3.11+ and, by the limited API's forward guarantee, on interpreters newer than the
  one it was built against. Metadata and artifacts now agree.
- **`import slickit` works.** The crust re-exports `Manifest` and `TypedStruct` from
  `_native`; CI's wheel smoke test imports, round-trips, and pins the cross-language
  digest against the Rust constant. 0.2.0 shipped an unimportable wheel.
- **The workspace is actually tested.** Members are `[".", "crusts/python",
  "crusts/wasm"]` with no `default-members`, so `cargo test --workspace
  --all-features` reaches the crusts. Previously `default-members = ["."]` hid them
  from CI.
- **Unknown fields are no longer silently dropped.** `deny_unknown_fields` on every
  wire struct, with the `schema_version` peek (`SLICK-E020`) running *before* the
  closed-world door — so a future-revision artifact gets "upgrade the tool", never
  "remove the unknown field".
- **The WASM ES `Map` leak.** `Serializer::json_compatible()` on both `toObject`
  surfaces; `fromObject` routes through the checked JSON door. A Rust round-trip test
  could not have caught this — it took a cross-implementation vector.
- **`wasm-bindgen` exactly pinned** (`=0.2.114`). The crate ABI is coupled to the CLI
  version; a floating caret was an ABI break waiting to happen.
- **The SD-03 parse pins hold on every construction path** (security F-01) —
  duplicate-key rejection and the ±2^53 number domain apply on `from_json_bytes`
  *and* the serde `Deserialize` door, in the core and in both crusts. The plain serde
  door previously bypassed them.
- **Input is bounded** (security F-02) — over 16 MB is refused with `SLICK-E023`,
  which also guards the identity door.
- **Secret-detection recall** (security F-06) — an entropy fallback in `SLICK-W002`
  catches high-entropy tokens that no known-prefix rule matches.

### Removed

- The five-field manifest of 0.2.0: `type_url`, `source`, `relations`, and the flat
  `requires` / `provides` lists are gone. Each has a designated home — identity to
  the digest, fetch to stores, replaces to `supersedes`, deps to typed ports (SD-02
  fence). Do not reintroduce them under any name.
- `id`, `depends_on`, `composes_with`, warrants-on-wire, and inline `config_schema`
  are fenced out permanently (SD-02).
- The `cix.*` type_url root, from `src/`, `crusts/`, examples, templates, and vectors.
- The legacy `docs/src/decisions.md` D1–D8 numbering, retired in favour of `SD-*`.

### Known gaps

- **`attestations` carries no cryptography.** It is schema-present, optional, and
  unverified; the signed-preserve path is unreachable until revocation and
  trust-store semantics are ratified (SD-11, P-04).
- **Effects are unmodelled.** An absent effects declaration is not an effect-free
  component — nothing may read manifest silence as safety (SD-12).
- **No Flow-in-Flow, no Skill or Agent members in a Flow** (SD-08; parked P-03).
- **Skill package content is unmanaged.** Packages live on disk and harnesses load
  them natively; the package digest is an empty-string sentinel until canonical tree
  serialization lands (SD-07, P-02).
- **Remote stores are not implemented.** Local-directory resolution only (SD-11, P-05).
- **npm publish is disabled** in `.github/workflows/release.yml` pending npm org and
  2FA setup, so a tag ships crates.io and PyPI only.
- **The wasm crust has no automated CI coverage.** Its npm publish is disabled and it
  carries no Rust tests of its own, so the cross-host digest matrix is the only thing
  that exercises it — and that is run by hand, not on every commit. A wasm-side
  regression between matrix runs would not be caught by the test gate.
- **The digest matrix covers one platform.** Darwin arm64 only; the three hosts differ
  in language and runtime, not in CPU or OS.

### Verification

- **The SD-03 cross-host digest matrix is run and closed** — the ship gate SD-03 names
  before any registry publish mints digests as public fact. 111 artifacts (48 repo
  vectors + 63 purpose-built adversarial), three hosts (Rust CLI, the `cp311-abi3`
  Python wheel, the wasm crust under node), **0 divergences**: 88 artifacts with an
  identical digest string on 3/3 hosts and 23 rejected by 3/3 with the same stable code
  and message. All 22 twin laws asserted about the digest function hold. Evidence and
  rerunnable scripts: `lab/digest-matrix/`, results in
  `results/matrix-20260831-r2.{json,md}` (run 1, `matrix-20260831.{json,md}`, is the
  pre-fix baseline that found the synonymy defect above).
- **The abi3 wheel is verified behaviourally**, not just by its tag: the one
  `cp311-abi3` artifact was replayed over the whole 111-artifact corpus on CPython
  3.11, 3.12, 3.13, and 3.14 with zero deviations, including all 23 error paths.

## [0.2.0] — 2026-03-24

Five-field manifest (`type_url`, `source`, `requires`, `provides`, `relations`);
`TypedConfig` renamed to `TypedStruct`. Superseded in full by 0.3.0. The published
wheel was unimportable — see *Fixed* above.

## [0.1.0] — 2026-03-10

First extraction of `slickit` from geist.sh as a free-licensed package: the
`TypedRegistry` and `TypedStruct` surface.
