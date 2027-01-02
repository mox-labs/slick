---
name: composing-flows
description: >-
  This skill should be used when the user asks to "write a slick manifest", "describe this
  component for slick", "write a flow", "compose these components into a flow", "wire these
  components together in slick", "how should these components work together", "check this flow", "can this flow have a loop" or "fix this slick check problem", or
  when a `slick/v1alpha1` document is being written or changed, since a manifest or flow written
  from memory of the format drifts from what the installed `slick` accepts, and the binary
  prints the guide for its own version. Provides the route to that guide (`slick --skill`)
  the write, check, fix loop, and the questions that decide how several components act together. Not for deciding what a component should be or where its
  boundary goes (aces).
---

# Composing flows

## Across components

`aces` is about one component. This skill is about several, and there two questions come up that are easy to
mistake for one.

The first is whether the parts fit: whether each is given what it requires, in the kind it expects. That can
be settled before anything runs. Wiring is where models go wrong most, and where a person reading the result
is least likely to notice, since every step looks reasonable by itself. Written as a slick flow, components
applied to configs, in order, with what it starts from and ends with declared, it is settled by `slick check`. The person is spared
tracing it by hand, and Claude has an answer that does not rest on its own confidence.

The second is how the parts act together once it runs, and no check on the wiring answers it. Two parts that
fit perfectly can both write the same result, or wait for each other, or carry on after a third has failed.
The host runs the flow, so these are settled between its design and the host's, and they are cheapest to
settle while the flow is still a page:

- What does each part share with the others, and which one part writes it? With two writers, the result
  depends on which came last.
- What lets a part begin? Having what it needs is a better answer than its place in a list, because the
  order then follows from the parts when one is added.
- When a part fails, or can do only some of what was asked, who finds out, and who decides whether the rest
  goes on? The part knows what it could not do. Whether that is enough is for the flow's purpose to say.
- What ends it, when parts answer each other: a count, a budget, a person?
- Does it need several parts at all? One component with a plain function inside has none of these questions.

These are this kit's practice and no study of them is claimed. When the answers keep coming out awkward, the
cut between the components is usually wrong, and that is a question for `aces`.

## The format is the binary's

The format belongs to the `slick` binary, and it is an alpha that is still changing. So this skill carries no
copy of it. The binary prints the guide for its own version:

```
slick --skill
```

A manifest or flow written from memory of an earlier version can look right and fail the check, or pass it
and mean something else.

## The loop

1. Load the guide with `slick --skill`.
2. Describe each component that has no manifest yet, from what its code really requires and
   provides. A manifest for a component that does not exist, or one that states more than the
   code does, makes the check pass on a fiction.
3. Write the flow.
4. Run the check, with `slick check FLOW --catalog DIR` or the `slick_check` tool, and read the
   problems. Each carries a code, the step it is about and what would put it right. Fix the document and
   check again until it passes.
5. Hand the flow to the host that runs it. A host checks the flow again before it starts a run,
   and that is expected.

## Flows inside flows, and loops

A flow can be a step of another, and stays checkable there as long as it presents what it requires
and provides the way a component does. A loop, a critic or a retry says where it starts, what bounds it, and
reads only what was already written, or else its meaning depends on the order in which things happen to run.
`references/nesting-and-loops.md` has the reasons, the questions to ask, and what a check made before
running cannot promise. That is design guidance. Whether the installed version accepts a loop at all is in `slick --skill`.

## When `slick` is not installed

The check is then not run, and the honest report says so: "slick check: not run (slick is not
installed)". A flow that was only read by eye has not been checked, and whoever runs it needs
to know that. Installing the binary is the user's decision, and the note at the start of the
session says how it is asked.

## Hand-offs

Deciding what a component is, where its boundary goes or what its config should hold is
design, and belongs to `aces`. When a flow needs a component that does not
exist, it is designed there before it is described here.
