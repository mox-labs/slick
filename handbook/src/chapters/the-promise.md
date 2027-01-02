Say a flow passes the check, and on Monday the last thing it promised isn't there. What do you know?

You know there is a reason, and you can find it by walking backwards.

**Try:** Make one of the steps fail. Then two. Follow the line back from what is missing.

::figure TraceBack

Each step that didn't run lacked something. Something else should have given that. Go there, and either it didn't run for the same sort of reason, or it is the one that failed. The walk always ends, because a flow has a first step.

So this is what a pass promises: every run comes to an end, as long as its parts do and nobody tries again for ever. Each thing the flow promised is there at the end, or some step that failed, or that gave less than it said it could, accounts for its absence. This has been proved for every flow that passes, and the proof is checked by a computer.

This is what it doesn't promise:

- **That the work is good.** `digest-written` means that a step finished.
- **That a manifest is honest.** If a part says it gives rows and never does, the check believes it. Run the part to find out.
- **That a fact is still fresh.** That was [the chapter before this one](#still-true).
- **That it ends by Friday.** slick has no clock. [Somebody else has](#no-answer).

It is a small promise and it holds everywhere, which is what makes it useful. You never have to ask whether a thing was forgotten in the wiring. You can spend your attention on whether the work is right.
