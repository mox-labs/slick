---
name: manifest-model
description: >
  How slick's written documents work: a component's manifest and a flow. Use when writing or reviewing a
  manifest or a flow, or changing src/check.rs, src/model.rs or api/proto/slick/v1alpha1/manifest.proto.
---

# Manifests and flows

The messages and their meaning are in `api/proto/slick/v1alpha1/manifest.proto`: read it first. Real
examples are in `tests/manifests/` and `examples/issue-digest/flow.json`.

A document is JSON: `apiVersion: slick/v1alpha1`, `kind`, `metadata.name`, `spec`. An unknown or repeated
field is refused, so a misspelt `requires` cannot pass as an absent one.

**A component** (`Capability` or `Agent`) has one manifest, with a command for each thing it can be asked to
do. A command names its config type and the types of data it requires and provides. It says nothing of how
the component is reached, and nothing of any flow.

**A flow** (`Flow`) is steps in the order they run.

- A step has a name, a `typedConfig` whose `@type` picks the command, a description of this use, and the
  conditions it waits for and achieves. It does not repeat the data its command reads and writes.
- A condition is a name that belongs to the flow. One a step achieves has an entry in `conditions`. It has
  no `.` or `/`, which tells it from a type of data.
- The flow's `requires` is what it starts from, and its `provides` what it is meant to end with.
- `Parallel`, `Loop`, and a flow used as a step take their `requires` and `provides` from what is inside, so the
  step states none. An `Integrate` states them as any step does.
- With a `config` of its own, a flow can be a step of another.

Check a flow with `cargo run --features cli -- check FLOW --catalog DIR`. What the tool prints for `--skill`
(`src/bin/guide.md`) is the format as a model is taught it, so it changes with the format. Each problem has a code and says
what would put it right (`src/model.rs`). The order of problems follows the formal model, so a change to the
check is compared with it before it is kept (`tests/construct.rs`).
