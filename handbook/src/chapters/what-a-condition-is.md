Somebody hands you a sheet of paper with numbers on it. You can see that it is a list of issues. You can't see that it is *the list for Monday's digest*, or that your colleague has already approved it. The first is in the thing. The other two are in the situation.

slick keeps those apart. What a thing is, is its [[type]], and the component that makes it says so. What holds in this piece of work, is a [[condition]], and the flow says so.

**Try:** Sort these. Is it what something is, or what holds here?

::figure SortNames

A condition can be one of two sorts, and the difference is easy to hear when you say it aloud.

| A condition says | For example |
|---|---|
| Something is there to use | `draft`, `open-issues-selected` |
| Something has happened | `approved`, `tests-pass`, `letter-sent` |

The first sort is usually a piece of data with a role. The data travels with it: a step that waits for `draft` is handed the draft. The second sort is a fact, and there may be nothing worth reading in it. A step that waits for `approved` is glad to know, and goes on.

slick treats both the same. Each has a name, and the name is there or it isn't.

::why meaning

## Say it so that it can be false

A good condition is one you could be wrong about. `step-two-done` only says that time has passed. `tests-pass` says something about the world, and somebody could check. `digest` is a thing, `digest-approved` is a claim.

A flow lists its conditions in one place, so that a misspelled one is caught.

When you write a flow, start from the last one. What has to be true at the end? Then ask what has to be true before that. You often have most of the flow before you have thought about a single component.
